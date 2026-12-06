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
    this.useDimensions = true,
    this.unit = AreaUnit.feet,
    this.length = 12.0,
    this.width = 10.0,
    this.directArea = 120.0,
    this.wastagePercent = 10.0,
  });

  final TileProduct? selectedTile;
  final int presetIndex;
  final bool useDimensions;
  final AreaUnit unit;
  final double length;
  final double width;
  final double directArea;
  final double wastagePercent;

  double get effectiveRawArea =>
      useDimensions ? (length * width) : directArea;

  TilePresetSize get activePreset =>
      TilePresetSize.defaults[presetIndex.clamp(
        0,
        TilePresetSize.defaults.length - 1,
      )];

  CalculatorState copyWith({
    TileProduct? selectedTile,
    bool clearSelectedTile = false,
    int? presetIndex,
    bool? useDimensions,
    AreaUnit? unit,
    double? length,
    double? width,
    double? directArea,
    double? wastagePercent,
  }) {
    return CalculatorState(
      selectedTile:
          clearSelectedTile ? null : (selectedTile ?? this.selectedTile),
      presetIndex: presetIndex ?? this.presetIndex,
      useDimensions: useDimensions ?? this.useDimensions,
      unit: unit ?? this.unit,
      length: length ?? this.length,
      width: width ?? this.width,
      directArea: directArea ?? this.directArea,
      wastagePercent: wastagePercent ?? this.wastagePercent,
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

  void setUseDimensions(bool useDimensions) {
    state = state.copyWith(useDimensions: useDimensions);
  }

  void setUnit(AreaUnit unit) {
    state = state.copyWith(unit: unit);
  }

  void setLength(double value) {
    state = state.copyWith(length: value);
  }

  void setWidth(double value) {
    state = state.copyWith(width: value);
  }

  void setDirectArea(double value) {
    state = state.copyWith(directArea: value);
  }

  void setWastage(double percent) {
    state = state.copyWith(wastagePercent: percent);
  }

  void applyRoomPreset({required double lengthFt, required double widthFt}) {
    state = state.copyWith(
      useDimensions: true,
      unit: AreaUnit.feet,
      length: lengthFt,
      width: widthFt,
    );
  }
}

final calculatorResultProvider = Provider<TileCalculationResult>((ref) {
  final calc = ref.watch(calculatorControllerProvider);
  final user = ref.watch(authControllerProvider);
  final isDealer = user?.isDealer ?? false;

  final tile = calc.selectedTile;
  if (tile != null) {
    return TileCalculatorService.calculateForTile(
      rawArea: calc.effectiveRawArea,
      unit: calc.unit,
      tile: tile,
      wastagePercent: calc.wastagePercent,
      isDealer: isDealer,
    );
  }

  final preset = calc.activePreset;
  return TileCalculatorService.calculate(
    rawArea: calc.effectiveRawArea,
    unit: calc.unit,
    coverageSqFtPerBox: preset.coverageSqFtPerBox,
    tilesPerBox: preset.tilesPerBox,
    wastagePercent: calc.wastagePercent,
  );
});
