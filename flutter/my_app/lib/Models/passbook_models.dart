import 'package:my_app/Models/savings_common_models.dart';

class PassbookModels {
  final String savingsId;
  final String userSavingsId;
  final String schemeId;
  final String schemeName;
  final String allocatedId;
  final String schemeType;
  final String schemeTypeLabel;
  final String assetType;
  final String? purity;
  final String? purityLabel;
  final String assetLabel;
  final int durationMonths;
  final double averageRate;
  final double totalSavedAmount;
  final double savedWeight;
  final double benefitEarned;
  final double rewardsEarned;
  final double totalGoldSaved;
  final DateTime? dateOfJoining;
  final DateTime? maturityDate;
  final int? remainingMonths;
  final int? remainingDays;
  final bool isMatured;
  final double targetAmount;
  final double targetAchievedPercentage;
  final double remainingAmount;
  final String status;
  final String statusLabel;
  final int? schemeInstance;

  /// Same number as [schemeInstance] ("Monthly Scheme N"), read from
  /// whichever key the API sends (instanceNo / schemeInstance / instance).
  final int? instanceNo;

  /// Schemes level only: how many savings rows this scheme has.
  final int schemeCount;

  /// Backend flags on the instances level.
  final bool canDeposit;
  final bool paidThisMonth;
  final bool canPayThisMonth;
  final bool canClaim;
  final bool isClosed;
  final bool isClaimed;
  final String claimMessage;
  final SavingsClaimInfo? claimInfo;

  // ── join / cycle fields (new savings API) ──
  /// 1 = first time joined, 2 = second time, ...
  final int joinNo;
  final String joinLabel;
  final int cycleNo;
  final String cycleLabel;

  /// True for the latest cycle; false = previous cycle (history).
  final bool isCurrentCycle;

  const PassbookModels({
    required this.savingsId,
    required this.userSavingsId,
    required this.schemeId,
    required this.schemeName,
    required this.allocatedId,
    required this.schemeType,
    required this.schemeTypeLabel,
    required this.assetType,
    required this.purity,
    required this.purityLabel,
    required this.assetLabel,
    required this.durationMonths,
    required this.averageRate,
    required this.totalSavedAmount,
    required this.savedWeight,
    required this.benefitEarned,
    required this.rewardsEarned,
    required this.totalGoldSaved,
    required this.dateOfJoining,
    required this.maturityDate,
    required this.remainingMonths,
    required this.remainingDays,
    required this.isMatured,
    required this.targetAmount,
    required this.targetAchievedPercentage,
    required this.remainingAmount,
    required this.status,
    this.statusLabel = '',
    this.schemeInstance,
    this.instanceNo,
    this.schemeCount = 0,
    this.canDeposit = false,
    this.paidThisMonth = false,
    this.canPayThisMonth = false,
    this.canClaim = false,
    this.isClosed = false,
    this.isClaimed = false,
    this.claimMessage = '',
    this.claimInfo,
    this.joinNo = 0,
    this.joinLabel = '',
    this.cycleNo = 0,
    this.cycleLabel = '',
    this.isCurrentCycle = true,
  });

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static int? _toNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static DateTime? _toDate(dynamic value) {
    if (value == null || value.toString().isEmpty) return null;
    return DateTime.tryParse(value.toString());
  }

  factory PassbookModels.fromJson(Map<String, dynamic> json) {
    return PassbookModels(
      savingsId: json['savingsId']?.toString() ?? '',
      userSavingsId: json['userSavingsId']?.toString() ?? '',
      schemeId: (json['schemeId'] ?? json['scheme_id'] ?? '').toString(),
      schemeName: json['schemeName']?.toString() ?? '',
      allocatedId: json['allocatedId']?.toString() ?? '',
      schemeType: json['schemeType']?.toString().toLowerCase() ?? '',
      schemeTypeLabel: json['schemeTypeLabel']?.toString() ?? '',
      assetType: json['assetType']?.toString() ?? '',
      purity: json['purity']?.toString(),
      purityLabel: json['purityLabel']?.toString(),
      assetLabel: json['assetLabel']?.toString() ?? '',
      durationMonths: _toInt(json['durationMonths']),
      averageRate: _toDouble(json['averageRate']),
      totalSavedAmount: _toDouble(json['totalSavedAmount']),
      savedWeight: _toDouble(json['savedWeight']),
      benefitEarned: _toDouble(json['benefitEarned']),
      rewardsEarned: _toDouble(json['rewardsEarned']),
      totalGoldSaved: _toDouble(json['totalGoldSaved']),
      dateOfJoining: _toDate(json['dateOfJoining']),
      maturityDate: _toDate(json['maturityDate']),
      remainingMonths: _toNullableInt(json['remainingMonths']),
      remainingDays: _toNullableInt(json['remainingDays']),
      isMatured: json['isMatured'] == true,
      targetAmount: _toDouble(json['targetAmount']),
      targetAchievedPercentage: _toDouble(json['targetAchievedPercentage']),
      remainingAmount: _toDouble(json['remainingAmount']),
      status: json['status']?.toString() ?? '',
      statusLabel: json['statusLabel']?.toString() ?? '',
      schemeInstance: _toNullableInt(
        json['schemeInstance'] ??
            json['scheme_instance'] ??
            json['instance'] ??
            json['instanceNo'],
      ),
      instanceNo: _toNullableInt(
        json['instanceNo'] ??
            json['schemeInstance'] ??
            json['scheme_instance'] ??
            json['instance'],
      ),
      schemeCount: _toInt(json['schemeCount']),
      canDeposit: json['canDeposit'] == true,
      paidThisMonth: json['paidThisMonth'] == true,
      canPayThisMonth: json['canPayThisMonth'] == true,
      canClaim: json['canClaim'] == true,
      isClosed: json['isClosed'] == true,
      isClaimed: json['isClaimed'] == true,
      claimMessage: (json['claimMessage'] ?? '').toString(),
      claimInfo: SavingsClaimInfo.maybeFrom(json['claimInfo']),
      joinNo: _toInt(json['joinNo']),
      joinLabel: (json['joinLabel'] ?? '').toString(),
      cycleNo: _toInt(json['cycleNo']),
      cycleLabel: (json['cycleLabel'] ?? json['joinLabel'] ?? '')
          .toString(),
      isCurrentCycle: json['isCurrentCycle'] != false,
    );
  }
}
