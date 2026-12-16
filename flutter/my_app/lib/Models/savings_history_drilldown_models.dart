// ─────────────────────────────────────────────────────────────
//  savings_history_drilldown_models.dart
//  Models for the hierarchical GET /api/v1/savings/history API:
//    level "types"     -> schemeType totals (no params)
//    level "schemes"   -> ?schemeType=daily|monthly|anytime
//    level "instances" -> ?schemeType=...&schemeId=... (transactions
//                         are embedded inside each instance)
// ─────────────────────────────────────────────────────────────

/// One row of the "types" level: totals per schemeType.
class HistorySchemeType {
  final String schemeType;
  final String schemeTypeLabel;
  final int schemeCount;
  final double totalSavedAmount;
  final double totalGold;

  const HistorySchemeType({
    required this.schemeType,
    required this.schemeTypeLabel,
    required this.schemeCount,
    required this.totalSavedAmount,
    required this.totalGold,
  });

  factory HistorySchemeType.fromJson(Map<String, dynamic> json) {
    return HistorySchemeType(
      schemeType: (json['schemeType'] ?? '').toString().toLowerCase(),
      schemeTypeLabel: (json['schemeTypeLabel'] ?? '').toString(),
      schemeCount: _toInt(json['schemeCount']),
      totalSavedAmount: _toDouble(json['totalSavedAmount']),
      totalGold: _toDouble(json['totalGold']),
    );
  }
}

/// One row of the "schemes" level: a scheme the user has savings in.
class HistoryScheme {
  /// Mongo _id of the scheme.
  final String schemeId;

  /// Display code, e.g. "SCH-2026-0021".
  final String schemeCode;
  final String schemeName;
  final String assetType;
  final String purity;
  final int schemeCount;
  final double totalSavedAmount;
  final double totalGold;

  const HistoryScheme({
    required this.schemeId,
    required this.schemeCode,
    required this.schemeName,
    required this.assetType,
    required this.purity,
    required this.schemeCount,
    required this.totalSavedAmount,
    required this.totalGold,
  });

  factory HistoryScheme.fromJson(Map<String, dynamic> json) {
    return HistoryScheme(
      schemeId: (json['schemeId'] ?? '').toString(),
      schemeCode: (json['schemeCode'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      assetType: (json['assetType'] ?? '').toString(),
      purity: (json['purity'] ?? '').toString(),
      schemeCount: _toInt(json['schemeCount']),
      totalSavedAmount: _toDouble(json['totalSavedAmount']),
      totalGold: _toDouble(json['totalGold']),
    );
  }
}

/// One embedded transaction inside an instance.
class HistoryTransaction {
  final String id;
  final String transactionId;
  final double amount;
  final double grams;
  final double bonusGrams;
  final double? goldRate;
  final double discountPercentage;
  final double discountAmount;
  final String paymentMethod;
  final String cycleKey;
  final DateTime? createdAt;

  const HistoryTransaction({
    required this.id,
    required this.transactionId,
    required this.amount,
    required this.grams,
    required this.bonusGrams,
    required this.goldRate,
    required this.discountPercentage,
    required this.discountAmount,
    required this.paymentMethod,
    required this.cycleKey,
    required this.createdAt,
  });

  factory HistoryTransaction.fromJson(Map<String, dynamic> json) {
    return HistoryTransaction(
      id: (json['_id'] ?? '').toString(),
      transactionId: (json['transactionId'] ?? '').toString(),
      amount: _toDouble(json['amount']),
      grams: _toDouble(json['grams']),
      bonusGrams: _toDouble(json['bonusGrams']),
      goldRate: json['goldRate'] == null
          ? null
          : _toDouble(json['goldRate']),
      discountPercentage: _toDouble(json['discountPercentage']),
      discountAmount: _toDouble(json['discountAmount']),
      paymentMethod: (json['paymentMethod'] ?? '').toString(),
      cycleKey: (json['cycleKey'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
    );
  }
}

/// One row of the "instances" level: a single enrollment
/// ("Monthly Scheme N", a daily savings, ...) with its transactions.
class HistoryInstance {
  /// UserSavings Mongo _id.
  final String userSavingsObjectId;

  /// Display id, e.g. "SAV000008".
  final String savingsId;

  /// "Monthly Scheme N" number (monthly schemes only).
  final int? instanceNo;
  final String schemeName;
  final String status;
  final String statusLabel;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final double totalSavedAmount;
  final double totalGold;
  final double totalDiscount;
  final List<HistoryTransaction> transactions;

  const HistoryInstance({
    required this.userSavingsObjectId,
    required this.savingsId,
    required this.instanceNo,
    required this.schemeName,
    required this.status,
    required this.statusLabel,
    required this.joinedAt,
    required this.maturityDate,
    required this.totalSavedAmount,
    required this.totalGold,
    required this.totalDiscount,
    required this.transactions,
  });

  factory HistoryInstance.fromJson(Map<String, dynamic> json) {
    return HistoryInstance(
      userSavingsObjectId: (json['userSavingsObjectId'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: _toNullableInt(json['instanceNo']),
      schemeName: (json['schemeName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      joinedAt: DateTime.tryParse((json['joinedAt'] ?? '').toString()),
      maturityDate: DateTime.tryParse((json['maturityDate'] ?? '').toString()),
      totalSavedAmount: _toDouble(json['totalSavedAmount']),
      totalGold: _toDouble(json['totalGold']),
      totalDiscount: _toDouble(json['totalDiscount']),
      transactions: (json['transactions'] as List<dynamic>? ?? [])
          .map((e) => HistoryTransaction.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Whole response of GET /api/v1/savings/history. Only the list matching
/// [level] is filled; the others stay empty.
class SavingsHistoryDrilldown {
  final String level;
  final List<HistorySchemeType> types;
  final List<HistoryScheme> schemes;
  final List<HistoryInstance> instances;

  const SavingsHistoryDrilldown({
    required this.level,
    required this.types,
    required this.schemes,
    required this.instances,
  });

  factory SavingsHistoryDrilldown.fromJson(Map<String, dynamic> json) {
    final level = (json['level'] ?? '').toString().toLowerCase();
    final data = (json['data'] as List<dynamic>? ?? []);

    return SavingsHistoryDrilldown(
      level: level,
      types: level == 'types'
          ? data
                .map((e) => HistorySchemeType.fromJson(e as Map<String, dynamic>))
                .toList()
          : const [],
      schemes: level == 'schemes'
          ? data
                .map((e) => HistoryScheme.fromJson(e as Map<String, dynamic>))
                .toList()
          : const [],
      instances: level == 'instances'
          ? data
                .map((e) => HistoryInstance.fromJson(e as Map<String, dynamic>))
                .toList()
          : const [],
    );
  }
}

// ── helpers shared by the models above ──
double _toDouble(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

int? _toNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}
