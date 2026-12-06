import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/platform_utils.dart';
import '../../../shared/models/app_info.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/jktiles_logo.dart';

/// Diagnostics screen displaying environment, platform, and appearance controls.
class StatusScreen extends ConsumerWidget {
  const StatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = AppStatusInfo(
      appName: AppConfig.appName,
      version: AppConfig.appVersion,
      environment: AppConfig.environment,
      platformName: PlatformUtils.platformDisplayName(
        PlatformUtils.currentPlatform(context),
      ),
    );

    return AdaptiveScaffold(
      title: 'Foundation Diagnostics',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const JKtilesLogo(size: 40, borderRadius: 10),
                  title: const Text('Application'),
                  subtitle: Text('${info.appName} v${info.version}'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.layers_outlined),
                  title: const Text('Environment'),
                  subtitle: Text(info.environment),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.phone_android_rounded),
                  title: const Text('Detected Platform'),
                  subtitle: Text(info.platformName),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spaceMd),
          Card(
            child: SwitchListTile.adaptive(
              title: const Text('Dark Appearance'),
              subtitle: Text(
                themeMode == ThemeMode.system
                    ? 'Following system setting'
                    : (isDark ? 'Dark mode active' : 'Light mode active'),
              ),
              value: isDark,
              onChanged: (enabled) {
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);
              },
            ),
          ),
        ],
      ),
    );
  }
}
