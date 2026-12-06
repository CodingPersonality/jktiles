import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../data/firestore_tile_catalog_repository.dart';
import '../data/tile_catalog_repository.dart';
import '../domain/tile_product.dart';

/// Repository provider using Cloud Firestore when initialized, else local seed.
final tileCatalogRepositoryProvider = Provider<TileCatalogRepository>((ref) {
  if (Firebase.apps.isNotEmpty) {
    return FirestoreTileCatalogRepository();
  }
  return LocalSeedTileCatalogRepository();
});

/// Loads the tile catalog, including dealer trade rates for dealer/admin accounts.
final catalogTilesProvider = FutureProvider<List<TileProduct>>((ref) async {
  final user = ref.watch(authControllerProvider);
  final includeDealerRates =
      (user?.isDealer ?? false) || (user?.isAdmin ?? false);
  return ref
      .read(tileCatalogRepositoryProvider)
      .fetchTiles(includeDealerPrices: includeDealerRates);
});

@immutable
class CatalogFilterState {
  const CatalogFilterState({
    this.query = '',
    this.room,
    this.finish,
    this.sizeLabel,
    this.onlyInStock = false,
    this.onlyFavorites = false,
  });

  final String query;
  final TileRoom? room;
  final TileFinish? finish;
  final String? sizeLabel;
  final bool onlyInStock;
  final bool onlyFavorites;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      room != null ||
      finish != null ||
      sizeLabel != null ||
      onlyInStock ||
      onlyFavorites;

  CatalogFilterState copyWith({
    String? query,
    TileRoom? room,
    bool clearRoom = false,
    TileFinish? finish,
    bool clearFinish = false,
    String? sizeLabel,
    bool clearSize = false,
    bool? onlyInStock,
    bool? onlyFavorites,
  }) {
    return CatalogFilterState(
      query: query ?? this.query,
      room: clearRoom ? null : (room ?? this.room),
      finish: clearFinish ? null : (finish ?? this.finish),
      sizeLabel: clearSize ? null : (sizeLabel ?? this.sizeLabel),
      onlyInStock: onlyInStock ?? this.onlyInStock,
      onlyFavorites: onlyFavorites ?? this.onlyFavorites,
    );
  }
}

final catalogFilterProvider =
    NotifierProvider<CatalogFilterNotifier, CatalogFilterState>(
  CatalogFilterNotifier.new,
);

class CatalogFilterNotifier extends Notifier<CatalogFilterState> {
  @override
  CatalogFilterState build() => const CatalogFilterState();

  void setQuery(String value) => state = state.copyWith(query: value);

  void toggleRoom(TileRoom room) {
    state = state.room == room
        ? state.copyWith(clearRoom: true)
        : state.copyWith(room: room);
  }

  void toggleFinish(TileFinish finish) {
    state = state.finish == finish
        ? state.copyWith(clearFinish: true)
        : state.copyWith(finish: finish);
  }

  void toggleSize(String sizeLabel) {
    state = state.sizeLabel == sizeLabel
        ? state.copyWith(clearSize: true)
        : state.copyWith(sizeLabel: sizeLabel);
  }

  void toggleInStock() {
    state = state.copyWith(onlyInStock: !state.onlyInStock);
  }

  void toggleFavorites() {
    state = state.copyWith(onlyFavorites: !state.onlyFavorites);
  }

  void clearAll() => state = const CatalogFilterState();
}

/// Applies search text and attribute filters cleanly over loaded tiles.
List<TileProduct> filterTiles(
  List<TileProduct> tiles,
  CatalogFilterState filter, {
  Set<String> favoriteIds = const {},
}) {
  final q = filter.query.trim().toLowerCase();
  return tiles.where((tile) {
    if (filter.onlyFavorites && !favoriteIds.contains(tile.id)) return false;
    if (filter.onlyInStock && !tile.inStock) return false;
    if (filter.room != null && !tile.rooms.contains(filter.room)) return false;
    if (filter.finish != null && tile.finish != filter.finish) return false;
    if (filter.sizeLabel != null && tile.sizeLabel != filter.sizeLabel) {
      return false;
    }
    if (q.isNotEmpty) {
      final matches = tile.name.toLowerCase().contains(q) ||
          tile.sku.toLowerCase().contains(q) ||
          tile.colorName.toLowerCase().contains(q) ||
          tile.sizeLabel.toLowerCase().contains(q) ||
          tile.finish.label.toLowerCase().contains(q);
      if (!matches) return false;
    }
    return true;
  }).toList(growable: false);
}

final filteredTilesProvider = Provider<AsyncValue<List<TileProduct>>>((ref) {
  final tilesAsync = ref.watch(catalogTilesProvider);
  final filter = ref.watch(catalogFilterProvider);
  final favoriteIds = ref.watch(favoritesProvider);
  return tilesAsync.whenData(
    (tiles) => filterTiles(tiles, filter, favoriteIds: favoriteIds),
  );
});

final availableTileSizesProvider = Provider<List<String>>((ref) {
  final tiles = ref.watch(catalogTilesProvider).value ?? const [];
  final sizes = tiles.map((t) => t.sizeLabel).toSet().toList()..sort();
  return sizes;
});
