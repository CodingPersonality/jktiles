import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../catalog/domain/tile_product.dart';

/// Surface scope for an individual room space.
enum SpaceSurfaceType {
  floor('Floor'),
  wall('Wall'),
  floorAndWall('Floor + Wall');

  const SpaceSurfaceType(this.label);
  final String label;
}

/// Standard room types with display labels matching showroom estimation sheets.
class CalculatorRoomTypeCatalog {
  const CalculatorRoomTypeCatalog._();

  static const List<String> types = [
    'None',
    'Other',
    'Bathroom Tiles',
    'Kitchen Tiles',
    'Living Room Tiles',
    'Outdoor Tiles',
    'Parking Tiles',
    'Balcony Tiles',
    'Bedroom Tiles',
    'Stair Tiles',
    'Elevation Tiles',
    'Dining Room Tiles',
    'Drawing Room Tiles',
    'Garden Tiles',
    'Hall Tiles',
    'Pathway Tiles',
    'Paving Tiles',
    'Pooja Room Tiles',
    'Terrace Tiles',
    'Porch Tiles',
    'Swimming Pool Tiles',
  ];
}

/// Individual project space measured directly in sq.ft.
@immutable
class CalculatorRoom {
  const CalculatorRoom({
    required this.id,
    required this.name,
    this.roomType = 'None',
    this.spaceType = SpaceSurfaceType.floor,
    this.areaSqFt = 120.0,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String roomType;
  final SpaceSurfaceType spaceType;
  final double areaSqFt;
  final bool isDefault;

  double get netAreaSqFt => math.max(0.0, areaSqFt);

  CalculatorRoom copyWith({
    String? id,
    String? name,
    String? roomType,
    SpaceSurfaceType? spaceType,
    double? areaSqFt,
    bool? isDefault,
  }) {
    return CalculatorRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      roomType: roomType ?? this.roomType,
      spaceType: spaceType ?? this.spaceType,
      areaSqFt: areaSqFt ?? this.areaSqFt,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

/// Companion installation material quantities derived from supplied tile coverage.
@immutable
class CompanionMaterialsEstimate {
  const CompanionMaterialsEstimate({
    required this.adhesiveBags,
    required this.groutKg,
    required this.spacerPacks,
  });

  final int adhesiveBags;
  final int groutKg;
  final int spacerPacks;

  static const empty = CompanionMaterialsEstimate(
    adhesiveBags: 0,
    groutKg: 0,
    spacerPacks: 0,
  );
}

/// Standard tile pack preset when calculating without picking a catalog item.
@immutable
class TilePresetSize {
  const TilePresetSize({
    required this.label,
    required this.tilesPerBox,
    required this.coverageSqFtPerBox,
  });

  final String label;
  final int tilesPerBox;
  final double coverageSqFtPerBox;

  static const List<TilePresetSize> defaults = [
    TilePresetSize(
      label: '600 × 1200 mm (2 pcs/box)',
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '600 × 600 mm (4 pcs/box)',
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '800 × 1600 mm (2 pcs/box)',
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
    ),
    TilePresetSize(
      label: '300 × 600 mm (6 pcs/box)',
      tilesPerBox: 6,
      coverageSqFtPerBox: 11.62,
    ),
  ];
}

@immutable
class TileCalculationResult {
  const TileCalculationResult({
    required this.netAreaSqFt,
    required this.boxesNeeded,
    required this.totalTilesNeeded,
    required this.actualCoveredSqFt,
    required this.estimatedPrice,
  });

  final double netAreaSqFt;
  final int boxesNeeded;
  final int totalTilesNeeded;
  final double actualCoveredSqFt;
  final double? estimatedPrice;

  static const empty = TileCalculationResult(
    netAreaSqFt: 0,
    boxesNeeded: 0,
    totalTilesNeeded: 0,
    actualCoveredSqFt: 0,
    estimatedPrice: null,
  );
}

/// Pure Dart calculation engine for estimating tile boxes, costs, and companion materials.
class TileCalculatorService {
  const TileCalculatorService._();

  static TileCalculationResult calculateForSqFtArea({
    required double netAreaSqFt,
    required double coverageSqFtPerBox,
    required int tilesPerBox,
    double? pricePerSqFt,
  }) {
    if (netAreaSqFt <= 0 || coverageSqFtPerBox <= 0 || tilesPerBox <= 0) {
      return TileCalculationResult.empty;
    }

    final boxesNeeded = (netAreaSqFt / coverageSqFtPerBox).ceil();
    final totalTiles = boxesNeeded * tilesPerBox;
    final actualCoveredSqFt = boxesNeeded * coverageSqFtPerBox;
    final estimatedPrice =
        pricePerSqFt != null ? actualCoveredSqFt * pricePerSqFt : null;

    return TileCalculationResult(
      netAreaSqFt: netAreaSqFt,
      boxesNeeded: boxesNeeded,
      totalTilesNeeded: totalTiles,
      actualCoveredSqFt: actualCoveredSqFt,
      estimatedPrice: estimatedPrice,
    );
  }

  static TileCalculationResult calculateForTile({
    required double areaSqFt,
    required TileProduct tile,
    required bool isDealer,
  }) {
    return calculateForSqFtArea(
      netAreaSqFt: areaSqFt,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      pricePerSqFt: tile.priceForRole(isDealer: isDealer),
    );
  }

  static CompanionMaterialsEstimate estimateCompanionMaterials(
    double suppliedSqFt,
  ) {
    if (suppliedSqFt <= 0) return CompanionMaterialsEstimate.empty;
    return CompanionMaterialsEstimate(
      adhesiveBags: math.max(1, (suppliedSqFt / 45.0).ceil()),
      groutKg: math.max(1, (suppliedSqFt / 55.0).ceil()),
      spacerPacks: math.max(1, (suppliedSqFt / 90.0).ceil()),
    );
  }
}
