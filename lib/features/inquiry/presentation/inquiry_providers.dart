import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../data/firestore_inquiry_repository.dart';
import '../data/inquiry_repository.dart';
import '../domain/inquiry_item.dart';

final inquiryRepositoryProvider = Provider<InquiryRepository>((ref) {
  if (Firebase.apps.isNotEmpty) {
    return FirestoreInquiryRepository();
  }
  return LocalInquiryRepository();
});

final inquiryItemsProvider =
    NotifierProvider<InquiryItemsNotifier, List<InquiryItem>>(
  InquiryItemsNotifier.new,
);

class InquiryItemsNotifier extends Notifier<List<InquiryItem>> {
  @override
  List<InquiryItem> build() => const [];

  void addTile(TileProduct tile, {int boxes = 1}) {
    final safeBoxes = boxes < 1 ? 1 : boxes;
    final index = state.indexWhere((item) => item.tile.id == tile.id);
    if (index == -1) {
      state = [...state, InquiryItem(tile: tile, boxes: safeBoxes)];
    } else {
      final updated = [...state];
      updated[index] = updated[index].copyWith(
        boxes: updated[index].boxes + safeBoxes,
      );
      state = updated;
    }
  }

  void updateBoxes(String tileId, int boxes) {
    if (boxes <= 0) {
      removeTile(tileId);
      return;
    }
    state = [
      for (final item in state)
        if (item.tile.id == tileId) item.copyWith(boxes: boxes) else item,
    ];
  }

  void removeTile(String tileId) {
    state = state.where((item) => item.tile.id != tileId).toList();
  }

  void clear() => state = const [];
}

final inquiryHistoryProvider =
    NotifierProvider<InquiryHistoryNotifier, List<InquirySubmission>>(
  InquiryHistoryNotifier.new,
);

class InquiryHistoryNotifier extends Notifier<List<InquirySubmission>> {
  @override
  List<InquirySubmission> build() {
    ref.watch(authControllerProvider);
    if (Firebase.apps.isNotEmpty) {
      unawaited(refresh());
    }
    return const [];
  }

  Future<void> refresh() async {
    state = await ref.read(inquiryRepositoryProvider).fetchHistory();
  }

  Future<InquirySubmission> submit({
    required String contactName,
    required String phone,
    required String notes,
  }) async {
    final items = ref.read(inquiryItemsProvider);
    final user = ref.read(authControllerProvider);
    final draft = InquirySubmission(
      id: 'INQ-${DateTime.now().millisecondsSinceEpoch}',
      contactName: contactName.trim(),
      phone: phone.trim(),
      role: user?.role ?? UserRole.customer,
      items: List.unmodifiable(items),
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    final saved = await ref.read(inquiryRepositoryProvider).submitInquiry(draft);
    // Refresh user state if anonymous sign-in happened during submission.
    if (user == null && Firebase.apps.isNotEmpty) {
      ref.invalidate(authControllerProvider);
    }
    state = [saved, ...state];
    ref.read(inquiryItemsProvider.notifier).clear();
    return saved;
  }
}

final inquiryTotalBoxesProvider = Provider<int>((ref) {
  final items = ref.watch(inquiryItemsProvider);
  return items.fold(0, (sum, item) => sum + item.boxes);
});

final inquiryEstimatedTotalProvider = Provider<double>((ref) {
  final items = ref.watch(inquiryItemsProvider);
  final isDealer = ref.watch(authControllerProvider)?.isDealer ?? false;
  return items.fold(
    0.0,
    (sum, item) => sum + item.estimatedCost(isDealer: isDealer),
  );
});
