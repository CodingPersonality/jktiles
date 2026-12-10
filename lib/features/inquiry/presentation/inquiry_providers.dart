import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../catalog/domain/tile_product.dart';
import '../../salesmen/domain/salesman_models.dart';
import '../../salesmen/presentation/salesmen_providers.dart';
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

  void addTile(TileProduct tile, {int boxes = 1, double? customRatePerSqFt}) {
    final safeBoxes = boxes < 1 ? 1 : boxes;
    final sanitizedRate = customRatePerSqFt != null && customRatePerSqFt >= 0
        ? customRatePerSqFt
        : null;
    final index = state.indexWhere((item) => item.tile.id == tile.id);
    if (index == -1) {
      state = [
        ...state,
        InquiryItem(
          tile: tile,
          boxes: safeBoxes,
          customRatePerSqFt: sanitizedRate,
        ),
      ];
    } else {
      final updated = [...state];
      updated[index] = updated[index].copyWith(
        boxes: updated[index].boxes + safeBoxes,
        customRatePerSqFt: sanitizedRate ?? updated[index].customRatePerSqFt,
      );
      state = updated;
    }
  }

  void updateRate(String tileId, double ratePerSqFt) {
    final safeRate = ratePerSqFt < 0 || ratePerSqFt.isNaN ? 0.0 : ratePerSqFt;
    state = [
      for (final item in state)
        if (item.tile.id == tileId)
          item.copyWith(customRatePerSqFt: safeRate)
        else
          item,
    ];
  }

  void updateBoxes(String tileId, int boxes) {
    if (boxes <= 0) {
      removeTile(tileId);
      return;
    }
    state = [
      for (final item in state)
        if (item.tile.id == tileId)
          item.copyWith(boxes: boxes, clearCustomSqFt: true)
        else
          item,
    ];
  }

  /// Updates an item's total square footage directly and syncs its required
  /// box count upwards (ceiling) so custom sq.ft overrides persist cleanly.
  void updateSqFt(
    String tileId,
    double sqFt, {
    double? ratePerSqFt,
  }) {
    if (!sqFt.isFinite || sqFt <= 0) {
      removeTile(tileId);
      return;
    }
    state = [
      for (final item in state)
        if (item.tile.id == tileId)
          item.copyWith(
            boxes: item.tile.coverageSqFtPerBox > 0
                ? (sqFt / item.tile.coverageSqFtPerBox)
                    .ceil()
                    .clamp(1, 100000)
                : item.boxes,
            customSqFt: sqFt,
            customRatePerSqFt: ratePerSqFt,
          )
        else
          item,
    ];
  }

  void removeTile(String tileId) {
    state = state.where((item) => item.tile.id != tileId).toList();
  }

  void replaceAll(List<InquiryItem> items) {
    state = List<InquiryItem>.unmodifiable(items);
  }

  void clear() => state = const [];
}

/// Editable customer contact details for the active quote (empty by default).
@immutable
class InquiryCustomerState {
  const InquiryCustomerState({
    this.name = '',
    this.phone = '',
    this.address = '',
  });

  final String name;
  final String phone;
  final String address;

  InquiryCustomerState copyWith({
    String? name,
    String? phone,
    String? address,
  }) {
    return InquiryCustomerState(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
    );
  }
}

final inquiryCustomerProvider =
    NotifierProvider<InquiryCustomerNotifier, InquiryCustomerState>(
  InquiryCustomerNotifier.new,
);

class InquiryCustomerNotifier extends Notifier<InquiryCustomerState> {
  @override
  InquiryCustomerState build() => const InquiryCustomerState();

  void setName(String name) => state = state.copyWith(name: name);

  void setPhone(String phone) => state = state.copyWith(phone: phone);

  void setAddress(String address) => state = state.copyWith(address: address);

  void setAll({
    required String name,
    required String phone,
    required String address,
  }) {
    state = InquiryCustomerState(name: name, phone: phone, address: address);
  }

  void clear() => state = const InquiryCustomerState();
}

/// Trade discount (%) and GST slab (%) state for Quote Pro Smart Estimate.
@immutable
class InquiryTaxDiscountState {
  const InquiryTaxDiscountState({
    this.discountPercent = 0,
    this.gstPercent = 0,
  });

