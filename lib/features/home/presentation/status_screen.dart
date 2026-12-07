import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/platform_utils.dart';
import '../../../shared/models/app_info.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/jktiles_logo.dart';
import '../../../shared/widgets/terra_components.dart';

/// Diagnostics screen displaying environment, platform, Terra Atelier tokens,
/// and appearance controls.
class StatusScreen extends ConsumerWidget {
  const StatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = theme.brightness == Brightness.dark;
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
          TerraCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const JKtilesLogo(size: 40, borderRadius: 10),
                  title: const Text('Application'),
                  subtitle: Text(
                    '${info.appName} v${info.version} • Terra Atelier',
                    style: TerraTypography.monoSm(context),
                  ),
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
          const SizedBox(height: AppConstants.gutterLg),
          TerraCard(
            tone: TerraCardTone.container,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Terra Atelier Palette',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppConstants.gutterSm),
                Wrap(
                  spacing: AppConstants.gutterSm,
                  runSpacing: AppConstants.gutterSm,
                  children: [
                    _TokenSwatch(label: 'Primary', color: colorScheme.primary),
                    _TokenSwatch(
                      label: 'Secondary',
                      color: colorScheme.secondary,
                    ),
                    _TokenSwatch(
                      label: 'Tertiary',
                      color: colorScheme.tertiary,
                    ),
                    _TokenSwatch(label: 'Success', color: semantic.success),
                    _TokenSwatch(label: 'Warning', color: semantic.warning),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.gutterLg),
          TerraCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile.adaptive(
              title: const Text('Dark Atelier Appearance'),
              subtitle: Text(
                themeMode == ThemeMode.system
                    ? 'Following system setting'
                    : (isDark
                        ? 'Deep Espresso & Almond active'
                        : 'Warm Stone & Umber active'),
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

class _TokenSwatch extends StatelessWidget {
  const _TokenSwatch({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        shape: StadiumBorder(
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppConstants.gutterXs),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}
