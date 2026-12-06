import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/calculator/presentation/calculator_screen.dart';
import '../features/catalog/domain/tile_product.dart';
import '../features/catalog/presentation/admin_catalog_screen.dart';
import '../features/catalog/presentation/admin_tile_form_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/catalog/presentation/compare_screen.dart';
import '../features/catalog/presentation/tile_detail_screen.dart';
import '../features/home/presentation/status_screen.dart';
import '../features/inquiry/presentation/inquiry_screen.dart';
import '../shared/widgets/app_shell.dart';
import '../shared/widgets/error_view.dart';

/// Provides the application's [GoRouter] instance via Riverpod.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppConstants.catalogRoute,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppConstants.catalogRoute,
                name: 'catalog',
                builder: (context, state) => const CatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppConstants.calculatorRoute,
                name: 'calculator',
                builder: (context, state) => const CalculatorScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppConstants.inquiryRoute,
                name: 'inquiry',
                builder: (context, state) => const InquiryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppConstants.accountRoute,
                name: 'account',
                builder: (context, state) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '${AppConstants.tileDetailRoute}/:id',
        name: 'tileDetail',
        builder: (context, state) {
          final tileId = state.pathParameters['id'] ?? '';
          return TileDetailScreen(tileId: tileId);
        },
      ),
      GoRoute(
        path: AppConstants.compareRoute,
        name: 'compare',
        builder: (context, state) => const CompareScreen(),
      ),
      GoRoute(
        path: AppConstants.adminCatalogRoute,
        name: 'adminCatalog',
        builder: (context, state) => const AdminCatalogScreen(),
      ),
      GoRoute(
        path: AppConstants.adminTileFormRoute,
        name: 'adminTileForm',
        builder: (context, state) {
          final existingTile = state.extra is TileProduct
              ? state.extra as TileProduct
              : null;
          return AdminTileFormScreen(existingTile: existingTile);
        },
      ),
      GoRoute(
        path: AppConstants.statusRoute,
        name: 'diagnostics',
        builder: (context, state) => const StatusScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: ErrorView(
        title: 'Screen not found',
        message: 'The requested screen could not be opened.',
        onRetry: () => context.go(AppConstants.catalogRoute),
      ),
    ),
  );
});
