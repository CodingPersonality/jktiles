import 'package:flutter/animation.dart';

/// App-wide layout, spacing, shape, motion, and route constants
/// implementing the Terra Atelier design system.
class AppConstants {
  const AppConstants._();

  // Terra Atelier 8px spacing scale (4px half-step)
  static const double gutterXs = 4.0;
  static const double gutterSm = 8.0;
  static const double gutterMd = 12.0;
  static const double gutterLg = 16.0;
  static const double gutterXl = 24.0;
  static const double sectionGap = 24.0;
  static const double pageMargin = 16.0;

  // Legacy spacing aliases mapped onto the cohesive rhythm
  static const double spaceXs = gutterXs;
  static const double spaceSm = gutterSm;
  static const double spaceMd = gutterLg;
  static const double spaceLg = gutterXl;
  static const double spaceXl = 32.0;

  // Minimum accessible touch target height (44dp/pt across Android & iOS)
  static const double minTouchTarget = 44.0;

  // Terra Atelier chamfered ceramic corner radii
  static const double radiusSm = 8.0;
  static const double radiusDefault = 12.0;
  static const double radiusMd = 16.0;
  static const double radiusLg = 20.0;
  static const double radiusXl = 28.0;
  static const double radiusFull = 9999.0;

  // Responsive layout breakpoints (logical pixels, 390px mobile-first)
  static const double compactBreakpoint = 600.0;
  static const double mediumBreakpoint = 840.0;
  static const double maxContentWidth = 1040.0;

  // Named route paths
  static const String loginRoute = '/login';
  static const String resetPasswordRoute = '/reset-password';
  static const String firebaseAuthActionRoute = '/__/auth/action';
  static const String catalogRoute = '/';
  static const String tileDetailRoute = '/tile';
  static const String compareRoute = '/compare';
  static const String adminCatalogRoute = '/admin-catalog';
  static const String adminTileFormRoute = '/admin-catalog/edit';
  static const String adminTeamRoute = '/admin-team';
  static const String calculatorRoute = '/calculator';
  static const String inquiryRoute = '/inquiry';
  static const String salesmenRoute = '/salesmen';
  static const String accountRoute = '/account';
  static const String statusRoute = '/diagnostics';

  // Conversion constants
  static const double sqMetersToSqFeet = 10.7639104167;
}

/// Calm, tactile motion timings from the Terra Atelier specification.
class AppMotion {
  const AppMotion._();

  static const Duration stateChangeDuration = Duration(milliseconds: 100);
  static const Curve stateChangeCurve = Curves.easeOut;

  static const Duration surfaceEnterDuration = Duration(milliseconds: 220);
  static const Curve surfaceEnterCurve = Cubic(0.2, 0.0, 0.0, 1.0);

  static const Duration surfaceExitDuration = Duration(milliseconds: 150);
  static const Curve surfaceExitCurve = Cubic(0.3, 0.0, 1.0, 1.0);
}
