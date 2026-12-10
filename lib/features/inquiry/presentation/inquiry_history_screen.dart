import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../../shared/widgets/terra_feedback.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../salesmen/domain/salesman_models.dart';
import '../../salesmen/presentation/salesmen_providers.dart';
import '../domain/inquiry_item.dart';
import '../domain/quote_formatter.dart';
import '../domain/quote_pdf_generator.dart';
import 'inquiry_providers.dart';
import 'quote_export_sheet.dart';

/// Clean history screen listing saved quotations with direct View (PDF) & Share.
class InquiryHistoryScreen extends ConsumerStatefulWidget {
  const InquiryHistoryScreen({super.key});

  @override
  ConsumerState<InquiryHistoryScreen> createState() =>
      _InquiryHistoryScreenState();
}

class _InquiryHistoryScreenState extends ConsumerState<InquiryHistoryScreen>
    with WidgetsBindingObserver {
  bool _isSyncingNow = false;
  String? _openingPdfId;
  String? _addingTxId;

  static const _months = [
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_syncAndRefresh);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAndRefresh();
    }
  }

  Future<void> _syncAndRefresh() async {
    if (_isSyncingNow) return;
    setState(() => _isSyncingNow = true);
    try {
      await ref.read(inquiryHistoryProvider.notifier).refresh();
    } finally {
      if (mounted) {
        setState(() => _isSyncingNow = false);
      }
    }
  }

  String _formatShortDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _months[dt.month - 1];
    return '$day $month';
  }

  String _extractAddress(String notes) {
    for (final line in notes.split('\n')) {
      final trimmed = line.trim();
      final lower = trimmed.toLowerCase();
      if (lower.startsWith('address:')) {
        return trimmed.substring('address:'.length).trim();
      }
      if (lower.startsWith('site:')) {
        return trimmed.substring('site:'.length).trim();
      }
    }
    return '';
  }

  List<InquiryItem> _enrichItemsWithCatalogImages(List<InquiryItem> items) {
    final catalogTiles =
        ref.read(catalogTilesProvider).value ?? const <TileProduct>[];
    if (catalogTiles.isEmpty) return items;

    final byId = {for (final t in catalogTiles) t.id: t};
    final bySku = {for (final t in catalogTiles) t.sku.toLowerCase(): t};

    return items.map((item) {
      if (item.tile.imageUrls.isNotEmpty) return item;
      final matched =
          byId[item.tile.id] ?? bySku[item.tile.sku.toLowerCase()];
      if (matched == null || matched.imageUrls.isEmpty) return item;
      return InquiryItem(
        tile: item.tile.copyWith(imageUrls: matched.imageUrls),
        boxes: item.boxes,
        customRatePerSqFt: item.customRatePerSqFt,
        customSqFt: item.customSqFt,
      );
    }).toList(growable: false);
  }

  Future<void> _viewSubmissionPdf(
    BuildContext context,
    InquirySubmission entry,
  ) async {
    if (_openingPdfId != null) return;
    setState(() => _openingPdfId = entry.id);
    final code = entry.displayQuoteNumber;
    final address = _extractAddress(entry.notes);
    final fileName = QuotePdfGenerator.buildFileName(code);
    final enrichedItems = _enrichItemsWithCatalogImages(entry.items);

    try {
      final pdfBytes = await QuotePdfGenerator.generate(
        quoteCode: code,
        items: enrichedItems,
        contactName: entry.contactName,
        phone: entry.phone,
        site: address,
        notes: entry.notes,
        statusLabel: entry.isPendingSync ? 'Pending Sync' : 'Quotation',
        createdAt: entry.createdAt,
      );
      if (!context.mounted) return;
      await Printing.layoutPdf(
        name: fileName,
        onLayout: (_) async => pdfBytes,
      );
    } catch (_) {
      if (context.mounted) {
        TerraSnack.error(
          context,
          'Could not open PDF viewer on this device.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _openingPdfId = null);
      }
    }
  }

  void _shareSubmission(BuildContext context, InquirySubmission entry) {
    final code = entry.displayQuoteNumber;
    final address = _extractAddress(entry.notes);
    final enrichedItems = _enrichItemsWithCatalogImages(entry.items);
    final total = enrichedItems.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final summaryText = QuoteFormatter.formatTextSummary(
      items: enrichedItems,
      total: total,
      contactName: entry.contactName,
      phone: entry.phone,
      notes: entry.notes,
      quoteNumber: code,
    );
    final csvText = QuoteFormatter.formatCsv(items: enrichedItems);

    showQuoteExportSheet(
      context,
      quoteCode: code,
      items: enrichedItems,
      contactName: entry.contactName,
      phone: entry.phone,
      address: address,
      notes: entry.notes,
      statusLabel: entry.isPendingSync ? 'Pending Sync' : 'Quotation',
      createdAt: entry.createdAt,
      summaryText: summaryText,
      csvText: csvText,
    );
  }

  SalesmanProfile? _findMatchingSalesman(
    List<SalesmanProfile> salesmen,
    InquirySubmission entry,
  ) {
    if (salesmen.isEmpty) return null;
    final user = ref.read(authControllerProvider);
    for (final s in salesmen) {
      if (entry.userId.isNotEmpty && s.id == entry.userId) return s;
    }
    if (user != null) {
      for (final s in salesmen) {
        if (s.id == user.id) return s;
      }
      if (user.email.isNotEmpty) {
        final lowerEmail = user.email.trim().toLowerCase();
        for (final s in salesmen) {
          if (s.email.trim().toLowerCase() == lowerEmail) return s;
        }
      }
      if ((user.salesmanCode ?? '').isNotEmpty) {
        for (final s in salesmen) {
          if (s.code == user.salesmanCode) return s;
        }
      }
    }
    return null;
  }

  Future<void> _onAddToTransactions(
    BuildContext context,
    InquirySubmission entry,
  ) async {
    if (_addingTxId != null || entry.addedToTransactions) return;

    if (entry.isPendingSync) {
      TerraSnack.important(
        context,
        'Tap "Sync Now" first so this offline quote gets its final ID.',
        tone: TerraSnackTone.warning,
        actionLabel: 'OK',
      );
      return;
    }

    var salesmen =
        ref.read(salesmenListProvider).value ?? const <SalesmanProfile>[];
    if (salesmen.isEmpty) {
      try {
        salesmen = await ref
            .read(salesmenListProvider.future)
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    if (!context.mounted) return;

    final currentUser = ref.read(authControllerProvider);
    final isAdmin = currentUser?.isAdmin ?? false;
    final matched = _findMatchingSalesman(salesmen, entry);

    SalesmanProfile? adminSelfProfile;
    if (isAdmin && currentUser != null) {
      final existingIdx = salesmen.indexWhere((s) => s.id == currentUser.id);
      if (existingIdx >= 0) {
        adminSelfProfile = salesmen[existingIdx];
      } else {
        final cleanName = currentUser.name.trim();
        final displayName = cleanName.isEmpty
            ? 'Admin Direct'
            : (cleanName.toLowerCase().contains('admin')
                  ? cleanName
                  : '$cleanName (Admin)');
        adminSelfProfile = SalesmanProfile(
          id: currentUser.id,
          name: displayName,
          code: 'JK-ADM',
          companyName: (currentUser.companyName ?? '').trim().isNotEmpty
              ? currentUser.companyName!.trim()
              : AppConfig.appName,
          phone: (currentUser.phone ?? '').trim().isNotEmpty
              ? currentUser.phone!.trim()
              : '9620052112',
          territory: (currentUser.territory ?? '').trim().isNotEmpty
              ? currentUser.territory!.trim()
              : 'Showroom Direct',
          email: currentUser.email.trim(),
          monthlyTargetInr: 0,
          isActive: true,
          updatedAt: DateTime.now(),
        );
      }
    }

    final List<SalesmanProfile> selectableProfiles = [
      if (adminSelfProfile != null &&
          !salesmen.any((s) => s.id == adminSelfProfile!.id))
        adminSelfProfile,
      ...salesmen,
    ];

    if (selectableProfiles.isEmpty) {
      TerraSnack.important(
        context,
        'No salesman account found in Salesmen tab yet. Add a salesman profile first.',
        tone: TerraSnackTone.warning,
        actionLabel: 'OK',
      );
      return;
    }

    if (currentUser != null && !isAdmin && matched == null) {
      TerraSnack.important(
        context,
        'Your salesman profile is not linked in Salesmen yet. Ask Admin to add your profile.',
        tone: TerraSnackTone.warning,
        actionLabel: 'OK',
      );
      return;
    }

    final initialSalesman =
        matched ?? adminSelfProfile ?? selectableProfiles.first;

    final result = await showModalBottomSheet<
      ({SalesmanProfile salesman, String paymentMode})
    >(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ConfirmTransactionSheet(
        entry: entry,
        salesmen: selectableProfiles,
        initialSalesman: initialSalesman,
        canSelectOtherSalesman: isAdmin || matched == null,
      ),
    );
    if (result == null || !context.mounted) return;

    setState(() => _addingTxId = entry.id);
    try {
      if (adminSelfProfile != null &&
          result.salesman.id == adminSelfProfile.id &&
          !salesmen.any((s) => s.id == adminSelfProfile!.id)) {
        await ref.read(salesmenRepositoryProvider).saveSalesman(result.salesman);
      }
      await ref
          .read(inquiryHistoryProvider.notifier)
          .addSubmissionToTransactions(
            submission: entry,
            salesman: result.salesman,
            paymentMode: result.paymentMode,
          );
      if (!context.mounted) return;
      TerraSnack.important(
        context,
        'Confirmed & added ${entry.displayQuoteNumber} to ${result.salesman.name}\'s transactions.',
        tone: TerraSnackTone.success,
        actionLabel: 'Open',
        onAction: () {
          if (context.mounted) {
            context.push(
              '${AppConstants.salesmenRoute}/${result.salesman.id}',
              extra: result.salesman,
            );
          }
        },
      );
    } catch (e) {
      if (!context.mounted) return;
      TerraSnack.error(context, e.toString());
    } finally {
      if (mounted) {
        setState(() => _addingTxId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    ref.watch(salesmenListProvider);
    final history = [...ref.watch(inquiryHistoryProvider)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final pendingCount = history.where((e) => e.isPendingSync).length;

    return AdaptiveScaffold(
      title: 'Inquiry History',
      fallbackRoute: AppConstants.inquiryRoute,
      actions: [
        if (pendingCount > 0)
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: TextButton.icon(
              onPressed: _isSyncingNow ? null : _syncAndRefresh,
              icon: _isSyncingNow
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 18),
              label: Text(_isSyncingNow ? 'Syncing' : 'Sync ($pendingCount)'),
            ),
          ),
      ],
      body: history.isEmpty
          ? TerraCard(
              tone: TerraCardTone.lowest,
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusMd,
                      ),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      size: 28,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  Text(
                    'No saved quotes yet',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Text(
                    'Quotes you save on the Inquiry page will appear here.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  FilledButton(
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppConstants.inquiryRoute);
                      }
                    },
                    child: const Text('Back to Inquiry'),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pendingCount > 0) ...[
                  TerraCard(
                    tone: TerraCardTone.container,
                    padding: const EdgeInsets.all(AppConstants.gutterMd),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Expanded(
                          child: Text(
                            '$pendingCount offline ${pendingCount == 1 ? 'quote' : 'quotes'} waiting for sequential ID sync.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: _isSyncingNow ? null : _syncAndRefresh,
                          child: const Text('Sync Now'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Saved Quotes (${history.length})',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _isSyncingNow ? null : _syncAndRefresh,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.gutterMd),
                for (var i = 0; i < history.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppConstants.gutterMd),
                  _HistoryQuoteCard(
                    code: history[i].displayQuoteNumber,
                    entry: history[i],
                    formattedDate: _formatShortDate(history[i].createdAt),
                    address: _extractAddress(history[i].notes),
                    isOpeningPdf: _openingPdfId == history[i].id,
                    isAddingTransaction: _addingTxId == history[i].id,
                    onViewPdf: () => _viewSubmissionPdf(context, history[i]),
                    onShare: () => _shareSubmission(context, history[i]),
                    onEdit: history[i].addedToTransactions
                        ? null
                        : () {
                            final enriched = history[i].copyWith();
                            final enrichedItems = _enrichItemsWithCatalogImages(
                              enriched.items,
                            );
                            ref
                                .read(inquiryHistoryProvider.notifier)
                                .startEditing(
                                  InquirySubmission(
                                    id: enriched.id,
                                    contactName: enriched.contactName,
                                    phone: enriched.phone,
                                    role: enriched.role,
                                    items: enrichedItems,
                                    notes: enriched.notes,
                                    createdAt: enriched.createdAt,
                                    userId: enriched.userId,
                                    userName: enriched.userName,
                                    status: enriched.status,
                                    quoteNumber: enriched.quoteNumber,
                                    sequenceNumber: enriched.sequenceNumber,
                                    isPendingSync: enriched.isPendingSync,
                                  ),
                                );
                            context.go(AppConstants.inquiryRoute);
                          },
                    onAddToTransactions: () =>
                        _onAddToTransactions(context, history[i]),
                    onOpenSalesmanLedger: history[i].addedToTransactions &&
                            history[i].transactionSalesmanId.isNotEmpty
                        ? () => context.push(
                              '${AppConstants.salesmenRoute}/${history[i].transactionSalesmanId}',
                            )
                        : null,
                  ),
                ],
              ],
            ),
    );
  }
}

class _HistoryQuoteCard extends StatelessWidget {
  const _HistoryQuoteCard({
    required this.code,
    required this.entry,
    required this.formattedDate,
    required this.address,
    required this.isOpeningPdf,
    required this.isAddingTransaction,
    required this.onViewPdf,
    required this.onShare,
    this.onEdit,
    required this.onAddToTransactions,
    this.onOpenSalesmanLedger,
  });

  final String code;
  final InquirySubmission entry;
  final String formattedDate;
  final String address;
  final bool isOpeningPdf;
  final bool isAddingTransaction;
  final VoidCallback onViewPdf;
  final VoidCallback onShare;
  final VoidCallback? onEdit;
  final VoidCallback onAddToTransactions;
  final VoidCallback? onOpenSalesmanLedger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = entry.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );

    return TerraCard(
      tone: TerraCardTone.lowest,
      padding: const EdgeInsets.all(AppConstants.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$code · ${entry.contactName}',
                      style: TerraTypography.tabular(
                        theme.textTheme.titleMedium,
                      ),
                    ),
                    if (entry.isPendingSync) ...[
                      const SizedBox(height: 4),
                      const TerraStatusPill(
                        label: 'Offline · Temp ID',
                        tone: TerraPillTone.warning,
                        icon: Icons.schedule_rounded,
                      ),
                    ] else if (entry.addedToTransactions) ...[
                      const SizedBox(height: 4),
                      TerraStatusPill(
                        label: entry.transactionSalesmanName.isNotEmpty
                            ? 'Cleared · ${entry.transactionSalesmanName}'
                            : 'Paid & Cleared',
                        tone: TerraPillTone.success,
                        icon: Icons.verified_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Text(
                TerraFormat.inr(total, decimals: 0),
                style: TerraTypography.tabular(
                  theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$formattedDate · ${entry.totalBoxes} ${entry.totalBoxes == 1 ? 'box' : 'boxes'} · '
            '${entry.items.length} ${entry.items.length == 1 ? 'SKU' : 'SKUs'}',
            style: TerraTypography.tabular(
              theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              address,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isOpeningPdf ? null : onViewPdf,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: isOpeningPdf
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator.adaptive(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: Text(
                    isOpeningPdf ? 'Opening...' : (onEdit != null ? 'PDF' : 'View (PDF)'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onShare,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.share_outlined, size: 17),
                  label: const Text('Share'),
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: AppConstants.gutterSm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          if (entry.addedToTransactions)
            OutlinedButton.icon(
              onPressed: onOpenSalesmanLedger,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.check_circle_rounded, size: 17),
              label: Text(
                entry.transactionSalesmanName.isNotEmpty
                    ? 'Added to ${entry.transactionSalesmanName} · View Record'
                    : 'Added to Transaction',
              ),
            )
          else
            FilledButton.icon(
              onPressed: isAddingTransaction ? null : onAddToTransactions,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: isAddingTransaction
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 17),
              label: Text(
                isAddingTransaction ? 'Recording...' : 'Add to Transaction',
              ),
            ),
        ],
      ),
    );
  }
}

class _ConfirmTransactionSheet extends StatefulWidget {
  const _ConfirmTransactionSheet({
    required this.entry,
    required this.salesmen,
    required this.initialSalesman,
    required this.canSelectOtherSalesman,
  });

  final InquirySubmission entry;
  final List<SalesmanProfile> salesmen;
  final SalesmanProfile initialSalesman;
  final bool canSelectOtherSalesman;

  @override
  State<_ConfirmTransactionSheet> createState() =>
      _ConfirmTransactionSheetState();
}

class _ConfirmTransactionSheetState extends State<_ConfirmTransactionSheet> {
  static const _paymentModes = ['UPI', 'NEFT / Bank', 'Cash', 'Card / Cheque'];

  late SalesmanProfile _selectedSalesman;
  String _paymentMode = _paymentModes.first;

  @override
  void initState() {
    super.initState();
    _selectedSalesman = widget.initialSalesman;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = widget.entry.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppConstants.pageMargin,
        0,
        AppConstants.pageMargin,
        AppConstants.gutterLg + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add to Transaction',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Marks ${widget.entry.displayQuoteNumber} as confirmed, payment received & cleared, and posts it to the salesman\'s live record.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          TerraCard(
            tone: TerraCardTone.container,
            padding: const EdgeInsets.all(AppConstants.gutterMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.entry.contactName.trim().isEmpty
                            ? 'Showroom Client'
                            : widget.entry.contactName.trim(),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      TerraFormat.inr(total, decimals: 0),
                      style: TerraTypography.tabular(
                        theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.entry.totalBoxes} boxes · ${widget.entry.items.length} ${widget.entry.items.length == 1 ? 'SKU' : 'SKUs'} · Payment Received & Cleared',
                  style: TerraTypography.tabular(
                    theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Text(
            'Salesman Account',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.gutterXs),
          if (widget.canSelectOtherSalesman && widget.salesmen.length > 1)
            DropdownButtonFormField<SalesmanProfile>(
              initialValue: _selectedSalesman,
              isExpanded: true,
              items: [
                for (final s in widget.salesmen)
                  DropdownMenuItem<SalesmanProfile>(
                    value: s,
                    child: Text(
                      '${s.name} (${s.code})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedSalesman = val);
                }
              },
            )
          else
            TerraCard(
              tone: TerraCardTone.lowest,
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.gutterMd,
                vertical: AppConstants.gutterSm,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.badge_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: Text(
                      '${_selectedSalesman.name} (${_selectedSalesman.code})',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppConstants.gutterMd),
          Text(
            'Payment Mode Received',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.gutterXs),
          Wrap(
            spacing: AppConstants.gutterXs,
            runSpacing: AppConstants.gutterXs,
            children: [
              for (final mode in _paymentModes)
                ChoiceChip(
                  label: Text(mode),
                  selected: _paymentMode == mode,
                  onSelected: (_) => setState(() => _paymentMode = mode),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterLg),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop((
              salesman: _selectedSalesman,
              paymentMode: _paymentMode,
            )),
            icon: const Icon(Icons.verified_rounded, size: 18),
            label: const Text('Confirm & Clear Transaction'),
          ),
        ],
      ),
    );
  }
}
