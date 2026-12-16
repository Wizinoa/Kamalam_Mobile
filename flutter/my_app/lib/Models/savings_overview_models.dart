/// Scheme product row from GET /api/v1/savings/overview?schemeType=...
/// (level "schemes"). Instances come from the flat /savings/summary list,
/// filtered by schemeObjectId — the overview "instances" level is not
/// needed for the dashboard cards.
class SavingsOverviewScheme {
  final String schemeId; // scheme Mongo _id
  final String schemeCode; // e.g. SCH-2026-0021
  final String schemeName; // product name, e.g. "Monthly Scheme"
  final String assetType;
  final String purity;
  final int durationMonths;
  final int schemeCount;
  final double totalSavedAmount;
  final double totalGold;

  const SavingsOverviewScheme({
    required this.schemeId,
    required this.schemeCode,
    required this.schemeName,
    required this.assetType,
    required this.purity,
    required this.durationMonths,
    required this.schemeCount,
    required this.totalSavedAmount,
    required this.totalGold,
  });

  factory SavingsOverviewScheme.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

    return SavingsOverviewScheme(
      schemeId: (json['schemeId'] ?? '').toString(),
      schemeCode: (json['schemeCode'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      assetType: (json['assetType'] ?? '').toString(),
      purity: (json['purity'] ?? '').toString(),
      durationMonths: toNum(json['durationMonths']).toInt(),
      schemeCount: toNum(json['schemeCount']).toInt(),
      totalSavedAmount: toNum(json['totalSavedAmount']).toDouble(),
      totalGold: toNum(json['totalGold']).toDouble(),
    );
  }
}

/// One savings instance row from
/// GET /api/v1/savings/overview?schemeType=...&schemeId=...
/// (level "instances") — e.g. "Monthly Scheme 1", "Monthly Scheme 2".
class SavingsOverviewInstance {
  final String userSavingsObjectId; // UserSavings Mongo _id
  final String savingsId; // e.g. SAV000008
  final int instanceNo;
  final String schemeName; // e.g. "Monthly Scheme 1"
  final String status;
  final String statusLabel;
  final double totalSavedAmount;
  final double totalGold;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final int remainingMonths;
  final bool canDeposit;
  final bool paidThisMonth;
  final bool canPayThisMonth;
  final String claimMessage;

  const SavingsOverviewInstance({
    required this.userSavingsObjectId,
    required this.savingsId,
    required this.instanceNo,
    required this.schemeName,
    required this.status,
    required this.statusLabel,
    required this.totalSavedAmount,
    required this.totalGold,
    required this.joinedAt,
    required this.maturityDate,
    required this.remainingMonths,
    required this.canDeposit,
    required this.paidThisMonth,
    required this.canPayThisMonth,
    required this.claimMessage,
  });

  factory SavingsOverviewInstance.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    int toInt(dynamic v) => toNum(v).toInt();
    bool toBool(dynamic v) => v == true;
    DateTime? toDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v')?.toLocal();
    }

    return SavingsOverviewInstance(
      userSavingsObjectId: (json['userSavingsObjectId'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: toInt(json['instanceNo']),
      schemeName: (json['schemeName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      totalSavedAmount: toNum(json['totalSavedAmount']).toDouble(),
      totalGold: toNum(json['totalGold']).toDouble(),
      joinedAt: toDate(json['joinedAt']),
      maturityDate: toDate(json['maturityDate']),
      remainingMonths: toInt(json['remainingMonths']),
      canDeposit: toBool(json['canDeposit']),
      paidThisMonth: toBool(json['paidThisMonth']),
      canPayThisMonth: toBool(json['canPayThisMonth']),
      claimMessage: (json['claimMessage'] ?? '').toString(),
    );
  }
}
