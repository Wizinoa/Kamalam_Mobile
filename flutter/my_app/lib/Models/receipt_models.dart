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

  // Scheme completion fields echoed on each receipt row.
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
          ? null
          : DateTime.tryParse(rawCreatedAt.toString()),
      transactionId: json['transactionId']?.toString() ?? '',
      purity: scheme['purity']?.toString(),
      schemeName: scheme['name']?.toString(),
      schemeType: scheme['schema_type']?.toString(),
      assetType: scheme['assetType']?.toString(),
      schemeCode: scheme['schemeId']?.toString(),
      goldRate: json['goldRate']?.toString(),
      txnNo: json['txnNo'] is num ? (json['txnNo'] as num).toInt() : null,
      discountPercentage: json['discountPercentage'] is num
          ? json['discountPercentage'] as num
          : null,
      discountAmount: json['discountAmount'] is num
          ? json['discountAmount'] as num
          : null,
      gstAmount: json['gstAmount'] is num ? json['gstAmount'] as num : null,
      paymentMethod: json['paymentMethod']?.toString(),
      paymentStatus: json['paymentStatus']?.toString(),
      schemeDisplayName: json['schemeDisplayName']?.toString(),
      instanceNo: json['instanceNo'] is num
          ? (json['instanceNo'] as num).toInt()
          : null,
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
