import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/terra_format.dart';
import '../../../../shared/widgets/terra_components.dart';
import '../../data/tile_media_service.dart';
import '../../domain/tile_product.dart';

/// Unified image renderer supporting HTTPS URLs, `fsmedia://` Firestore images,
/// inline `data:image/` strings, and a clean fallback widget when offline.
class TilePhotoImage extends StatefulWidget {
  const TilePhotoImage({
    super.key,
    required this.source,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String source;
  final Widget fallback;
  final BoxFit fit;

  @override
  State<TilePhotoImage> createState() => _TilePhotoImageState();
}

class _TilePhotoImageState extends State<TilePhotoImage> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _initSource();
  }

  @override
  void didUpdateWidget(covariant TilePhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _initSource();
    }
  }

  void _initSource() {
    final s = widget.source.trim();
    if (s.startsWith(TileMediaService.firestoreMediaPrefix) ||
        s.startsWith('data:image/')) {
      _bytesFuture = TileMediaService.resolveMediaBytes(s);
    } else {
      _bytesFuture = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final future = _bytesFuture;
    if (future != null) {
      return FutureBuilder<Uint8List?>(
        future: future,
        builder: (_, snapshot) {
          final bytes = snapshot.data;
          if (bytes != null && bytes.isNotEmpty) {
            return Image.memory(
              bytes,
              fit: widget.fit,
              errorBuilder: (_, _, _) => widget.fallback,
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Stack(
              fit: StackFit.expand,
              children: [
                widget.fallback,
                const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                  ),
                ),
              ],
            );
          }
          return widget.fallback;
        },
      );
    }

    return Image.network(
      widget.source,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.fallback,
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Displays the tile's primary uploaded photo when available, or a clean
/// neutral placeholder when no product photo has been uploaded.
class TileSwatchPreview extends StatelessWidget {
  const TileSwatchPreview({
    super.key,
    required this.tile,
    this.height = 140,
    this.borderRadius = AppConstants.radiusDefault,
    this.showBadges = true,
  });

  final TileProduct tile;
  final double height;
  final double borderRadius;
  final bool showBadges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPhoto = tile.imageUrls.isNotEmpty;
    final pillBg = colorScheme.surfaceContainerLowest.withValues(alpha: 0.92);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              TilePhotoImage(
                source: tile.imageUrls.first,
                fallback: const _NeutralPhotoPlaceholder(),
              )
            else
              const _NeutralPhotoPlaceholder(),
            if (tile.imageUrls.length > 1)
              Positioned(
                bottom: AppConstants.gutterSm,
                right: AppConstants.gutterSm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        size: 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${tile.imageUrls.length}',
                        style: TerraTypography.tabular(
                          theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (showBadges) ...[
              Positioned(
                top: AppConstants.gutterSm,
                left: AppConstants.gutterSm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: AppConstants.gutterXs,
                  ),
                  decoration: ShapeDecoration(
                    color: pillBg,
                    shape: StadiumBorder(
                      side: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: Text(
                    tile.effectiveFinishLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: AppConstants.gutterSm,
                right: AppConstants.gutterSm,
                child: TerraStatusPill(
                  label: tile.stockStatusLabel,
                  tone: tile.effectiveInStock
                      ? (tile.isLowStock
                            ? TerraPillTone.warning
                            : TerraPillTone.success)
                      : TerraPillTone.warning,
                ),
              ),
              Positioned(
                bottom: AppConstants.gutterSm,
                left: AppConstants.gutterSm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.gutterSm,
                    vertical: AppConstants.gutterXs,
                  ),
                  decoration: ShapeDecoration(
                    color: pillBg,
                    shape: StadiumBorder(
                      side: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: Text(
                    TerraFormat.dimensionsMm(tile.widthMm, tile.heightMm),
                    style: TerraTypography.monoSm(
                      context,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Interactive multi-image swipeable gallery for [TileDetailScreen] with
/// tap-to-zoom lightbox and a clean neutral placeholder when no images exist.
class TileImageGallery extends StatefulWidget {
  const TileImageGallery({
    super.key,
    required this.tile,
    this.height = 240,
  });

  final TileProduct tile;
  final double height;

  @override
  State<TileImageGallery> createState() => _TileImageGalleryState();
}

class _TileImageGalleryState extends State<TileImageGallery> {
  final PageController _pageController = PageController();
  int _activeIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openLightbox(BuildContext context, int initialPage) {
    final urls = widget.tile.imageUrls;
    if (urls.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        final ctrl = PageController(initialPage: initialPage);
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              PageView.builder(
                controller: ctrl,
                itemCount: urls.length,
                itemBuilder: (_, idx) => InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Center(
                    child: TilePhotoImage(
                      source: urls[idx],
                      fit: BoxFit.contain,
                      fallback: const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: SafeArea(
                  child: IconButton.filled(
                    onPressed: () {
                      ctrl.dispose();
                      Navigator.of(dlgCtx).pop();
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.tile.imageUrls;
    if (urls.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          ),
          child: const _NeutralPhotoPlaceholder(showLabel: true),
        ),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pageController,
                  itemCount: urls.length,
                  onPageChanged: (idx) => setState(() => _activeIndex = idx),
                  itemBuilder: (ctx, idx) => GestureDetector(
                    onTap: () => _openLightbox(ctx, idx),
                    child: TilePhotoImage(
                      source: urls[idx],
                      fallback: const _NeutralPhotoPlaceholder(showLabel: true),
                    ),
                  ),
                ),
                Positioned(
                  bottom: AppConstants.gutterSm,
                  right: AppConstants.gutterSm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppConstants.radiusSm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.zoom_out_map_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_activeIndex + 1}/${urls.length}',
                          style: TerraTypography.tabular(
                            Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (urls.length > 1) ...[
          const SizedBox(height: AppConstants.gutterSm),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: urls.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppConstants.gutterSm),
              itemBuilder: (_, idx) {
                final selected = idx == _activeIndex;
                return GestureDetector(
                  onTap: () {
                    _pageController.animateToPage(
                      idx,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                    );
                  },
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusSm,
                      ),
                      border: Border.all(
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusSm - 1,
                      ),
                      child: TilePhotoImage(
                        source: urls[idx],
                        fallback: const _NeutralPhotoPlaceholder(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _NeutralPhotoPlaceholder extends StatelessWidget {
  const _NeutralPhotoPlaceholder({this.showLabel = false});

  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return ColoredBox(
      color: colorScheme.surfaceContainerLow,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.image_outlined,
              size: showLabel ? 36 : 28,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
            ),
            if (showLabel) ...[
              const SizedBox(height: AppConstants.gutterXs),
              Text(
                'No product photo',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
