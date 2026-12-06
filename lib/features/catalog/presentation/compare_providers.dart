import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/tile_product.dart';

/// Holds up to 3 [TileProduct] items selected for side-by-side comparison.
final compareTilesProvider =
    NotifierProvider<CompareTilesNotifier, List<TileProduct>>(
  CompareTilesNotifier.new,
);

class CompareTilesNotifier extends Notifier<List<TileProduct>> {
  static const int maxCompareCount = 3;

  @override
  List<TileProduct> build() => const [];

  bool contains(String tileId) => state.any((t) => t.id == tileId);

  /// Returns `false` if already at [maxCompareCount] when adding a new tile.
  bool toggle(TileProduct tile) {
    if (contains(tile.id)) {
      state = state.where((t) => t.id != tile.id).toList();
      return true;
    }
    if (state.length >= maxCompareCount) {
      return false;
    }
    state = [...state, tile];
    return true;
  }

  void remove(String tileId) {
    state = state.where((t) => t.id != tileId).toList();
  }

  void clear() => state = const [];
}
