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
    this.customSqFt,
  });

  final TileProduct tile;
  final int boxes;
  final double? customRatePerSqFt;
  final double? customSqFt;

  double get effectiveRatePerSqFt => customRatePerSqFt ?? tile.ratePerSqFt;

  double get totalSqFt => customSqFt ?? (boxes * tile.coverageSqFtPerBox);

  double get estimatedCost => totalSqFt * effectiveRatePerSqFt;

  InquiryItem copyWith({
    int? boxes,
    double? customRatePerSqFt,
    bool clearCustomRate = false,
    double? customSqFt,
    bool clearCustomSqFt = false,
  }) => InquiryItem(
    tile: tile,
    boxes: boxes ?? this.boxes,
    customRatePerSqFt: clearCustomRate
        ? null
        : (customRatePerSqFt ?? this.customRatePerSqFt),
    customSqFt: clearCustomSqFt ? null : (customSqFt ?? this.customSqFt),
  );
}

/// Breaks down a GST-inclusive grand total (e.g. 18% GST) into taxable value,
/// CGST (9%), and SGST (9%) so total UI and Quote PDF share identical math.
@immutable
class GstInclusiveBreakdown {
  const GstInclusiveBreakdown({
    required this.taxableAmount,
    required this.totalGst,
    required this.cgst,
    required this.sgst,
    required this.grandTotal,
    required this.gstPercent,
  });

  factory GstInclusiveBreakdown.fromGrossTotal(
    double grossTotal, {
    int gstPercent = 18,
  }) {
    final safeGross = grossTotal.isFinite && grossTotal > 0 ? grossTotal : 0.0;
    final rate = gstPercent / 100.0;
    final taxable = rate > 0 ? safeGross / (1.0 + rate) : safeGross;
    final gst = safeGross - taxable;
    final half = gst / 2.0;
    return GstInclusiveBreakdown(
      taxableAmount: taxable,
      totalGst: gst,
      cgst: half,
      sgst: half,
      grandTotal: safeGross,
      gstPercent: gstPercent,
    );
  }

  final double taxableAmount;
  final double totalGst;
  final double cgst;
  final double sgst;
  final double grandTotal;
  final int gstPercent;

  String get halfRateLabel {
    final half = gstPercent / 2.0;
    return half == half.roundToDouble()
        ? half.toInt().toString()
        : half.toStringAsFixed(1);
  }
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
