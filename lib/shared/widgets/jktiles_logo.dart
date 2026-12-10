import 'package:material_ui/material_ui.dart';

/// Reusable rounded JK Trading Co. brand emblem loaded from bundled assets.
class JKtilesLogo extends StatelessWidget {
  const JKtilesLogo({
    super.key,
    this.size = 32,
    this.borderRadius = 8,
  });

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/images/jktiles_logo.jpg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: theme.colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            Icons.diamond_outlined,
            size: size * 0.6,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
