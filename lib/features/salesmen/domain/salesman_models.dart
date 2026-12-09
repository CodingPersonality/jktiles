import 'package:cloud_firestore/cloud_firestore.dart';

enum SalesmanRoleType {
  salesman('salesman', 'Salesman'),
  distributor('distributor', 'Distributor');

  const SalesmanRoleType(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  static SalesmanRoleType fromString(String? raw) {
    if (raw == 'distributor') return SalesmanRoleType.distributor;
    return SalesmanRoleType.salesman;
  }
}

enum LedgerEntryType {
  sale('sale', 'Sale'),
  payment('payment', 'Payment'),
  returnCredit('return', 'Return'),
  adjustment('adjustment', 'Credit Adj.');

  const LedgerEntryType(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  bool get increasesBalance => this == LedgerEntryType.sale;

  static LedgerEntryType fromString(String? raw) {
    switch (raw) {
      case 'payment':
        return LedgerEntryType.payment;
      case 'return':
        return LedgerEntryType.returnCredit;
      case 'adjustment':
        return LedgerEntryType.adjustment;
      case 'sale':
      default:
        return LedgerEntryType.sale;
    }
  }
}

DateTime _parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  }
  return fallback ?? DateTime.now();
}

class SalesmanProfile {
  const SalesmanProfile({
    required this.id,
    required this.name,
    required this.code,
    required this.roleType,
    required this.companyName,
    required this.phone,
    required this.territory,
    required this.email,
    required this.monthlyTargetInr,
    required this.isActive,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String code;
  final SalesmanRoleType roleType;
  final String companyName;
  final String phone;
  final String territory;
  final String email;
  final double monthlyTargetInr;
  final bool isActive;
  final DateTime updatedAt;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'JK';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  SalesmanProfile copyWith({
    String? id,
    String? name,
    String? code,
    SalesmanRoleType? roleType,
    String? companyName,
    String? phone,
    String? territory,
    String? email,
    double? monthlyTargetInr,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return SalesmanProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      roleType: roleType ?? this.roleType,
      companyName: companyName ?? this.companyName,
      phone: phone ?? this.phone,
      territory: territory ?? this.territory,
      email: email ?? this.email,
      monthlyTargetInr: monthlyTargetInr ?? this.monthlyTargetInr,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'name': name.trim(),
      'code': code.trim(),
      'roleType': roleType.firestoreValue,
      'companyName': companyName.trim(),
      'phone': phone.trim(),
      'territory': territory.trim(),
      'email': email.trim(),
      'monthlyTargetInr': monthlyTargetInr < 0 ? 0.0 : monthlyTargetInr,
      'isActive': isActive,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory SalesmanProfile.fromMap(String id, Map<String, dynamic> map) {
    return SalesmanProfile(
      id: id,
      name: (map['name'] as String?)?.trim() ?? 'Unnamed Partner',
      code: (map['code'] as String?)?.trim() ?? 'JK-SLM-00',
      roleType: SalesmanRoleType.fromString(map['roleType'] as String?),
      companyName: (map['companyName'] as String?)?.trim() ?? '',
      phone: (map['phone'] as String?)?.trim() ?? '',
      territory: (map['territory'] as String?)?.trim() ?? '',
      email: (map['email'] as String?)?.trim() ?? '',
      monthlyTargetInr: (map['monthlyTargetInr'] as num?)?.toDouble() ?? 0.0,
      isActive: map['isActive'] as bool? ?? true,
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }
}

class SalesmanLedgerEntry {
  const SalesmanLedgerEntry({
    required this.id,
    required this.salesmanId,
    required this.entryType,
    required this.referenceNo,
    required this.customerName,
    required this.tileSummary,
    required this.totalBoxes,
    required this.totalSqFt,
    required this.amountInr,
    required this.paymentMode,
    required this.notes,
    required this.createdByUid,
    required this.entryDate,
    required this.createdAt,
  });

  final String id;
  final String salesmanId;
  final LedgerEntryType entryType;
  final String referenceNo;
  final String customerName;
  final String tileSummary;
  final int totalBoxes;
  final double totalSqFt;
  final double amountInr;
  final String paymentMode;
  final String notes;
  final String createdByUid;
  final DateTime entryDate;
  final DateTime createdAt;

  double get signedImpact =>
      entryType.increasesBalance ? amountInr : -amountInr;

  SalesmanLedgerEntry copyWith({
    String? id,
    String? salesmanId,
    LedgerEntryType? entryType,
    String? referenceNo,
    String? customerName,
    String? tileSummary,
    int? totalBoxes,
    double? totalSqFt,
    double? amountInr,
    String? paymentMode,
    String? notes,
    String? createdByUid,
    DateTime? entryDate,
    DateTime? createdAt,
  }) {
    return SalesmanLedgerEntry(
      id: id ?? this.id,
      salesmanId: salesmanId ?? this.salesmanId,
      entryType: entryType ?? this.entryType,
      referenceNo: referenceNo ?? this.referenceNo,
      customerName: customerName ?? this.customerName,
      tileSummary: tileSummary ?? this.tileSummary,
      totalBoxes: totalBoxes ?? this.totalBoxes,
      totalSqFt: totalSqFt ?? this.totalSqFt,
      amountInr: amountInr ?? this.amountInr,
      paymentMode: paymentMode ?? this.paymentMode,
      notes: notes ?? this.notes,
      createdByUid: createdByUid ?? this.createdByUid,
      entryDate: entryDate ?? this.entryDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'salesmanId': salesmanId.trim(),
      'entryType': entryType.firestoreValue,
      'referenceNo': referenceNo.trim(),
      'customerName': customerName.trim(),
      'tileSummary': tileSummary.trim(),
      'totalBoxes': totalBoxes < 0 ? 0 : totalBoxes,
      'totalSqFt': totalSqFt < 0 ? 0.0 : totalSqFt,
      'amountInr': amountInr < 0 ? 0.0 : amountInr,
      'paymentMode': paymentMode.trim(),
      'notes': notes.trim(),
      'createdByUid': createdByUid.trim(),
      'entryDate': Timestamp.fromDate(entryDate),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory SalesmanLedgerEntry.fromMap(
    String id,
    Map<String, dynamic> map, {
    String? fallbackSalesmanId,
  }) {
    return SalesmanLedgerEntry(
      id: id,
      salesmanId:
          (map['salesmanId'] as String?)?.trim() ?? (fallbackSalesmanId ?? ''),
      entryType: LedgerEntryType.fromString(map['entryType'] as String?),
      referenceNo: (map['referenceNo'] as String?)?.trim() ?? '',
      customerName: (map['customerName'] as String?)?.trim() ?? '',
      tileSummary: (map['tileSummary'] as String?)?.trim() ?? '',
      totalBoxes: (map['totalBoxes'] as num?)?.toInt() ?? 0,
      totalSqFt: (map['totalSqFt'] as num?)?.toDouble() ?? 0.0,
      amountInr: (map['amountInr'] as num?)?.toDouble() ?? 0.0,
      paymentMode: (map['paymentMode'] as String?)?.trim() ?? '',
      notes: (map['notes'] as String?)?.trim() ?? '',
      createdByUid: (map['createdByUid'] as String?)?.trim() ?? '',
      entryDate: _parseDateTime(map['entryDate']),
      createdAt: _parseDateTime(map['createdAt']),
    );
  }
}

class LedgerEntryWithBalance {
  const LedgerEntryWithBalance({
    required this.entry,
    required this.runningBalanceInr,
  });

  final SalesmanLedgerEntry entry;
  final double runningBalanceInr;
}

class SalesmanLedgerSummary {
  const SalesmanLedgerSummary({
    required this.totalSalesInr,
    required this.totalPaymentsInr,
    required this.totalReturnsInr,
    required this.totalAdjustmentsInr,
    required this.balanceDueInr,
    required this.totalBoxes,
    required this.totalSqFt,
    required this.entryCount,
    required this.lastActivityDate,
  });

  const SalesmanLedgerSummary.empty()
    : totalSalesInr = 0,
      totalPaymentsInr = 0,
      totalReturnsInr = 0,
      totalAdjustmentsInr = 0,
      balanceDueInr = 0,
      totalBoxes = 0,
      totalSqFt = 0,
      entryCount = 0,
      lastActivityDate = null;

  final double totalSalesInr;
  final double totalPaymentsInr;
  final double totalReturnsInr;
  final double totalAdjustmentsInr;
  final double balanceDueInr;
  final int totalBoxes;
  final double totalSqFt;
  final int entryCount;
  final DateTime? lastActivityDate;

  double targetProgress(double monthlyTargetInr) {
    if (monthlyTargetInr <= 0) return 0;
    return (totalSalesInr / monthlyTargetInr).clamp(0.0, 1.0);
  }

  int targetPercent(double monthlyTargetInr) {
    if (monthlyTargetInr <= 0) return 0;
    return ((totalSalesInr / monthlyTargetInr) * 100).round();
  }

  /// Computes cumulative summary and running balances (returned newest-first).
  static (SalesmanLedgerSummary, List<LedgerEntryWithBalance>) compute(
    List<SalesmanLedgerEntry> entries,
  ) {
    if (entries.isEmpty) {
      return (const SalesmanLedgerSummary.empty(), const []);
    }

    final chronological = List<SalesmanLedgerEntry>.from(entries)
      ..sort((a, b) {
        final dateCmp = a.entryDate.compareTo(b.entryDate);
        if (dateCmp != 0) return dateCmp;
        final createdCmp = a.createdAt.compareTo(b.createdAt);
        if (createdCmp != 0) return createdCmp;
        return a.id.compareTo(b.id);
      });

    double sales = 0;
    double payments = 0;
    double returns = 0;
    double adjustments = 0;
    double running = 0;
    int boxes = 0;
    double sqFt = 0;

    final withBalance = <LedgerEntryWithBalance>[];
    for (final entry in chronological) {
      switch (entry.entryType) {
        case LedgerEntryType.sale:
          sales += entry.amountInr;
          boxes += entry.totalBoxes;
          sqFt += entry.totalSqFt;
        case LedgerEntryType.payment:
          payments += entry.amountInr;
        case LedgerEntryType.returnCredit:
          returns += entry.amountInr;
          boxes = (boxes - entry.totalBoxes).clamp(0, 1 << 30);
          sqFt = (sqFt - entry.totalSqFt).clamp(0.0, double.infinity);
        case LedgerEntryType.adjustment:
          adjustments += entry.amountInr;
      }
      running += entry.signedImpact;
      withBalance.add(
        LedgerEntryWithBalance(entry: entry, runningBalanceInr: running),
      );
    }

    final summary = SalesmanLedgerSummary(
      totalSalesInr: sales,
      totalPaymentsInr: payments,
      totalReturnsInr: returns,
      totalAdjustmentsInr: adjustments,
      balanceDueInr: running,
      totalBoxes: boxes,
      totalSqFt: sqFt,
      entryCount: chronological.length,
      lastActivityDate: chronological.last.entryDate,
    );

    return (summary, withBalance.reversed.toList());
  }
}
