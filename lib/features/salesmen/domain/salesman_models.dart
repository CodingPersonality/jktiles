import 'package:cloud_firestore/cloud_firestore.dart';

enum LedgerEntryType {
  sale('sale', 'Sale'),
  clearedSale('cleared_sale', 'Sale & Paid'),
  payment('payment', 'Payment'),
  returnCredit('return', 'Return'),
  adjustment('adjustment', 'Credit Adj.');

  const LedgerEntryType(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  bool get increasesBalance => this == LedgerEntryType.sale;

  bool get countsAsSale =>
      this == LedgerEntryType.sale || this == LedgerEntryType.clearedSale;

  bool get countsAsPayment =>
      this == LedgerEntryType.payment || this == LedgerEntryType.clearedSale;

  static LedgerEntryType fromString(String? raw) {
    switch (raw) {
      case 'cleared_sale':
        return LedgerEntryType.clearedSale;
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
    required this.companyName,
    required this.phone,
    required this.territory,
    required this.email,
    required this.monthlyTargetInr,
    required this.isActive,
    required this.updatedAt,
  });

  static const String roleTypeValue = 'salesman';

  final String id;
  final String name;
  final String code;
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
      'roleType': roleTypeValue,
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
      name: (map['name'] as String?)?.trim() ?? 'Unnamed Salesman',
      code: (map['code'] as String?)?.trim() ?? 'JK-SLM-00',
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

  double get signedImpact => switch (entryType) {
    LedgerEntryType.sale => amountInr,
    LedgerEntryType.clearedSale => 0.0,
    LedgerEntryType.payment ||
    LedgerEntryType.returnCredit ||
    LedgerEntryType.adjustment =>
      -amountInr,
  };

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

enum SalesmanReportPeriod {
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly'),
  customDate('Customize Date');

  const SalesmanReportPeriod(this.label);

  final String label;
}

class SalesmanPeriodReport {
  const SalesmanPeriodReport({
    required this.period,
    required this.rangeLabel,
    required this.totalSalesInr,
    required this.totalPaymentsInr,
    required this.totalReturnsInr,
    required this.totalAdjustmentsInr,
    required this.netBalanceInr,
    required this.totalBoxes,
    required this.totalSqFt,
    required this.saleCount,
    required this.entryCount,
  });

  final SalesmanReportPeriod period;
  final String rangeLabel;
  final double totalSalesInr;
  final double totalPaymentsInr;
  final double totalReturnsInr;
  final double totalAdjustmentsInr;
  final double netBalanceInr;
  final int totalBoxes;
  final double totalSqFt;
  final int saleCount;
  final int entryCount;
}

class SalesmanPeriodReports {
  const SalesmanPeriodReports({
    required this.weekly,
    required this.monthly,
    required this.yearly,
  });

  final SalesmanPeriodReport weekly;
  final SalesmanPeriodReport monthly;
  final SalesmanPeriodReport yearly;

  List<SalesmanPeriodReport> get all => [weekly, monthly, yearly];

  SalesmanPeriodReport byPeriod(SalesmanReportPeriod period) {
    return switch (period) {
      SalesmanReportPeriod.weekly => weekly,
      SalesmanReportPeriod.monthly => monthly,
      SalesmanReportPeriod.yearly => yearly,
      SalesmanReportPeriod.customDate => weekly,
    };
  }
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

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const _fullMonthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String _shortDayMonth(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    return '$day ${_monthNames[d.month - 1]}';
  }

  /// Computes personal Weekly (Mon-Sun), Monthly, and Yearly performance
  /// reports from a salesman's ledger entries relative to [now].
  static SalesmanPeriodReports computePeriodReports(
    List<SalesmanLedgerEntry> entries, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final weekStart = DateTime(ref.year, ref.month, ref.day)
        .subtract(Duration(days: ref.weekday - 1));
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 6,
      23,
      59,
      59,
      999,
    );

    final monthStart = DateTime(ref.year, ref.month, 1);
    final monthEnd = DateTime(ref.year, ref.month + 1, 0, 23, 59, 59, 999);

    final yearStart = DateTime(ref.year, 1, 1);
    final yearEnd = DateTime(ref.year, 12, 31, 23, 59, 59, 999);

    final weekRange =
        '${_shortDayMonth(weekStart)} – ${_shortDayMonth(weekEnd)} ${weekEnd.year}';
    final monthRange = '${_fullMonthNames[ref.month - 1]} ${ref.year}';
    final yearRange = 'Year ${ref.year}';

    SalesmanPeriodReport summarizePeriod(
      SalesmanReportPeriod period,
      String rangeLabel,
      DateTime start,
      DateTime end,
    ) {
      double sales = 0;
      double payments = 0;
      double returns = 0;
      double adjustments = 0;
      double net = 0;
      int boxes = 0;
      double sqFt = 0;
      int saleCount = 0;
      int entryCount = 0;

      for (final e in entries) {
        if (e.entryDate.isBefore(start) || e.entryDate.isAfter(end)) continue;
        entryCount++;
        switch (e.entryType) {
          case LedgerEntryType.sale:
            sales += e.amountInr;
            boxes += e.totalBoxes;
            sqFt += e.totalSqFt;
            saleCount++;
          case LedgerEntryType.clearedSale:
            sales += e.amountInr;
            payments += e.amountInr;
            boxes += e.totalBoxes;
            sqFt += e.totalSqFt;
            saleCount++;
          case LedgerEntryType.payment:
            payments += e.amountInr;
          case LedgerEntryType.returnCredit:
            returns += e.amountInr;
            boxes = (boxes - e.totalBoxes).clamp(0, 1 << 30);
            sqFt = (sqFt - e.totalSqFt).clamp(0.0, double.infinity);
          case LedgerEntryType.adjustment:
            adjustments += e.amountInr;
        }
        net += e.signedImpact;
      }

      return SalesmanPeriodReport(
        period: period,
        rangeLabel: rangeLabel,
        totalSalesInr: sales,
        totalPaymentsInr: payments,
        totalReturnsInr: returns,
        totalAdjustmentsInr: adjustments,
        netBalanceInr: net,
        totalBoxes: boxes,
        totalSqFt: sqFt,
        saleCount: saleCount,
        entryCount: entryCount,
      );
    }

    return SalesmanPeriodReports(
      weekly: summarizePeriod(
        SalesmanReportPeriod.weekly,
        weekRange,
        weekStart,
        weekEnd,
      ),
      monthly: summarizePeriod(
        SalesmanReportPeriod.monthly,
        monthRange,
        monthStart,
        monthEnd,
      ),
      yearly: summarizePeriod(
        SalesmanReportPeriod.yearly,
        yearRange,
        yearStart,
        yearEnd,
      ),
    );
  }

  /// Computes a personal report for a custom date range (`From` [startDate] `To` [endDate]).
  static SalesmanPeriodReport computeCustomRangeReport(
    List<SalesmanLedgerEntry> entries, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final normalizedStart = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );
    final normalizedEnd = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    );
    final start = normalizedStart.isAfter(normalizedEnd)
        ? DateTime(endDate.year, endDate.month, endDate.day)
        : normalizedStart;
    final end = normalizedStart.isAfter(normalizedEnd)
        ? DateTime(
            startDate.year,
            startDate.month,
            startDate.day,
            23,
            59,
            59,
            999,
          )
        : normalizedEnd;

