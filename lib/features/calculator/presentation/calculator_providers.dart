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
    this.wastagePercent = 10.0,
    this.rooms = const [
      CalculatorRoom(
        id: 'room-1',
        name: 'Random Room',
        roomType: 'None',
        spaceType: SpaceSurfaceType.floor,
        useDimensions: true,
        unit: AreaUnit.feet,
        length: 12.0,
        width: 10.0,
        directArea: 120.0,
        deduction: 0.0,
        isDefault: true,
      ),
    ],
    this.nextRoomSeq = 2,
  });

  final TileProduct? selectedTile;
  final int presetIndex;
  final bool useDimensions;
  final AreaUnit unit;
  final double wastagePercent;
  final List<CalculatorRoom> rooms;
  final int nextRoomSeq;

  double get totalNetAreaSqFt =>
      rooms.fold<double>(0.0, (sum, room) => sum + room.netAreaSqFt);

  double get totalNetAreaSqM =>
      rooms.fold<double>(0.0, (sum, room) => sum + room.netAreaSqM);

  double get length => rooms.isNotEmpty ? rooms.first.length : 0.0;
  double get width => rooms.isNotEmpty ? rooms.first.width : 0.0;
  double get directArea => rooms.isNotEmpty ? rooms.first.directArea : 0.0;

  double get effectiveRawArea =>
      rooms.fold<double>(0.0, (sum, room) => sum + room.netRawArea);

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
    double? wastagePercent,
    List<CalculatorRoom>? rooms,
    int? nextRoomSeq,
  }) {
    return CalculatorState(
      selectedTile:
          clearSelectedTile ? null : (selectedTile ?? this.selectedTile),
      presetIndex: presetIndex ?? this.presetIndex,
      useDimensions: useDimensions ?? this.useDimensions,
      unit: unit ?? this.unit,
      wastagePercent: wastagePercent ?? this.wastagePercent,
      rooms: rooms ?? this.rooms,
      nextRoomSeq: nextRoomSeq ?? this.nextRoomSeq,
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
    if (state.useDimensions == useDimensions) return;
    final updatedRooms = [
      for (final room in state.rooms) room.withMode(useDimensions),
    ];
    state = state.copyWith(
      useDimensions: useDimensions,
      rooms: updatedRooms,
    );
  }

  void setUnit(AreaUnit unit) {
    if (state.unit == unit) return;
    final updatedRooms = [
      for (final room in state.rooms) room.withUnit(unit),
    ];
    state = state.copyWith(
      unit: unit,
      rooms: updatedRooms,
    );
  }

  void setLength(double value) {
    if (state.rooms.isEmpty) return;
    updateRoomValues(state.rooms.first.id, length: value);
  }

  void setWidth(double value) {
    if (state.rooms.isEmpty) return;
    updateRoomValues(state.rooms.first.id, width: value);
  }

  void setDirectArea(double value) {
    if (state.rooms.isEmpty) return;
    updateRoomValues(state.rooms.first.id, directArea: value);
  }

  void setWastage(double percent) {
    state = state.copyWith(wastagePercent: percent);
  }

  void applyRoomPreset({
    required double lengthFt,
    required double widthFt,
    String? name,
  }) {
    final targetId =
        state.rooms.isNotEmpty ? state.rooms.first.id : 'room-1';
    final updatedRooms = [
      for (final room in state.rooms)
        if (room.id == targetId)
          room.copyWith(
            name: name ?? room.name,
            useDimensions: true,
            unit: AreaUnit.feet,
            length: lengthFt,
            width: widthFt,
            directArea: lengthFt * widthFt,
            deduction: 0.0,
          )
        else
          room.withUnit(AreaUnit.feet).withMode(true),
    ];
    state = state.copyWith(
      useDimensions: true,
      unit: AreaUnit.feet,
      rooms: updatedRooms,
    );
  }

  void addRoom({
    required String name,
    required String roomType,
    required SpaceSurfaceType spaceType,
    required bool useDimensions,
    required AreaUnit unit,
    required double length,
    required double width,
    required double directArea,
    required double deduction,
  }) {
    final seq = state.nextRoomSeq;
    final hasDefaultRoom = state.rooms.any((r) => r.isDefault);
    final nextRoom = CalculatorRoom(
      id: 'room-$seq',
      name: name.trim().isEmpty ? 'Room $seq' : name.trim(),
      roomType: roomType,
      spaceType: spaceType,
      useDimensions: useDimensions,
      unit: unit,
      length: length,
      width: width,
      directArea: directArea,
      deduction: deduction,
      isDefault: false,
    );

    // Replace the default Random Room container once the user adds their first specific room;
    // append subsequent added rooms normally for multi-room calculations.
    final nextRooms = hasDefaultRoom
        ? [
            ...state.rooms.where((r) => !r.isDefault),
            nextRoom,
          ]
        : [...state.rooms, nextRoom];

    state = state.copyWith(
      rooms: nextRooms,
      nextRoomSeq: seq + 1,
    );
  }

  void removeRoom(String roomId) {
    if (state.rooms.length <= 1) return;
    state = state.copyWith(
      rooms: state.rooms.where((r) => r.id != roomId).toList(),
    );
  }

  void updateRoomValues(
    String roomId, {
    String? name,
    SpaceSurfaceType? spaceType,
    double? length,
    double? width,
    double? directArea,
    double? deduction,
  }) {
    final updatedRooms = [
      for (final room in state.rooms)
        if (room.id == roomId)
          room.copyWith(
            name: name,
            spaceType: spaceType,
            length: length,
            width: width,
            directArea: directArea,
            deduction: deduction,
          )
        else
          room,
    ];
    state = state.copyWith(rooms: updatedRooms);
  }
}

final calculatorResultProvider = Provider<TileCalculationResult>((ref) {
  final calc = ref.watch(calculatorControllerProvider);
  final user = ref.watch(authControllerProvider);
  final isDealer = user?.isDealer ?? false;
  final netAreaSqFt = calc.totalNetAreaSqFt;

  final tile = calc.selectedTile;
  if (tile != null) {
    return TileCalculatorService.calculateForSqFtArea(
      netAreaSqFt: netAreaSqFt,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      wastagePercent: calc.wastagePercent,
      pricePerSqFt: tile.priceForRole(isDealer: isDealer),
    );
  }

  final preset = calc.activePreset;
  return TileCalculatorService.calculateForSqFtArea(
    netAreaSqFt: netAreaSqFt,
    coverageSqFtPerBox: preset.coverageSqFtPerBox,
    tilesPerBox: preset.tilesPerBox,
    wastagePercent: calc.wastagePercent,
  );
});

final companionMaterialsProvider = Provider<CompanionMaterialsEstimate>((ref) {
  final result = ref.watch(calculatorResultProvider);
  return TileCalculatorService.estimateCompanionMaterials(
    result.actualCoveredSqFt,
  );
});
