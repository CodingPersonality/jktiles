import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';

/// Screen size classifications derived from [MediaQuery] / [BoxConstraints].
enum ScreenSizeClass { compact, medium, expanded }

/// Responsive layout helpers to avoid hardcoded device pixel assumptions
/// on a 390px mobile-first fluid grid.
class Responsive {
  const Responsive._();

  static ScreenSizeClass sizeClassForWidth(double width) {
    if (width < AppConstants.compactBreakpoint) {
      return ScreenSizeClass.compact;
    }
    if (width < AppConstants.mediumBreakpoint) {
      return ScreenSizeClass.medium;
    }
    return ScreenSizeClass.expanded;
  }

  static ScreenSizeClass sizeClassOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return sizeClassForWidth(width);
  }

  static EdgeInsets pagePaddingForWidth(double width) {
    final sizeClass = sizeClassForWidth(width);
    return switch (sizeClass) {
      ScreenSizeClass.compact => const EdgeInsets.all(AppConstants.pageMargin),
      ScreenSizeClass.medium => const EdgeInsets.all(AppConstants.gutterXl),
      ScreenSizeClass.expanded => const EdgeInsets.symmetric(
        horizontal: AppConstants.spaceXl,
        vertical: AppConstants.gutterXl,
      ),
    };
  }
}

/// Centers content cleanly on wider screens (tablets/landscape) while keeping
/// compact phones edge-to-edge within [SafeArea] using 16px horizontal margins.
class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = AppConstants.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = Responsive.pagePaddingForWidth(constraints.maxWidth);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(padding: padding, child: child),
          ),
        );
      },
    );
  }
}