    final rangeLabel = start.year == end.year
        ? '${_shortDayMonth(start)} – ${_shortDayMonth(end)} ${end.year}'
        : '${_shortDayMonth(start)} ${start.year} – ${_shortDayMonth(end)} ${end.year}';

    double sales = 0;
    double payments = 0;
    double returns = 0;
    double adjustments = 0;
    double net = 0;
    int boxes = 0;
    double sqFt = 0;
    int saleCount = 0;
    int entryCount = 0;

    for (final e in entries) {
      if (e.entryDate.isBefore(start) || e.entryDate.isAfter(end)) continue;
      entryCount++;
      switch (e.entryType) {
        case LedgerEntryType.sale:
          sales += e.amountInr;
          boxes += e.totalBoxes;
          sqFt += e.totalSqFt;
          saleCount++;
        case LedgerEntryType.clearedSale:
          sales += e.amountInr;
          payments += e.amountInr;
          boxes += e.totalBoxes;
          sqFt += e.totalSqFt;
          saleCount++;
        case LedgerEntryType.payment:
          payments += e.amountInr;
        case LedgerEntryType.returnCredit:
          returns += e.amountInr;
          boxes = (boxes - e.totalBoxes).clamp(0, 1 << 30);
          sqFt = (sqFt - e.totalSqFt).clamp(0.0, double.infinity);
        case LedgerEntryType.adjustment:
          adjustments += e.amountInr;
      }
      net += e.signedImpact;
    }

    return SalesmanPeriodReport(
      period: SalesmanReportPeriod.customDate,
      rangeLabel: rangeLabel,
      totalSalesInr: sales,
      totalPaymentsInr: payments,
      totalReturnsInr: returns,
      totalAdjustmentsInr: adjustments,
      netBalanceInr: net,
      totalBoxes: boxes,
      totalSqFt: sqFt,
      saleCount: saleCount,
      entryCount: entryCount,
    );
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
        case LedgerEntryType.clearedSale:
          sales += entry.amountInr;
          payments += entry.amountInr;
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
