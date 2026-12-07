import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../catalog/domain/tile_product.dart';

/// Measurement unit used by the user when entering room dimensions.
enum AreaUnit {
  feet('ft / sq.ft', 'ft', 'sq.ft'),
  meters('m / sq.m', 'm', 'sq.m');

  const AreaUnit(this.label, this.lengthSuffix, this.areaSuffix);
  final String label;
  final String lengthSuffix;
  final String areaSuffix;
}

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

/// Individual project space (with dimensions or total area and area deductions).
@immutable
class CalculatorRoom {
  const CalculatorRoom({
    required this.id,
    required this.name,
    this.roomType = 'None',
    this.spaceType = SpaceSurfaceType.floor,
    this.useDimensions = true,
    this.unit = AreaUnit.feet,
    this.length = 12.0,
    this.width = 10.0,
    this.directArea = 120.0,
    this.deduction = 0.0,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String roomType;
  final SpaceSurfaceType spaceType;
  final bool useDimensions;
  final AreaUnit unit;
  final double length;
  final double width;
  final double directArea;
  final double deduction;
  final bool isDefault;

  double get grossRawArea =>
      useDimensions ? math.max(0.0, length * width) : math.max(0.0, directArea);

  double get netRawArea =>
      math.max(0.0, grossRawArea - math.max(0.0, deduction));

  double get netAreaSqFt => unit == AreaUnit.feet
      ? netRawArea
      : netRawArea * AppConstants.sqMetersToSqFeet;

  double get netAreaSqM => netAreaSqFt / AppConstants.sqMetersToSqFeet;

  CalculatorRoom copyWith({
    String? id,
    String? name,
    String? roomType,
    SpaceSurfaceType? spaceType,
    bool? useDimensions,
    AreaUnit? unit,
    double? length,
    double? width,
    double? directArea,
    double? deduction,
    bool? isDefault,
  }) {
    return CalculatorRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      roomType: roomType ?? this.roomType,
      spaceType: spaceType ?? this.spaceType,
      useDimensions: useDimensions ?? this.useDimensions,
      unit: unit ?? this.unit,
      length: length ?? this.length,
      width: width ?? this.width,
      directArea: directArea ?? this.directArea,
      deduction: deduction ?? this.deduction,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  /// Switches cleanly between L × W and direct area while preserving net totals.
  CalculatorRoom withMode(bool nextUseDimensions) {
    if (nextUseDimensions == useDimensions) return this;
    if (!nextUseDimensions) {
      final roundedGross = double.parse((length * width).toStringAsFixed(2));
      return copyWith(useDimensions: false, directArea: roundedGross);
    }
    return copyWith(useDimensions: true);
  }

  /// Converts room dimensions and deductions cleanly when toggling ft ↔ m.
  CalculatorRoom withUnit(AreaUnit nextUnit) {
    if (nextUnit == unit) return this;
    const ftToMeters = 0.3048;
    final toMetric = nextUnit == AreaUnit.meters;
    final lenFactor = toMetric ? ftToMeters : (1.0 / ftToMeters);
    final areaFactor = toMetric
        ? (1.0 / AppConstants.sqMetersToSqFeet)
        : AppConstants.sqMetersToSqFeet;

    double round2(double value) => double.parse(value.toStringAsFixed(2));

    return copyWith(
      unit: nextUnit,
      length: round2(length * lenFactor),
      width: round2(width * lenFactor),
      directArea: round2(directArea * areaFactor),
      deduction: round2(deduction * areaFactor),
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
    required this.areaWithWastageSqFt,
    required this.boxesNeeded,
    required this.totalTilesNeeded,
    required this.actualCoveredSqFt,
    required this.estimatedPrice,
  });

  final double netAreaSqFt;
  final double areaWithWastageSqFt;
  final int boxesNeeded;
  final int totalTilesNeeded;
  final double actualCoveredSqFt;
  final double? estimatedPrice;

  double get netAreaSqM => netAreaSqFt / AppConstants.sqMetersToSqFeet;
  double get areaWithWastageSqM =>
      areaWithWastageSqFt / AppConstants.sqMetersToSqFeet;

  static const empty = TileCalculationResult(
    netAreaSqFt: 0,
    areaWithWastageSqFt: 0,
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
    required double wastagePercent,
    double? pricePerSqFt,
  }) {
    if (netAreaSqFt <= 0 || coverageSqFtPerBox <= 0 || tilesPerBox <= 0) {
      return TileCalculationResult.empty;
    }

    final safeWastage = math.max(0.0, wastagePercent);
    final areaWithWastage = netAreaSqFt * (1.0 + safeWastage / 100.0);
    final boxesNeeded = (areaWithWastage / coverageSqFtPerBox).ceil();
    final totalTiles = boxesNeeded * tilesPerBox;
    final actualCoveredSqFt = boxesNeeded * coverageSqFtPerBox;
    final estimatedPrice =
        pricePerSqFt != null ? actualCoveredSqFt * pricePerSqFt : null;

    return TileCalculationResult(
      netAreaSqFt: netAreaSqFt,
      areaWithWastageSqFt: areaWithWastage,
      boxesNeeded: boxesNeeded,
      totalTilesNeeded: totalTiles,
      actualCoveredSqFt: actualCoveredSqFt,
      estimatedPrice: estimatedPrice,
    );
  }

  static TileCalculationResult calculate({
    required double rawArea,
    required AreaUnit unit,
    required double coverageSqFtPerBox,
    required int tilesPerBox,
    required double wastagePercent,
    double? pricePerSqFt,
  }) {
    if (rawArea <= 0 || coverageSqFtPerBox <= 0 || tilesPerBox <= 0) {
      return TileCalculationResult.empty;
    }

    final netAreaSqFt = unit == AreaUnit.feet
        ? rawArea
        : rawArea * AppConstants.sqMetersToSqFeet;

    return calculateForSqFtArea(
      netAreaSqFt: netAreaSqFt,
      coverageSqFtPerBox: coverageSqFtPerBox,
      tilesPerBox: tilesPerBox,
      wastagePercent: wastagePercent,
      pricePerSqFt: pricePerSqFt,
    );
  }

  static TileCalculationResult calculateForTile({
    required double rawArea,
    required AreaUnit unit,
    required TileProduct tile,
    required double wastagePercent,
    required bool isDealer,
  }) {
    return calculate(
      rawArea: rawArea,
      unit: unit,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      wastagePercent: wastagePercent,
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