  final int discountPercent;
  final int gstPercent;

  InquiryTaxDiscountState copyWith({
    int? discountPercent,
    int? gstPercent,
  }) {
    return InquiryTaxDiscountState(
      discountPercent: discountPercent ?? this.discountPercent,
      gstPercent: gstPercent ?? this.gstPercent,
    );
  }

  double discountAmount(double subtotal) => subtotal * (discountPercent / 100.0);

  double gstAmount(double subtotal) {
    final afterDiscount = (subtotal - discountAmount(subtotal)).clamp(
      0.0,
      double.infinity,
    );
    return afterDiscount * (gstPercent / 100.0);
  }

  double grandTotal(double subtotal) {
    final afterDiscount = (subtotal - discountAmount(subtotal)).clamp(
      0.0,
      double.infinity,
    );
    return afterDiscount + gstAmount(subtotal);
  }
}

final inquiryTaxDiscountProvider =
    NotifierProvider<InquiryTaxDiscountNotifier, InquiryTaxDiscountState>(
  InquiryTaxDiscountNotifier.new,
);

class InquiryTaxDiscountNotifier extends Notifier<InquiryTaxDiscountState> {
  @override
  InquiryTaxDiscountState build() => const InquiryTaxDiscountState();

  void setDiscount(int percent) {
    state = state.copyWith(discountPercent: percent);
  }

  void setGst(int percent) {
    state = state.copyWith(gstPercent: percent);
  }
}

/// Local draft quote stored in session memory for quick reload and sharing.
@immutable
class InquiryDraft {
  const InquiryDraft({
    required this.id,
    required this.quoteNumber,
    required this.contactName,
    required this.phone,
    required this.site,
    required this.notes,
    required this.role,
    required this.items,
    required this.discountPercent,
    required this.gstPercent,
    required this.createdAt,
  });

  final String id;
  final String quoteNumber;
  final String contactName;
  final String phone;
  final String site;
  final String notes;
  final UserRole role;
  final List<InquiryItem> items;
  final int discountPercent;
  final int gstPercent;
  final DateTime createdAt;

  int get totalBoxes => items.fold(0, (sum, item) => sum + item.boxes);

  double grandTotal() {
    final subtotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    return InquiryTaxDiscountState(
      discountPercent: discountPercent,
      gstPercent: gstPercent,
    ).grandTotal(subtotal);
  }
}

final inquiryDraftsProvider =
    NotifierProvider<InquiryDraftsNotifier, List<InquiryDraft>>(
  InquiryDraftsNotifier.new,
);

class InquiryDraftsNotifier extends Notifier<List<InquiryDraft>> {
  int _counter = 1;

  @override
  List<InquiryDraft> build() => const [];

  InquiryDraft saveDraft({
    required String contactName,
    required String phone,
    required String site,
    required String notes,
  }) {
    final items = ref.read(inquiryItemsProvider);
    final taxState = ref.read(inquiryTaxDiscountProvider);
    final user = ref.read(authControllerProvider);
    final now = DateTime.now();
    final seq = _counter.toString().padLeft(3, '0');
    _counter++;
    final draft = InquiryDraft(
      id: 'DRAFT-${now.millisecondsSinceEpoch}',
      quoteNumber: 'QT-${now.year}-D$seq',
      contactName: contactName.trim().isEmpty
          ? 'Draft Customer'
          : contactName.trim(),
      phone: phone.trim(),
      site: site.trim(),
      notes: notes.trim(),
      role: user?.role ?? UserRole.customer,
      items: List.unmodifiable(items),
      discountPercent: taxState.discountPercent,
      gstPercent: taxState.gstPercent,
      createdAt: now,
    );
    state = [draft, ...state];
    return draft;
  }

  void deleteDraft(String id) {
    state = state.where((d) => d.id != id).toList();
  }
}

final editingInquiryProvider =
    NotifierProvider<EditingInquiryNotifier, InquirySubmission?>(
  EditingInquiryNotifier.new,
);

