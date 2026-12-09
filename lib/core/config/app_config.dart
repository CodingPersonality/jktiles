/// Environment and application configuration values for JKtiles.
///
/// Never store secrets or API keys directly in this file.
class AppConfig {
  const AppConfig._();

  static const String appName = 'JK Tiles Co.';
  static const String appVersion = '1.0.0';

  /// Current application environment label (override via `--dart-define`).
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static bool get isProduction => environment == 'production';
}
