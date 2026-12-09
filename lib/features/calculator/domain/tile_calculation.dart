import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../catalog/domain/tile_product.dart';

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
    double? customRatePerSqFt,
  }) {
    final effectiveRate = customRatePerSqFt ?? tile.ratePerSqFt;
    return calculateForSqFtArea(
      netAreaSqFt: areaSqFt,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      pricePerSqFt: effectiveRate,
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
