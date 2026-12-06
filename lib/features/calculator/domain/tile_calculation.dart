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
      label: '600x1200 mm (2 pcs/box)',
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '600x600 mm (4 pcs/box)',
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
    ),
    TilePresetSize(
      label: '800x1600 mm (2 pcs/box)',
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
    ),
    TilePresetSize(
      label: '300x600 mm (6 pcs/box)',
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

  static const empty = TileCalculationResult(
    netAreaSqFt: 0,
    areaWithWastageSqFt: 0,
    boxesNeeded: 0,
    totalTilesNeeded: 0,
    actualCoveredSqFt: 0,
    estimatedPrice: null,
  );
}

/// Pure Dart calculation engine for estimating tile boxes and cost.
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

    return TileCalculationResult(
      netAreaSqFt: netAreaSqFt,
      areaWithWastageSqFt: areaWithWastage,
      boxesNeeded: boxesNeeded,
      totalTilesNeeded: totalTiles,
      actualCoveredSqFt: actualCoveredSqFt,
      estimatedPrice: estimatedPrice,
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
}
