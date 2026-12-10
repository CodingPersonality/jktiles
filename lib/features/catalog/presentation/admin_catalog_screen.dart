import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/terra_format.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/navigation_back.dart';
import '../../../shared/widgets/terra_components.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/tile_product.dart';
import 'admin_tile_form_screen.dart';
import 'catalog_providers.dart';
import 'widgets/tile_swatch_preview.dart';

/// Admin screen to add, edit, toggle stock, or remove JK Trading Co. SKUs.
class AdminCatalogScreen extends ConsumerStatefulWidget {
  const AdminCatalogScreen({super.key});

  @override
  ConsumerState<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends ConsumerState<AdminCatalogScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleStock(TileProduct tile, bool inStock) async {
    final updated = tile.copyWith(
      inStock: inStock,
      stockBoxes: (!inStock && tile.stockBoxes != null)
          ? 0
          : (inStock && tile.stockBoxes == 0 ? 1 : tile.stockBoxes),
    );

    try {
      await ref.read(tileCatalogRepositoryProvider).saveTile(updated);
      ref.invalidate(catalogTilesProvider);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _confirmDelete(TileProduct tile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Tile?'),
        content: Text(
          'Remove "${tile.name}" (${tile.sku}) from the live catalog?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(tileCatalogRepositoryProvider).deleteTile(tile.id);
      ref.invalidate(catalogTilesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted ${tile.name}')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider);
    if (!(user?.isAdmin ?? false)) {
      return TerraBackScope(
        fallbackRoute: AppConstants.accountRoute,
        child: Scaffold(
          appBar: AppBar(
            leading: const TerraBackButton(
              fallbackRoute: AppConstants.accountRoute,
            ),
            title: const Text('Admin Catalog Editor'),
          ),
          body: ErrorView(
            title: 'Admin Access Required',
            message:
                'Sign in with an authorized JK Trading Co. Admin account to add or edit catalog items.',
            onRetry: () => context.go(AppConstants.accountRoute),
            retryLabel: 'Go to Account',
          ),
        ),
      );
    }

    final tilesAsync = ref.watch(catalogTilesProvider);
    final theme = Theme.of(context);

    return TerraBackScope(
      fallbackRoute: AppConstants.accountRoute,
      child: Scaffold(
        appBar: AppBar(
          leading: const TerraBackButton(
            fallbackRoute: AppConstants.accountRoute,
          ),
          title: const Text('Admin Catalog Editor'),
        ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppConstants.adminTileFormRoute),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Tile'),
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search SKUs or tile names...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppConstants.gutterLg),
              Expanded(
                child: tilesAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator.adaptive(),
                  ),
                  error: (err, _) => ErrorView(
                    title: 'Failed to Load Catalog',
                    message: err.toString(),
                    onRetry: () => ref.invalidate(catalogTilesProvider),
                    retryLabel: 'Retry',
                  ),
                  data: (tiles) {
                    final filtered = _query.isEmpty
                        ? tiles
                        : tiles
                            .where(
                              (t) =>
                                  t.name.toLowerCase().contains(_query) ||
                                  t.sku.toLowerCase().contains(_query),
                            )
                            .toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppConstants.gutterXl),
                          child: Text(
                            _query.isEmpty
                                ? 'No tiles in catalog yet.\nTap + Add Tile below to create your first product.'
                                : 'No tiles match "$_query".',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppConstants.gutterSm),
                      itemBuilder: (context, index) {
                        final tile = filtered[index];
                        return TerraCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppConstants.gutterLg,
                            vertical: AppConstants.gutterMd,
                          ),
                          child: Row(
                            children: [
                              if (tile.imageUrls.isNotEmpty)
                                SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: TilePhotoImage(
                                      source: tile.imageUrls.first,
                                      fallback: CircleAvatar(
                                        backgroundColor:
                                            theme.colorScheme.surfaceContainerHigh,
                                        child: Icon(
                                          Icons.image_outlined,
                                          size: 18,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                CircleAvatar(
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.image_outlined,
                                    size: 18,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              const SizedBox(width: AppConstants.gutterMd),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tile.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: AppConstants.gutterXs,
                                      runSpacing: AppConstants.gutterXs,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        TerraMonoBadge(text: tile.sku),
                                        if (tile.stockBoxes != null)
                                          TerraStatusPill(
                                            label:
                                                '${tile.stockBoxes} boxes',
                                            tone: tile.effectiveInStock
                                                ? (tile.isLowStock
                                                      ? TerraPillTone.warning
                                                      : TerraPillTone.success)
                                                : TerraPillTone.warning,
                                          ),
                                        if (tile.ratePerSqFt > 0)
                                          Text(
                                            '${TerraFormat.inr(tile.ratePerSqFt)}/sq.ft',
                                            style: TerraTypography.tabular(
                                              theme.textTheme.bodySmall,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: tile.effectiveInStock,
                                onChanged: (v) => _toggleStock(tile, v),
                              ),
                              IconButton(
                                tooltip: 'Clone tile',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.copy_outlined, size: 20),
                                onPressed: () => context.push(
                                  AppConstants.adminTileFormRoute,
                                  extra: AdminTileFormArgs(
                                    tile: tile,
                                    isCloning: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit tile',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => context.push(
                                  AppConstants.adminTileFormRoute,
                                  extra: tile,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete tile',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                ),
                                onPressed: () => _confirmDelete(tile),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
