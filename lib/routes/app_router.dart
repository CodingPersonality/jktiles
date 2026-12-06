import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/status_screen.dart';
import '../shared/widgets/error_view.dart';

/// Provides the application's [GoRouter] instance via Riverpod.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppConstants.homeRoute,
    routes: [
      GoRoute(
        path: AppConstants.homeRoute,
        name: 'home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppConstants.statusRoute,
        name: 'status',
        builder: (context, state) => const StatusScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: ErrorView(
        title: 'Screen not found',
        message: 'The requested screen could not be opened.',
        onRetry: () => context.go(AppConstants.homeRoute),
      ),
    ),
  );
});
