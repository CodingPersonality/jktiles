import 'package:material_ui/material_ui.dart';

/// Terra Atelier color palette for JK Tiles & Ceramics (light & dark themes).
class AppColors {
  const AppColors._();

  // Semantic Status Tokens (shared anchors + tonal containers)
  static const Color success = Color(0xFF2E6A44);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color successContainer = Color(0xFFDCF0E2);
  static const Color onSuccessContainer = Color(0xFF164227);

  static const Color warning = Color(0xFF8C5A1E);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningContainer = Color(0xFFFAEBCD);
  static const Color onWarningContainer = Color(0xFF59360B);

  // Dark Mode Semantic Status Tokens (harmonized high contrast)
  static const Color darkSuccess = Color(0xFF86D9A3);
  static const Color darkOnSuccess = Color(0xFF0A381D);
  static const Color darkSuccessContainer = Color(0xFF164227);
  static const Color darkOnSuccessContainer = Color(0xFFDCF0E2);

  static const Color darkWarning = Color(0xFFF2BE7E);
  static const Color darkOnWarning = Color(0xFF472A06);
  static const Color darkWarningContainer = Color(0xFF59360B);
  static const Color darkOnWarningContainer = Color(0xFFFAEBCD);

  // Light Palette (Warm Stone & Earthy Umber)
  static const Color lightPrimary = Color(0xFF604630);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFF7A5E46);
  static const Color lightOnPrimaryContainer = Color(0xFFFFDABC);

  static const Color lightSecondary = Color(0xFF6A5C50);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFF0DCCD);
  static const Color lightOnSecondaryContainer = Color(0xFF4F4237);

  static const Color lightTertiary = Color(0xFF3B4E5C);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFF536675);
  static const Color lightOnTertiaryContainer = Color(0xFFCFE4F5);

  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFFFDAD6);
  static const Color lightOnErrorContainer = Color(0xFF93000A);

  static const Color lightBackground = Color(0xFFF7F3EE);
  static const Color lightOnBackground = Color(0xFF1E1B19);
  static const Color lightSurface = Color(0xFFF7F3EE);
  static const Color lightSurfaceDim = Color(0xFFE0D9D5);
  static const Color lightSurfaceBright = Color(0xFFFFF8F5);
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLow = Color(0xFFFAF6F1);
  static const Color lightSurfaceContainer = Color(0xFFF2ECE5);
  static const Color lightSurfaceContainerHigh = Color(0xFFEAE3DA);
  static const Color lightSurfaceContainerHighest = Color(0xFFE3DBD1);
  static const Color lightOnSurface = Color(0xFF1E1B19);
  static const Color lightSurfaceVariant = Color(0xFFEFE0D5);
  static const Color lightOnSurfaceVariant = Color(0xFF4F453D);
  static const Color lightOutline = Color(0xFF81756C);
  static const Color lightOutlineVariant = Color(0xFFDDD3C8);
  static const Color lightInverseSurface = Color(0xFF33302D);
  static const Color lightInverseOnSurface = Color(0xFFF7EFEB);
  static const Color lightInversePrimary = Color(0xFFE4C0A3);

  // Dark Palette (Espresso & Warm Almond)
  static const Color darkPrimary = Color(0xFFE4C0A3);
  static const Color darkOnPrimary = Color(0xFF422C17);
  static const Color darkPrimaryContainer = Color(0xFF7A5E46);
  static const Color darkOnPrimaryContainer = Color(0xFFFFDABC);

  static const Color darkSecondary = Color(0xFFD6C3B5);
  static const Color darkOnSecondary = Color(0xFF3A2E24);
  static const Color darkSecondaryContainer = Color(0xFF52443A);
  static const Color darkOnSecondaryContainer = Color(0xFFC4B2A4);

  static const Color darkTertiary = Color(0xFFB5C9DA);
  static const Color darkOnTertiary = Color(0xFF203240);
  static const Color darkTertiaryContainer = Color(0xFF536675);
  static const Color darkOnTertiaryContainer = Color(0xFFCFE4F5);

  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkOnError = Color(0xFF690005);
  static const Color darkErrorContainer = Color(0xFF93000A);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);

  static const Color darkBackground = Color(0xFF161311);
  static const Color darkOnBackground = Color(0xFFE9E1DD);
  static const Color darkSurface = Color(0xFF161311);
  static const Color darkSurfaceDim = Color(0xFF161311);
  static const Color darkSurfaceBright = Color(0xFF3C3836);
  static const Color darkSurfaceContainerLowest = Color(0xFF100E0C);
  static const Color darkSurfaceContainerLow = Color(0xFF1E1B19);
  static const Color darkSurfaceContainer = Color(0xFF221F1D);
  static const Color darkSurfaceContainerHigh = Color(0xFF2D2927);
  static const Color darkSurfaceContainerHighest = Color(0xFF383432);
  static const Color darkOnSurface = Color(0xFFE9E1DD);
  static const Color darkSurfaceVariant = Color(0xFF4F453D);
  static const Color darkOnSurfaceVariant = Color(0xFFD2C4BA);
  static const Color darkOutline = Color(0xFF9B8E85);
  static const Color darkOutlineVariant = Color(0xFF4F453D);
  static const Color darkInverseSurface = Color(0xFFE9E1DD);
  static const Color darkInverseOnSurface = Color(0xFF33302D);
  static const Color darkInversePrimary = Color(0xFF745941);
}

/// Custom semantic colors extending Material 3 [ColorScheme] with inventory status tokens.
@immutable
class TerraSemanticColors extends ThemeExtension<TerraSemanticColors> {
  const TerraSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  static const light = TerraSemanticColors(
    success: AppColors.success,
    onSuccess: AppColors.onSuccess,
    successContainer: AppColors.successContainer,
    onSuccessContainer: AppColors.onSuccessContainer,
    warning: AppColors.warning,
    onWarning: AppColors.onWarning,
    warningContainer: AppColors.warningContainer,
    onWarningContainer: AppColors.onWarningContainer,
  );

  static const dark = TerraSemanticColors(
    success: AppColors.darkSuccess,
    onSuccess: AppColors.darkOnSuccess,
    successContainer: AppColors.darkSuccessContainer,
    onSuccessContainer: AppColors.darkOnSuccessContainer,
    warning: AppColors.darkWarning,
    onWarning: AppColors.darkOnWarning,
    warningContainer: AppColors.darkWarningContainer,
    onWarningContainer: AppColors.darkOnWarningContainer,
  );

  @override
  TerraSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
  }) {
    return TerraSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    );
  }

  @override
  TerraSemanticColors lerp(
    covariant ThemeExtension<TerraSemanticColors>? other,
    double t,
  ) {
    if (other is! TerraSemanticColors) return this;
    return TerraSemanticColors(
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t) ??
          successContainer,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t) ??
          onSuccessContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      onWarning: Color.lerp(onWarning, other.onWarning, t) ?? onWarning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
          warningContainer,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t) ??
          onWarningContainer,
    );
  }
}

/// Convenience accessor for [TerraSemanticColors] from any [BuildContext].
extension TerraThemeExtension on BuildContext {
  TerraSemanticColors get terraColors {
    final ext = Theme.of(this).extension<TerraSemanticColors>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? TerraSemanticColors.dark
        : TerraSemanticColors.light;
  }
}
