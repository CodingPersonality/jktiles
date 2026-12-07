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
    this.unit = AreaUnit.feet,
    this.wastagePercent = 10.0,
    this.rooms = const [
      CalculatorRoom(
        id: 'room-1',
        name: 'Living Room',
        surfaceType: RoomSurfaceType.floor,
        length: 12.0,
        width: 10.0,
        directArea: 120.0,
        deductSqFt: 0.0,
      ),
    ],
    this.nextRoomSeq = 2,
  });

  final TileProduct? selectedTile;
  final int presetIndex;
  final AreaUnit unit;
  final double wastagePercent;
  final List<CalculatorRoom> rooms;
  final int nextRoomSeq;

  CalculatorRoom get primaryRoom => rooms.isNotEmpty
      ? rooms.first
      : const CalculatorRoom(id: 'room-1', name: 'Living Room');

  bool get useDimensions => primaryRoom.useDimensions;
  double get length => primaryRoom.length;
  double get width => primaryRoom.width;
  double get directArea => primaryRoom.directArea;

  double get effectiveRawArea => rooms.fold<double>(
        0.0,
        (sum, room) => sum + room.effectiveRawArea(),
      );

  TilePresetSize get activePreset =>
      TilePresetSize.defaults[presetIndex.clamp(
        0,
        TilePresetSize.defaults.length - 1,
      )];

  CalculatorState copyWith({
    TileProduct? selectedTile,
    bool clearSelectedTile = false,
    int? presetIndex,
    AreaUnit? unit,
    double? wastagePercent,
    List<CalculatorRoom>? rooms,
    int? nextRoomSeq,
  }) {
    return CalculatorState(
      selectedTile:
          clearSelectedTile ? null : (selectedTile ?? this.selectedTile),
      presetIndex: presetIndex ?? this.presetIndex,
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

  void setUnit(AreaUnit unit) {
    state = state.copyWith(unit: unit);
  }

  void setWastage(double percent) {
    state = state.copyWith(wastagePercent: percent);
  }

  void addRoom() {
    final seq = state.nextRoomSeq;
    final newRoom = CalculatorRoom(
      id: 'room-$seq',
      name: 'Space $seq',
      surfaceType: RoomSurfaceType.floor,
      useDimensions: true,
      length: 10.0,
      width: 10.0,
      directArea: 100.0,
      deductSqFt: 0.0,
    );
    state = state.copyWith(
      rooms: [...state.rooms, newRoom],
      nextRoomSeq: seq + 1,
    );
  }

  void removeRoom(String roomId) {
    if (state.rooms.length <= 1) return;
    state = state.copyWith(
      rooms: state.rooms.where((r) => r.id != roomId).toList(),
    );
  }

  void updateRoom(
    String roomId, {
    String? name,
    RoomSurfaceType? surfaceType,
    bool? useDimensions,
    double? length,
    double? width,
    double? directArea,
    double? deductSqFt,
  }) {
    state = state.copyWith(
      rooms: [
        for (final room in state.rooms)
          if (room.id == roomId)
            room.copyWith(
              name: name,
              surfaceType: surfaceType,
              useDimensions: useDimensions,
              length: length,
              width: width,
              directArea: directArea,
              deductSqFt: deductSqFt,
            )
          else
            room,
      ],
    );
  }

  void cycleRoomSurfaceType(String roomId) {
    for (final room in state.rooms) {
      if (room.id == roomId) {
        updateRoom(roomId, surfaceType: room.surfaceType.next);
        break;
      }
    }
  }

  // Backward-compatible helpers updating the first room cleanly
  void setUseDimensions(bool useDimensions) {
    updateRoom(state.primaryRoom.id, useDimensions: useDimensions);
  }

  void setLength(double value) {
    updateRoom(state.primaryRoom.id, length: value);
  }

  void setWidth(double value) {
    updateRoom(state.primaryRoom.id, width: value);
  }

  void setDirectArea(double value) {
    updateRoom(state.primaryRoom.id, directArea: value);
  }

  void applyRoomPreset({
    required double lengthFt,
    required double widthFt,
    String? targetRoomId,
  }) {
    final id = targetRoomId ?? state.primaryRoom.id;
    state = state.copyWith(unit: AreaUnit.feet);
    updateRoom(
      id,
      useDimensions: true,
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
    return TileCalculatorService.calculateMultiRoom(
      rooms: calc.rooms,
      unit: calc.unit,
      coverageSqFtPerBox: tile.coverageSqFtPerBox,
      tilesPerBox: tile.tilesPerBox,
      wastagePercent: calc.wastagePercent,
      pricePerSqFt: tile.priceForRole(isDealer: isDealer),
    );
  }

  final preset = calc.activePreset;
  return TileCalculatorService.calculateMultiRoom(
    rooms: calc.rooms,
    unit: calc.unit,
    coverageSqFtPerBox: preset.coverageSqFtPerBox,
    tilesPerBox: preset.tilesPerBox,
    wastagePercent: calc.wastagePercent,
  );
});
