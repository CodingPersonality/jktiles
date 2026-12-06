import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/responsive.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';

/// Simple Riverpod state provider for theme mode selection in the base shell.
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;

  void setThemeMode(ThemeMode mode) => state = mode;
}

/// Minimal foundation home screen proving navigation, theming, and responsiveness.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sizeClass = Responsive.sizeClassOf(context);

    return AdaptiveScaffold(
      title: AppConfig.appName,
      actions: [
        IconButton(
          tooltip: 'Foundation Status',
          icon: const Icon(Icons.info_outline_rounded),
          onPressed: () => context.push(AppConstants.statusRoute),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spaceLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.grid_view_rounded,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppConstants.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConfig.appName,
                              style: theme.textTheme.headlineSmall,
                            ),
                            Text(
                              'Foundation Shell • v${AppConfig.appVersion}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.spaceMd),
                  Text(
                    'This is the clean starting foundation for Android and iOS. '
                    'Features and screens can now be added safely module by module.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppConstants.spaceLg),
                  Wrap(
                    spacing: AppConstants.spaceSm,
                    runSpacing: AppConstants.spaceSm,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push(AppConstants.statusRoute),
                        icon: const Icon(Icons.verified_outlined),
                        label: const Text('View App Diagnostics'),
                      ),
                      Chip(
                        label: Text('Layout: ${sizeClass.name}'),
                        avatar: const Icon(Icons.devices_rounded, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
