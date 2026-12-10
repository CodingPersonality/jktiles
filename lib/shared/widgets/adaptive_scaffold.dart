import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/responsive.dart';
import 'navigation_back.dart';

/// Safe-area-aware, responsive page scaffold for consistent Android & iOS layout.
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.leading,
    this.fallbackRoute = AppConstants.catalogRoute,
    this.guardSystemBack = true,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget? leading;
  final String fallbackRoute;
  final bool guardSystemBack;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(
        leading: leading ?? TerraBackButton(fallbackRoute: fallbackRoute),
        title: Text(title),
        actions: actions,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppConstants.gutterMd,
              ),
              child: body,
            ),
          ),
        ),
      ),
      floatingActionButton: floatingActionButton,
    );

    if (!guardSystemBack) {
      return scaffold;
    }

    return TerraBackScope(
      fallbackRoute: fallbackRoute,
      child: scaffold,
    );
  }
}
