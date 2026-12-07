import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calculator/presentation/calculator_providers.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../../inquiry/presentation/inquiry_providers.dart';
import '../domain/tile_product.dart';
import 'catalog_providers.dart';
import 'compare_providers.dart';
import 'widgets/tile_swatch_preview.dart';

/// Detailed architectural product view for a single [TileProduct].
class TileDetailScreen extends ConsumerWidget {
  const TileDetailScreen({
    super.key,
    required this.tileId,
  });

  final String tileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tilesAsync = ref.watch(catalogTilesProvider);
    final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;

    return tilesAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      ),
      error: (err, _) => Scaffold(
        body: ErrorView(
          title: 'Failed to Load Tile',
          message: err.toString(),
          onRetry: () => context.go(AppConstants.catalogRoute),
        ),
      ),
      data: (tiles) {
        TileProduct? tile;
        for (final item in tiles) {
          if (item.id == tileId) {
            tile = item;
            break;
          }
        }
        if (tile == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tile Not Found')),
            body: ErrorView(
              title: 'Tile Not Found',
              message: 'This tile SKU could not be found in the catalog.',
              onRetry: () => context.go(AppConstants.catalogRoute),
            ),
          );
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final activeRate = tile.priceForRole(isDealer: isDealer);
        final boxPrice = activeRate * tile.coverageSqFtPerBox;
        final isFavorite = ref.watch(favoritesProvider).contains(tile.id);
        final isCompared = ref
            .watch(compareTilesProvider)
            .any((item) => item.id == tile!.id);

        return AdaptiveScaffold(
          title: tile.name,
          actions: [
            IconButton(
              tooltip: isCompared ? 'Remove from compare' : 'Compare tile',
              icon: Icon(
                Icons.compare_arrows_rounded,
                color: isCompared ? colorScheme.primary : null,
              ),
              onPressed: () {
                final added =
                    ref.read(compareTilesProvider.notifier).toggle(tile!);
                if (!added) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('You can compare up to 3 tiles at a time.'),
                    ),
                  );
                }
              },
            ),
            IconButton(
              tooltip: isFavorite ? 'Remove favorite' : 'Save favorite',
              icon: Icon(
                isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: isFavorite ? colorScheme.primary : null,
              ),
              onPressed: () =>
                  ref.read(favoritesProvider.notifier).toggle(tile!.id),
            ),
          ],
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TileSwatchPreview(
                tile: tile,
                height: 224,
                borderRadius: AppConstants.radiusMd,
              ),
              const SizedBox(height: AppConstants.gutterLg),
              Text(
                tile.name,
                style: theme.textTheme.headlineLarge,
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Wrap(
                spacing: AppConstants.gutterSm,
                runSpacing: AppConstants.gutterSm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TerraMonoBadge(text: tile.sku),
                  TerraStatusPill(
                    label: tile.category.label,
                    tone: TerraPillTone.tertiary,
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterLg),
              TerraCard(
                tone: TerraCardTone.container,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: AppConstants.gutterMd,
                  spacing: AppConstants.gutterLg,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isDealer ? 'Dealer Trade Rate' : 'Customer MRP',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppConstants.gutterXs),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              TerraFormat.inr(activeRate),
                              style: TerraTypography.tabular(
                                theme.textTheme.headlineLarge?.copyWith(
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                            Text(
                              ' /sq.ft',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Box Estimate',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppConstants.gutterXs),
                        Text(
                          TerraFormat.inr(boxPrice),
                          style: TerraTypography.tabular(
                            theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.gutterLg),
              Text(tile.description, style: theme.textTheme.bodyLarge),
              const SizedBox(height: AppConstants.gutterMd),
              Wrap(
                spacing: AppConstants.gutterSm,
                runSpacing: AppConstants.gutterSm,
                children: [
                  for (final room in tile.rooms)
                    Chip(label: Text(room.label)),
                ],
              ),
              const SizedBox(height: AppConstants.gutterLg),
              TerraCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SpecRow(
                      label: 'Dimensions',
                      value: TerraFormat.dimensionsMm(
                        tile.widthMm,
                        tile.heightMm,
                      ),
                      useMono: true,
                    ),
                    const Divider(height: 1),
                    _SpecRow(
                      label: 'Surface Finish',
                      value: tile.finish.label,
                    ),
                    const Divider(height: 1),
                    _SpecRow(label: 'Color Tone', value: tile.colorName),
                    const Divider(height: 1),
                    _SpecRow(
                      label: 'Packing',
                      value:
                          '${tile.tilesPerBox} tiles / box (${TerraFormat.sqFt(tile.coverageSqFtPerBox)})',
                      useTabular: true,
                    ),
                    const Divider(height: 1),
                    _SpecRow(
                      label: 'Pricing Tier',
                      value: isDealer
                          ? 'Dealer Trade Rate (MRP ${TerraFormat.inr(tile.customerPricePerSqFt)})'
                          : 'Customer MRP',
                      useTabular: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.gutterXl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref
                            .read(calculatorControllerProvider.notifier)
                            .selectTile(tile);
                        context.go(AppConstants.calculatorRoute);
                      },
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Calculate Boxes'),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterMd),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        ref.read(inquiryItemsProvider.notifier).addTile(tile!);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('Added 1 box of ${tile.name} to Inquiry'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text('Add to Inquiry'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.label,
    required this.value,
    this.useMono = false,
    this.useTabular = false,
  });

  final String label;
  final String value;
  final bool useMono;
  final bool useTabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle? valueStyle = theme.textTheme.titleSmall;
    if (useMono) {
      valueStyle = TerraTypography.monoSm(
        context,
        color: theme.colorScheme.onSurface,
      );
    } else if (useTabular) {
      valueStyle = TerraTypography.tabular(valueStyle);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.gutterLg,
        vertical: 14,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppConstants.gutterLg),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}
