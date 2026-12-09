import '../domain/tile_product.dart';

/// Catalog data contract backed by Cloud Firestore in production.
abstract interface class TileCatalogRepository {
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
  }

  @override
  Future<void> deleteTile(String tileId) async {
    _tiles.removeWhere((t) => t.id == tileId);
  }
}
