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
  });

  factory SavingsSummaryModel.fromJson(
    Map<String, dynamic> json,
  ) {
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
          (json["totalSavedAmount"] ?? 0)
              .toDouble(),

      totalGoldAccumulated:
          (json["totalGoldAccumulated"] ?? 0)
              .toDouble(),

      benefitEarned:
          (json["benefitEarned"] ?? 0)
              .toDouble(),

      rewardsEarned:
          (json["rewardsEarned"] ?? 0)
              .toDouble(),

      totalGoldSaved:
          (json["totalGoldSaved"] ?? 0)
              .toDouble(),

      targetAmount:
          (json["targetAmount"] ?? 0)
              .toDouble(),

      targetWeight:
          (json["targetWeight"] ?? 0)
              .toDouble(),

      targetAchievedPercentage:
          (json[
                  "targetAchievedPercentage"] ??
              0)
              .toDouble(),

      startDate: DateTime.parse(
        json["startDate"],
      ),
    );
  }
}