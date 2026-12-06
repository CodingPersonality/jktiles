import 'package:flutter/foundation.dart';

/// Immutable foundation status model shared across the base app shell.
@immutable
class AppStatusInfo {
  const AppStatusInfo({
    required this.appName,
    required this.version,
    required this.environment,
    required this.platformName,
  });

  final String appName;
  final String version;
  final String environment;
  final String platformName;
}
