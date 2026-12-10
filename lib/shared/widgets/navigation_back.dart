import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

/// Interface exposed by [AppShell] so active branch screens and unified back
/// buttons can step backward through tab history before exiting.
abstract interface class AppShellNavigationController {
  /// Registers or updates a back-step interceptor for [branchIndex].
  /// The callback should return `true` if it consumed the back navigation.
  void setBranchBackHandler(int branchIndex, bool Function()? handler);

  /// Steps back one step using the active branch handler, previous tab history,
  /// or returns to the Catalog home tab. Returns `true` if handled.
  bool stepBackTab();

  /// Switches directly to [index] and clears forward tab-back history when
  /// returning to Catalog.
  void goBranchDirect(int index);
}

/// Inherited lookup for [AppShellNavigationController] inside shell branches.
class AppShellControllerScope extends InheritedWidget {
  const AppShellControllerScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AppShellNavigationController controller;

  static AppShellNavigationController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppShellControllerScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(AppShellControllerScope oldWidget) =>
      controller != oldWidget.controller;
}

/// Standard, safe one-step-back AppBar action for Android & iOS.
///
/// Order of precedence:
/// 1. Pop current pushed route when `context.canPop()` is true.
/// 2. Step back inside [AppShellControllerScope] (branch handler or previous tab).
/// 3. Navigate safely to [fallbackRoute] so pressing back never exits the app.
class TerraBackButton extends StatelessWidget {
  const TerraBackButton({
    super.key,
    this.fallbackRoute = AppConstants.catalogRoute,
    this.onPressedOverride,
    this.tooltip = 'Back',
  });

  final String fallbackRoute;
  final VoidCallback? onPressedOverride;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(Icons.adaptive.arrow_back),
      onPressed: onPressedOverride ??
          () {
            ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
            if (context.canPop()) {
              context.pop();
              return;
            }
            final shell = AppShellControllerScope.maybeOf(context);
            if (shell != null && shell.stepBackTab()) {
              return;
            }
            context.go(fallbackRoute);
          },
    );
  }
}

/// Wraps a top-level (non-shell) screen in a [PopScope] so Android system Back
/// or iOS edge-back pops when a route exists beneath it, or navigates safely
/// to [fallbackRoute] instead of closing the application when the stack is empty.
class TerraBackScope extends StatelessWidget {
  const TerraBackScope({
    super.key,
    required this.child,
    this.fallbackRoute = AppConstants.catalogRoute,
    this.onStepBack,
  });

  final Widget child;
  final String fallbackRoute;
  final bool Function()? onStepBack;

  @override
  Widget build(BuildContext context) {
    final canPop = onStepBack == null && context.canPop();
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        if (onStepBack != null && onStepBack!()) {
          return;
        }
        if (context.canPop()) {
          context.pop();
          return;
        }
        final shell = AppShellControllerScope.maybeOf(context);
        if (shell != null && shell.stepBackTab()) {
          return;
        }
        context.go(fallbackRoute);
      },
      child: child,
    );
  }
}
