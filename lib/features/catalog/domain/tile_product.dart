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

/// Admin-defined customizable attribute group on a tile (e.g., Available Sizes,
/// Edge Type, Surface Options, or Grade).
@immutable
class TileCustomOption {
  const TileCustomOption({
    required this.label,
    required this.values,
  });

  final String label;
  final List<String> values;

  Map<String, dynamic> toMap() => {
    'label': label,
    'values': values,
  };

  factory TileCustomOption.fromMap(Map<String, dynamic> map) {
    final rawValues = map['values'] as List<dynamic>? ?? const [];
    return TileCustomOption(
      label: (map['label'] as String? ?? '').trim(),
      values: rawValues
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
  }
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
    required this.ratePerSqFt,
    required this.inStock,
    required this.primaryColorHex,
    required this.veinColorHex,
    required this.description,
    this.imageUrls = const [],
    this.stockBoxes,
    this.brand = '',
    this.thicknessMm,
    this.customCategory = '',
    this.customFinish = '',
    this.customOptions = const [],
    this.customRooms = const [],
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
  final double ratePerSqFt;
  final bool inStock;
  final int primaryColorHex;
  final int veinColorHex;
  final String description;

  /// Real product photos (uploaded via Firebase Storage or external HTTPS URLs).
  final List<String> imageUrls;

  /// Optional live warehouse box count; null indicates manual stock toggle only.
  final int? stockBoxes;

  /// Optional brand or collection series name.
  final String brand;

  /// Optional tile thickness in millimeters.
  final double? thicknessMm;

  /// Optional custom category override (e.g. "Parking", "Staircase").
  final String customCategory;

  /// Optional custom finish override (e.g. "Sugar", "High Gloss").
  final String customFinish;

  /// Customizable option groups (e.g. "Available Sizes": ["600x600", "600x1200"]).
  final List<TileCustomOption> customOptions;

  /// Admin-defined custom recommended rooms (e.g. "Bedroom", "Pooja Room", "Balcony").
  final List<String> customRooms;

  List<String> get effectiveRoomLabels {
    final labels = <String>[];
    final seen = <String>{};
    for (final room in rooms) {
      final key = room.label.trim().toLowerCase();
      if (seen.add(key)) {
        labels.add(room.label);
      }
    }
    for (final custom in customRooms) {
      final trimmed = custom.trim();
      if (trimmed.isEmpty) continue;
      if (seen.add(trimmed.toLowerCase())) {
        labels.add(trimmed);
      }
    }
    return List<String>.unmodifiable(labels);
  }

  String get effectiveCategoryLabel =>
      customCategory.trim().isNotEmpty ? customCategory.trim() : category.label;

  String get effectiveFinishLabel =>
      customFinish.trim().isNotEmpty ? customFinish.trim() : finish.label;

  bool get effectiveInStock => stockBoxes != null ? stockBoxes! > 0 : inStock;

  bool get isLowStock =>
      stockBoxes != null && stockBoxes! > 0 && stockBoxes! <= 20;

  String get stockStatusLabel {
    if (!effectiveInStock) {
      return stockBoxes == 0 ? 'Out of Stock' : 'Made to Order';
    }
    if (stockBoxes != null && stockBoxes! > 0) {
      final boxWord = stockBoxes == 1 ? 'box' : 'boxes';
      return isLowStock
          ? 'Low Stock · $stockBoxes $boxWord'
          : 'In Stock · $stockBoxes $boxWord';
    }
    return 'In Stock';
  }

  TileProduct copyWith({
    String? id,
    String? name,
    String? sku,
    TileCategory? category,
    List<TileRoom>? rooms,
    String? sizeLabel,
    int? widthMm,
    int? heightMm,
    int? tilesPerBox,
    double? coverageSqFtPerBox,
    TileFinish? finish,
    String? colorName,
    double? ratePerSqFt,
    bool? inStock,
    int? primaryColorHex,
    int? veinColorHex,
    String? description,
    List<String>? imageUrls,
    int? stockBoxes,
    bool clearStockBoxes = false,
    String? brand,
    double? thicknessMm,
    bool clearThickness = false,
    String? customCategory,
    String? customFinish,
    List<TileCustomOption>? customOptions,
    List<String>? customRooms,
  }) => TileProduct(
    id: id ?? this.id,
    name: name ?? this.name,
    sku: sku ?? this.sku,
    category: category ?? this.category,
    rooms: rooms ?? this.rooms,
    sizeLabel: sizeLabel ?? this.sizeLabel,
    widthMm: widthMm ?? this.widthMm,
    heightMm: heightMm ?? this.heightMm,
    tilesPerBox: tilesPerBox ?? this.tilesPerBox,
    coverageSqFtPerBox: coverageSqFtPerBox ?? this.coverageSqFtPerBox,
    finish: finish ?? this.finish,
    colorName: colorName ?? this.colorName,
    ratePerSqFt: ratePerSqFt ?? this.ratePerSqFt,
    inStock: inStock ?? this.inStock,
    primaryColorHex: primaryColorHex ?? this.primaryColorHex,
    veinColorHex: veinColorHex ?? this.veinColorHex,
    description: description ?? this.description,
    imageUrls: imageUrls ?? this.imageUrls,
    stockBoxes: clearStockBoxes ? null : (stockBoxes ?? this.stockBoxes),
    brand: brand ?? this.brand,
    thicknessMm: clearThickness ? null : (thicknessMm ?? this.thicknessMm),
    customCategory: customCategory ?? this.customCategory,
    customFinish: customFinish ?? this.customFinish,
    customOptions: customOptions ?? this.customOptions,
    customRooms: customRooms ?? this.customRooms,
  );
}
