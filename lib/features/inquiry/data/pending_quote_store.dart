import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/inquiry_item.dart';

/// Persists offline quotes locally until the device reconnects and receives
/// official sequential quotation IDs (`QT-2026-XX`) from Cloud Firestore.
abstract interface class PendingQuoteStore {
  Future<List<InquirySubmission>> loadPending(String userId);
  Future<void> savePending(String userId, List<InquirySubmission> entries);
  Future<int> nextTempSequence(String userId);
}

class SharedPreferencesPendingQuoteStore implements PendingQuoteStore {
  static String _listKey(String userId) => 'pending_quotes_v1_$userId';
  static String _seqKey(String userId) => 'pending_tmp_seq_v1_$userId';

  @override
  Future<List<InquirySubmission>> loadPending(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_listKey(userId));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(InquirySubmission.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> savePending(
    String userId,
    List<InquirySubmission> entries,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (entries.isEmpty) {
        await prefs.remove(_listKey(userId));
      } else {
        final encoded = jsonEncode(entries.map((e) => e.toJson()).toList());
        await prefs.setString(_listKey(userId), encoded);
      }
    } catch (_) {
      // Ignore storage write errors in non-platform test environments.
    }
  }

  @override
  Future<int> nextTempSequence(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final next = (prefs.getInt(_seqKey(userId)) ?? 0) + 1;
      await prefs.setInt(_seqKey(userId), next);
      return next;
    } catch (_) {
      return 1;
    }
  }
}

/// In-memory pending quote storage for automated tests.
class InMemoryPendingQuoteStore implements PendingQuoteStore {
  final Map<String, List<InquirySubmission>> _byUser = {};
  final Map<String, int> _tempSeqByUser = {};

  @override
  Future<List<InquirySubmission>> loadPending(String userId) async =>
      List.unmodifiable(_byUser[userId] ?? const []);

  @override
  Future<void> savePending(
    String userId,
    List<InquirySubmission> entries,
  ) async {
    if (entries.isEmpty) {
      _byUser.remove(userId);
    } else {
      _byUser[userId] = List<InquirySubmission>.from(entries);
    }
  }

  @override
  Future<int> nextTempSequence(String userId) async {
    final next = (_tempSeqByUser[userId] ?? 0) + 1;
    _tempSeqByUser[userId] = next;
    return next;
  }
}
