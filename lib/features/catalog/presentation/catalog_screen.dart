import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/jktiles_logo.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calculator/presentation/calculator_providers.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_product.dart';
import 'catalog_providers.dart';
import 'compare_providers.dart';
import 'widgets/tile_swatch_preview.dart';

/// Main JK Tiles & Ceramics catalog screen with search, attribute filters,
/// and Terra Atelier editorial card hierarchy.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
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
    final user = ref.watch(authControllerProvider);
    final isDealer = user?.isDealer ?? false;
    final filter = ref.watch(catalogFilterProvider);
    final tilesAsync = ref.watch(filteredTilesProvider);
    final sizes = ref.watch(availableTileSizesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            JKtilesLogo(size: 30, borderRadius: 8),
            SizedBox(width: AppConstants.gutterSm),
            Expanded(
              child: Text(
                AppConfig.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (user?.isAdmin ?? false)
            IconButton(
              tooltip: 'Admin Catalog Editor',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_note_rounded),
              onPressed: () => context.push(AppConstants.adminCatalogRoute),
            ),
          if (ref.watch(compareTilesProvider).isNotEmpty)
            IconButton(
              tooltip: 'Compare selected tiles',
              visualDensity: VisualDensity.compact,
              icon: Badge.count(
                count: ref.watch(compareTilesProvider).length,
                backgroundColor: colorScheme.primary,
                textColor: colorScheme.onPrimary,
                child: const Icon(Icons.compare_arrows_rounded),
              ),
              onPressed: () => context.push(AppConstants.compareRoute),
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: ActionChip(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              backgroundColor: isDealer
                  ? colorScheme.secondaryContainer
                  : colorScheme.surfaceContainerLowest,
              avatar: Icon(
                isDealer
                    ? Icons.storefront_rounded
                    : Icons.person_outline_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              label: Text(isDealer ? 'Dealer Rates' : 'Customer MRP'),
              onPressed: () => context.go(AppConstants.accountRoute),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchController,
                onChanged: (value) =>
                    ref.read(catalogFilterProvider.notifier).setQuery(value),
                decoration: InputDecoration(
                  hintText: 'Search tiles, SKU, size, color or finish...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: filter.query.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(catalogFilterProvider.notifier)
                                .setQuery('');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              _FilterStrip(
                filter: filter,
                sizes: sizes,
                onClearAll: () {
                  _searchController.clear();
                  ref.read(catalogFilterProvider.notifier).clearAll();
                },
              ),
              const SizedBox(height: AppConstants.gutterMd),
              Expanded(
                child: tilesAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator.adaptive(),
                  ),
                  error: (error, _) => ErrorView(
                    title: 'Could Not Load Catalog',
                    message: error.toString(),
                    onRetry: () => ref.invalidate(catalogTilesProvider),
                    retryLabel: 'Retry',
                  ),
                  data: (tiles) {
                    if (tiles.isEmpty) {
                      return Center(
                        child: TerraCard(
                          tone: TerraCardTone.container,
                          padding: const EdgeInsets.all(AppConstants.gutterXl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 42,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: AppConstants.gutterMd),
                              Text(
                                'No Matching Tiles Found',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppConstants.gutterXs),
                              Text(
                                'Try clearing a filter or searching by tile size or finish.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: AppConstants.gutterLg),
                              OutlinedButton(
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(catalogFilterProvider.notifier)
                                      .clearAll();
                                },
                                child: const Text('Reset Filters'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Showroom Collection',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.headlineMedium,
                              ),
                            ),
                            const SizedBox(width: AppConstants.gutterSm),
                            TerraMonoBadge(
                              text: '${tiles.length} SKUs',
                            ),
                          ],
                        ),
                        const SizedBox(height: AppConstants.gutterMd),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 900
                                  ? 3
                                  : (constraints.maxWidth >= 560 ? 2 : 1);
                              final rowCount = (tiles.length / columns).ceil();
                              return ListView.builder(
                                padding: const EdgeInsets.only(
                                  bottom: AppConstants.gutterXl,
                                ),
                                itemCount: rowCount,
                                itemBuilder: (context, rowIndex) {
                                  final start = rowIndex * columns;
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppConstants.gutterLg,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (var col = 0; col < columns; col++) ...[
                                          if (col > 0)
                                            const SizedBox(
                                              width: AppConstants.gutterLg,
                                            ),
                                          Expanded(
                                            child: start + col < tiles.length
                                                ? _TileProductCard(
                                                    tile: tiles[start + col],
                                                    isDealer: isDealer,
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterStrip extends ConsumerWidget {
  const _FilterStrip({
    required this.filter,
    required this.sizes,
    required this.onClearAll,
  });

  final CatalogFilterState filter;
  final List<String> sizes;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(catalogFilterProvider.notifier);

    return SizedBox(
      height: AppConstants.minTouchTarget,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (filter.hasActiveFilters)
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.gutterSm),
              child: ActionChip(
                avatar: const Icon(Icons.clear_all_rounded, size: 16),
                label: const Text('Clear'),
                onPressed: onClearAll,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: FilterChip(
              avatar: Icon(
                filter.onlyFavorites
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 16,
              ),
              label: const Text('Favorites'),
              selected: filter.onlyFavorites,
              onSelected: (_) => notifier.toggleFavorites(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: FilterChip(
              label: const Text('In Stock'),
              selected: filter.onlyInStock,
              onSelected: (_) => notifier.toggleInStock(),
            ),
          ),
          for (final room in TileRoom.values)
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.gutterSm),
              child: FilterChip(
                label: Text(room.label),
                selected: filter.room == room,
                onSelected: (_) => notifier.toggleRoom(room),
              ),
            ),
          for (final finish in TileFinish.values)
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.gutterSm),
              child: FilterChip(
                label: Text(finish.label),
                selected: filter.finish == finish,
                onSelected: (_) => notifier.toggleFinish(finish),
              ),
            ),
          for (final size in sizes)
            Padding(
              padding: const EdgeInsets.only(right: AppConstants.gutterSm),
              child: FilterChip(
                label: Text(TerraFormat.formatSizeLabel(size)),
                selected: filter.sizeLabel == size,
                onSelected: (_) => notifier.toggleSize(size),
              ),
            ),
        ],
      ),
    );
  }
}

class _TileProductCard extends ConsumerWidget {
  const _TileProductCard({
    required this.tile,
    required this.isDealer,
  });

  final TileProduct tile;
  final bool isDealer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activePrice = tile.priceForRole(isDealer: isDealer);
    final isFavorite = ref.watch(favoritesProvider).contains(tile.id);
    final isCompared = ref
        .watch(compareTilesProvider)
        .any((item) => item.id == tile.id);

    return TerraCard(
      onTap: () => context.push('${AppConstants.tileDetailRoute}/${tile.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TileSwatchPreview(tile: tile, height: 132),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: Text(
                  tile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: isCompared ? 'Remove from compare' : 'Compare tile',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.compare_arrows_rounded,
                  size: 20,
                  color: isCompared
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                onPressed: () {
                  final added =
                      ref.read(compareTilesProvider.notifier).toggle(tile);
                  if (!added) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('You can compare up to 3 tiles at a time.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              IconButton(
                tooltip: isFavorite ? 'Remove favorite' : 'Save favorite',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isFavorite
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                onPressed: () =>
                    ref.read(favoritesProvider.notifier).toggle(tile.id),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterXs),
          Row(
            children: [
              TerraMonoBadge(text: tile.sku),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: Text(
                  '${tile.colorName} • ${TerraFormat.sqFt(tile.coverageSqFtPerBox)}/box',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TerraTypography.tabular(theme.textTheme.bodySmall),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppConstants.gutterSm,
            runSpacing: AppConstants.gutterXs,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: TerraFormat.inr(activePrice),
                      style: TerraTypography.tabular(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    TextSpan(
                      text: ' /sq.ft',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (isDealer)
                Text(
                  'MRP ${TerraFormat.inr(tile.customerPricePerSqFt)}',
                  style: TerraTypography.tabular(
                    theme.textTheme.bodySmall?.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    ref
                        .read(calculatorControllerProvider.notifier)
                        .selectTile(tile);
                    context.go(AppConstants.calculatorRoute);
                  },
                  child: const Text(
                    'Calculate',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    ref.read(inquiryItemsProvider.notifier).addTile(tile);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('Added 1 box of ${tile.name} to Inquiry'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: const Text(
                    '+ Inquire',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
