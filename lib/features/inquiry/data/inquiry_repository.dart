import '../domain/inquiry_item.dart';

/// Contract for submitting quote inquiries (local preview now, Firestore in Phase 2B).
abstract interface class InquiryRepository {
  Future<List<InquirySubmission>> fetchHistory();
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry);
}

class LocalInquiryRepository implements InquiryRepository {
  final List<InquirySubmission> _history = [];

  @override
  Future<List<InquirySubmission>> fetchHistory() async =>
      List.unmodifiable(_history);

  @override
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry) async {
    _history.insert(0, inquiry);
    return inquiry;
  }
}
