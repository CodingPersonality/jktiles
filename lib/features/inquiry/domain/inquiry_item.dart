import 'package:flutter/foundation.dart';

import '../../auth/domain/app_user.dart';
import '../../catalog/domain/tile_product.dart';

/// A single tile SKU and box quantity inside the user's quote/order inquiry.
@immutable
class InquiryItem {
  const InquiryItem({
    required this.tile,
    required this.boxes,
  });

  final TileProduct tile;
  final int boxes;

  double get totalSqFt => boxes * tile.coverageSqFtPerBox;

  double estimatedCost({required bool isDealer}) =>
      totalSqFt * tile.priceForRole(isDealer: isDealer);

  InquiryItem copyWith({int? boxes}) => InquiryItem(
        tile: tile,
        boxes: boxes ?? this.boxes,
      );
}

/// Submitted customer or dealer inquiry record.
@immutable
class InquirySubmission {
  const InquirySubmission({
    required this.id,
    required this.contactName,
    required this.phone,
    required this.role,
    required this.items,
    required this.notes,
    required this.createdAt,
    this.status = 'Submitted',
  });

  final String id;
  final String contactName;
  final String phone;
  final UserRole role;
  final List<InquiryItem> items;
  final String notes;
  final DateTime createdAt;
  final String status;

  int get totalBoxes => items.fold(0, (sum, item) => sum + item.boxes);
}
