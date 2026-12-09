import 'dart:async';

import '../domain/salesman_models.dart';

/// Data contract for live distributor/salesman profiles and sales ledgers.
abstract class SalesmenRepository {
  Stream<List<SalesmanProfile>> watchSalesmen();

  Stream<List<SalesmanLedgerEntry>> watchLedger(String salesmanId);

  /// Live aggregated ledger summaries keyed by `salesmanId`.
  Stream<Map<String, SalesmanLedgerSummary>> watchTeamSummaries();

  Future<void> saveSalesman(SalesmanProfile profile);

  Future<void> deleteSalesman(String salesmanId);

  Future<void> addLedgerEntry(SalesmanLedgerEntry entry);

  Future<void> deleteLedgerEntry({
    required String salesmanId,
    required String entryId,
  });
}

/// Combines [watchSalesmen] and per-salesman [watchLedger] streams into a
/// single live map of [SalesmanLedgerSummary] without requiring Firestore
/// collection-group indexes.
Stream<Map<String, SalesmanLedgerSummary>> combineTeamSummariesStream({
  required Stream<List<SalesmanProfile>> salesmenStream,
  required Stream<List<SalesmanLedgerEntry>> Function(String salesmanId)
      watchLedger,
}) {
  late final StreamController<Map<String, SalesmanLedgerSummary>> controller;
  StreamSubscription<List<SalesmanProfile>>? listSub;
  final ledgerSubs = <String, StreamSubscription<List<SalesmanLedgerEntry>>>{};
  final summaries = <String, SalesmanLedgerSummary>{};
  var activeIds = <String>{};

  void emitCurrent() {
    if (!controller.isClosed) {
      controller.add(Map<String, SalesmanLedgerSummary>.unmodifiable(summaries));
    }
  }

  controller = StreamController<Map<String, SalesmanLedgerSummary>>.broadcast(
    onListen: () {
      emitCurrent();
      listSub = salesmenStream.listen(
        (salesmen) {
          final nextIds = salesmen.map((s) => s.id).toSet();
          final removedIds = activeIds.difference(nextIds);
          for (final id in removedIds) {
            ledgerSubs.remove(id)?.cancel();
            summaries.remove(id);
          }

          for (final id in nextIds) {
            if (ledgerSubs.containsKey(id)) continue;
            summaries.putIfAbsent(id, () => const SalesmanLedgerSummary.empty());
            ledgerSubs[id] = watchLedger(id).listen(
              (entries) {
                final (summary, _) = SalesmanLedgerSummary.compute(entries);
                summaries[id] = summary;
                emitCurrent();
              },
              onError: (_) {},
            );
          }
          activeIds = nextIds;
          emitCurrent();
        },
        onError: (Object error, StackTrace stack) {
          if (!controller.isClosed) {
            controller.addError(error, stack);
          }
        },
      );
    },
    onCancel: () async {
      await listSub?.cancel();
      listSub = null;
      for (final sub in ledgerSubs.values) {
        await sub.cancel();
      }
      ledgerSubs.clear();
      activeIds = <String>{};
    },
  );

  return controller.stream;
}

