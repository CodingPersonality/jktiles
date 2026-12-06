import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calculator/presentation/calculator_providers.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_product.dart';
import 'compare_providers.dart';
import 'widgets/tile_swatch_preview.dart';

/// Side-by-side comparison screen for up to 3 selected [TileProduct] items.
class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tiles = ref.watch(compareTilesProvider);
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;

    return AdaptiveScaffold(
      title: 'Compare Tiles',
      actions: [
        if (tiles.isNotEmpty)
          TextButton(
            onPressed: () => ref.read(compareTilesProvider.notifier).clear(),
            child: const Text('Clear'),
          ),
      ],
      body: tiles.isEmpty
          ? Card(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spaceLg),
                child: Column(
                  children: [
                    Icon(
                      Icons.compare_arrows_rounded,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Text(
                      'No tiles selected to compare',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    Text(
                      'Tap the compare icon on up to 3 tiles in the Catalog to compare size, finish, coverage, and pricing side by side.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    FilledButton(
                      onPressed: () => context.go(AppConstants.catalogRoute),
                      child: const Text('Browse Catalog'),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tile in tiles)
                    Container(
                      width: 240,
                      margin: const EdgeInsets.only(right: AppConstants.spaceMd),
                      child: _CompareTileColumn(
                        tile: tile,
                        isDealer: isDealer,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _CompareTileColumn extends ConsumerWidget {
  const _CompareTileColumn({
    required this.tile,
    required this.isDealer,
  });

  final TileProduct tile;
  final bool isDealer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rate = tile.priceForRole(isDealer: isDealer);
    final boxPrice = rate * tile.coverageSqFtPerBox;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove from compare',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () =>
                      ref.read(compareTilesProvider.notifier).remove(tile.id),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spaceSm),
            TileSwatchPreview(tile: tile, height: 110),
            const SizedBox(height: AppConstants.spaceMd),
            _CompareFact(label: 'SKU', value: tile.sku),
            _CompareFact(label: 'Size', value: tile.sizeLabel),
            _CompareFact(label: 'Finish', value: tile.finish.label),
            _CompareFact(label: 'Color', value: tile.colorName),
            _CompareFact(
              label: 'Packing',
              value: '${tile.tilesPerBox} pcs (${tile.coverageSqFtPerBox} sq.ft)',
            ),
            _CompareFact(
              label: isDealer ? 'Dealer Rate' : 'Customer MRP',
              value: '₹${rate.toStringAsFixed(0)} /sq.ft',
              highlight: true,
            ),
            _CompareFact(
              label: 'Box Price',
              value: '₹${boxPrice.toStringAsFixed(0)} /box',
            ),
            _CompareFact(
              label: 'Availability',
              value: tile.inStock ? 'In Stock' : 'Made to Order',
            ),
            const SizedBox(height: AppConstants.spaceMd),
            OutlinedButton(
              onPressed: () {
                ref.read(calculatorControllerProvider.notifier).selectTile(tile);
                context.go(AppConstants.calculatorRoute);
              },
              child: const Text('Calculate'),
            ),
            const SizedBox(height: AppConstants.spaceSm),
            FilledButton(
              onPressed: () {
                ref.read(inquiryItemsProvider.notifier).addTile(tile);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Added 1 box of ${tile.name} to Inquiry'),
                  ),
                );
              },
              child: const Text('+ Inquire'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareFact extends StatelessWidget {
  const _CompareFact({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlight ? theme.colorScheme.primary : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
