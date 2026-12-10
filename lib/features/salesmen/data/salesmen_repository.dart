import 'dart:async';

import '../domain/salesman_models.dart';

/// Data contract for live salesman profiles and sales ledgers.
abstract class SalesmenRepository {
  Stream<List<SalesmanProfile>> watchSalesmen();

  Stream<List<SalesmanLedgerEntry>> watchLedger(String salesmanId);

  /// Live aggregated ledger summaries keyed by `salesmanId`.
  Stream<Map<String, SalesmanLedgerSummary>> watchTeamSummaries();

  Future<void> saveSalesman(SalesmanProfile profile);

  Future<void> deleteSalesman(String salesmanId);

  Future<void> addLedgerEntry(SalesmanLedgerEntry entry);

  Future<void> updateLedgerEntry(SalesmanLedgerEntry entry);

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

/// In-memory live implementation (starts empty unless supplied by tests).
class LocalSalesmenRepository implements SalesmenRepository {
  LocalSalesmenRepository({
    List<SalesmanProfile>? initialSalesmen,
    Map<String, List<SalesmanLedgerEntry>>? initialLedgers,
  }) : _salesmen = List<SalesmanProfile>.from(initialSalesmen ?? const []),
       _ledgers = {
         for (final entry
             in (initialLedgers ?? const <String, List<SalesmanLedgerEntry>>{})
                 .entries)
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
    final existingIdx = list.indexWhere((e) => e.id == id);
    if (existingIdx >= 0) {
      list[existingIdx] = stored;
    } else {
      list.add(stored);
    }
    final idx = _salesmen.indexWhere((s) => s.id == stored.salesmanId);
    if (idx >= 0) {
      _salesmen[idx] = _salesmen[idx].copyWith(updatedAt: DateTime.now());
      _emitSalesmen();
    }
    _emitLedger(stored.salesmanId);
  }

  @override
  Future<void> updateLedgerEntry(SalesmanLedgerEntry entry) async {
    await addLedgerEntry(entry);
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
