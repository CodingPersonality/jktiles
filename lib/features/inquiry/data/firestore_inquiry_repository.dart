import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../../auth/domain/app_user.dart';
import '../../catalog/data/tile_catalog_repository.dart';
import '../../catalog/domain/tile_product.dart';
import '../domain/inquiry_item.dart';
import 'inquiry_repository.dart';

/// Persists quote/order inquiries to Cloud Firestore (`inquiries` collection).
class FirestoreInquiryRepository implements InquiryRepository {
  FirestoreInquiryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  @override
  Future<List<InquirySubmission>> fetchHistory() async {
    final user = _auth.currentUser;
    if (user == null) return const [];

    try {
      final snapshot = await _firestore
          .collection('inquiries')
          .where('userId', isEqualTo: user.uid)
          .get();

      final list = snapshot.docs.map((doc) {
        final data = doc.data();
        final createdAt = data['createdAt'] is Timestamp
            ? (data['createdAt'] as Timestamp).toDate()
            : DateTime.now();
        final role = data['role'] == UserRole.dealer.name
            ? UserRole.dealer
            : UserRole.customer;
        final rawItems = data['items'] as List<dynamic>? ?? const [];
        final items = rawItems.whereType<Map<String, dynamic>>().map((m) {
          final tileId = m['tileId'] as String? ?? '';
          final matchedTile = LocalSeedTileCatalogRepository.seedTiles
              .cast<TileProduct?>()
              .firstWhere((t) => t?.id == tileId, orElse: () => null);
          final tile = matchedTile ??
              TileProduct(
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
                customerPricePerSqFt:
                    (m['unitPricePerSqFt'] as num?)?.toDouble() ?? 0,
                dealerPricePerSqFt:
                    (m['unitPricePerSqFt'] as num?)?.toDouble() ?? 0,
                inStock: true,
                primaryColorHex: 0xFF34373D,
                veinColorHex: 0xFFD4AF37,
                description: '',
              );
          return InquiryItem(
            tile: tile,
            boxes: (m['boxes'] as num?)?.toInt() ?? 1,
          );
        }).toList();

        return InquirySubmission(
          id: doc.id,
          contactName: data['contactName'] as String? ?? '',
          phone: data['phone'] as String? ?? '',
          role: role,
          items: items,
          notes: data['notes'] as String? ?? '',
          createdAt: createdAt,
          status: (data['status'] as String?)?.trim().isNotEmpty == true
              ? data['status'] as String
              : 'Submitted',
        );
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return list;
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'FirestoreInquiry.fetchHistory',
      );
      return const [];
    }
  }

  @override
  Future<InquirySubmission> submitInquiry(InquirySubmission inquiry) async {
    var user = _auth.currentUser;
    if (user == null) {
      final cred = await _auth.signInAnonymously();
      user = cred.user;
    }
    if (user == null) {
      throw const NetworkException(
        'Please sign in before submitting an inquiry.',
      );
    }

    final isDealer = inquiry.role == UserRole.dealer;
    final payload = {
      'userId': user.uid,
      'contactName': inquiry.contactName,
      'phone': inquiry.phone,
      'role': inquiry.role.name,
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
              'unitPricePerSqFt': item.tile.priceForRole(isDealer: isDealer),
            },
          )
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    final docRef = await _firestore.collection('inquiries').add(payload);
    return InquirySubmission(
      id: docRef.id,
      contactName: inquiry.contactName,
      phone: inquiry.phone,
      role: inquiry.role,
      items: inquiry.items,
      notes: inquiry.notes,
      createdAt: DateTime.now(),
    );
  }
}
