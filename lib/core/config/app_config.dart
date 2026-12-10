/// Environment and application configuration values for JK Trading Co.
///
/// Never store secrets or API keys directly in this file.
class AppConfig {
  const AppConfig._();

  static const String appName = 'JK Trading Co.';
  static const String appVersion = '1.0.0';

  /// Current application environment label (override via `--dart-define`).
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static bool get isProduction => environment == 'production';
}
