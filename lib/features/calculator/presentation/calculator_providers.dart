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
    this.rooms = const [
      CalculatorRoom(
        id: 'room-1',
        name: 'Random Room',
        roomType: 'None',
        spaceType: SpaceSurfaceType.floor,
        areaSqFt: 120.0,
        isDefault: true,
      ),
    ],
    this.nextRoomSeq = 2,
  });

  final TileProduct? selectedTile;
  final int presetIndex;
  final List<CalculatorRoom> rooms;
  final int nextRoomSeq;

  double get totalNetAreaSqFt =>
      rooms.fold<double>(0.0, (sum, room) => sum + room.netAreaSqFt);

  TilePresetSize get activePreset =>
      TilePresetSize.defaults[presetIndex.clamp(
        0,
        TilePresetSize.defaults.length - 1,
      )];

  CalculatorState copyWith({
    TileProduct? selectedTile,
    bool clearSelectedTile = false,
    int? presetIndex,
    List<CalculatorRoom>? rooms,
    int? nextRoomSeq,
  }) {
    return CalculatorState(
      selectedTile:
          clearSelectedTile ? null : (selectedTile ?? this.selectedTile),
      presetIndex: presetIndex ?? this.presetIndex,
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

  void setDirectArea(double value) {
    if (state.rooms.isEmpty) return;
    updateRoomValues(state.rooms.first.id, areaSqFt: value);
  }

  void addRoom({
    required String name,
    required String roomType,
    required SpaceSurfaceType spaceType,
    required double areaSqFt,
  }) {
    final seq = state.nextRoomSeq;
    final hasDefaultRoom = state.rooms.any((r) => r.isDefault);
    final nextRoom = CalculatorRoom(
      id: 'room-$seq',
      name: name.trim().isEmpty ? 'Room $seq' : name.trim(),
      roomType: roomType,
      spaceType: spaceType,
      areaSqFt: areaSqFt,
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
    double? areaSqFt,
  }) {
    final updatedRooms = [
      for (final room in state.rooms)
        if (room.id == roomId)
          room.copyWith(
            name: name,
            spaceType: spaceType,
            areaSqFt: areaSqFt,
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
      pricePerSqFt: tile.priceForRole(isDealer: isDealer),
    );
  }

  final preset = calc.activePreset;
  return TileCalculatorService.calculateForSqFtArea(
    netAreaSqFt: netAreaSqFt,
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