/// Seeded realistic team data for offline preview, simulator, and widget tests.
List<SalesmanProfile> buildSeededSalesmen() {
  final now = DateTime(2026, 12, 9, 10, 0);
  return [
    SalesmanProfile(
      id: 'slm-arjun',
      name: 'Arjun Rao',
      code: 'JK-SLM-01',
      roleType: SalesmanRoleType.salesman,
      companyName: 'JK Tiles Co. · Indiranagar',
      phone: '9845011223',
      territory: 'East Bengaluru',
      email: 'arjun.rao@jktiles.example',
      monthlyTargetInr: 450000,
      isActive: true,
      updatedAt: now,
    ),
    SalesmanProfile(
      id: 'dst-kavitha',
      name: 'Kavitha Ceramics',
      code: 'JK-DST-02',
      roleType: SalesmanRoleType.distributor,
      companyName: 'Kavitha Tiles & Sanitary Pvt Ltd',
      phone: '9880233445',
      territory: 'Whitefield & ITPL',
      email: 'orders@kavithaceramics.example',
      monthlyTargetInr: 800000,
      isActive: true,
      updatedAt: now.subtract(const Duration(hours: 2)),
    ),
    SalesmanProfile(
      id: 'slm-rohit',
      name: 'Rohit Verma',
      code: 'JK-SLM-03',
      roleType: SalesmanRoleType.salesman,
      companyName: 'JK Tiles Co. · Kalyan Nagar',
      phone: '9740055667',
      territory: 'North Bengaluru',
      email: 'rohit.verma@jktiles.example',
      monthlyTargetInr: 350000,
      isActive: true,
      updatedAt: now.subtract(const Duration(hours: 5)),
    ),
    SalesmanProfile(
      id: 'dst-balaji',
      name: 'Sri Balaji Agencies',
      code: 'JK-DST-04',
      roleType: SalesmanRoleType.distributor,
      companyName: 'Balaji Building Materials',
      phone: '9900177889',
      territory: 'Electronic City',
      email: 'balaji.agencies@example.com',
      monthlyTargetInr: 650000,
      isActive: true,
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
  ];
}

Map<String, List<SalesmanLedgerEntry>> buildSeededLedgers() {
  return {
    'slm-arjun': [
      SalesmanLedgerEntry(
        id: 'led-arjun-1',
        salesmanId: 'slm-arjun',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-841',
        customerName: 'Skyline Residency · Block B',
        tileSummary: 'Calacatta Aurelia Gold · 600×1200 mm',
        totalBoxes: 48,
        totalSqFt: 744.0,
        amountInr: 107880.0,
        paymentMode: 'Credit 15d',
        notes: 'Delivered to Indiranagar site Gate 2.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 2, 11, 30),
        createdAt: DateTime(2026, 12, 2, 11, 30),
      ),
      SalesmanLedgerEntry(
        id: 'led-arjun-2',
        salesmanId: 'slm-arjun',
        entryType: LedgerEntryType.payment,
        referenceNo: 'RCP-2026-412',
        customerName: 'Skyline Residency · Block B',
        tileSummary: 'Part settlement via NEFT',
        totalBoxes: 0,
        totalSqFt: 0,
        amountInr: 65000.0,
        paymentMode: 'NEFT',
        notes: 'UTR #HDFC99281726 verified.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 5, 16, 15),
        createdAt: DateTime(2026, 12, 5, 16, 15),
      ),
      SalesmanLedgerEntry(
        id: 'led-arjun-3',
        salesmanId: 'slm-arjun',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-869',
        customerName: 'Greenwood Villas · Villa 14',
        tileSummary: 'Travertine Cream Matte · 600×600 mm',
        totalBoxes: 65,
        totalSqFt: 1007.5,
        amountInr: 68510.0,
        paymentMode: 'UPI on Delivery',
        notes: 'Ground floor foyer and kitchen',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 8, 14, 0),
        createdAt: DateTime(2026, 12, 8, 14, 0),
      ),
    ],
    'dst-kavitha': [
      SalesmanLedgerEntry(
        id: 'led-kav-1',
        salesmanId: 'dst-kavitha',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-820',
        customerName: 'Whitefield Trade Stock',
        tileSummary: 'Nero Marquina Royale + Statuario',
        totalBoxes: 180,
        totalSqFt: 2790.0,
        amountInr: 342400.0,
        paymentMode: 'Distributor Credit 30d',
        notes: 'Monthly showroom replenishment pallet.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 1, 10, 0),
        createdAt: DateTime(2026, 12, 1, 10, 0),
      ),
      SalesmanLedgerEntry(
        id: 'led-kav-2',
        salesmanId: 'dst-kavitha',
        entryType: LedgerEntryType.returnCredit,
        referenceNo: 'CRN-2026-019',
        customerName: 'Whitefield Trade Stock',
        tileSummary: 'Damaged pallet return · Nero Marquina',
        totalBoxes: 6,
        totalSqFt: 93.0,
        amountInr: 11997.0,
        paymentMode: 'Credit Note',
        notes: 'Transit corner chip verified by warehouse.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 4, 13, 20),
        createdAt: DateTime(2026, 12, 4, 13, 20),
      ),
      SalesmanLedgerEntry(
        id: 'led-kav-3',
        salesmanId: 'dst-kavitha',
        entryType: LedgerEntryType.payment,
        referenceNo: 'RCP-2026-435',
        customerName: 'Kavitha Ceramics HO',
        tileSummary: 'RTGS Clearing Batch #18',
        totalBoxes: 0,
        totalSqFt: 0,
        amountInr: 225000.0,
        paymentMode: 'RTGS',
        notes: 'Cleared in HDFC account.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 7, 17, 45),
        createdAt: DateTime(2026, 12, 7, 17, 45),
      ),
    ],
    'slm-rohit': [
      SalesmanLedgerEntry(
        id: 'led-roh-1',
        salesmanId: 'slm-rohit',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-852',
        customerName: 'Prestige North Point',
        tileSummary: 'Alabaster Satin Subway · 300×600 mm',
        totalBoxes: 90,
        totalSqFt: 1045.8,
        amountInr: 71114.4,
        paymentMode: 'Credit 15d',
        notes: 'Washroom dado wall lot.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 3, 12, 10),
        createdAt: DateTime(2026, 12, 3, 12, 10),
      ),
      SalesmanLedgerEntry(
        id: 'led-roh-2',
        salesmanId: 'slm-rohit',
        entryType: LedgerEntryType.payment,
        referenceNo: 'RCP-2026-441',
        customerName: 'Prestige North Point',
        tileSummary: 'UPI Settlement',
        totalBoxes: 0,
        totalSqFt: 0,
        amountInr: 50000.0,
        paymentMode: 'UPI',
        notes: 'Paid against INV-2026-852.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 8, 11, 0),
        createdAt: DateTime(2026, 12, 8, 11, 0),
      ),
    ],
    'dst-balaji': [
      SalesmanLedgerEntry(
        id: 'led-bal-1',
        salesmanId: 'dst-balaji',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-874',
        customerName: 'Neotown Commercial Plaza',
        tileSummary: 'Basaltina Slate Matte · 600×600 mm',
        totalBoxes: 115,
        totalSqFt: 1782.5,
        amountInr: 192510.0,
        paymentMode: 'Cheque 15d',
        notes: 'Corridor & lobby heavy-traffic porcelain.',
        createdByUid: 'preview-admin',
        entryDate: DateTime(2026, 12, 6, 15, 30),
        createdAt: DateTime(2026, 12, 6, 15, 30),
      ),
    ],
  };
}

