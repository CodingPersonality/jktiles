import 'package:flutter/foundation.dart';

/// Tile application category.
enum TileCategory {
  floor('Floor'),
  wall('Wall'),
  outdoor('Outdoor'),
  elevation('Elevation');

  const TileCategory(this.label);
  final String label;
}

/// Target room suitability for filtering.
enum TileRoom {
  livingRoom('Living Room'),
  bathroom('Bathroom'),
  kitchen('Kitchen'),
  outdoor('Outdoor & Patio'),
  commercial('Commercial');

  const TileRoom(this.label);
  final String label;
}

/// Surface finish options.
enum TileFinish {
  glossy('Glossy'),
  matte('Matte'),
  satin('Satin'),
  carving('Carving'),
  rustic('Rustic Grip');

  const TileFinish(this.label);
  final String label;
}

/// Immutable tile catalog product model.
@immutable
class TileProduct {
  const TileProduct({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.rooms,
    required this.sizeLabel,
    required this.widthMm,
    required this.heightMm,
    required this.tilesPerBox,
    required this.coverageSqFtPerBox,
    required this.finish,
    required this.colorName,
    required this.customerPricePerSqFt,
    required this.dealerPricePerSqFt,
    required this.inStock,
    required this.primaryColorHex,
    required this.veinColorHex,
    required this.description,
  });

  final String id;
  final String name;
  final String sku;
  final TileCategory category;
  final List<TileRoom> rooms;
  final String sizeLabel;
  final int widthMm;
  final int heightMm;
  final int tilesPerBox;
  final double coverageSqFtPerBox;
  final TileFinish finish;
  final String colorName;
  final double customerPricePerSqFt;
  final double dealerPricePerSqFt;
  final bool inStock;
  final int primaryColorHex;
  final int veinColorHex;
  final String description;

  double priceForRole({required bool isDealer}) =>
      isDealer ? dealerPricePerSqFt : customerPricePerSqFt;
}
