import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/responsive.dart';
import '../../features/inquiry/presentation/inquiry_providers.dart';

/// Adaptive navigation shell switching between a hairline-bordered bottom
/// [NavigationBar] on phones and side [NavigationRail] on tablets/wide screens.
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inquiryBoxes = ref.watch(inquiryTotalBoxesProvider);
    final sizeClass = Responsive.sizeClassOf(context);
    final useRail = sizeClass != ScreenSizeClass.compact;

    final inquiryIcon = inquiryBoxes > 0
        ? Badge.count(
            count: inquiryBoxes,
            backgroundColor: theme.colorScheme.primary,
            textColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.receipt_long_outlined),
          )
        : const Icon(Icons.receipt_long_outlined);

    final selectedInquiryIcon = inquiryBoxes > 0
        ? Badge.count(
            count: inquiryBoxes,
            backgroundColor: theme.colorScheme.primary,
            textColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.receipt_long_rounded),
          )
        : const Icon(Icons.receipt_long_rounded);

    if (useRail) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onDestinationSelected,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  const NavigationRailDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: Text('Catalog'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.calculate_outlined),
                    selectedIcon: Icon(Icons.calculate_rounded),
                    label: Text('Calculator'),
                  ),
                  NavigationRailDestination(
                    icon: inquiryIcon,
                    selectedIcon: selectedInquiryIcon,
                    label: const Text('Inquiry'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.groups_outlined),
                    selectedIcon: Icon(Icons.groups_rounded),
                    label: Text('Salesmen'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: Text('Account'),
                  ),
                ],
              ),
              VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
              Expanded(child: navigationShell),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Catalog',
            ),
            const NavigationDestination(
              icon: Icon(Icons.calculate_outlined),
              selectedIcon: Icon(Icons.calculate_rounded),
              label: 'Calculator',
            ),
            NavigationDestination(
              icon: inquiryIcon,
              selectedIcon: selectedInquiryIcon,
              label: 'Inquiry',
            ),
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups_rounded),
              label: 'Salesmen',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
