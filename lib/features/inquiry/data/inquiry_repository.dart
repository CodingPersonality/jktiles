import '../domain/inquiry_item.dart';

/// Contract for submitting quote inquiries and syncing offline temporary quotes
/// into sequential database quotation numbers (`QT-2026-01`, `QT-2026-02`, ...).
abstract interface class InquiryRepository {
  Future<List<InquirySubmission>> fetchHistory();
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry);
  Future<InquirySubmission> updateInquiry(InquirySubmission inquiry);
  Future<int> syncPendingQuotes();
  Future<InquirySubmission> markAddedToTransactions({
    required InquirySubmission submission,
    required String salesmanId,
    required String salesmanName,
    required String paymentMode,
  });
}

/// In-memory inquiry repository with global sequential numbering + simulated
/// offline temporary numbering (`QT-2026-TMP-01`) and reconnect sync for tests.
class LocalInquiryRepository implements InquiryRepository {
  LocalInquiryRepository({this.isOffline = false});

  bool isOffline;
  final List<InquirySubmission> _history = [];
  final Map<int, int> _yearSeq = {};
  int _tempSeq = 0;

  @override
  Future<List<InquirySubmission>> fetchHistory() async =>
      List.unmodifiable(_history);

  @override
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry) async {
    final year = inquiry.createdAt.year;
    if (isOffline) {
      _tempSeq++;
      final tempCode = formatTempQuoteNumber(year, _tempSeq);
      final pending = inquiry.copyWith(
        id: 'TMP-${DateTime.now().microsecondsSinceEpoch}-$_tempSeq',
        quoteNumber: tempCode,
        isPendingSync: true,
      );
      _history.insert(0, pending);
      return pending;
    }

    final nextSeq = (_yearSeq[year] ?? 0) + 1;
    _yearSeq[year] = nextSeq;
    final quoteNumber = formatSequentialQuoteNumber(year, nextSeq);
    final saved = inquiry.copyWith(
      quoteNumber: quoteNumber,
      sequenceNumber: nextSeq,
      isPendingSync: false,
    );
    _history.insert(0, saved);
    return saved;
  }

  @override
  Future<InquirySubmission> updateInquiry(InquirySubmission inquiry) async {
    final idx = _history.indexWhere((e) => e.id == inquiry.id);
    if (idx >= 0) {
      _history[idx] = inquiry;
    }
    return inquiry;
  }

  @override
  Future<int> syncPendingQuotes() async {
    if (isOffline) return 0;
    var synced = 0;
    final pendingIndices = <int>[];
    for (var i = 0; i < _history.length; i++) {
      if (_history[i].isPendingSync) pendingIndices.add(i);
    }
    // Sync oldest temporary entries first so numbering follows creation order.
    pendingIndices.sort(
      (a, b) => _history[a].createdAt.compareTo(_history[b].createdAt),
    );
    for (final idx in pendingIndices) {
      final entry = _history[idx];
      final year = entry.createdAt.year;
      final nextSeq = (_yearSeq[year] ?? 0) + 1;
      _yearSeq[year] = nextSeq;
      final realNumber = formatSequentialQuoteNumber(year, nextSeq);
      _history[idx] = entry.copyWith(
        quoteNumber: realNumber,
        sequenceNumber: nextSeq,
        isPendingSync: false,
      );
      synced++;
    }
    return synced;
  }

  @override
  Future<InquirySubmission> markAddedToTransactions({
    required InquirySubmission submission,
    required String salesmanId,
    required String salesmanName,
    required String paymentMode,
  }) async {
    final updated = submission.copyWith(
      addedToTransactions: true,
      transactionSalesmanId: salesmanId,
      transactionSalesmanName: salesmanName,
      transactionPaymentMode: paymentMode,
      addedToTransactionsAt: DateTime.now(),
    );
    final idx = _history.indexWhere((e) => e.id == submission.id);
    if (idx >= 0) {
      _history[idx] = updated;
    }
    return updated;
  }
}
