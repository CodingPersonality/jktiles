import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/navigation_back.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../../shared/widgets/terra_feedback.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/salesman_models.dart';
import 'salesmen_providers.dart';
import 'widgets/salesman_form_sheet.dart';

const _ledgerMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _formatLedgerDate(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = _ledgerMonths[dt.month - 1];
  return '$day $month ${dt.year}';
}

/// Live sales ledger and statement screen for a specific Salesman.
class SalesmanLedgerScreen extends ConsumerStatefulWidget {
  const SalesmanLedgerScreen({
    super.key,
    required this.salesmanId,
    this.initialProfile,
  });

  final String salesmanId;
  final SalesmanProfile? initialProfile;

  @override
  ConsumerState<SalesmanLedgerScreen> createState() =>
      _SalesmanLedgerScreenState();
}

class _SalesmanLedgerScreenState extends ConsumerState<SalesmanLedgerScreen> {
  final _searchController = TextEditingController();
  LedgerEntryFilter _filter = LedgerEntryFilter.all;
  SalesmanReportPeriod _reportPeriod = SalesmanReportPeriod.weekly;
  DateTimeRange _selectedDateRange = DateTimeRange(
    start: DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    ).subtract(const Duration(days: 6)),
    end: DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    ),
  );
  String _searchQuery = '';

  Future<void> _pickReportDateRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialRange = DateTimeRange(
      start: DateTime(
        _selectedDateRange.start.year,
        _selectedDateRange.start.month,
        _selectedDateRange.start.day,
      ),
      end: DateTime(
        _selectedDateRange.end.year,
        _selectedDateRange.end.month,
        _selectedDateRange.end.day,
      ),
    );
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: initialRange,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 5, 12, 31),
      helpText: 'Customize Date (From X to Y)',
      saveText: 'Apply',
      fieldStartLabelText: 'From date',
      fieldEndLabelText: 'To date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateRange = picked;
      _reportPeriod = SalesmanReportPeriod.customDate;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  SalesmanProfile? _resolveProfile(List<SalesmanProfile>? list) {
    if (list != null) {
      for (final item in list) {
        if (item.id == widget.salesmanId) {
          return item;
        }
      }
    }
    return widget.initialProfile;
  }

  Future<void> _openAddEntry(
    BuildContext context,
    SalesmanProfile profile,
    AppUser? user,
  ) async {
    final requiresFirebaseAuth =
        Firebase.apps.isNotEmpty &&
        (user == null || user.isAnonymous || user.isPreviewSession);
    if (requiresFirebaseAuth) {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (sheetCtx) => Padding(
          padding: const EdgeInsets.all(AppConstants.pageMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Sign In to Record Entries',
                style: Theme.of(sheetCtx).textTheme.headlineMedium?.copyWith(
                  fontFamily: TerraTypography.displayFont,
                ),
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Text(
                'Anyone can view live salesman ledgers. Please sign in with a team or dealer account to record new sales, payments, or returns.',
                style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppConstants.gutterLg),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.go(AppConstants.accountRoute);
                },
                icon: const Icon(Icons.login_rounded),
                label: const Text('Go to Account Sign In'),
              ),
            ],
          ),
        ),
      );
      return;
    }

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LedgerEntryFormSheet(
        profile: profile,
        createdByUid: user?.id ?? 'preview-user',
      ),
    );
    if (added == true && context.mounted) {
      TerraSnack.success(context, 'Ledger updated for ${profile.name}');
    }
  }

  Future<void> _openEditEntrySheet(
    BuildContext context,
    SalesmanProfile profile,
    SalesmanLedgerEntry entry,
  ) async {
    final user = ref.read(authControllerProvider);
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LedgerEntryFormSheet(
        profile: profile,
        createdByUid: user?.id ?? entry.createdByUid,
        existingEntry: entry,
      ),
    );
    if (updated == true && context.mounted) {
      TerraSnack.success(context, 'Transaction entry updated');
    }
  }

  Future<void> _openStatementSheet(
    BuildContext context,
    SalesmanProfile profile,
    SalesmanLedgerSummary summary,
    SalesmanPeriodReports periodReports,
    List<LedgerEntryWithBalance> entries,
  ) async {
    final buf = StringBuffer()
      ..writeln('${AppConfig.appName} — Sales Ledger Statement')
      ..writeln('${profile.name} (${profile.code}) · Salesman');
    if (profile.companyName.isNotEmpty) {
      buf.writeln('Showroom: ${profile.companyName}');
    }
    if (profile.territory.isNotEmpty) {
      buf.writeln('Territory: ${profile.territory}');
    }
    if (profile.phone.isNotEmpty) {
      buf.writeln('Phone: ${profile.phone}');
    }
    buf
      ..writeln('---')
      ..writeln('Total Sales: ${TerraFormat.inr(summary.totalSalesInr)}')
      ..writeln('Collected: ${TerraFormat.inr(summary.totalPaymentsInr)}')
      ..writeln(
        'Returns & Adj: ${TerraFormat.inr(summary.totalReturnsInr + summary.totalAdjustmentsInr)}',
      )
      ..writeln('Balance Due: ${TerraFormat.inr(summary.balanceDueInr)}')
      ..writeln(
        'Volume: ${summary.totalBoxes} boxes (${TerraFormat.sqFt(summary.totalSqFt)})',
      )
      ..writeln('---')
      ..writeln('Personal Period Reports:');
    for (final r in periodReports.all) {
      buf.writeln(
        '- ${r.period.label} (${r.rangeLabel}): Sales ${TerraFormat.inr(r.totalSalesInr, decimals: 0)}, '
        'Collected ${TerraFormat.inr(r.totalPaymentsInr, decimals: 0)}, '
        '${r.totalBoxes} boxes (${r.saleCount} sales)',
      );
    }
    buf
      ..writeln('---')
      ..writeln('Transactions (${entries.length}):');

    for (final row in entries) {
      final e = row.entry;
      final prefix = switch (e.entryType) {
        LedgerEntryType.sale => '+',
        LedgerEntryType.clearedSale => 'Cleared ',
        LedgerEntryType.payment ||
        LedgerEntryType.returnCredit ||
        LedgerEntryType.adjustment =>
          '-',
      };
      buf.writeln(
        '- ${_formatLedgerDate(e.entryDate)} | ${e.entryType.label} | ${e.referenceNo} | '
        '${e.customerName} | $prefix${TerraFormat.inr(e.amountInr)} '
        '(Bal: ${TerraFormat.inr(row.runningBalanceInr)})',
      );
    }
    final statementText = buf.toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.pageMargin,
          0,
          AppConstants.pageMargin,
          AppConstants.gutterLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ledger Statement',
              style: Theme.of(sheetCtx).textTheme.headlineMedium?.copyWith(
                fontFamily: TerraTypography.displayFont,
              ),
            ),
            const SizedBox(height: AppConstants.gutterSm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(AppConstants.gutterMd),
                  decoration: BoxDecoration(
                    color: Theme.of(sheetCtx).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(
                      AppConstants.radiusDefault,
                    ),
                    border: Border.all(
                      color: Theme.of(sheetCtx).colorScheme.outlineVariant,
                    ),
                  ),
                  child: SelectableText(
                    statementText,
                    style: TerraTypography.tabular(
                      Theme.of(sheetCtx).textTheme.bodySmall,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: statementText));
                if (sheetCtx.mounted) {
                  Navigator.of(sheetCtx).pop();
                  TerraSnack.success(context, 'Ledger statement copied');
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy Statement'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteEntry(
    BuildContext context,
    SalesmanLedgerEntry entry,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Remove Ledger Entry?'),
        content: Text(
          'Delete ${entry.entryType.label} (${entry.referenceNo}) for '
          '${TerraFormat.inr(entry.amountInr)}? Running balance will recalculate automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(salesmenRepositoryProvider).deleteLedgerEntry(
          salesmanId: widget.salesmanId,
          entryId: entry.id,
        );
    if (context.mounted) {
      TerraSnack.success(context, 'Ledger entry removed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final user = ref.watch(authControllerProvider);
    final isAdmin = user?.isAdmin ?? false;

    final listAsync = ref.watch(salesmenListProvider);
    final ledgerAsync = ref.watch(salesmanLedgerEntriesProvider(widget.salesmanId));
    final profile = _resolveProfile(listAsync.value);

    if (profile == null) {
      return TerraBackScope(
        fallbackRoute: AppConstants.salesmenRoute,
        child: Scaffold(
          appBar: AppBar(
            leading: const TerraBackButton(
              fallbackRoute: AppConstants.salesmenRoute,
            ),
            title: const Text('Sales Ledger'),
          ),
          body: listAsync.isLoading
              ? const Center(child: CircularProgressIndicator())
              : const ErrorView(
                  title: 'Salesman Not Found',
                  message: 'Salesman profile could not be found.',
                ),
        ),
      );
    }

    final entries = ledgerAsync.value ?? const <SalesmanLedgerEntry>[];
    final (summary, rowsWithBalance) = SalesmanLedgerSummary.compute(entries);
    final periodReports = SalesmanLedgerSummary.computePeriodReports(entries);
    final customDateReport = SalesmanLedgerSummary.computeCustomRangeReport(
      entries,
      startDate: _selectedDateRange.start,
      endDate: _selectedDateRange.end,
    );
    final activePeriodReport =
        _reportPeriod == SalesmanReportPeriod.customDate
            ? customDateReport
            : periodReports.byPeriod(_reportPeriod);
    final filteredRows = rowsWithBalance.where((row) {
      final entry = row.entry;
      final matchesFilter = switch (_filter) {
        LedgerEntryFilter.all => true,
        LedgerEntryFilter.sale => entry.entryType.countsAsSale,
        LedgerEntryFilter.payment => entry.entryType.countsAsPayment,
        LedgerEntryFilter.returnCredit =>
          entry.entryType == LedgerEntryType.returnCredit ||
              entry.entryType == LedgerEntryType.adjustment,
      };
      if (!matchesFilter) return false;
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return entry.referenceNo.toLowerCase().contains(q) ||
          entry.customerName.toLowerCase().contains(q) ||
          entry.tileSummary.toLowerCase().contains(q) ||
          entry.paymentMode.toLowerCase().contains(q) ||
          entry.notes.toLowerCase().contains(q);
    }).toList(growable: false);

    return TerraBackScope(
      fallbackRoute: AppConstants.salesmenRoute,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 68,
          leading: const TerraBackButton(
            fallbackRoute: AppConstants.salesmenRoute,
          ),
          title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              profile.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: TerraTypography.displayFont,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${profile.code} · Salesman Ledger',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Statement',
            onPressed: () => _openStatementSheet(
              context,
              profile,
              summary,
              periodReports,
              rowsWithBalance,
            ),
            icon: const Icon(Icons.share_rounded),
          ),
          if (isAdmin)
            IconButton(
              tooltip: 'Edit Profile',
              onPressed: () async {
                final saved = await showSalesmanFormSheet(
                  context: context,
                  initial: profile,
                );
                if (saved && context.mounted) {
                  TerraSnack.success(context, 'Profile updated');
                }
              },
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfileDetailCard(profile: profile),
                    const SizedBox(height: AppConstants.gutterMd),
                    _LedgerAccountSummaryCard(
                      profile: profile,
                      summary: summary,
                      semantic: semantic,
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                    _PersonalReportsCard(
                      activeReport: activePeriodReport,
                      selectedPeriod: _reportPeriod,
                      semantic: semantic,
                      onPeriodChanged: (p) {
                        if (p == SalesmanReportPeriod.customDate) {
                          _pickReportDateRange();
                        } else {
                          setState(() => _reportPeriod = p);
                        }
                      },
                      onChangeDate: _pickReportDateRange,
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Transactions (${filteredRows.length})',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontFamily: TerraTypography.displayFont,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () =>
                              _openAddEntry(context, profile, user),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                          label: const Text('Add Entry'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppConstants.gutterSm),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() => _searchQuery = value.trim());
                      },
                      decoration: InputDecoration(
                        hintText: 'Search ref #, buyer, tile, payment mode...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterSm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _LedgerFilterChip(
                            label: 'All (${rowsWithBalance.length})',
                            selected: _filter == LedgerEntryFilter.all,
                            onTap: () =>
                                setState(() => _filter = LedgerEntryFilter.all),
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          _LedgerFilterChip(
                            label: 'Sales',
                            selected: _filter == LedgerEntryFilter.sale,
                            onTap: () => setState(
                              () => _filter = LedgerEntryFilter.sale,
                            ),
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          _LedgerFilterChip(
                            label: 'Payments',
                            selected: _filter == LedgerEntryFilter.payment,
                            onTap: () => setState(
                              () => _filter = LedgerEntryFilter.payment,
                            ),
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          _LedgerFilterChip(
                            label: 'Returns / Adj.',
                            selected: _filter == LedgerEntryFilter.returnCredit,
                            onTap: () => setState(
                              () => _filter = LedgerEntryFilter.returnCredit,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                  ],
                ),
              ),
              if (ledgerAsync.isLoading && rowsWithBalance.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (ledgerAsync.hasError && rowsWithBalance.isEmpty)
                SliverToBoxAdapter(
                  child: ErrorView(
                    title: 'Could Not Load Ledger',
                    message: ledgerAsync.error.toString(),
                    retryLabel: 'Retry',
                    onRetry: () => ref.invalidate(
                      salesmanLedgerEntriesProvider(widget.salesmanId),
                    ),
                  ),
                )
              else if (filteredRows.isEmpty)
                SliverToBoxAdapter(
                  child: TerraCard(
                    tone: TerraCardTone.container,
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 36,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(height: AppConstants.gutterSm),
                        Text(
                          _searchQuery.isNotEmpty ||
                                  _filter != LedgerEntryFilter.all
                              ? 'No matching ledger entries'
                              : 'No ledger entries recorded yet',
                          style: theme.textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppConstants.gutterXs),
                        Text(
                          'Tap Add Entry to record a sale, payment receipt, or return.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: filteredRows.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppConstants.gutterMd),
                  itemBuilder: (context, index) {
                    final row = filteredRows[index];
                    return _LedgerEntryCard(
                      row: row,
                      isAdmin: isAdmin,
                      onEdit: isAdmin
                          ? () => _openEditEntrySheet(context, profile, row.entry)
                          : null,
                      onDelete: isAdmin
                          ? () => _confirmDeleteEntry(context, row.entry)
                          : null,
                    );
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _ProfileDetailCard extends StatelessWidget {
  const _ProfileDetailCard({required this.profile});

  final SalesmanProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: colorScheme.secondaryContainer,
                child: Text(
                  profile.initials,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontFamily: TerraTypography.displayFont,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppConstants.gutterXs,
                      runSpacing: AppConstants.gutterXs,
                      children: [
                        TerraMonoBadge(text: profile.code),
                        const TerraStatusPill(
                          label: 'Salesman',
                          tone: TerraPillTone.neutral,
                        ),
                        TerraStatusPill(
                          label: profile.isActive ? 'Active' : 'Inactive',
                          tone: profile.isActive
                              ? TerraPillTone.success
                              : TerraPillTone.warning,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Wrap(
            spacing: AppConstants.gutterMd,
            runSpacing: AppConstants.gutterXs,
            children: [
              if (profile.companyName.isNotEmpty)
                _MetaInfoChip(
                  icon: Icons.storefront_outlined,
                  label: profile.companyName,
                ),
              if (profile.territory.isNotEmpty)
                _MetaInfoChip(
                  icon: Icons.location_on_outlined,
                  label: profile.territory,
                ),
              if (profile.phone.isNotEmpty)
                InkWell(
                  borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: profile.phone));
                    if (context.mounted) {
                      TerraSnack.success(
                        context,
                        'Phone ${profile.phone} copied',
                      );
                    }
                  },
                  child: _MetaInfoChip(
                    icon: Icons.call_outlined,
                    label: profile.phone,
                    highlight: true,
                  ),
                ),
              if (profile.email.isNotEmpty)
                _MetaInfoChip(
                  icon: Icons.mail_outline_rounded,
                  label: profile.email,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaInfoChip extends StatelessWidget {
  const _MetaInfoChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: highlight ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TerraTypography.tabular(
              theme.textTheme.bodySmall?.copyWith(
                color: highlight
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LedgerAccountSummaryCard extends StatelessWidget {
  const _LedgerAccountSummaryCard({
    required this.profile,
    required this.summary,
    required this.semantic,
  });

  final SalesmanProfile profile;
  final SalesmanLedgerSummary summary;
  final TerraSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final targetPct = summary.targetPercent(profile.monthlyTargetInr);

    return TerraCard(
      tone: TerraCardTone.container,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ACCOUNT BALANCE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              if (summary.lastActivityDate != null)
                Text(
                  'Updated ${_formatLedgerDate(summary.lastActivityDate!)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Balance Due',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        TerraFormat.inr(summary.balanceDueInr),
                        style: TerraTypography.tabular(
                          theme.textTheme.headlineLarge?.copyWith(
                            fontFamily: TerraTypography.displayFont,
                            color: summary.balanceDueInr > 0
                                ? semantic.warning
                                : semantic.success,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterMd),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Total Sales',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    TerraFormat.inr(summary.totalSalesInr),
                    style: TerraTypography.tabular(
                      theme.textTheme.titleLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: AppConstants.gutterXl),
          Row(
            children: [
              Expanded(
                child: _BreakdownStat(
                  label: 'Collected',
                  value: TerraFormat.inr(summary.totalPaymentsInr, decimals: 0),
                  color: semantic.success,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _BreakdownStat(
                  label: 'Returns / Adj.',
                  value: TerraFormat.inr(
                    summary.totalReturnsInr + summary.totalAdjustmentsInr,
                    decimals: 0,
                  ),
                  color: colorScheme.tertiary,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _BreakdownStat(
                  label: 'Volume',
                  value: '${summary.totalBoxes} boxes',
                  subtitle: TerraFormat.sqFt(summary.totalSqFt),
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
          if (profile.monthlyTargetInr > 0) ...[
            const SizedBox(height: AppConstants.gutterMd),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
              child: LinearProgressIndicator(
                minHeight: 7,
                value: summary.targetProgress(profile.monthlyTargetInr),
                backgroundColor: colorScheme.surfaceContainerLowest,
                color: targetPct >= 100
                    ? semantic.success
                    : colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppConstants.gutterXs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Monthly Target: ${TerraFormat.inr(profile.monthlyTargetInr, decimals: 0)}',
                    style: TerraTypography.tabular(
                      theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppConstants.gutterSm),
                Text(
                  '$targetPct%',
                  style: TerraTypography.tabular(
                    theme.textTheme.labelMedium?.copyWith(
                      color: targetPct >= 100
                          ? semantic.success
                          : colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BreakdownStat extends StatelessWidget {
  const _BreakdownStat({
    required this.label,
    required this.value,
    required this.color,
    this.subtitle,
  });

  final String label;
  final String value;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppConstants.gutterSm),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TerraTypography.tabular(
                theme.textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: TerraTypography.tabular(
                theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _PersonalReportsCard extends StatelessWidget {
  const _PersonalReportsCard({
    required this.activeReport,
    required this.selectedPeriod,
    required this.semantic,
    required this.onPeriodChanged,
    required this.onChangeDate,
  });

  final SalesmanPeriodReport activeReport;
  final SalesmanReportPeriod selectedPeriod;
  final TerraSemanticColors semantic;
  final ValueChanged<SalesmanReportPeriod> onPeriodChanged;
  final VoidCallback onChangeDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final active = activeReport;
    final isCustomDate = selectedPeriod == SalesmanReportPeriod.customDate;

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'PERSONAL REPORTS',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              InkWell(
                onTap: isCustomDate ? onChangeDate : null,
                borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.gutterSm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppConstants.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCustomDate) ...[
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 12,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        active.rangeLabel,
                        style: TerraTypography.tabular(
                          theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Wrap(
            spacing: AppConstants.gutterXs,
            runSpacing: AppConstants.gutterXs,
            children: [
              for (final period in SalesmanReportPeriod.values)
                _LedgerFilterChip(
                  label: period.label,
                  selected: selectedPeriod == period,
                  onTap: () => onPeriodChanged(period),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: _BreakdownStat(
                  label: isCustomDate
                      ? 'Custom Sales'
                      : '${active.period.label} Sales',
                  value: TerraFormat.inr(active.totalSalesInr, decimals: 0),
                  subtitle:
                      '${active.saleCount} ${active.saleCount == 1 ? 'sale' : 'sales'}',
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _BreakdownStat(
                  label: 'Collected',
                  value: TerraFormat.inr(active.totalPaymentsInr, decimals: 0),
                  subtitle:
                      '${active.entryCount} ${active.entryCount == 1 ? 'entry' : 'entries'}',
                  color: semantic.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            children: [
              Expanded(
                child: _BreakdownStat(
                  label: 'Period Net',
                  value: TerraFormat.inr(active.netBalanceInr, decimals: 0),
                  subtitle:
                      'Returns/Adj: ${TerraFormat.inr(active.totalReturnsInr + active.totalAdjustmentsInr, decimals: 0)}',
                  color: active.netBalanceInr > 0
                      ? semantic.warning
                      : semantic.success,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _BreakdownStat(
                  label: 'Volume Sold',
                  value: '${active.totalBoxes} boxes',
                  subtitle: TerraFormat.sqFt(active.totalSqFt),
                  color: colorScheme.tertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LedgerFilterChip extends StatelessWidget {
  const _LedgerFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radiusFull),
      child: Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.gutterMd,
          vertical: AppConstants.gutterXs,
        ),
        decoration: ShapeDecoration(
          color: selected
              ? colorScheme.primary
              : colorScheme.surfaceContainerLowest,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected
                  ? colorScheme.onPrimary
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgerEntryCard extends StatelessWidget {
  const _LedgerEntryCard({
    required this.row,
    required this.isAdmin,
    this.onEdit,
    this.onDelete,
  });

  final LedgerEntryWithBalance row;
  final bool isAdmin;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final entry = row.entry;

    final (pillTone, amountColor, prefix) = switch (entry.entryType) {
      LedgerEntryType.sale => (
        TerraPillTone.warning,
        colorScheme.onSurface,
        '+',
      ),
      LedgerEntryType.clearedSale => (
        TerraPillTone.success,
        semantic.success,
        '',
      ),
      LedgerEntryType.payment => (
        TerraPillTone.success,
        semantic.success,
        '-',
      ),
      LedgerEntryType.returnCredit => (
        TerraPillTone.tertiary,
        colorScheme.tertiary,
        '-',
      ),
      LedgerEntryType.adjustment => (
        TerraPillTone.neutral,
        colorScheme.onSurfaceVariant,
        '-',
      ),
    };

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppConstants.gutterXs,
                  runSpacing: AppConstants.gutterXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TerraStatusPill(
                      label: entry.entryType.label,
                      tone: pillTone,
                    ),
                    if (entry.referenceNo.isNotEmpty)
                      TerraMonoBadge(text: entry.referenceNo),
                    Text(
                      _formatLedgerDate(entry.entryDate),
                      style: TerraTypography.tabular(
                        theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$prefix${TerraFormat.inr(entry.amountInr)}',
                    style: TerraTypography.tabular(
                      theme.textTheme.titleMedium?.copyWith(
                        color: amountColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    'Bal: ${TerraFormat.inr(row.runningBalanceInr)}',
                    style: TerraTypography.tabular(
                      theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (entry.customerName.isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterSm),
            Text(
              entry.customerName,
              style: theme.textTheme.titleSmall,
            ),
          ],
          if (entry.tileSummary.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              entry.tileSummary,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppConstants.gutterSm),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppConstants.gutterSm,
                  runSpacing: AppConstants.gutterXs,
                  children: [
                    if (entry.totalBoxes > 0 || entry.totalSqFt > 0)
                      Text(
                        '${entry.totalBoxes} boxes · ${TerraFormat.sqFt(entry.totalSqFt)}',
                        style: TerraTypography.tabular(
                          theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    if (entry.paymentMode.isNotEmpty)
                      Text(
                        'Mode: ${entry.paymentMode}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (isAdmin && onEdit != null)
                IconButton(
                  tooltip: 'Edit entry',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ),
              if (isAdmin && onDelete != null)
                IconButton(
                  tooltip: 'Delete entry',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: colorScheme.error,
                  ),
                ),
            ],
          ),
          if (entry.notes.isNotEmpty) ...[
            const SizedBox(height: AppConstants.gutterXs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppConstants.gutterSm),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              ),
              child: Text(
                entry.notes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LedgerEntryFormSheet extends ConsumerStatefulWidget {
  const _LedgerEntryFormSheet({
    required this.profile,
    required this.createdByUid,
    this.existingEntry,
  });

  final SalesmanProfile profile;
  final String createdByUid;
  final SalesmanLedgerEntry? existingEntry;

  @override
  ConsumerState<_LedgerEntryFormSheet> createState() =>
      _LedgerEntryFormSheetState();
}

class _LedgerEntryFormSheetState extends ConsumerState<_LedgerEntryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _refController;
  late final TextEditingController _customerController;
  late final TextEditingController _tileController;
  late final TextEditingController _boxesController;
  late final TextEditingController _sqFtController;
  late final TextEditingController _amountController;
  late final TextEditingController _modeController;
  late final TextEditingController _notesController;

  late LedgerEntryType _entryType;
  late DateTime _entryDate;
  bool _saving = false;
  String? _errorText;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEntry;
    if (existing != null) {
      _entryType = existing.entryType;
      _entryDate = existing.entryDate;
      _refController = TextEditingController(text: existing.referenceNo);
      _customerController = TextEditingController(text: existing.customerName);
      _tileController = TextEditingController(text: existing.tileSummary);
      _boxesController = TextEditingController(
        text: existing.totalBoxes > 0 ? '${existing.totalBoxes}' : '',
      );
      _sqFtController = TextEditingController(
        text: existing.totalSqFt > 0
            ? (existing.totalSqFt == existing.totalSqFt.roundToDouble()
                  ? existing.totalSqFt.toStringAsFixed(0)
                  : existing.totalSqFt.toStringAsFixed(2))
            : '',
      );
      _amountController = TextEditingController(
        text: existing.amountInr == existing.amountInr.roundToDouble()
            ? existing.amountInr.toStringAsFixed(0)
            : existing.amountInr.toStringAsFixed(2),
      );
      _modeController = TextEditingController(text: existing.paymentMode);
      _notesController = TextEditingController(text: existing.notes);
    } else {
      _entryType = LedgerEntryType.sale;
      _entryDate = DateTime.now();
      final seq = DateTime.now().millisecondsSinceEpoch % 1000;
      _refController = TextEditingController(
        text: 'INV-2026-${seq.toString().padLeft(3, '0')}',
      );
      _customerController = TextEditingController();
      _tileController = TextEditingController();
      _boxesController = TextEditingController();
      _sqFtController = TextEditingController();
      _amountController = TextEditingController();
      _modeController = TextEditingController(text: 'UPI');
      _notesController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _refController.dispose();
    _customerController.dispose();
    _tileController.dispose();
    _boxesController.dispose();
    _sqFtController.dispose();
    _amountController.dispose();
    _modeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onTypeChanged(LedgerEntryType type) {
    setState(() {
      _entryType = type;
      if (_isEditing) return;
      final prefix = switch (type) {
        LedgerEntryType.sale => 'INV',
        LedgerEntryType.clearedSale => 'TXN',
        LedgerEntryType.payment => 'RCP',
        LedgerEntryType.returnCredit => 'CRN',
        LedgerEntryType.adjustment => 'ADJ',
      };
      final suffix = (DateTime.now().millisecondsSinceEpoch % 1000)
          .toString()
          .padLeft(3, '0');
      _refController.text = '$prefix-${DateTime.now().year}-$suffix';
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() => _entryDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final now = DateTime.now();
      final existing = widget.existingEntry;
      final rawMode = _modeController.text.trim();
      final safeMode = rawMode.isEmpty
          ? 'Cash'
          : (rawMode.length > 40 ? rawMode.substring(0, 40) : rawMode);
      final rawRef = _refController.text.trim();
      final safeRef = rawRef.isEmpty ? 'TXN-${now.year}' : rawRef;

      final entry = SalesmanLedgerEntry(
        id: existing?.id ?? '',
        salesmanId: widget.profile.id,
        entryType: _entryType,
        referenceNo: safeRef,
        customerName: _customerController.text.trim(),
        tileSummary: _tileController.text.trim(),
        totalBoxes: int.tryParse(_boxesController.text.trim()) ?? 0,
        totalSqFt: double.tryParse(_sqFtController.text.trim()) ?? 0.0,
        amountInr: double.tryParse(_amountController.text.trim()) ?? 0.0,
        paymentMode: safeMode,
        notes: _notesController.text.trim(),
        createdByUid: existing?.createdByUid ?? widget.createdByUid,
        entryDate: _entryDate,
        createdAt: existing?.createdAt ?? now,
      );

      final repo = ref.read(salesmenRepositoryProvider);
      if (_isEditing) {
        await repo.updateLedgerEntry(entry);
      } else {
        await repo.addLedgerEntry(entry);
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString();
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.pageMargin,
        0,
        AppConstants.pageMargin,
        AppConstants.gutterLg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isEditing ? 'Edit Ledger Entry' : 'Add Ledger Entry',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: TerraTypography.displayFont,
                ),
              ),
              const SizedBox(height: AppConstants.gutterXs),
              Text(
                'Recording for ${widget.profile.name} (${widget.profile.code})',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<LedgerEntryType>(
                  segments: const [
                    ButtonSegment(
                      value: LedgerEntryType.sale,
                      label: Text('Sale'),
                    ),
                    ButtonSegment(
                      value: LedgerEntryType.clearedSale,
                      label: Text('Sale & Paid'),
                    ),
                    ButtonSegment(
                      value: LedgerEntryType.payment,
                      label: Text('Payment'),
                    ),
                    ButtonSegment(
                      value: LedgerEntryType.returnCredit,
                      label: Text('Return'),
                    ),
                    ButtonSegment(
                      value: LedgerEntryType.adjustment,
                      label: Text('Adj.'),
                    ),
                  ],
                  selected: {_entryType},
                  onSelectionChanged: (sel) => _onTypeChanged(sel.first),
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _refController,
                      decoration: const InputDecoration(
                        labelText: 'Reference / Bill #',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusDefault,
                      ),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Entry Date',
                          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                        ),
                        child: Text(
                          _formatLedgerDate(_entryDate),
                          style: TerraTypography.tabular(
                            theme.textTheme.bodyMedium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _customerController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Customer / Buyer / Site *',
                  hintText: 'e.g. Skyline Residency · Block B',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Customer or party name required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _tileController,
                decoration: const InputDecoration(
                  labelText: 'Tile / Payment Description',
                  hintText: 'e.g. Floor Tile 600×1200 or NEFT Receipt',
                ),
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Amount (INR) *',
                        hintText: '25000',
                      ),
                      validator: (val) {
                        final parsed = double.tryParse(val?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid amount';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: TextFormField(
                      controller: _modeController,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'Mode / Terms',
                        hintText: 'UPI / NEFT / Credit 15d',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              if (_entryType == LedgerEntryType.sale ||
                  _entryType == LedgerEntryType.clearedSale ||
                  _entryType == LedgerEntryType.returnCredit) ...[
                const SizedBox(height: AppConstants.gutterSm),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _boxesController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Boxes',
                          hintText: '0',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      child: TextFormField(
                        controller: _sqFtController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Area (sq.ft)',
                          hintText: '0.00',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  hintText: 'Delivery gate, UTR number, batch details...',
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppConstants.gutterXs),
                Text(
                  _errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.gutterMd),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  _saving
                      ? 'Saving...'
                      : (_isEditing ? 'Save Changes' : 'Save Ledger Entry'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
