class RewardModel {

  /// Mongo _id string from the API (e.g. "6b1fba30...").
  final String id;
  final String type;
  final double amount;
  final DateTime? date;
  final String description;

  /// Discount percentage for "Transaction Discount" rewards (e.g. 10, 5).
  final num? percentage;

  /// Receipt txn number this discount applied to (1 = first transaction).
  final int? txnNo;

  /// Transaction amount the discount was calculated on.
  final num? transactionAmount;

  /// Linked receipt/deposit id for transaction discounts.
  final String? depositId;

  RewardModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.description,
    this.percentage,
    this.txnNo,
    this.transactionAmount,
    this.depositId,
  });

  factory RewardModel.fromJson(
    Map<String, dynamic> json,
  ) {

    return RewardModel(
      id: json['id']?.toString() ?? '',
      type: json['type'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      date: json['date'] == null
          ? null
          : DateTime.tryParse(json['date'].toString()),
      description: json['description'] ?? '',
      percentage: json['percentage'] is num ? json['percentage'] as num : null,
      txnNo: json['txnNo'] is num ? (json['txnNo'] as num).toInt() : null,
      transactionAmount: json['transactionAmount'] is num
          ? json['transactionAmount'] as num
          : null,
      depositId: json['depositId']?.toString(),
    );
  }
}
