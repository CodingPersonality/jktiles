import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Semantic tone variants for [TerraStatusPill].
enum TerraPillTone { success, warning, error, neutral, tertiary }

/// Tonal surface depth options for [TerraCard] without heavy drop shadows.
enum TerraCardTone { lowest, container, secondary }

/// Architectural flat card using Terra Atelier tonal surfaces and hairline borders.
class TerraCard extends StatelessWidget {
  const TerraCard({
    super.key,
    required this.child,
    this.tone = TerraCardTone.lowest,
    this.padding = const EdgeInsets.all(AppConstants.gutterLg),
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final TerraCardTone tone;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bgColor = switch (tone) {
      TerraCardTone.lowest => colorScheme.surfaceContainerLowest,
      TerraCardTone.container => colorScheme.surfaceContainer,
      TerraCardTone.secondary => colorScheme.secondaryContainer,
    };
    final effectiveBorder = borderColor ?? colorScheme.outlineVariant;

    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        side: BorderSide(color: effectiveBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
    );
  }
}

/// Full-capsule semantic status badge following Terra Atelier inventory colors.
class TerraStatusPill extends StatelessWidget {
  const TerraStatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final TerraPillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = context.terraColors;

    final (bg, fg, border) = switch (tone) {
      TerraPillTone.success => (
        semantic.successContainer,
        semantic.onSuccessContainer,
        semantic.success.withValues(alpha: 0.28),
      ),
      TerraPillTone.warning => (
        semantic.warningContainer,
        semantic.onWarningContainer,
        semantic.warning.withValues(alpha: 0.28),
      ),
      TerraPillTone.error => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
        colorScheme.error.withValues(alpha: 0.28),
      ),
      TerraPillTone.tertiary => (
        colorScheme.tertiaryContainer.withValues(alpha: 0.18),
        colorScheme.tertiary,
        colorScheme.tertiary.withValues(alpha: 0.25),
      ),
      TerraPillTone.neutral => (
        colorScheme.surfaceContainerHighest,
        colorScheme.onSurfaceVariant,
        colorScheme.outlineVariant,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: AppConstants.gutterXs,
      ),
      decoration: ShapeDecoration(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: AppConstants.gutterXs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Technical `Spline Sans Mono` pill for SKU codes, batch references, and dimensions.
class TerraMonoBadge extends StatelessWidget {
  const TerraMonoBadge({
    super.key,
    required this.text,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String text;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.gutterSm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: backgroundColor ?? colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppConstants.radiusSm),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Text(
        text,
        style: TerraTypography.monoSm(
          context,
          color: foregroundColor ?? colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Subtle tactile press wrapper respecting `prefers-reduced-motion`.
class TerraMotionTap extends StatefulWidget {
  const TerraMotionTap({
    super.key,
    required this.child,
    this.onTap,
  });

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<TerraMotionTap> createState() => _TerraMotionTapState();
}

class _TerraMotionTapState extends State<TerraMotionTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.985 : 1.0,
        duration: reduceMotion ? Duration.zero : AppMotion.stateChangeDuration,
        curve: AppMotion.stateChangeCurve,
        child: widget.child,
      ),
    );
  }
}
