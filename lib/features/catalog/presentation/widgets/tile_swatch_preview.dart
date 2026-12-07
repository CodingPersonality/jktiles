import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/terra_format.dart';
import '../../../../shared/widgets/terra_components.dart';
import '../../domain/tile_product.dart';

/// Pure-Flutter procedural stone/marble visual swatch for a [TileProduct]
/// styled with Terra Atelier chamfered corners and semantic capsule badges.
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
    final baseColor = Color(tile.primaryColorHex);
    final veinColor = Color(tile.veinColorHex);
    final pillBg = colorScheme.surfaceContainerLowest.withValues(alpha: 0.92);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              baseColor,
              Color.lerp(baseColor, veinColor, 0.22) ?? baseColor,
              baseColor,
              Color.lerp(baseColor, veinColor, 0.35) ?? veinColor,
            ],
            stops: const [0.0, 0.35, 0.65, 1.0],
          ),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MarbleVeinPainter(
                  veinColor: veinColor,
                  isGlossy: tile.finish == TileFinish.glossy,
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
                    tile.finish.label,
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
                  label: tile.inStock ? 'In Stock' : 'Made to Order',
                  tone: tile.inStock
                      ? TerraPillTone.success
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

class _MarbleVeinPainter extends CustomPainter {
  const _MarbleVeinPainter({
    required this.veinColor,
    required this.isGlossy,
  });

  final Color veinColor;
  final bool isGlossy;

  @override
  void paint(Canvas canvas, Size size) {
    final veinPaint = Paint()
      ..color = veinColor.withValues(alpha: 0.28)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.45,
        size.width * 0.65,
        size.height * 0.55,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.62,
        size.width,
        size.height * 0.22,
      );
    canvas.drawPath(path, veinPaint);

    final secondaryPath = Path()
      ..moveTo(size.width * 0.18, 0)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.38,
        size.width * 0.78,
        size.height,
      );
    canvas.drawPath(
      secondaryPath,
      veinPaint..strokeWidth = 0.9,
    );

    if (isGlossy) {
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0.20),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), sheenPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MarbleVeinPainter oldDelegate) {
    return oldDelegate.veinColor != veinColor || oldDelegate.isGlossy != isGlossy;
  }
}