/// Optional route remembered when navigating directly to Inquiry (for example
/// after clicking "Add Boxes to Inquiry" from a Tile Detail page) so one-step
/// back returns smoothly to that screen instead of leaving the app.
final inquiryReturnRouteProvider =
    NotifierProvider<InquiryReturnRouteNotifier, String?>(
  InquiryReturnRouteNotifier.new,
);

class InquiryReturnRouteNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setRoute(String route) => state = route;

  void clear() => state = null;
}

class EditingInquiryNotifier extends Notifier<InquirySubmission?> {
  @override
  InquirySubmission? build() => null;

  void setEditing(InquirySubmission? submission) => state = submission;

  void clear() => state = null;
}

final inquiryHistoryProvider =
    NotifierProvider<InquiryHistoryNotifier, List<InquirySubmission>>(
  InquiryHistoryNotifier.new,
);

final pendingQuoteSyncCountProvider = Provider<int>((ref) {
  final history = ref.watch(inquiryHistoryProvider);
  return history.where((e) => e.isPendingSync).length;
});

class InquiryHistoryNotifier extends Notifier<List<InquirySubmission>> {
  Timer? _syncTimer;
  bool _isSyncing = false;

  @override
  List<InquirySubmission> build() {
    ref.watch(authControllerProvider);
    ref.onDispose(() {
      _syncTimer?.cancel();
      _syncTimer = null;
    });
    if (Firebase.apps.isNotEmpty) {
      unawaited(refresh());
    }
    return const [];
  }

