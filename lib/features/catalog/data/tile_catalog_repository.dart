import 'dart:async';

import '../domain/tile_product.dart';

/// Catalog data contract backed by Cloud Firestore in production.
abstract interface class TileCatalogRepository {
  Stream<List<TileProduct>> watchTiles();
  Future<List<TileProduct>> fetchTiles();
  Future<void> saveTile(TileProduct tile);
  Future<void> deleteTile(String tileId);
}

/// In-memory catalog implementation (starts empty unless initial items are
/// supplied explicitly by automated tests).
class LocalTileCatalogRepository implements TileCatalogRepository {
  LocalTileCatalogRepository({List<TileProduct>? initialTiles})
    : _tiles = List<TileProduct>.from(initialTiles ?? const []);

  final List<TileProduct> _tiles;
  final _controller = StreamController<List<TileProduct>>.broadcast();

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List<TileProduct>.unmodifiable(_tiles));
    }
  }

  @override
  Stream<List<TileProduct>> watchTiles() async* {
    yield List<TileProduct>.unmodifiable(_tiles);
    yield* _controller.stream;
  }

  @override
  Future<List<TileProduct>> fetchTiles() async => List.unmodifiable(_tiles);

  @override
  Future<void> saveTile(TileProduct tile) async {
    final index = _tiles.indexWhere((t) => t.id == tile.id);
    if (index == -1) {
      _tiles.insert(0, tile);
    } else {
      _tiles[index] = tile;
    }
    _emit();
  }

  @override
  Future<void> deleteTile(String tileId) async {
    _tiles.removeWhere((t) => t.id == tileId);
    _emit();
  }
}
