import 'package:my_app/Models/savings_common_models.dart';

/// GET /api/v1/savings/summary response wrapper.
/// `joinTabs` counts are computed BEFORE join/status filters are applied.
class SavingsSummaryResponse {
  final bool success;
  final List<SavingsJoinTab> joinTabs;
  final List<SavingsSummaryModel> data;

  const SavingsSummaryResponse({
    required this.success,
    required this.joinTabs,
    required this.data,
  });

  factory SavingsSummaryResponse.fromJson(Map<String, dynamic> json) {
    final list = (json['data'] as List<dynamic>? ?? []);
    return SavingsSummaryResponse(
      success: json['success'] == true,
      joinTabs: SavingsJoinTab.listFrom(json['joinTabs']),
      data: list
          .whereType<Map<String, dynamic>>()
          .map(SavingsSummaryModel.fromJson)
          .toList(),
    );
  }
}

class SavingsSummaryModel {
  final String userId;
  final String name;
  final String savingsId;

  /// UserSavings Mongo _id — send this as `savingsId` to
  /// POST /deposit/create to pay THIS monthly instance again.
  final String userSavingsObjectId;

  /// "Monthly Scheme N" number (monthly schemes only).
  final int? instanceNo;

  /// True when this instance already paid in the current calendar month.
  final bool paidThisMonth;

  /// Backend flag: scheme still accepts payments AND this instance
  /// hasn't paid this month. False -> hide/disable Pay.
  final bool canPayThisMonth;

  final String status;

  final String assetType;
  final String schemeName;
  final String schemeId;
  final String purity;

  /// Scheme product Mongo _id — matches /savings/overview schemeId and
  /// is used to group monthly instances under their scheme name.
  final String schemeObjectId;

  /// 'daily' | 'monthly' | 'anytime' (when the API sends it).
  final String schemeType;

  final double totalSavedAmount;
  final double totalGoldAccumulated;

  final double benefitEarned;
  final double rewardsEarned;
  final double totalGoldSaved;

  final double targetAmount;
  final double targetWeight;
  final double targetAchievedPercentage;

  final DateTime startDate;

  // ── join / cycle fields (new savings API) ──
  /// 1 = first time joined, 2 = second time, ...
  final int joinNo;
  final String joinLabel;
  final int cycleNo;
  final String cycleLabel;

  /// True for the latest cycle of this scheme; false = previous cycle
  /// (still returned inside `history` of level-3 responses).
  final bool isCurrentCycle;

  /// Backend action flags.
  final bool canDeposit;
  final bool canClaim;
  final bool isClosed;
  final bool isClaimed;
  final String claimMessage;
  final SavingsClaimInfo? claimInfo;

  // ── display labels / schedule fields ──
  final String schemeTypeLabel;
  final String assetLabel;
  final String purityLabel;
  final int durationMonths;
  final DateTime? maturityDate;
  final int remainingMonths;
  final int remainingDays;
  final bool isMatured;

  SavingsSummaryModel({
    required this.userId,
    required this.name,
    required this.savingsId,
    this.userSavingsObjectId = '',
    this.instanceNo,
    this.paidThisMonth = false,
    this.canPayThisMonth = true,
    required this.status,
    required this.assetType,
    required this.schemeName,
    required this.schemeId,
    required this.purity,
    this.schemeObjectId = '',
    this.schemeType = '',
    required this.totalSavedAmount,
    required this.totalGoldAccumulated,
    required this.benefitEarned,
    required this.rewardsEarned,
    required this.totalGoldSaved,
    required this.targetAmount,
    required this.targetWeight,
    required this.targetAchievedPercentage,
    required this.startDate,
    this.joinNo = 0,
    this.joinLabel = '',
    this.cycleNo = 0,
    this.cycleLabel = '',
    this.isCurrentCycle = true,
    this.canDeposit = false,
    this.canClaim = false,
    this.isClosed = false,
    this.isClaimed = false,
    this.claimMessage = '',
    this.claimInfo,
    this.schemeTypeLabel = '',
    this.assetLabel = '',
    this.purityLabel = '',
    this.durationMonths = 0,
    this.maturityDate,
    this.remainingMonths = 0,
    this.remainingDays = 0,
    this.isMatured = false,
  });

