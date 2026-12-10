import 'package:flutter/foundation.dart';

import '../../auth/domain/app_user.dart';
import '../../catalog/domain/tile_product.dart';

/// Formats a sequential database quote ID like `QT-2026-01`, `QT-2026-02`, ...
String formatSequentialQuoteNumber(int year, int sequence) =>
    'QT-$year-${sequence.toString().padLeft(2, '0')}';

/// Formats a temporary offline quote ID like `QT-2026-TMP-01` until synced.
String formatTempQuoteNumber(int year, int tempSequence) =>
    'QT-$year-TMP-${tempSequence.toString().padLeft(2, '0')}';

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

  Map<String, dynamic> toJson() => {
    'tileId': tile.id,
    'tileName': tile.name,
    'sku': tile.sku,
    'sizeLabel': tile.sizeLabel,
    'widthMm': tile.widthMm,
    'heightMm': tile.heightMm,
    'tilesPerBox': tile.tilesPerBox,
    'coverageSqFtPerBox': tile.coverageSqFtPerBox,
    'finish': tile.finish.name,
    'colorName': tile.colorName,
    'ratePerSqFt': tile.ratePerSqFt,
    'primaryColorHex': tile.primaryColorHex,
    'veinColorHex': tile.veinColorHex,
    'boxes': boxes,
    if (tile.imageUrls.isNotEmpty) 'imageUrl': tile.imageUrls.first,
    if (customRatePerSqFt != null) 'customRatePerSqFt': customRatePerSqFt,
    if (customSqFt != null) 'customSqFt': customSqFt,
  };

  factory InquiryItem.fromJson(Map<String, dynamic> json) {
    final finishName = json['finish'] as String? ?? 'matte';
    final finish = TileFinish.values.firstWhere(
      (f) => f.name == finishName,
      orElse: () => TileFinish.matte,
    );
    final rawImageUrl = (json['imageUrl'] as String?)?.trim() ?? '';
    final tile = TileProduct(
      id: json['tileId'] as String? ?? '',
      name: json['tileName'] as String? ?? 'Tile',
      sku: json['sku'] as String? ?? '',
      category: TileCategory.floor,
      rooms: const [TileRoom.livingRoom],
      sizeLabel: json['sizeLabel'] as String? ?? '',
      widthMm: (json['widthMm'] as num?)?.toInt() ?? 600,
      heightMm: (json['heightMm'] as num?)?.toInt() ?? 600,
      tilesPerBox: (json['tilesPerBox'] as num?)?.toInt() ?? 1,
      coverageSqFtPerBox:
          (json['coverageSqFtPerBox'] as num?)?.toDouble() ?? 15.5,
      finish: finish,
      colorName: json['colorName'] as String? ?? '',
      ratePerSqFt: (json['ratePerSqFt'] as num?)?.toDouble() ?? 0.0,
      inStock: true,
      primaryColorHex: (json['primaryColorHex'] as num?)?.toInt() ?? 0xFFF3EFE6,
      veinColorHex: (json['veinColorHex'] as num?)?.toInt() ?? 0xFF7A5E46,
      description: '',
      imageUrls: rawImageUrl.isEmpty ? const [] : [rawImageUrl],
    );
    return InquiryItem(
      tile: tile,
      boxes: (json['boxes'] as num?)?.toInt() ?? 1,
      customRatePerSqFt: (json['customRatePerSqFt'] as num?)?.toDouble(),
      customSqFt: (json['customSqFt'] as num?)?.toDouble(),
    );
  }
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
    this.userId = '',
    this.userName = '',
    this.status = 'Submitted',
    this.quoteNumber = '',
    this.sequenceNumber,
    this.isPendingSync = false,
    this.addedToTransactions = false,
    this.transactionSalesmanId = '',
    this.transactionSalesmanName = '',
    this.transactionPaymentMode = '',
    this.addedToTransactionsAt,
  });

  final String id;
  final String contactName;
  final String phone;
  final UserRole role;
  final List<InquiryItem> items;
  final String notes;
  final DateTime createdAt;
  final String userId;
  final String userName;
  final String status;
  final String quoteNumber;
  final int? sequenceNumber;
  final bool isPendingSync;
  final bool addedToTransactions;
  final String transactionSalesmanId;
  final String transactionSalesmanName;
  final String transactionPaymentMode;
  final DateTime? addedToTransactionsAt;

  int get totalBoxes => items.fold(0, (sum, item) => sum + item.boxes);

  String get displayQuoteNumber {
    if (quoteNumber.trim().isNotEmpty) return quoteNumber.trim();
    if (sequenceNumber != null && sequenceNumber! > 0) {
      return formatSequentialQuoteNumber(createdAt.year, sequenceNumber!);
    }
    final digits = id.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    final tail = digits.length >= 2
        ? digits.substring(digits.length - 2).toUpperCase()
        : digits.toUpperCase().padLeft(2, '0');
    return 'QT-${createdAt.year}-$tail';
  }

  InquirySubmission copyWith({
    String? id,
    String? userId,
    String? userName,
    String? quoteNumber,
    int? sequenceNumber,
    bool? isPendingSync,
    bool? addedToTransactions,
    String? transactionSalesmanId,
    String? transactionSalesmanName,
    String? transactionPaymentMode,
    DateTime? addedToTransactionsAt,
  }) => InquirySubmission(
    id: id ?? this.id,
    contactName: contactName,
    phone: phone,
    role: role,
    items: items,
    notes: notes,
    createdAt: createdAt,
    userId: userId ?? this.userId,
    userName: userName ?? this.userName,
    status: status,
    quoteNumber: quoteNumber ?? this.quoteNumber,
    sequenceNumber: sequenceNumber ?? this.sequenceNumber,
    isPendingSync: isPendingSync ?? this.isPendingSync,
    addedToTransactions: addedToTransactions ?? this.addedToTransactions,
    transactionSalesmanId: transactionSalesmanId ?? this.transactionSalesmanId,
    transactionSalesmanName:
        transactionSalesmanName ?? this.transactionSalesmanName,
    transactionPaymentMode:
        transactionPaymentMode ?? this.transactionPaymentMode,
    addedToTransactionsAt: addedToTransactionsAt ?? this.addedToTransactionsAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'contactName': contactName,
    'phone': phone,
    'role': role.name,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'userId': userId,
    'userName': userName,
    'status': status,
    'quoteNumber': quoteNumber,
    if (sequenceNumber != null) 'sequenceNumber': sequenceNumber,
    'isPendingSync': isPendingSync,
    'addedToTransactions': addedToTransactions,
    if (transactionSalesmanId.isNotEmpty)
      'transactionSalesmanId': transactionSalesmanId,
    if (transactionSalesmanName.isNotEmpty)
      'transactionSalesmanName': transactionSalesmanName,
    if (transactionPaymentMode.isNotEmpty)
      'transactionPaymentMode': transactionPaymentMode,
    if (addedToTransactionsAt != null)
      'addedToTransactionsAt': addedToTransactionsAt!.toIso8601String(),
    'items': items.map((e) => e.toJson()).toList(),
  };

  factory InquirySubmission.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return InquirySubmission(
      id: json['id'] as String? ?? '',
      contactName: json['contactName'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      role: UserRole.fromString(json['role'] as String?),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(InquiryItem.fromJson)
          .toList(),
      notes: json['notes'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      status: json['status'] as String? ?? 'Submitted',
      quoteNumber: json['quoteNumber'] as String? ?? '',
      sequenceNumber: (json['sequenceNumber'] as num?)?.toInt(),
      isPendingSync: json['isPendingSync'] as bool? ?? false,
      addedToTransactions: json['addedToTransactions'] as bool? ?? false,
      transactionSalesmanId: json['transactionSalesmanId'] as String? ?? '',
      transactionSalesmanName: json['transactionSalesmanName'] as String? ?? '',
      transactionPaymentMode: json['transactionPaymentMode'] as String? ?? '',
      addedToTransactionsAt: json['addedToTransactionsAt'] is String
          ? DateTime.tryParse(json['addedToTransactionsAt'] as String)
          : null,
    );
  }
}
