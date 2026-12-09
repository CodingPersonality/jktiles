import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firestore_salesmen_repository.dart';
import '../data/salesmen_repository.dart';
import '../domain/salesman_models.dart';

enum SalesmenRoleFilter { all, salesman, distributor }

enum LedgerEntryFilter { all, sale, payment, returnCredit }

final salesmenRepositoryProvider = Provider<SalesmenRepository>((ref) {
  if (Firebase.apps.isNotEmpty) {
    return FirestoreSalesmenRepository();
  }
  return LocalSalesmenRepository();
});

final salesmenListProvider = StreamProvider<List<SalesmanProfile>>((ref) {
  return ref.watch(salesmenRepositoryProvider).watchSalesmen();
});

final salesmenTeamSummariesProvider =
    StreamProvider<Map<String, SalesmanLedgerSummary>>((ref) {
  return ref.watch(salesmenRepositoryProvider).watchTeamSummaries();
});

final salesmanLedgerEntriesProvider =
    StreamProvider.family<List<SalesmanLedgerEntry>, String>((ref, salesmanId) {
  return ref.watch(salesmenRepositoryProvider).watchLedger(salesmanId);
});

final salesmenSearchQueryProvider =
    NotifierProvider<_SearchQueryNotifier, String>(_SearchQueryNotifier.new);

class _SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
}

final salesmenRoleFilterProvider =
    NotifierProvider<_RoleFilterNotifier, SalesmenRoleFilter>(
  _RoleFilterNotifier.new,
);

class _RoleFilterNotifier extends Notifier<SalesmenRoleFilter> {
  @override
  SalesmenRoleFilter build() => SalesmenRoleFilter.all;

  void setFilter(SalesmenRoleFilter value) => state = value;
}

final filteredSalesmenProvider =
    Provider<AsyncValue<List<SalesmanProfile>>>((ref) {
  final listAsync = ref.watch(salesmenListProvider);
  final query = ref.watch(salesmenSearchQueryProvider).trim().toLowerCase();
  final filter = ref.watch(salesmenRoleFilterProvider);

  return listAsync.whenData((salesmen) {
    return salesmen.where((person) {
      final matchesRole = switch (filter) {
        SalesmenRoleFilter.all => true,
        SalesmenRoleFilter.salesman =>
          person.roleType == SalesmanRoleType.salesman,
        SalesmenRoleFilter.distributor =>
          person.roleType == SalesmanRoleType.distributor,
      };
      if (!matchesRole) return false;
      if (query.isEmpty) return true;
      return person.name.toLowerCase().contains(query) ||
          person.code.toLowerCase().contains(query) ||
          person.companyName.toLowerCase().contains(query) ||
          person.territory.toLowerCase().contains(query) ||
          person.phone.toLowerCase().contains(query);
    }).toList(growable: false);
  });
});

class SalesmenTeamTotals {
  const SalesmenTeamTotals({
    required this.partnerCount,
    required this.totalSalesInr,
    required this.totalCollectedInr,
    required this.totalBalanceDueInr,
    required this.totalBoxes,
  });

  final int partnerCount;
  final double totalSalesInr;
  final double totalCollectedInr;
  final double totalBalanceDueInr;
  final int totalBoxes;
}

final salesmenTeamTotalsProvider = Provider<SalesmenTeamTotals>((ref) {
  final salesmen = ref.watch(salesmenListProvider).value ?? const [];
  final summaries = ref.watch(salesmenTeamSummariesProvider).value ?? const {};

  double sales = 0;
  double collected = 0;
  double due = 0;
  int boxes = 0;

  for (final s in salesmen) {
    final summary = summaries[s.id];
    if (summary == null) continue;
    sales += summary.totalSalesInr;
    collected += summary.totalPaymentsInr;
    due += summary.balanceDueInr;
    boxes += summary.totalBoxes;
  }

  return SalesmenTeamTotals(
    partnerCount: salesmen.length,
    totalSalesInr: sales,
    totalCollectedInr: collected,
    totalBalanceDueInr: due,
    totalBoxes: boxes,
  );
});
