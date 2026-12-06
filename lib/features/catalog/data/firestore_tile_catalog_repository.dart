import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../domain/tile_product.dart';
import 'tile_catalog_repository.dart';

/// Reads the live tile catalog from Cloud Firestore (`tiles` + optional `dealer_prices`).
class FirestoreTileCatalogRepository implements TileCatalogRepository {
  FirestoreTileCatalogRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<List<TileProduct>> fetchTiles({bool includeDealerPrices = false}) async {
    try {
      final snapshot = await _firestore.collection('tiles').get();
      if (snapshot.docs.isEmpty) {
        return LocalSeedTileCatalogRepository.seedTiles;
      }

      final dealerRates = <String, double>{};
      if (includeDealerPrices) {
        try {
          final dealerSnapshot =
              await _firestore.collection('dealer_prices').get();
          for (final doc in dealerSnapshot.docs) {
            final price = (doc.data()['dealerPricePerSqFt'] as num?)?.toDouble();
            if (price != null) {
              dealerRates[doc.id] = price;
            }
          }
        } catch (e, st) {
          ErrorHandler.logError(
            e,
            stackTrace: st,
            context: 'FirestoreTileCatalog.dealerPrices',
          );
        }
      }

      final tiles = snapshot.docs.map((doc) {
        return _fromFirestore(
          doc.id,
          doc.data(),
          dealerPriceOverride: dealerRates[doc.id],
        );
      }).toList()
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
      final batch = _firestore.batch();
      final tileRef = _firestore.collection('tiles').doc(tile.id);
      final dealerRef = _firestore.collection('dealer_prices').doc(tile.id);

      batch.set(tileRef, {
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
        'customerPricePerSqFt': tile.customerPricePerSqFt,
        'inStock': tile.inStock,
        'primaryColorHex': tile.primaryColorHex,
        'veinColorHex': tile.veinColorHex,
        'description': tile.description,
      });

      batch.set(dealerRef, {
        'dealerPricePerSqFt': tile.dealerPricePerSqFt,
      });

      await batch.commit();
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
      final batch = _firestore.batch();
      batch.delete(_firestore.collection('tiles').doc(tileId));
      batch.delete(_firestore.collection('dealer_prices').doc(tileId));
      await batch.commit();
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.code == 'permission-denied'
            ? 'Admin permission required to delete catalog items.'
            : (e.message ?? 'Could not delete tile.'),
        cause: e,
      );
    }
  }

  TileProduct _fromFirestore(
    String id,
    Map<String, dynamic> data, {
    double? dealerPriceOverride,
  }) {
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

    final customerPrice =
        (data['customerPricePerSqFt'] as num?)?.toDouble() ?? 0.0;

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
      customerPricePerSqFt: customerPrice,
      dealerPricePerSqFt: dealerPriceOverride ?? customerPrice,
      inStock: data['inStock'] as bool? ?? true,
      primaryColorHex: (data['primaryColorHex'] as num?)?.toInt() ?? 0xFF34373D,
      veinColorHex: (data['veinColorHex'] as num?)?.toInt() ?? 0xFFD4AF37,
      description: data['description'] as String? ?? '',
    );
  }
}