  factory SavingsSummaryModel.fromJson(
    Map<String, dynamic> json,
  ) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    int toInt(dynamic v) => toNum(v).toInt();
    DateTime? toDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v')?.toLocal();
    }

    return SavingsSummaryModel(
      userId: json["userId"] ?? "",

      name: json["name"] ?? "",

      savingsId: json["savingsId"] ?? "",

      userSavingsObjectId: json["userSavingsObjectId"] ?? "",

      instanceNo: json["instanceNo"] == null
          ? null
          : int.tryParse(json["instanceNo"].toString()),

      paidThisMonth: json["paidThisMonth"] == true,

      canPayThisMonth: json["canPayThisMonth"] != false,

      status: json["status"] ?? "",

      assetType: json["assetType"] ?? "",

      schemeName: json["schemeName"] ?? "",

      schemeId: json["schemeId"] ?? "",

      purity: json["purity"] ?? "",

      schemeObjectId: json["schemeObjectId"] ?? "",

      schemeType: json["schemeType"] ?? "",

      totalSavedAmount:
          toNum(json["totalSavedAmount"]).toDouble(),

      totalGoldAccumulated:
          toNum(json["totalGoldAccumulated"] ?? json["totalGoldSaved"])
              .toDouble(),

      benefitEarned:
          toNum(json["benefitEarned"]).toDouble(),

      rewardsEarned:
          toNum(json["rewardsEarned"]).toDouble(),

      totalGoldSaved:
          toNum(json["totalGoldSaved"]).toDouble(),

      targetAmount:
          toNum(json["targetAmount"]).toDouble(),

      targetWeight:
          toNum(json["targetWeight"]).toDouble(),

      targetAchievedPercentage:
          toNum(json["targetAchievedPercentage"]).toDouble(),

      startDate: toDate(json["startDate"] ?? json["joinedAt"]) ??
          DateTime.now(),

      joinNo: toInt(json["joinNo"]),
      joinLabel: (json["joinLabel"] ?? '').toString(),
      cycleNo: toInt(json["cycleNo"]),
      cycleLabel: (json["cycleLabel"] ?? json["joinLabel"] ?? '').toString(),
      isCurrentCycle: json["isCurrentCycle"] != false,
      canDeposit: json["canDeposit"] == true,
      canClaim: json["canClaim"] == true,
      isClosed: json["isClosed"] == true,
      isClaimed: json["isClaimed"] == true,
      claimMessage: (json["claimMessage"] ?? '').toString(),
      claimInfo: SavingsClaimInfo.maybeFrom(json["claimInfo"]),
      schemeTypeLabel: (json["schemeTypeLabel"] ?? '').toString(),
      assetLabel: (json["assetLabel"] ?? '').toString(),
      purityLabel: (json["purityLabel"] ?? '').toString(),
      durationMonths: toInt(json["durationMonths"]),
      maturityDate: toDate(json["maturityDate"]),
      remainingMonths: toInt(json["remainingMonths"]),
      remainingDays: toInt(json["remainingDays"]),
      isMatured: json["isMatured"] == true,
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  GET /api/v1/savings/:savingsId/details
// ─────────────────────────────────────────────────────────────
class SavingsDetailsModel {
  final String userId;
  final String customerName;
  final String savingsId;
  final int? instanceNo;
  final int joinNo;
  final String joinLabel;
  final String status;
  final String statusLabel;
  final bool canDeposit;
  final bool paidThisMonth;
  final bool canPayThisMonth;
  final bool canClaim;
  final bool isClosed;
  final bool isClaimed;
  final String claimMessage;
  final SavingsClaimInfo? claimInfo;
  final String schemeId;
  final String schemeName;
  final String schemeType;
  final String schemeTypeLabel;
  final String assetType;
  final String purity;
  final String purityLabel;
  final String assetLabel;
  final int durationMonths;
  final double weightSaved;
  final double benefitEarned;
  final double rewardsEarned;
  final double totalGoldSaved;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final int remainingMonths;
  final int remainingDays;
  final bool isMatured;
  final double targetAchievedPercentage;
  final double targetAmount;
  final double savedAmount;
  final double remainingAmount;

  const SavingsDetailsModel({
    required this.userId,
    required this.customerName,
    required this.savingsId,
    required this.instanceNo,
    required this.joinNo,
    required this.joinLabel,
    required this.status,
    required this.statusLabel,
    required this.canDeposit,
    required this.paidThisMonth,
    required this.canPayThisMonth,
    required this.canClaim,
    required this.isClosed,
    required this.isClaimed,
    required this.claimMessage,
    required this.claimInfo,
    required this.schemeId,
    required this.schemeName,
    required this.schemeType,
    required this.schemeTypeLabel,
    required this.assetType,
    required this.purity,
    required this.purityLabel,
    required this.assetLabel,
    required this.durationMonths,
    required this.weightSaved,
    required this.benefitEarned,
    required this.rewardsEarned,
    required this.totalGoldSaved,
    required this.joinedAt,
    required this.maturityDate,
    required this.remainingMonths,
    required this.remainingDays,
    required this.isMatured,
    required this.targetAchievedPercentage,
    required this.targetAmount,
    required this.savedAmount,
    required this.remainingAmount,
  });

  factory SavingsDetailsModel.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    int toInt(dynamic v) => toNum(v).toInt();
    DateTime? toDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v')?.toLocal();
    }

    return SavingsDetailsModel(
      userId: (json['userId'] ?? '').toString(),
      customerName: (json['customerName'] ?? json['name'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: json['instanceNo'] == null
          ? null
          : int.tryParse('${json['instanceNo']}'),
      joinNo: toInt(json['joinNo']),
      joinLabel: (json['joinLabel'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      canDeposit: json['canDeposit'] == true,
      paidThisMonth: json['paidThisMonth'] == true,
      canPayThisMonth: json['canPayThisMonth'] == true,
      canClaim: json['canClaim'] == true,
      isClosed: json['isClosed'] == true,
      isClaimed: json['isClaimed'] == true,
      claimMessage: (json['claimMessage'] ?? '').toString(),
      claimInfo: SavingsClaimInfo.maybeFrom(json['claimInfo']),
      schemeId: (json['schemeId'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      schemeType: (json['schemeType'] ?? '').toString(),
      schemeTypeLabel: (json['schemeTypeLabel'] ?? '').toString(),
      assetType: (json['assetType'] ?? '').toString(),
      purity: (json['purity'] ?? '').toString(),
      purityLabel: (json['purityLabel'] ?? '').toString(),
      assetLabel: (json['assetLabel'] ?? '').toString(),
      durationMonths: toInt(json['durationMonths']),
      weightSaved: toNum(json['weightSaved']).toDouble(),
      benefitEarned: toNum(json['benefitEarned']).toDouble(),
      rewardsEarned: toNum(json['rewardsEarned']).toDouble(),
      totalGoldSaved: toNum(json['totalGoldSaved']).toDouble(),
      joinedAt: toDate(json['joinedAt']),
      maturityDate: toDate(json['maturityDate']),
      remainingMonths: toInt(json['remainingMonths']),
      remainingDays: toInt(json['remainingDays']),
      isMatured: json['isMatured'] == true,
      targetAchievedPercentage:
          toNum(json['targetAchievedPercentage']).toDouble(),
      targetAmount: toNum(json['targetAmount']).toDouble(),
      savedAmount: toNum(json['savedAmount'] ?? json['totalSavedAmount'])
          .toDouble(),
      remainingAmount: toNum(json['remainingAmount']).toDouble(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  GET /api/v1/savings/:savingsId/monthly-payments
// ─────────────────────────────────────────────────────────────
class MonthlyPaymentMonth {
  final int monthNo;
  final String cycleKey; // e.g. "2026-11"
  final String status; // paid | due | missed
  final double amount;
  final double grams;
  final DateTime? paidAt;
  final String? transactionId;

  const MonthlyPaymentMonth({
    required this.monthNo,
    required this.cycleKey,
    required this.status,
    required this.amount,
    required this.grams,
    required this.paidAt,
    required this.transactionId,
  });

  factory MonthlyPaymentMonth.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return MonthlyPaymentMonth(
      monthNo: toNum(json['monthNo']).toInt(),
      cycleKey: (json['cycleKey'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      amount: toNum(json['amount']).toDouble(),
      grams: toNum(json['grams']).toDouble(),
      paidAt: json['paidAt'] == null
          ? null
          : DateTime.tryParse('${json['paidAt']}')?.toLocal(),
      transactionId: json['transactionId']?.toString(),
    );
  }
}

class MonthlyPaymentsData {
  final String savingsId;
  final int joinNo;
  final String joinLabel;
  final String schemeName;
  final String status;
  final String statusLabel;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final int totalMonths;
  final int paidCount;
  final int missedCount;
  final List<MonthlyPaymentMonth> months;

  const MonthlyPaymentsData({
    required this.savingsId,
    required this.joinNo,
    required this.joinLabel,
    required this.schemeName,
    required this.status,
    required this.statusLabel,
    required this.joinedAt,
    required this.maturityDate,
    required this.totalMonths,
    required this.paidCount,
    required this.missedCount,
    required this.months,
  });

  factory MonthlyPaymentsData.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : const <String, dynamic>{};
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return MonthlyPaymentsData(
      savingsId: (data['savingsId'] ?? json['savingsId'] ?? '').toString(),
      joinNo: toNum(data['joinNo']).toInt(),
      joinLabel: (data['joinLabel'] ?? '').toString(),
      schemeName: (data['schemeName'] ?? '').toString(),
      status: (data['status'] ?? '').toString(),
      statusLabel: (data['statusLabel'] ?? '').toString(),
      joinedAt: data['joinedAt'] == null
          ? null
          : DateTime.tryParse('${data['joinedAt']}')?.toLocal(),
      maturityDate: data['maturityDate'] == null
          ? null
          : DateTime.tryParse('${data['maturityDate']}')?.toLocal(),
      totalMonths: toNum(data['totalMonths']).toInt(),
      paidCount: toNum(data['paidCount']).toInt(),
      missedCount: toNum(data['missedCount']).toInt(),
      months: (data['months'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MonthlyPaymentMonth.fromJson)
          .toList(),
    );
  }
}
