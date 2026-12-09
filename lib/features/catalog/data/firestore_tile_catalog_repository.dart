import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../domain/tile_product.dart';
import 'tile_catalog_repository.dart';

/// Reads and writes the live tile catalog in Cloud Firestore (`tiles`).
class FirestoreTileCatalogRepository implements TileCatalogRepository {
  FirestoreTileCatalogRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<List<TileProduct>> fetchTiles() async {
    try {
      final snapshot = await _firestore.collection('tiles').get();
      if (snapshot.docs.isEmpty) {
        return LocalSeedTileCatalogRepository.seedTiles;
      }

      final tiles = snapshot.docs
          .map((doc) => _fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.sku.compareTo(b.sku));

      return tiles;
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'FirestoreTileCatalog.fetchTiles',
      );
      return LocalSeedTileCatalogRepository.seedTiles;
    }
  }

  @override
  Future<void> saveTile(TileProduct tile) async {
    try {
      await _firestore.collection('tiles').doc(tile.id).set({
        'name': tile.name,
        'sku': tile.sku,
        'category': tile.category.name,
        'rooms': tile.rooms.map((r) => r.name).toList(),
        'sizeLabel': tile.sizeLabel,
        'widthMm': tile.widthMm,
        'heightMm': tile.heightMm,
        'tilesPerBox': tile.tilesPerBox,
        'coverageSqFtPerBox': tile.coverageSqFtPerBox,
        'finish': tile.finish.name,
        'colorName': tile.colorName,
        'customerPricePerSqFt': tile.ratePerSqFt,
        'inStock': tile.inStock,
        'primaryColorHex': tile.primaryColorHex,
        'veinColorHex': tile.veinColorHex,
        'description': tile.description,
      });
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.code == 'permission-denied'
            ? 'Admin permission required to edit catalog.'
            : (e.message ?? 'Could not save tile.'),
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteTile(String tileId) async {
    try {
      await _firestore.collection('tiles').doc(tileId).delete();
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.code == 'permission-denied'
            ? 'Admin permission required to delete catalog items.'
            : (e.message ?? 'Could not delete tile.'),
        cause: e,
      );
    }
  }

  TileProduct _fromFirestore(String id, Map<String, dynamic> data) {
    final categoryName = data['category'] as String? ?? 'floor';
    final finishName = data['finish'] as String? ?? 'matte';
    final roomNames = (data['rooms'] as List<dynamic>? ?? const ['livingRoom'])
        .whereType<String>()
        .toList();

    final category = TileCategory.values.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => TileCategory.floor,
    );
    final finish = TileFinish.values.firstWhere(
      (f) => f.name == finishName,
      orElse: () => TileFinish.matte,
    );
    final rooms = roomNames
        .map(
          (name) => TileRoom.values.firstWhere(
            (r) => r.name == name,
            orElse: () => TileRoom.livingRoom,
          ),
        )
        .toSet()
        .toList();

    final baseRate =
        (data['ratePerSqFt'] as num?)?.toDouble() ??
        (data['customerPricePerSqFt'] as num?)?.toDouble() ??
        0.0;

    return TileProduct(
      id: id,
      name: data['name'] as String? ?? 'Tile',
      sku: data['sku'] as String? ?? id,
      category: category,
      rooms: rooms.isEmpty ? const [TileRoom.livingRoom] : rooms,
      sizeLabel: data['sizeLabel'] as String? ?? '600x600 mm',
      widthMm: (data['widthMm'] as num?)?.toInt() ?? 600,
      heightMm: (data['heightMm'] as num?)?.toInt() ?? 600,
      tilesPerBox: (data['tilesPerBox'] as num?)?.toInt() ?? 4,
      coverageSqFtPerBox:
          (data['coverageSqFtPerBox'] as num?)?.toDouble() ?? 15.5,
      finish: finish,
      colorName: data['colorName'] as String? ?? 'Neutral',
      ratePerSqFt: baseRate,
      inStock: data['inStock'] as bool? ?? true,
      primaryColorHex: (data['primaryColorHex'] as num?)?.toInt() ?? 0xFF34373D,
      veinColorHex: (data['veinColorHex'] as num?)?.toInt() ?? 0xFFD4AF37,
      description: data['description'] as String? ?? '',
    );
  }
}
