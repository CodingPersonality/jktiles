import 'package:material_ui/material_ui.dart';

import '../../domain/tile_product.dart';

/// Pure-Flutter procedural stone/marble visual swatch for a [TileProduct].
class TileSwatchPreview extends StatelessWidget {
  const TileSwatchPreview({
    super.key,
    required this.tile,
    this.height = 140,
    this.borderRadius = 12,
  });

  final TileProduct tile;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final baseColor = Color(tile.primaryColorHex);
    final veinColor = Color(tile.veinColorHex);
    final isLightSwatch = baseColor.computeLuminance() > 0.55;
    final badgeBg = isLightSwatch
        ? Colors.black.withValues(alpha: 0.68)
        : Colors.black.withValues(alpha: 0.58);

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
          border: Border.all(
            color: veinColor.withValues(alpha: 0.35),
          ),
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
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tile.finish.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: tile.inStock
                      ? const Color(0xFF1E5A3E).withValues(alpha: 0.9)
                      : const Color(0xFF7A3528).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tile.inStock ? 'In Stock' : 'Made to Order',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tile.sizeLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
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
