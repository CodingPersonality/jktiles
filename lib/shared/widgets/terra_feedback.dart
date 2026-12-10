import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

/// Visual severity tone for floating [TerraSnack] notifications.
enum TerraSnackTone {
  info,
  success,
  warning,
  error,
}

/// Standardized, Terra Atelier styled floating pop-ups (SnackBars) across
/// Android and iOS:
///
/// - Standard pop-ups auto-dismiss within **3 seconds max**.
/// - Important or actionable pop-ups auto-dismiss within **4 seconds max** and
///   always provide an explicit dismiss/action button (`OK`, `Close`, or custom).
class TerraSnack {
  const TerraSnack._();

  static const Duration _standardDuration = Duration(seconds: 3);
  static const Duration _importantDuration = Duration(seconds: 4);

  /// Standard feedback popup (<= 3 seconds, clean icon + message).
  static void show(
    BuildContext context,
    String message, {
    TerraSnackTone tone = TerraSnackTone.info,
    Duration duration = _standardDuration,
  }) {
    final safeDuration = duration > _standardDuration
        ? _standardDuration
        : duration;
    _present(
      context,
      message: message,
      tone: tone,
      duration: safeDuration,
    );
  }

  static void success(
    BuildContext context,
    String message, {
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    show(
      context,
      message,
      tone: TerraSnackTone.success,
      duration: duration,
    );
  }

  /// Important popup (<= 4 seconds max) with an explicit `OK` / `Close` /
  /// custom action button so users can read, act, or dismiss right away.
  static void important(
    BuildContext context,
    String message, {
    TerraSnackTone tone = TerraSnackTone.warning,
    String actionLabel = 'OK',
    VoidCallback? onAction,
    Duration duration = _importantDuration,
  }) {
    final safeDuration = duration > _importantDuration
        ? _importantDuration
        : duration;
    _present(
      context,
      message: message,
      tone: tone,
      duration: safeDuration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Error popup (<= 4 seconds max) with an explicit `Close` action button.
  static void error(
    BuildContext context,
    String message, {
    String actionLabel = 'Close',
    VoidCallback? onAction,
  }) {
    important(
      context,
      message,
      tone: TerraSnackTone.error,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void _present(
    BuildContext context, {
    required String message,
    required TerraSnackTone tone,
    required Duration duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<TerraSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? TerraSemanticColors.dark
            : TerraSemanticColors.light);

    final (IconData icon, Color badgeBg, Color badgeFg) = switch (tone) {
      TerraSnackTone.success => (
        Icons.check_circle_rounded,
        semantic.successContainer,
        semantic.onSuccessContainer,
      ),
      TerraSnackTone.warning => (
        Icons.warning_amber_rounded,
        semantic.warningContainer,
        semantic.onWarningContainer,
      ),
      TerraSnackTone.error => (
        Icons.error_outline_rounded,
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      TerraSnackTone.info => (
        Icons.info_outline_rounded,
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          behavior: SnackBarBehavior.floating,
          dismissDirection: DismissDirection.horizontal,
          elevation: 0,
          backgroundColor: colorScheme.inverseSurface,
          padding: EdgeInsets.symmetric(
            horizontal: AppConstants.gutterMd,
            vertical: actionLabel != null ? 6 : 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          content: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 17, color: badgeFg),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onInverseSurface,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          action: actionLabel != null
              ? SnackBarAction(
                  label: actionLabel,
                  textColor: colorScheme.inversePrimary,
                  onPressed: () {
                    messenger.hideCurrentSnackBar();
                    onAction?.call();
                  },
                )
              : null,
        ),
      );
  }
}