/// In-memory live implementation used in offline preview and automated tests.
class LocalSalesmenRepository implements SalesmenRepository {
  LocalSalesmenRepository({
    List<SalesmanProfile>? initialSalesmen,
    Map<String, List<SalesmanLedgerEntry>>? initialLedgers,
  }) : _salesmen = List<SalesmanProfile>.from(
         initialSalesmen ?? buildSeededSalesmen(),
       ),
       _ledgers = {
         for (final entry
             in (initialLedgers ?? buildSeededLedgers()).entries)
           entry.key: List<SalesmanLedgerEntry>.from(entry.value),
       };

  final List<SalesmanProfile> _salesmen;
  final Map<String, List<SalesmanLedgerEntry>> _ledgers;
  final _salesmenController =
      StreamController<List<SalesmanProfile>>.broadcast();
  final _ledgerControllers =
      <String, StreamController<List<SalesmanLedgerEntry>>>{};

  List<SalesmanProfile> _sortedSalesmen() {
    final copy = List<SalesmanProfile>.from(_salesmen)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List<SalesmanProfile>.unmodifiable(copy);
  }

  List<SalesmanLedgerEntry> _sortedLedger(String salesmanId) {
    final copy = List<SalesmanLedgerEntry>.from(
      _ledgers[salesmanId] ?? const [],
    )..sort((a, b) => b.entryDate.compareTo(a.entryDate));
    return List<SalesmanLedgerEntry>.unmodifiable(copy);
  }

  void _emitSalesmen() {
    if (!_salesmenController.isClosed) {
      _salesmenController.add(_sortedSalesmen());
    }
  }

  void _emitLedger(String salesmanId) {
    final ctrl = _ledgerControllers[salesmanId];
    if (ctrl != null && !ctrl.isClosed) {
      ctrl.add(_sortedLedger(salesmanId));
    }
  }

  @override
  Stream<List<SalesmanProfile>> watchSalesmen() async* {
    yield _sortedSalesmen();
    yield* _salesmenController.stream;
  }

  @override
  Stream<List<SalesmanLedgerEntry>> watchLedger(String salesmanId) async* {
    final ctrl = _ledgerControllers.putIfAbsent(
      salesmanId,
      () => StreamController<List<SalesmanLedgerEntry>>.broadcast(),
    );
    yield _sortedLedger(salesmanId);
    yield* ctrl.stream;
  }

  @override
  Stream<Map<String, SalesmanLedgerSummary>> watchTeamSummaries() {
    return combineTeamSummariesStream(
      salesmenStream: watchSalesmen(),
      watchLedger: watchLedger,
    );
  }

  @override
  Future<void> saveSalesman(SalesmanProfile profile) async {
    final normalizedId = profile.id.trim().isEmpty
        ? 'slm-${DateTime.now().microsecondsSinceEpoch}'
        : profile.id.trim();
    final updated = profile.copyWith(id: normalizedId, updatedAt: DateTime.now());
    final index = _salesmen.indexWhere((s) => s.id == normalizedId);
    if (index >= 0) {
      _salesmen[index] = updated;
    } else {
      _salesmen.add(updated);
      _ledgers.putIfAbsent(normalizedId, () => []);
    }
    _emitSalesmen();
    _emitLedger(normalizedId);
  }

  @override
  Future<void> deleteSalesman(String salesmanId) async {
    _salesmen.removeWhere((s) => s.id == salesmanId);
    _ledgers.remove(salesmanId);
    _emitSalesmen();
    _emitLedger(salesmanId);
  }

  @override
  Future<void> addLedgerEntry(SalesmanLedgerEntry entry) async {
    final id = entry.id.trim().isEmpty
        ? 'led-${DateTime.now().microsecondsSinceEpoch}'
        : entry.id.trim();
    final stored = entry.copyWith(id: id);
    final list = _ledgers.putIfAbsent(stored.salesmanId, () => []);
    list.add(stored);
    final idx = _salesmen.indexWhere((s) => s.id == stored.salesmanId);
    if (idx >= 0) {
      _salesmen[idx] = _salesmen[idx].copyWith(updatedAt: DateTime.now());
      _emitSalesmen();
    }
    _emitLedger(stored.salesmanId);
  }

  @override
  Future<void> deleteLedgerEntry({
    required String salesmanId,
    required String entryId,
  }) async {
    final list = _ledgers[salesmanId];
    if (list == null) return;
    list.removeWhere((e) => e.id == entryId);
    _emitLedger(salesmanId);
  }
}
