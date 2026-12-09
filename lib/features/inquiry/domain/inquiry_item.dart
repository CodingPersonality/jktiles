import 'package:flutter/foundation.dart';

import '../../auth/domain/app_user.dart';
import '../../catalog/domain/tile_product.dart';

/// A single tile SKU, box quantity, and customizable rate inside a quote.
@immutable
class InquiryItem {
  const InquiryItem({
    required this.tile,
    required this.boxes,
    this.customRatePerSqFt,
  });

  final TileProduct tile;
  final int boxes;
  final double? customRatePerSqFt;

  double get effectiveRatePerSqFt => customRatePerSqFt ?? tile.ratePerSqFt;

  double get totalSqFt => boxes * tile.coverageSqFtPerBox;

  double get estimatedCost => totalSqFt * effectiveRatePerSqFt;

  InquiryItem copyWith({
    int? boxes,
    double? customRatePerSqFt,
  }) => InquiryItem(
    tile: tile,
    boxes: boxes ?? this.boxes,
    customRatePerSqFt: customRatePerSqFt ?? this.customRatePerSqFt,
  );
}

/// Submitted team quote / inquiry record.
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
