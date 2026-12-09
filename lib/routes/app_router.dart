import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/auth/presentation/admin_team_screen.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/reset_password_screen.dart';
import '../features/auth/presentation/team_login_screen.dart';
import '../features/calculator/presentation/calculator_screen.dart';
import '../features/catalog/domain/tile_product.dart';
import '../features/catalog/presentation/admin_catalog_screen.dart';
import '../features/catalog/presentation/admin_tile_form_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/catalog/presentation/compare_screen.dart';
import '../features/catalog/presentation/tile_detail_screen.dart';
import '../features/home/presentation/status_screen.dart';
import '../features/inquiry/presentation/inquiry_screen.dart';
import '../features/salesmen/domain/salesman_models.dart';
import '../features/salesmen/presentation/salesman_ledger_screen.dart';
import '../features/salesmen/presentation/salesmen_directory_screen.dart';
import '../shared/widgets/app_shell.dart';
import '../shared/widgets/error_view.dart';

CustomTransitionPage<void> _terraPage({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration:
        reduceMotion ? Duration.zero : AppMotion.surfaceEnterDuration,
    reverseTransitionDuration:
        reduceMotion ? Duration.zero : AppMotion.surfaceExitDuration,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduceMotion) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.surfaceEnterCurve,
        reverseCurve: AppMotion.surfaceExitCurve,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _RouterAuthNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Provides the application's [GoRouter] instance via Riverpod.
final appRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = _RouterAuthNotifier();
  ref.listen(authControllerProvider, (previous, next) {
    authNotifier.refresh();
  });
  ref.onDispose(authNotifier.dispose);

  return GoRouter(
    initialLocation: AppConstants.catalogRoute,
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final gateEnabled = ref.read(authGateEnabledProvider);
      if (!gateEnabled) return null;

      final user = ref.read(authControllerProvider);
      final isAuthorized =
          user != null && !user.isAnonymous && user.isActive;
      final loc = state.matchedLocation;
      final isPublicAuthRoute =
          loc == AppConstants.loginRoute ||
          loc == AppConstants.resetPasswordRoute ||
          loc == AppConstants.firebaseAuthActionRoute ||
          loc == '/auth-action' ||
          loc == '/auth-action.html';

      if (!isAuthorized) {
        return isPublicAuthRoute ? null : AppConstants.loginRoute;
      }
      if (loc == AppConstants.loginRoute) {
        return AppConstants.catalogRoute;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppConstants.loginRoute,
        name: 'login',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: const TeamLoginScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.resetPasswordRoute,
        name: 'resetPassword',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: ResetPasswordScreen(rawUriOrCode: state.uri.toString()),
        ),
      ),
      GoRoute(
        path: AppConstants.firebaseAuthActionRoute,
        name: 'firebaseAuthAction',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: ResetPasswordScreen(rawUriOrCode: state.uri.toString()),
        ),
      ),
      GoRoute(
        path: '/auth-action',
        name: 'authAction',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: ResetPasswordScreen(rawUriOrCode: state.uri.toString()),
        ),
      ),
      GoRoute(
        path: '/auth-action.html',
        name: 'authActionHtml',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: ResetPasswordScreen(rawUriOrCode: state.uri.toString()),
        ),
      ),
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
                path: AppConstants.salesmenRoute,
                name: 'salesmen',
                builder: (context, state) => const SalesmenDirectoryScreen(),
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
        path: '${AppConstants.salesmenRoute}/:id',
        name: 'salesmanLedger',
        pageBuilder: (context, state) {
          final salesmanId = state.pathParameters['id'] ?? '';
          final extra = state.extra;
          final initialProfile = extra is SalesmanProfile ? extra : null;
          return _terraPage(
            context: context,
            state: state,
            child: SalesmanLedgerScreen(
              salesmanId: salesmanId,
              initialProfile: initialProfile,
            ),
          );
        },
      ),
      GoRoute(
        path: '${AppConstants.tileDetailRoute}/:id',
        name: 'tileDetail',
        pageBuilder: (context, state) {
          final tileId = state.pathParameters['id'] ?? '';
          return _terraPage(
            context: context,
            state: state,
            child: TileDetailScreen(tileId: tileId),
          );
        },
      ),
      GoRoute(
        path: AppConstants.compareRoute,
        name: 'compare',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: const CompareScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.adminCatalogRoute,
        name: 'adminCatalog',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: const AdminCatalogScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.adminTileFormRoute,
        name: 'adminTileForm',
        pageBuilder: (context, state) {
          final existingTile = state.extra is TileProduct
              ? state.extra as TileProduct
              : null;
          return _terraPage(
            context: context,
            state: state,
            child: AdminTileFormScreen(existingTile: existingTile),
          );
        },
      ),
      GoRoute(
        path: AppConstants.adminTeamRoute,
        name: 'adminTeam',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: const AdminTeamScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.statusRoute,
        name: 'diagnostics',
        pageBuilder: (context, state) => _terraPage(
          context: context,
          state: state,
          child: const StatusScreen(),
        ),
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
