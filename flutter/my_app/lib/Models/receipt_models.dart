class ReceiptModel {
  final String id;
  final String transactionType;
  final double amount;
  final double grams;
  final String status;
  final DateTime? createdAt;
  final String transactionId;
  final String? goldRate; // The purity of the asset, if available.


  // The API returns purity inside the populated schemeId object.
  final String? purity;

  // Extra nested scheme details, useful if needed elsewhere in the UI.
  final String? schemeName;
  final String? schemeType;
  final String? assetType;
  final String? schemeCode;

  // Real receipts payload extras.
  final int? txnNo;
  final num? discountPercentage;
  final num? discountAmount;
  final num? gstAmount;
  final String? paymentMethod;
  final String? paymentStatus;
  final String? schemeDisplayName;
  final int? instanceNo;

  // New receipts payload fields.
  final num? ratePerGram;
  final DateTime? rateDate;
  final num? bonusGrams;
  final int? joinNo;
  final String? joinLabel;
  final String? cycleKey;

  // Scheme completion fields echoed on each receipt row / scheme object.
  final String? schemeStatus;
  final String? schemeStatusLabel;
  final bool? canDeposit;
  final DateTime? completedAt;
  final String? completionReason;
  final String? claimMessage;


  ReceiptModel({
    required this.id,
    required this.transactionType,
    required this.amount,
    required this.grams,
    required this.status,
    required this.createdAt,
    required this.transactionId,
    this.goldRate,
    this.purity,
    this.schemeName,
    this.schemeType,
    this.assetType,
    this.schemeCode,
    this.txnNo,
    this.discountPercentage,
    this.discountAmount,
    this.gstAmount,
    this.paymentMethod,
    this.paymentStatus,
    this.schemeDisplayName,
    this.instanceNo,
    this.ratePerGram,
    this.rateDate,
    this.bonusGrams,
    this.joinNo,
    this.joinLabel,
    this.cycleKey,
    this.schemeStatus,
    this.schemeStatusLabel,
    this.canDeposit,
    this.completedAt,
    this.completionReason,
    this.claimMessage,
  });

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static num? _toNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value;
    return num.tryParse(value.toString());
  }

  factory ReceiptModel.fromJson(Map<String, dynamic> json) {
    // Handles the populated schemeId map in your transaction API.
    final dynamic rawScheme = json['schemeId'];
    final Map<String, dynamic> scheme = rawScheme is Map
        ? Map<String, dynamic>.from(rawScheme)
        : <String, dynamic>{};

    final dynamic rawCreatedAt = json['createdAt'];

    return ReceiptModel(
      id: json['_id']?.toString() ?? '',
      transactionType: json['transaction_type']?.toString() ?? '',
      amount: _toDouble(json['amount']),
      grams: _toDouble(json['grams']),
      status: json['status']?.toString() ?? '',
      createdAt: rawCreatedAt == null
          ? (json['rateDate'] == null
              ? null
              : DateTime.tryParse(json['rateDate'].toString()))
          : DateTime.tryParse(rawCreatedAt.toString()),
      transactionId: json['transactionId']?.toString() ?? '',
      purity: scheme['purity']?.toString() ?? json['purity']?.toString(),
      schemeName: scheme['name']?.toString() ??
          json['schemeDisplayName']?.toString(),
      schemeType: scheme['schema_type']?.toString() ??
          json['schemeType']?.toString(),
      assetType: scheme['assetType']?.toString() ??
          json['assetType']?.toString(),
      schemeCode: scheme['schemeId']?.toString(),
      goldRate: json['goldRate']?.toString(),
      txnNo: json['txnNo'] is num ? (json['txnNo'] as num).toInt() : null,
      discountPercentage: _toNum(json['discountPercentage']),
      discountAmount: _toNum(json['discountAmount']),
      gstAmount: _toNum(json['gstAmount']),
      paymentMethod: json['paymentMethod']?.toString(),
      paymentStatus: json['paymentStatus']?.toString(),
      schemeDisplayName: json['schemeDisplayName']?.toString(),
      instanceNo: json['instanceNo'] is num
          ? (json['instanceNo'] as num).toInt()
          : null,
      ratePerGram: _toNum(json['ratePerGram']),
      rateDate: json['rateDate'] == null
          ? null
          : DateTime.tryParse(json['rateDate'].toString()),
      bonusGrams: _toNum(json['bonusGrams']),
      joinNo: json['joinNo'] is num ? (json['joinNo'] as num).toInt() : null,
      joinLabel: json['joinLabel']?.toString(),
      cycleKey: json['cycleKey']?.toString(),
      schemeStatus: json['schemeStatus']?.toString(),
      schemeStatusLabel: json['schemeStatusLabel']?.toString(),
      canDeposit: json['canDeposit'] is bool ? json['canDeposit'] as bool : null,
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.tryParse(json['completedAt'].toString()),
      completionReason: json['completionReason']?.toString(),
      claimMessage: json['claimMessage']?.toString(),
    );
  }
}

/// Scheme-level block of GET /api/v1/savings/:id/receipts.
/// Carries the completion / claim state once for the whole list.
class ReceiptSchemeInfo {
  final int? joinNo;
  final String? joinLabel;
  final String? schemeStatus;
  final String? schemeStatusLabel;
  final bool? canDeposit;
  final dynamic completedBy;
  final DateTime? completedAt;
  final String? completionReason;
  final bool? canClaim;
  final bool? isClosed;
  final bool? isClaimed;
  final String? claimMessage;
  final dynamic claimInfo;

  const ReceiptSchemeInfo({
    this.joinNo,
    this.joinLabel,
    this.schemeStatus,
    this.schemeStatusLabel,
    this.canDeposit,
    this.completedBy,
    this.completedAt,
    this.completionReason,
    this.canClaim,
    this.isClosed,
    this.isClaimed,
    this.claimMessage,
    this.claimInfo,
  });

  factory ReceiptSchemeInfo.fromJson(Map<String, dynamic> json) {
    return ReceiptSchemeInfo(
      joinNo: json['joinNo'] is num ? (json['joinNo'] as num).toInt() : null,
      joinLabel: json['joinLabel']?.toString(),
      schemeStatus: json['schemeStatus']?.toString(),
      schemeStatusLabel: json['schemeStatusLabel']?.toString(),
      canDeposit: json['canDeposit'] is bool ? json['canDeposit'] as bool : null,
      completedBy: json['completedBy'],
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.tryParse(json['completedAt'].toString()),
      completionReason: json['completionReason']?.toString(),
      canClaim: json['canClaim'] is bool ? json['canClaim'] as bool : null,
      isClosed: json['isClosed'] is bool ? json['isClosed'] as bool : null,
      isClaimed: json['isClaimed'] is bool ? json['isClaimed'] as bool : null,
      claimMessage: json['claimMessage']?.toString(),
      claimInfo: json['claimInfo'],
    );
  }
}

/// Whole response of GET /api/v1/savings/:savingsId/receipts.
class ReceiptsResult {
  final double totalDiscount;
  final ReceiptSchemeInfo? scheme;
  final List<ReceiptModel> receipts;

  const ReceiptsResult({
    required this.totalDiscount,
    required this.scheme,
    required this.receipts,
  });
}
