import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/responsive.dart';
import '../../features/inquiry/presentation/inquiry_providers.dart';
import 'navigation_back.dart';

/// Persistent NavigationShell with mobile NavigationBar and wide-screen Rail,
/// plus Android/iOS one-step-back tab history and active-branch interception.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    implements AppShellNavigationController {
  final List<int> _tabHistory = <int>[];
  final Map<int, bool Function()> _branchBackHandlers = <int, bool Function()>{};
  int _lastBranchIndex = 0;
  bool _isSteppingBack = false;

  @override
  void initState() {
    super.initState();
    _lastBranchIndex = widget.navigationShell.currentIndex;
  }

  @override
  void setBranchBackHandler(int branchIndex, bool Function()? handler) {
    if (handler == null) {
      _branchBackHandlers.remove(branchIndex);
    } else {
      _branchBackHandlers[branchIndex] = handler;
    }
  }

  @override
  void goBranchDirect(int index) {
    _isSteppingBack = true;
    if (index == 0) {
      _tabHistory.clear();
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  bool stepBackTab() {
    final current = widget.navigationShell.currentIndex;
    final handler = _branchBackHandlers[current];
    if (handler != null && handler()) {
      return true;
    }

    if (_tabHistory.isNotEmpty) {
      final previousIndex = _tabHistory.removeLast();
      if (previousIndex != current) {
        _isSteppingBack = true;
        widget.navigationShell.goBranch(previousIndex);
        return true;
      }
    }

    if (current != 0) {
      _isSteppingBack = true;
      widget.navigationShell.goBranch(0);
      return true;
    }

    return false;
  }

  void _syncObservedBranch() {
    final current = widget.navigationShell.currentIndex;
    if (current == _lastBranchIndex) return;
    if (_isSteppingBack) {
      _isSteppingBack = false;
      if (current == 0) {
        _tabHistory.clear();
      }
    } else if (current == 0) {
      _tabHistory.clear();
    } else {
      if (_tabHistory.isEmpty || _tabHistory.last != _lastBranchIndex) {
        _tabHistory.add(_lastBranchIndex);
        if (_tabHistory.length > 10) {
          _tabHistory.removeAt(0);
        }
      }
    }
    _lastBranchIndex = current;
  }

  void _onDestinationSelected(int index) {
    if (index != widget.navigationShell.currentIndex) {
      ref.read(inquiryReturnRouteProvider.notifier).clear();
    }
    _isSteppingBack = false;
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    _syncObservedBranch();

    final theme = Theme.of(context);
    final inquiryBoxes = ref.watch(inquiryTotalBoxesProvider);
    final sizeClass = Responsive.sizeClassOf(context);
    final useRail = sizeClass != ScreenSizeClass.compact;
    final currentBranch = widget.navigationShell.currentIndex;
    final canExitApp = currentBranch == 0 && _tabHistory.isEmpty;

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

    final Widget shellScaffold = useRail
        ? Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: currentBranch,
                    onDestinationSelected: _onDestinationSelected,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.grid_view_outlined),
                        selectedIcon: Icon(Icons.grid_view_rounded),
                        label: Text('Catalog'),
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
                  VerticalDivider(
                    width: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  Expanded(child: widget.navigationShell),
                ],
              ),
            ),
          )
        : Scaffold(
            body: widget.navigationShell,
            bottomNavigationBar: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outlineVariant,
                    width: 1,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: currentBranch,
                onDestinationSelected: _onDestinationSelected,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: 'Catalog',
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

    return AppShellControllerScope(
      controller: this,
      child: PopScope(
        canPop: canExitApp,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
          stepBackTab();
        },
        child: shellScaffold,
      ),
    );
  }
}
