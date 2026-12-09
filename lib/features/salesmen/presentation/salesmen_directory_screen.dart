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
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/salesman_models.dart';
import 'salesmen_providers.dart';
import 'widgets/salesman_form_sheet.dart';

/// Team-wide live directory of all Salesmen & Distributors with instant access
/// to each member's running sales ledger.
class SalesmenDirectoryScreen extends ConsumerStatefulWidget {
  const SalesmenDirectoryScreen({super.key});

  @override
  ConsumerState<SalesmenDirectoryScreen> createState() =>
      _SalesmenDirectoryScreenState();
}

class _SalesmenDirectoryScreenState
    extends ConsumerState<SalesmenDirectoryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final user = ref.watch(authControllerProvider);
    final isAdmin = user?.isAdmin ?? false;

    final filteredAsync = ref.watch(filteredSalesmenProvider);
    final summaries =
        ref.watch(salesmenTeamSummariesProvider).value ??
        const <String, SalesmanLedgerSummary>{};
    final teamTotals = ref.watch(salesmenTeamTotalsProvider);
    final activeFilter = ref.watch(salesmenRoleFilterProvider);
    final searchQuery = ref.watch(salesmenSearchQueryProvider);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: AppConstants.pageMargin,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sales & Distribution',
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: TerraTypography.displayFont,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${AppConfig.appName} · Live Team Ledgers',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.gutterSm),
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  final saved = await showSalesmanFormSheet(context: context);
                  if (saved && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Partner added to live directory'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Add'),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.pageMargin),
              child: const TerraStatusPill(
                label: 'Live Team',
                tone: TerraPillTone.success,
                icon: Icons.sensors_rounded,
              ),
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
                    _TeamLiveSummaryCard(
                      totals: teamTotals,
                      semantic: semantic,
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        ref
                            .read(salesmenSearchQueryProvider.notifier)
                            .setQuery(value);
                      },
                      decoration: InputDecoration(
                        hintText: 'Search salesman, distributor, code, zone...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(salesmenSearchQueryProvider.notifier)
                                      .setQuery('');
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
                          _RoleFilterChip(
                            label: 'All (${teamTotals.partnerCount})',
                            selected: activeFilter == SalesmenRoleFilter.all,
                            onTap: () => ref
                                .read(salesmenRoleFilterProvider.notifier)
                                .setFilter(SalesmenRoleFilter.all),
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          _RoleFilterChip(
                            label: 'Salesmen',
                            selected:
                                activeFilter == SalesmenRoleFilter.salesman,
                            onTap: () => ref
                                .read(salesmenRoleFilterProvider.notifier)
                                .setFilter(SalesmenRoleFilter.salesman),
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          _RoleFilterChip(
                            label: 'Distributors',
                            selected:
                                activeFilter == SalesmenRoleFilter.distributor,
                            onTap: () => ref
                                .read(salesmenRoleFilterProvider.notifier)
                                .setFilter(SalesmenRoleFilter.distributor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterLg),
                  ],
                ),
              ),
              filteredAsync.when(
                data: (salesmen) {
                  if (salesmen.isEmpty) {
                    return SliverToBoxAdapter(
                      child: TerraCard(
                        tone: TerraCardTone.container,
                        child: Column(
                          children: [
                            Icon(
                              Icons.groups_2_outlined,
                              size: 40,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: AppConstants.gutterSm),
                            Text(
                              searchQuery.isNotEmpty
                                  ? 'No matching salesman or distributor'
                                  : 'No salesmen or distributors added yet',
                              style: theme.textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppConstants.gutterXs),
                            Text(
                              searchQuery.isNotEmpty
                                  ? 'Clear or adjust your search and role filter.'
                                  : isAdmin
                                      ? 'Tap Add above to register your first salesman or distributor.'
                                      : 'Registered salesmen and distributors will appear here live.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return SliverList.separated(
                    itemCount: salesmen.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppConstants.gutterMd),
                    itemBuilder: (context, index) {
                      final person = salesmen[index];
                      final summary =
                          summaries[person.id] ??
                          const SalesmanLedgerSummary.empty();
                      return _SalesmanDirectoryCard(
                        person: person,
                        summary: summary,
                        onTap: () {
                          context.push(
                            '${AppConstants.salesmenRoute}/${person.id}',
                            extra: person,
                          );
                        },
                      );
                    },
                  );
                },
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (error, _) => SliverToBoxAdapter(
                  child: ErrorView(
                    title: 'Could Not Load Team Directory',
                    message: error.toString(),
                    retryLabel: 'Retry',
                    onRetry: () => ref.invalidate(salesmenListProvider),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamLiveSummaryCard extends StatelessWidget {
  const _TeamLiveSummaryCard({
    required this.totals,
    required this.semantic,
  });

  final SalesmenTeamTotals totals;
  final TerraSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TerraCard(
      tone: TerraCardTone.container,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'LIVE TEAM OVERVIEW',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              TerraStatusPill(
                label: '${totals.partnerCount} Partners · ${totals.totalBoxes} Boxes',
                tone: TerraPillTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: _TeamKpiBlock(
                  label: 'Total Sales',
                  value: TerraFormat.inr(totals.totalSalesInr, decimals: 0),
                  valueColor: colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _TeamKpiBlock(
                  label: 'Collected',
                  value: TerraFormat.inr(totals.totalCollectedInr, decimals: 0),
                  valueColor: semantic.success,
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: _TeamKpiBlock(
                  label: 'Balance Due',
                  value: TerraFormat.inr(totals.totalBalanceDueInr, decimals: 0),
                  valueColor: totals.totalBalanceDueInr > 0
                      ? semantic.warning
                      : semantic.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.gutterSm,
              vertical: AppConstants.gutterXs,
            ),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  size: 14,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.gutterXs),
                Expanded(
                  child: Text(
                    'Shared team visibility — tap any salesman or distributor to inspect their live ledger.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamKpiBlock extends StatelessWidget {
  const _TeamKpiBlock({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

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
                  color: valueColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleFilterChip extends StatelessWidget {
  const _RoleFilterChip({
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
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.gutterLg,
          vertical: AppConstants.gutterSm,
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

class _SalesmanDirectoryCard extends StatelessWidget {
  const _SalesmanDirectoryCard({
    required this.person,
    required this.summary,
    required this.onTap,
  });

  final SalesmanProfile person;
  final SalesmanLedgerSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final isDistributor = person.roleType == SalesmanRoleType.distributor;
    final targetPct = summary.targetPercent(person.monthlyTargetInr);

    return TerraMotionTap(
      onTap: onTap,
      child: TerraCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: isDistributor
                      ? colorScheme.tertiaryContainer.withValues(alpha: 0.22)
                      : colorScheme.secondaryContainer,
                  foregroundColor: isDistributor
                      ? colorScheme.tertiary
                      : colorScheme.onSecondaryContainer,
                  child: Text(
                    person.initials,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDistributor
                          ? colorScheme.tertiary
                          : colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              person.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontFamily: TerraTypography.displayFont,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppConstants.gutterXs),
                          TerraStatusPill(
                            label: person.roleType.label,
                            tone: isDistributor
                                ? TerraPillTone.tertiary
                                : TerraPillTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppConstants.gutterXs),
                      Wrap(
                        spacing: AppConstants.gutterSm,
                        runSpacing: AppConstants.gutterXs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TerraMonoBadge(text: person.code),
                          if (!person.isActive)
                            const TerraStatusPill(
                              label: 'Inactive',
                              tone: TerraPillTone.warning,
                            ),
                          if (person.territory.isNotEmpty)
                            Text(
                              person.territory,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      if (person.companyName.isNotEmpty ||
                          person.phone.isNotEmpty) ...[
                        const SizedBox(height: AppConstants.gutterXs),
                        Text(
                          [
                            if (person.companyName.isNotEmpty)
                              person.companyName,
                            if (person.phone.isNotEmpty) person.phone,
                          ].join(' · '),
                          style: TerraTypography.tabular(
                            theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppConstants.gutterXs),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: AppConstants.gutterMd),
            Container(
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _LedgerMiniMetric(
                          label: 'Total Sales',
                          value: TerraFormat.inr(
                            summary.totalSalesInr,
                            decimals: 0,
                          ),
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Expanded(
                        child: _LedgerMiniMetric(
                          label: 'Collected',
                          value: TerraFormat.inr(
                            summary.totalPaymentsInr,
                            decimals: 0,
                          ),
                          color: semantic.success,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Expanded(
                        child: _LedgerMiniMetric(
                          label: 'Balance Due',
                          value: TerraFormat.inr(
                            summary.balanceDueInr,
                            decimals: 0,
                          ),
                          color: summary.balanceDueInr > 0
                              ? semantic.warning
                              : semantic.success,
                        ),
                      ),
                    ],
                  ),
                  if (person.monthlyTargetInr > 0) ...[
                    const SizedBox(height: AppConstants.gutterSm),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusFull,
                      ),
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value: summary.targetProgress(person.monthlyTargetInr),
                        backgroundColor: colorScheme.surfaceContainerHighest,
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
                            'Target ${TerraFormat.inr(person.monthlyTargetInr, decimals: 0)}',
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
                          '$targetPct% achieved',
                          style: TerraTypography.tabular(
                            theme.textTheme.labelSmall?.copyWith(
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
            ),
            const SizedBox(height: AppConstants.gutterSm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${summary.entryCount} entries · ${summary.totalBoxes} boxes · ${TerraFormat.sqFt(summary.totalSqFt)}',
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
                  'Open Ledger',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerMiniMetric extends StatelessWidget {
  const _LedgerMiniMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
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
      ],
    );
  }
}
