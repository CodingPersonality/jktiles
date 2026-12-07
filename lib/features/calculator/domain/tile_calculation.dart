import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../catalog/domain/tile_product.dart';

/// Measurement unit used by the user when entering room dimensions.
enum AreaUnit {
  feet('Feet / sq.ft', 'ft', 'sq.ft'),
  meters('Meters / sq.m', 'm', 'sq.m');

  const AreaUnit(this.label, this.lengthSuffix, this.areaSuffix);
  final String label;
  final String lengthSuffix;
  final String areaSuffix;
}

/// Installation surface classification for a space in a multi-room project.
enum RoomSurfaceType {
  floor('Floor'),
  wallAndFloor('Wall + Floor'),
  wall('Wall');

  const RoomSurfaceType(this.label);
  final String label;

  RoomSurfaceType get next => switch (this) {
        RoomSurfaceType.floor => RoomSurfaceType.wallAndFloor,
        RoomSurfaceType.wallAndFloor => RoomSurfaceType.wall,
        RoomSurfaceType.wall => RoomSurfaceType.floor,
      };
}

/// Represents a single room or project space with optional area deductions
/// (doors, windows, cabinets, pillars).
@immutable
class CalculatorRoom {
  const CalculatorRoom({
    required this.id,
    required this.name,
    this.surfaceType = RoomSurfaceType.floor,
    this.useDimensions = true,
    this.length = 12.0,
    this.width = 10.0,
    this.directArea = 120.0,
    this.deductSqFt = 0.0,
  });

  final String id;
  final String name;
  final RoomSurfaceType surfaceType;
  final bool useDimensions;
  final double length;
  final double width;
  final double directArea;
  final double deductSqFt;

  double effectiveRawArea() {
    final safeLen = length.isFinite && length > 0 ? length : 0.0;
    final safeWid = width.isFinite && width > 0 ? width : 0.0;
    final safeDirect = directArea.isFinite && directArea > 0 ? directArea : 0.0;
    return useDimensions ? (safeLen * safeWid) : safeDirect;
  }

  /// Gross room area converted to square feet.
  double grossAreaSqFt(AreaUnit unit) {
    final raw = effectiveRawArea();
    return unit == AreaUnit.feet ? raw : raw * AppConstants.sqMetersToSqFeet;
  }

  /// Net tileable area in square feet after subtracting clamped deductions.
  double netAreaSqFt(AreaUnit unit) {
    final gross = grossAreaSqFt(unit);
    final safeDeduct = deductSqFt.isFinite && deductSqFt > 0 ? deductSqFt : 0.0;
    return math.max(0.0, gross - safeDeduct);
  }

  CalculatorRoom copyWith({
    String? name,
    RoomSurfaceType? surfaceType,
    bool? useDimensions,
    double? length,
    double? width,
    double? directArea,
    double? deductSqFt,
  }) {
    return CalculatorRoom(
      id: id,
      name: name ?? this.name,
      surfaceType: surfaceType ?? this.surfaceType,
      useDimensions: useDimensions ?? this.useDimensions,
      length: length ?? this.length,
      width: width ?? this.width,
      directArea: directArea ?? this.directArea,
      deductSqFt: deductSqFt ?? this.deductSqFt,
    );
  }
}

/// Standard tile pack preset when calculating without picking a catalog item.
@immutable
class TilePresetSize {
  const TilePresetSize({
    required this.label,
    required this.shortLabel,
    required this.widthMm,
    required this.heightMm,
    required this.tilesPerBox,
    required this.coverageSqFtPerBox,
  });

  final String label;
  final String shortLabel;
  final int widthMm;
  final int heightMm;
  final int tilesPerBox;
  final double coverageSqFtPerBox;

  static const List<TilePresetSize> defaults = [
    TilePresetSize(
      label: '600 × 1200 mm (2 pcs/box)',
      shortLabel: '600 × 1200',
      widthMm: 600,
      heightMm: 1200,
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '600 × 600 mm (4 pcs/box)',
      shortLabel: '600 × 600',
      widthMm: 600,
      heightMm: 600,
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '800 × 1600 mm (2 pcs/box)',
      shortLabel: '800 × 1600',
      widthMm: 800,
      heightMm: 1600,
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
    ),
    TilePresetSize(
      label: '300 × 600 mm (6 pcs/box)',
      shortLabel: '300 × 600',
      widthMm: 300,
      heightMm: 600,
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
    this.adhesiveBags = 0,
    this.groutKg = 0,
    this.spacerPacks = 0,
  });

  final double netAreaSqFt;
  final double areaWithWastageSqFt;
  final int boxesNeeded;
  final int totalTilesNeeded;
  final double actualCoveredSqFt;
  final double? estimatedPrice;
  final int adhesiveBags;
  final int groutKg;
  final int spacerPacks;

  static const empty = TileCalculationResult(
    netAreaSqFt: 0,
    areaWithWastageSqFt: 0,
    boxesNeeded: 0,
    totalTilesNeeded: 0,
    actualCoveredSqFt: 0,
    estimatedPrice: null,
  );
}

/// Pure Dart calculation engine for estimating tile boxes, cost, and setting materials.
class TileCalculatorService {
  const TileCalculatorService._();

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

    final safeWastage = math.max(0.0, wastagePercent);
    final netAreaSqFt = unit == AreaUnit.feet
        ? rawArea
        : rawArea * AppConstants.sqMetersToSqFeet;

    final areaWithWastage = netAreaSqFt * (1.0 + safeWastage / 100.0);
    final boxesNeeded = (areaWithWastage / coverageSqFtPerBox).ceil();
    final totalTiles = boxesNeeded * tilesPerBox;
    final actualCoveredSqFt = boxesNeeded * coverageSqFtPerBox;
    final estimatedPrice =
        pricePerSqFt != null ? actualCoveredSqFt * pricePerSqFt : null;

    final adhesiveBags = boxesNeeded > 0 ? math.max(1, (actualCoveredSqFt / 45).ceil()) : 0;
    final groutKg = boxesNeeded > 0 ? math.max(1, (actualCoveredSqFt / 55).ceil()) : 0;
    final spacerPacks = boxesNeeded > 0 ? math.max(1, (actualCoveredSqFt / 90).ceil()) : 0;

    return TileCalculationResult(
      netAreaSqFt: netAreaSqFt,
      areaWithWastageSqFt: areaWithWastage,
      boxesNeeded: boxesNeeded,
      totalTilesNeeded: totalTiles,
      actualCoveredSqFt: actualCoveredSqFt,
      estimatedPrice: estimatedPrice,
      adhesiveBags: adhesiveBags,
      groutKg: groutKg,
      spacerPacks: spacerPacks,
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

  /// Calculates combined tile requirement across multiple rooms & deductions.
  static TileCalculationResult calculateMultiRoom({
    required List<CalculatorRoom> rooms,
    required AreaUnit unit,
    required double coverageSqFtPerBox,
    required int tilesPerBox,
    required double wastagePercent,
    double? pricePerSqFt,
  }) {
    final totalNetSqFt = rooms.fold<double>(
      0.0,
      (sum, room) => sum + room.netAreaSqFt(unit),
    );
    return calculate(
      rawArea: totalNetSqFt,
      unit: AreaUnit.feet,
      coverageSqFtPerBox: coverageSqFtPerBox,
      tilesPerBox: tilesPerBox,
      wastagePercent: wastagePercent,
      pricePerSqFt: pricePerSqFt,
    );
  }
}
