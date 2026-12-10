import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../domain/tile_product.dart';
import 'tile_catalog_repository.dart';

/// Reads, streams in real time, and writes the live tile catalog in Cloud
/// Firestore (`tiles` collection).
class FirestoreTileCatalogRepository implements TileCatalogRepository {
  FirestoreTileCatalogRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<TileProduct>> watchTiles() {
    return _firestore.collection('tiles').snapshots().map((snapshot) {
      final tiles = snapshot.docs
          .map((doc) => _fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.sku.compareTo(b.sku));
      return tiles;
    });
  }

  @override
  Future<List<TileProduct>> fetchTiles() async {
    try {
      final snapshot = await _firestore.collection('tiles').get();
      final tiles = snapshot.docs
          .map((doc) => _fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.sku.compareTo(b.sku));

      return tiles;
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.message ?? 'Could not load catalog. Check your connection and retry.',
        cause: e,
      );
    } catch (e) {
      throw NetworkException(
        'Could not load catalog. Check your connection and retry.',
        cause: e,
      );
    }
  }

  @override
  Future<void> saveTile(TileProduct tile) async {
    try {
      final payload = <String, dynamic>{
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
        'colorName': tile.colorName.trim().isEmpty
            ? 'Standard'
            : tile.colorName.trim(),
        'customerPricePerSqFt': tile.ratePerSqFt,
        'inStock': tile.effectiveInStock,
        'primaryColorHex': tile.primaryColorHex,
        'veinColorHex': tile.veinColorHex,
        'description': tile.description,
        'imageUrls': tile.imageUrls,
        if (tile.stockBoxes != null) 'stockBoxes': tile.stockBoxes,
        if (tile.brand.trim().isNotEmpty) 'brand': tile.brand.trim(),
        if (tile.thicknessMm != null) 'thicknessMm': tile.thicknessMm,
        if (tile.customCategory.trim().isNotEmpty)
          'customCategory': tile.customCategory.trim(),
        if (tile.customFinish.trim().isNotEmpty)
          'customFinish': tile.customFinish.trim(),
        if (tile.customOptions.isNotEmpty)
          'customOptions': tile.customOptions.map((o) => o.toMap()).toList(),
        if (tile.customRooms.isNotEmpty)
          'customRooms': tile.customRooms
              .map((r) => r.trim())
              .where((r) => r.isNotEmpty)
              .toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await _firestore.collection('tiles').doc(tile.id).set(payload);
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
    final rooms = <TileRoom>[];
    for (final name in roomNames) {
      for (final r in TileRoom.values) {
        if (r.name == name && !rooms.contains(r)) {
          rooms.add(r);
          break;
        }
      }
    }

    final customRooms = (data['customRooms'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final baseRate =
        (data['ratePerSqFt'] as num?)?.toDouble() ??
        (data['customerPricePerSqFt'] as num?)?.toDouble() ??
        0.0;

    final imageUrls = (data['imageUrls'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final customOptions = (data['customOptions'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TileCustomOption.fromMap)
        .where((o) => o.label.isNotEmpty && o.values.isNotEmpty)
        .toList();

    return TileProduct(
      id: id,
      name: data['name'] as String? ?? 'Tile',
      sku: data['sku'] as String? ?? id,
      category: category,
      rooms: rooms.isEmpty && customRooms.isEmpty
          ? const [TileRoom.livingRoom]
          : rooms,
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
      imageUrls: imageUrls,
      stockBoxes: (data['stockBoxes'] as num?)?.toInt(),
      brand: (data['brand'] as String? ?? '').trim(),
      thicknessMm: (data['thicknessMm'] as num?)?.toDouble(),
      customCategory: (data['customCategory'] as String? ?? '').trim(),
      customFinish: (data['customFinish'] as String? ?? '').trim(),
      customOptions: customOptions,
      customRooms: customRooms,
    );
  }
}
