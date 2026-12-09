import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../domain/tile_calculation.dart';

@immutable
class CalculatorState {
  const CalculatorState({
    this.selectedTile,
    this.presetIndex = 0,
    this.areaSqFt = 120.0,
  });

  final TileProduct? selectedTile;
  final int presetIndex;
  final double areaSqFt;

  TilePresetSize get activePreset =>
      TilePresetSize.defaults[presetIndex.clamp(
        0,
        TilePresetSize.defaults.length - 1,
      )];

  CalculatorState copyWith({
    TileProduct? selectedTile,
    bool clearSelectedTile = false,
    int? presetIndex,
    double? areaSqFt,
  }) {
    return CalculatorState(
      selectedTile:
          clearSelectedTile ? null : (selectedTile ?? this.selectedTile),
      presetIndex: presetIndex ?? this.presetIndex,
      areaSqFt: areaSqFt ?? this.areaSqFt,
    );
  }
}

final calculatorControllerProvider =
    NotifierProvider<CalculatorController, CalculatorState>(
  CalculatorController.new,
);

class CalculatorController extends Notifier<CalculatorState> {
  @override
  CalculatorState build() => const CalculatorState();

  void selectTile(TileProduct? tile) {
    state = tile == null
        ? state.copyWith(clearSelectedTile: true)
        : state.copyWith(selectedTile: tile);
  }

  void setPresetIndex(int index) {
    state = state.copyWith(presetIndex: index, clearSelectedTile: true);
  }

  void setDirectArea(double value) {
    final normalized = (value.isNaN || value < 0) ? 0.0 : value;
    state = state.copyWith(areaSqFt: math.max(0.0, normalized));
  }
}

final calculatorResultProvider = Provider<TileCalculationResult>((ref) {
  final calc = ref.watch(calculatorControllerProvider);
  final user = ref.watch(authControllerProvider);
  final isDealer = user?.isDealer ?? false;
  final area = calc.areaSqFt;

  final tile = calc.selectedTile;
  if (tile != null) {
    return TileCalculatorService.calculateForSqFtArea(
      netAreaSqFt: area,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      pricePerSqFt: tile.priceForRole(isDealer: isDealer),
    );
  }

  final preset = calc.activePreset;
  return TileCalculatorService.calculateForSqFtArea(
    netAreaSqFt: area,
    coverageSqFtPerBox: preset.coverageSqFtPerBox,
    tilesPerBox: preset.tilesPerBox,
  );
});

final companionMaterialsProvider = Provider<CompanionMaterialsEstimate>((ref) {
  final result = ref.watch(calculatorResultProvider);
  return TileCalculatorService.estimateCompanionMaterials(
    result.actualCoveredSqFt,
  );
});