  void _updateSyncMonitor(List<InquirySubmission> entries) {
    final hasPending = entries.any((e) => e.isPendingSync);
    if (!hasPending) {
      _syncTimer?.cancel();
      _syncTimer = null;
      return;
    }
    if (!Firebase.apps.isNotEmpty || _syncTimer != null) return;
    _syncTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(syncPending()),
    );
  }

  Future<int> syncPending() async {
    if (_isSyncing) return 0;
    _isSyncing = true;
    try {
      final synced = await ref.read(inquiryRepositoryProvider).syncPendingQuotes();
      final next = await ref.read(inquiryRepositoryProvider).fetchHistory();
      state = next;
      _updateSyncMonitor(next);
      return synced;
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> refresh() async {
    await syncPending();
    if (!_isSyncing) {
      final next = await ref.read(inquiryRepositoryProvider).fetchHistory();
      state = next;
      _updateSyncMonitor(next);
    }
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
      userId: user?.id ?? '',
      userName: user?.name ?? '',
    );
    final saved = await ref.read(inquiryRepositoryProvider).submitInquiry(draft);
    // Refresh user state if auth state updated during submission.
    if (user == null && Firebase.apps.isNotEmpty) {
      ref.invalidate(authControllerProvider);
    }
    final next = [saved, ...state];
    state = next;
    _updateSyncMonitor(next);
    ref.read(inquiryItemsProvider.notifier).clear();
    ref.read(inquiryReturnRouteProvider.notifier).clear();
    return saved;
  }

  void startEditing(InquirySubmission submission) {
    ref.read(inquiryReturnRouteProvider.notifier).clear();
    ref.read(editingInquiryProvider.notifier).setEditing(submission);
    final extractedAddress = _extractAddressFromNotes(submission.notes);
    ref.read(inquiryCustomerProvider.notifier).setAll(
          name: submission.contactName,
          phone: submission.phone,
          address: extractedAddress,
        );
    ref.read(inquiryItemsProvider.notifier).replaceAll(submission.items);
  }

  void cancelEditing() {
    ref.read(editingInquiryProvider.notifier).clear();
    ref.read(inquiryItemsProvider.notifier).clear();
    ref.read(inquiryCustomerProvider.notifier).clear();
    ref.read(inquiryReturnRouteProvider.notifier).clear();
  }

  Future<InquirySubmission> saveEditedQuote({
    required InquirySubmission original,
    required String contactName,
    required String phone,
    required String notes,
  }) async {
    final items = ref.read(inquiryItemsProvider);
    final edited = InquirySubmission(
      id: original.id,
      contactName: contactName.trim(),
      phone: phone.trim(),
      role: original.role,
      items: List<InquiryItem>.unmodifiable(items),
      notes: notes.trim(),
      createdAt: original.createdAt,
      userId: original.userId,
      userName: original.userName,
      status: original.status,
      quoteNumber: original.quoteNumber,
      sequenceNumber: original.sequenceNumber,
      isPendingSync: original.isPendingSync,
      addedToTransactions: original.addedToTransactions,
      transactionSalesmanId: original.transactionSalesmanId,
      transactionSalesmanName: original.transactionSalesmanName,
      transactionPaymentMode: original.transactionPaymentMode,
      addedToTransactionsAt: original.addedToTransactionsAt,
    );
    final saved = await ref.read(inquiryRepositoryProvider).updateInquiry(edited);
    final next = [
      for (final item in state)
        if (item.id == original.id) saved else item,
    ];
    state = next;
    _updateSyncMonitor(next);
    ref.read(editingInquiryProvider.notifier).clear();
    ref.read(inquiryItemsProvider.notifier).clear();
    ref.read(inquiryReturnRouteProvider.notifier).clear();
    return saved;
  }

  String _extractAddressFromNotes(String notes) {
    for (final line in notes.split('\n')) {
      final trimmed = line.trim();
      final lower = trimmed.toLowerCase();
      if (lower.startsWith('address:')) {
        return trimmed.substring('address:'.length).trim();
      }
      if (lower.startsWith('site:')) {
        return trimmed.substring('site:'.length).trim();
      }
    }
    return '';
  }

  Future<InquirySubmission> addSubmissionToTransactions({
    required InquirySubmission submission,
    required SalesmanProfile salesman,
    required String paymentMode,
  }) async {
    final user = ref.read(authControllerProvider);
    final quoteCode = submission.displayQuoteNumber;
    final safeId = submission.id
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .trim();
    final totalAmount = submission.items.fold<double>(
      0.0,
      (sum, item) => sum + item.estimatedCost,
    );
    final totalBoxes = submission.totalBoxes;
    final totalSqFt = submission.items.fold<double>(
      0.0,
      (sum, item) => sum + item.totalSqFt,
    );

    final firstNames = submission.items
        .take(2)
        .map((i) => i.tile.name)
        .join(', ');
    final extraCount = submission.items.length - 2;
    final tileSummary = extraCount > 0
        ? '$firstNames (+$extraCount more)'
        : (firstNames.isEmpty ? 'Tile Order' : firstNames);

    final customer = submission.contactName.trim().isEmpty
        ? 'Showroom Client'
        : submission.contactName.trim();
    final actorUid = (user?.id ?? '').trim().isNotEmpty
        ? user!.id
        : salesman.id;
    final now = DateTime.now();

    final salesmenRepo = ref.read(salesmenRepositoryProvider);
    await salesmenRepo.addLedgerEntry(
      SalesmanLedgerEntry(
        id: 'tx_$safeId',
        salesmanId: salesman.id,
        entryType: LedgerEntryType.clearedSale,
        referenceNo: quoteCode,
        customerName: customer,
        tileSummary: tileSummary,
        totalBoxes: totalBoxes,
        totalSqFt: totalSqFt,
        amountInr: totalAmount,
        paymentMode: '$paymentMode · Paid & Cleared',
        notes: 'Confirmed, payment received & transaction cleared ($quoteCode)',
        createdByUid: actorUid,
        entryDate: now,
        createdAt: now,
      ),
    );

    final updated = await ref
        .read(inquiryRepositoryProvider)
        .markAddedToTransactions(
          submission: submission,
          salesmanId: salesman.id,
          salesmanName: salesman.name,
          paymentMode: paymentMode,
        );

    state = [
      for (final item in state)
        if (item.id == submission.id) updated else item,
    ];
    return updated;
  }

  /// Removes a test-only inquiry record from local session history.
  void removePreviewEntry(String id) {
    final next = state.where((item) => item.id != id).toList();
    state = next;
    _updateSyncMonitor(next);
  }
}

final inquiryTotalBoxesProvider = Provider<int>((ref) {
  final items = ref.watch(inquiryItemsProvider);
  return items.fold(0, (sum, item) => sum + item.boxes);
});

final inquiryEstimatedTotalProvider = Provider<double>((ref) {
  final items = ref.watch(inquiryItemsProvider);
  return items.fold(
    0.0,
    (sum, item) => sum + item.estimatedCost,
  );
});
