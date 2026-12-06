import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/favorites_repository.dart';

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  if (Firebase.apps.isNotEmpty) {
    return FirestoreFavoritesRepository();
  }
  return LocalFavoritesRepository();
});

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);

class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(authControllerProvider);
    if (Firebase.apps.isNotEmpty) {
      unawaited(refresh());
    }
    return const {};
  }

  Future<void> refresh() async {
    final ids = await ref.read(favoritesRepositoryProvider).fetchFavoriteIds();
    state = ids;
  }

  Future<void> toggle(String tileId) async {
    final nextFavorite = !state.contains(tileId);
    state = nextFavorite
        ? {...state, tileId}
        : state.where((id) => id != tileId).toSet();
    await ref
        .read(favoritesRepositoryProvider)
        .setFavorite(tileId, isFavorite: nextFavorite);
  }
}
