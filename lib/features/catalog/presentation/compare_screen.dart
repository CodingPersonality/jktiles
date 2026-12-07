import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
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
          ? TerraCard(
              tone: TerraCardTone.container,
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                children: [
                  Icon(
                    Icons.compare_arrows_rounded,
                    size: 44,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  Text(
                    'No Tiles Selected to Compare',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  Text(
                    'Tap the compare icon on up to 3 tiles in the Catalog to compare size, finish, coverage, and pricing side by side.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  FilledButton(
                    onPressed: () => context.go(AppConstants.catalogRoute),
                    child: const Text('Browse Catalog'),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tile in tiles)
                    Container(
                      width: 276,
                      margin: const EdgeInsets.only(right: AppConstants.gutterLg),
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

    return TerraCard(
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
                  style: theme.textTheme.titleMedium,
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
          const SizedBox(height: AppConstants.gutterSm),
          TileSwatchPreview(tile: tile, height: 112),
          const SizedBox(height: AppConstants.gutterMd),
          _CompareFact(label: 'SKU', value: tile.sku, isMono: true),
          _CompareFact(
            label: 'Dimensions',
            value: TerraFormat.dimensionsMm(tile.widthMm, tile.heightMm),
            isMono: true,
          ),
          _CompareFact(label: 'Finish', value: tile.finish.label),
          _CompareFact(label: 'Color', value: tile.colorName),
          _CompareFact(
            label: 'Packing',
            value:
                '${tile.tilesPerBox} pcs (${TerraFormat.sqFt(tile.coverageSqFtPerBox)})',
          ),
          _CompareFact(
            label: isDealer ? 'Dealer Rate' : 'Customer MRP',
            value: '${TerraFormat.inr(rate)} /sq.ft',
            highlight: true,
          ),
          _CompareFact(
            label: 'Box Price',
            value: '${TerraFormat.inr(boxPrice)} /box',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppConstants.gutterSm,
              runSpacing: AppConstants.gutterXs,
              children: [
                Text(
                  'Availability',
                  style: theme.textTheme.bodySmall,
                ),
                TerraStatusPill(
                  label: tile.inStock ? 'In Stock' : 'Made to Order',
                  tone: tile.inStock
                      ? TerraPillTone.success
                      : TerraPillTone.warning,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterMd),
          OutlinedButton(
            onPressed: () {
              ref.read(calculatorControllerProvider.notifier).selectTile(tile);
              context.go(AppConstants.calculatorRoute);
            },
            child: const Text('Calculate'),
          ),
          const SizedBox(height: AppConstants.gutterSm),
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
    );
  }
}

class _CompareFact extends StatelessWidget {
  const _CompareFact({
    required this.label,
    required this.value,
    this.highlight = false,
    this.isMono = false,
  });

  final String label;
  final String value;
  final bool highlight;
  final bool isMono;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = isMono
        ? TerraTypography.monoSm(context, color: theme.colorScheme.onSurface)
        : TerraTypography.tabular(
            theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: highlight
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface,
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          const SizedBox(width: AppConstants.gutterSm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
