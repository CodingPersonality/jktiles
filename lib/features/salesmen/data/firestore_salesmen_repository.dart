import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../domain/salesman_models.dart';
import 'salesmen_repository.dart';

/// Live Cloud Firestore implementation of [SalesmenRepository].
///
/// Open read access (`allow read: if true`) allows every consultant and
/// salesman to view live profiles and ledger activity across the team.
class FirestoreSalesmenRepository implements SalesmenRepository {
  FirestoreSalesmenRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _salesmenCol =>
      _firestore.collection('salesmen');

  CollectionReference<Map<String, dynamic>> _ledgerCol(String salesmanId) =>
      _salesmenCol.doc(salesmanId).collection('ledger');

  @override
  Stream<List<SalesmanProfile>> watchSalesmen() {
    return _salesmenCol.orderBy('name').snapshots().map(
      (snap) {
        return snap.docs
            .map((doc) => SalesmanProfile.fromMap(doc.id, doc.data()))
            .toList(growable: false);
      },
    );
  }

  @override
  Stream<List<SalesmanLedgerEntry>> watchLedger(String salesmanId) {
    return _ledgerCol(salesmanId)
        .orderBy('entryDate', descending: true)
        .snapshots()
        .map((snap) {
          return snap.docs
              .map(
                (doc) => SalesmanLedgerEntry.fromMap(
                  doc.id,
                  doc.data(),
                  fallbackSalesmanId: salesmanId,
                ),
              )
              .toList(growable: false);
        });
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
    try {
      final docRef = profile.id.trim().isEmpty
          ? _salesmenCol.doc()
          : _salesmenCol.doc(profile.id.trim());
      final payload = profile
          .copyWith(id: docRef.id, updatedAt: DateTime.now())
          .toFirestoreMap();
      await docRef.set(payload, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw UnexpectedException(
        e.message ?? 'Could not save salesman profile.',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteSalesman(String salesmanId) async {
    try {
      final ledgerDocs = await _ledgerCol(salesmanId).get();
      final batch = _firestore.batch();
      for (final doc in ledgerDocs.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(_salesmenCol.doc(salesmanId));
      await batch.commit();
    } on FirebaseException catch (e) {
      throw UnexpectedException(
        e.message ?? 'Could not delete salesman profile.',
        cause: e,
      );
    }
  }

  @override
  Future<void> addLedgerEntry(SalesmanLedgerEntry entry) async {
    try {
      final col = _ledgerCol(entry.salesmanId);
      final docRef = entry.id.trim().isEmpty ? col.doc() : col.doc(entry.id.trim());
      await docRef.set(entry.copyWith(id: docRef.id).toFirestoreMap());
    } on FirebaseException catch (e) {
      throw UnexpectedException(
        e.message ?? 'Could not record ledger entry.',
        cause: e,
      );
    }
  }

  @override
  Future<void> updateLedgerEntry(SalesmanLedgerEntry entry) async {
    try {
      // Use partial update omitting immutable createdByUid/createdAt so
      // Timestamp sub-microsecond precision stays untouched under Firestore Rules.
      await _ledgerCol(entry.salesmanId).doc(entry.id.trim()).update({
        'salesmanId': entry.salesmanId,
        'entryType': entry.entryType.firestoreValue,
        'referenceNo': entry.referenceNo.trim(),
        'customerName': entry.customerName.trim(),
        'tileSummary': entry.tileSummary.trim(),
        'totalBoxes': entry.totalBoxes < 0 ? 0 : entry.totalBoxes,
        'totalSqFt': entry.totalSqFt < 0 ? 0.0 : entry.totalSqFt,
        'amountInr': entry.amountInr < 0 ? 0.0 : entry.amountInr,
        'paymentMode': entry.paymentMode.trim(),
        'notes': entry.notes.trim(),
        'entryDate': Timestamp.fromDate(entry.entryDate),
      });
    } on FirebaseException catch (e) {
      throw UnexpectedException(
        e.message ?? 'Could not update ledger entry.',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteLedgerEntry({
    required String salesmanId,
    required String entryId,
  }) async {
    try {
      await _ledgerCol(salesmanId).doc(entryId).delete();
    } on FirebaseException catch (e) {
      throw UnexpectedException(
        e.message ?? 'Could not delete ledger entry.',
        cause: e,
      );
    }
  }
}
