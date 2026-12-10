import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../../auth/domain/app_user.dart';
import '../../catalog/domain/tile_product.dart';
import '../domain/inquiry_item.dart';
import 'inquiry_repository.dart';
import 'pending_quote_store.dart';

/// Persists quote inquiries to Cloud Firestore (`inquiries`) with a global
/// sequential counter (`counters/quotes_<year>`) across all salesmen.
///
/// When offline, quotes are queued locally with temporary IDs
/// (`QT-2026-TMP-01`) and automatically upgraded to sequential server IDs
/// (`QT-2026-01`, `QT-2026-02`, ...) as soon as connectivity returns.
class FirestoreInquiryRepository implements InquiryRepository {
  FirestoreInquiryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    PendingQuoteStore? pendingStore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _pendingStore = pendingStore ?? SharedPreferencesPendingQuoteStore();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final PendingQuoteStore _pendingStore;

  static const Duration _transactionTimeout = Duration(seconds: 6);

  @override
  Future<List<InquirySubmission>> fetchHistory() async {
    final user = _auth.currentUser;
    if (user == null) return const [];

    final pending = await _pendingStore.loadPending(user.uid);
    final list = <InquirySubmission>[...pending];

    try {
      final snapshot = await _firestore
          .collection('inquiries')
          .where('userId', isEqualTo: user.uid)
          .get();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final createdAt = data['createdAt'] is Timestamp
            ? (data['createdAt'] as Timestamp).toDate()
            : DateTime.now();
        final role = UserRole.fromString(data['role'] as String?);
        final rawItems = data['items'] as List<dynamic>? ?? const [];
        final items = rawItems.whereType<Map<String, dynamic>>().map((m) {
          final tileId = m['tileId'] as String? ?? '';
          final unitRate = (m['unitPricePerSqFt'] as num?)?.toDouble();
          final rawImageUrl = (m['imageUrl'] as String?)?.trim() ?? '';
          final tile = TileProduct(
            id: tileId,
            name: m['tileName'] as String? ?? 'Tile',
            sku: m['sku'] as String? ?? tileId,
            category: TileCategory.floor,
            rooms: const [TileRoom.livingRoom],
            sizeLabel: m['sizeLabel'] as String? ?? '',
            widthMm: 600,
            heightMm: 600,
            tilesPerBox: 1,
            coverageSqFtPerBox:
                (m['coverageSqFtPerBox'] as num?)?.toDouble() ?? 15.5,
            finish: TileFinish.matte,
            colorName: '',
            ratePerSqFt: unitRate ?? 0,
            inStock: true,
            primaryColorHex: 0xFFF3EFE6,
            veinColorHex: 0xFF7A5E46,
            description: '',
            imageUrls: rawImageUrl.isEmpty ? const [] : [rawImageUrl],
          );
          return InquiryItem(
            tile: tile,
            boxes: (m['boxes'] as num?)?.toInt() ?? 1,
            customRatePerSqFt: unitRate,
            customSqFt: (m['customSqFt'] as num?)?.toDouble(),
          );
        }).toList();

        list.add(
          InquirySubmission(
            id: doc.id,
            contactName: data['contactName'] as String? ?? '',
            phone: data['phone'] as String? ?? '',
            role: role,
            items: items,
            notes: data['notes'] as String? ?? '',
            createdAt: createdAt,
            userId: data['userId'] as String? ?? user.uid,
            userName: data['userName'] as String? ?? '',
            status: (data['status'] as String?)?.trim().isNotEmpty == true
                ? data['status'] as String
                : 'Submitted',
            quoteNumber: data['quoteNumber'] as String? ?? '',
            sequenceNumber: (data['sequenceNumber'] as num?)?.toInt(),
            addedToTransactions: data['addedToTransactions'] as bool? ?? false,
            transactionSalesmanId:
                data['transactionSalesmanId'] as String? ?? '',
            transactionSalesmanName:
                data['transactionSalesmanName'] as String? ?? '',
            transactionPaymentMode:
                data['transactionPaymentMode'] as String? ?? '',
            addedToTransactionsAt: data['addedToTransactionsAt'] is Timestamp
                ? (data['addedToTransactionsAt'] as Timestamp).toDate()
                : null,
          ),
        );
      }
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'FirestoreInquiry.fetchHistory',
      );
    }

    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<InquirySubmission> _commitAtomicQuote(
    User user,
    InquirySubmission inquiry,
  ) async {
    final year = inquiry.createdAt.year;
    final counterRef = _firestore.collection('counters').doc('quotes_$year');
    final inquiryRef = _firestore.collection('inquiries').doc();

    final assignedSeq = await _firestore.runTransaction<int>((tx) async {
      final counterSnap = await tx.get(counterRef);
      final currentSeq = counterSnap.exists
          ? ((counterSnap.data()?['lastSeq'] as num?)?.toInt() ?? 0)
          : 0;
      final nextSeq = currentSeq + 1;
      final quoteNumber = formatSequentialQuoteNumber(year, nextSeq);

      if (counterSnap.exists) {
        tx.update(counterRef, {
          'lastSeq': nextSeq,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        tx.set(counterRef, {
          'year': year,
          'lastSeq': nextSeq,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      tx.set(inquiryRef, {
        'userId': user.uid,
        if ((inquiry.userName).trim().isNotEmpty)
          'userName': inquiry.userName.trim(),
        'contactName': inquiry.contactName,
        'phone': inquiry.phone,
        'role': inquiry.role.name,
        'notes': inquiry.notes,
        'totalBoxes': inquiry.totalBoxes,
        'quoteNumber': quoteNumber,
        'sequenceNumber': nextSeq,
        'addedToTransactions': false,
        'items': inquiry.items
            .map(
              (item) => {
                'tileId': item.tile.id,
                'tileName': item.tile.name,
                'sku': item.tile.sku,
                'sizeLabel': item.tile.sizeLabel,
                'boxes': item.boxes,
                'coverageSqFtPerBox': item.tile.coverageSqFtPerBox,
                if (item.customSqFt != null) 'customSqFt': item.customSqFt,
                if (item.tile.imageUrls.isNotEmpty)
                  'imageUrl': item.tile.imageUrls.first,
                'unitPricePerSqFt': item.effectiveRatePerSqFt,
              },
            )
            .toList(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return nextSeq;
    }).timeout(_transactionTimeout);

    return inquiry.copyWith(
      id: inquiryRef.id,
      userId: user.uid,
      quoteNumber: formatSequentialQuoteNumber(year, assignedSeq),
      sequenceNumber: assignedSeq,
      isPendingSync: false,
    );
  }

  bool _isTransientNetworkFailure(Object error) {
    if (error is TimeoutException) return true;
    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'deadline-exceeded' ||
          error.code == 'aborted' ||
          error.code == 'network-request-failed' ||
          error.code == 'unknown';
    }
    return false;
  }

  @override
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw const NetworkException(
        'Please sign in with your team account before submitting an inquiry.',
      );
    }

    try {
      return await _commitAtomicQuote(user, inquiry);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const NetworkException(
          'You do not have permission to submit quotes. Please contact Admin.',
        );
      }
      if (!_isTransientNetworkFailure(e)) {
        throw NetworkException(
          e.message ?? 'Could not save quote.',
          cause: e,
        );
      }
      return _queueOfflineQuote(user, inquiry);
    } catch (e) {
      if (_isTransientNetworkFailure(e)) {
        return _queueOfflineQuote(user, inquiry);
      }
      rethrow;
    }
  }

  Future<InquirySubmission> _queueOfflineQuote(
    User user,
    InquirySubmission inquiry,
  ) async {
    final tempSeq = await _pendingStore.nextTempSequence(user.uid);
    final tempCode = formatTempQuoteNumber(inquiry.createdAt.year, tempSeq);
    final pending = inquiry.copyWith(
      id: 'TMP-${DateTime.now().microsecondsSinceEpoch}-$tempSeq',
      quoteNumber: tempCode,
      isPendingSync: true,
    );
    final existing = await _pendingStore.loadPending(user.uid);
    await _pendingStore.savePending(user.uid, [pending, ...existing]);
    return pending;
  }

  @override
  Future<InquirySubmission> updateInquiry(InquirySubmission inquiry) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw const NetworkException(
        'Please sign in with your team account before editing a quote.',
      );
    }

    if (inquiry.isPendingSync) {
      final pending = await _pendingStore.loadPending(user.uid);
      final updatedList = [
        for (final p in pending)
          if (p.id == inquiry.id) inquiry else p,
      ];
      await _pendingStore.savePending(user.uid, updatedList);
      return inquiry;
    }

    try {
      await _firestore.collection('inquiries').doc(inquiry.id).update({
        'contactName': inquiry.contactName,
        'phone': inquiry.phone,
        'notes': inquiry.notes,
        'totalBoxes': inquiry.totalBoxes,
        'items': inquiry.items
            .map(
              (item) => {
                'tileId': item.tile.id,
                'tileName': item.tile.name,
                'sku': item.tile.sku,
                'sizeLabel': item.tile.sizeLabel,
                'boxes': item.boxes,
                'coverageSqFtPerBox': item.tile.coverageSqFtPerBox,
                if (item.customSqFt != null) 'customSqFt': item.customSqFt,
                if (item.tile.imageUrls.isNotEmpty)
                  'imageUrl': item.tile.imageUrls.first,
                'unitPricePerSqFt': item.effectiveRatePerSqFt,
              },
            )
            .toList(),
      });
      return inquiry;
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.code == 'permission-denied'
            ? 'You do not have permission to edit this quote.'
            : (e.message ?? 'Could not update quote.'),
        cause: e,
      );
    }
  }

  @override
  Future<int> syncPendingQuotes() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return 0;

    final pending = await _pendingStore.loadPending(user.uid);
    if (pending.isEmpty) return 0;

    // Sync oldest first so sequence numbers reflect creation order.
    final queue = [...pending]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    var syncedCount = 0;

    while (queue.isNotEmpty) {
      final item = queue.first;
      try {
        await _commitAtomicQuote(user, item);
        queue.removeAt(0);
        syncedCount++;
        await _pendingStore.savePending(user.uid, queue);
      } catch (e) {
        ErrorHandler.logError(
          e,
          context: 'FirestoreInquiry.syncPendingQuotes',
        );
        break;
      }
    }

    return syncedCount;
  }

  @override
  Future<InquirySubmission> markAddedToTransactions({
    required InquirySubmission submission,
    required String salesmanId,
    required String salesmanName,
    required String paymentMode,
  }) async {
    try {
      await _firestore.collection('inquiries').doc(submission.id).update({
        'addedToTransactions': true,
        'transactionSalesmanId': salesmanId.trim(),
        'transactionSalesmanName': salesmanName.trim(),
        'transactionPaymentMode': paymentMode.trim(),
        'addedToTransactionsAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw NetworkException(
        e.message ?? 'Could not mark inquiry as added to transactions.',
        cause: e,
      );
    }
    return submission.copyWith(
      addedToTransactions: true,
      transactionSalesmanId: salesmanId.trim(),
      transactionSalesmanName: salesmanName.trim(),
      transactionPaymentMode: paymentMode.trim(),
      addedToTransactionsAt: DateTime.now(),
    );
  }
}
