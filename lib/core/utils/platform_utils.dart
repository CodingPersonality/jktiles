import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Cross-platform helpers that remain safe in widget tests and across platforms.
class PlatformUtils {
  const PlatformUtils._();

  static TargetPlatform currentPlatform(BuildContext context) {
    return Theme.of(context).platform;
  }

  static bool isApplePlatform(BuildContext context) {
    final platform = currentPlatform(context);
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }

  static String platformDisplayName([TargetPlatform? platform]) {
    final resolved = platform ?? defaultTargetPlatform;
    return switch (resolved) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }
}
