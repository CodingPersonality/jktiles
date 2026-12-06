/// App-wide layout, spacing, and route path constants.
class AppConstants {
  const AppConstants._();

  // Spacing scale (dp)
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 32.0;

  // Responsive layout breakpoints (logical pixels)
  static const double compactBreakpoint = 600.0;
  static const double mediumBreakpoint = 840.0;
  static const double maxContentWidth = 720.0;

  // Named route paths
  static const String homeRoute = '/';
  static const String statusRoute = '/status';
}
