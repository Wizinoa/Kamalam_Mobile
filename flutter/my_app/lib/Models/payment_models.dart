class PaymentModel {
  final String amount;
  final String paymentMethod;
  final String schemeId;

  /// Which enrollment of the scheme this payment is for
  /// (1 = first, 2 = "Monthly Scheme 2", ...). Null = default/first.
  final int? schemeInstance;

  /// UserSavings _id — REQUIRED to pay an existing monthly instance
  /// again (e.g. next month's installment). Null = new scheme.
  final String? savingsId;

  PaymentModel({
    required this.amount,
    required this.paymentMethod,
    required this.schemeId,
    this.schemeInstance,
    this.savingsId,
  });

  Map<String, dynamic> toJson() {
    return {
      "amount": amount,
      "paymentMethod": paymentMethod,
      "schemeId": schemeId,
      if (schemeInstance != null) "schemeInstance": schemeInstance,
      if (savingsId != null && savingsId!.isNotEmpty) "savingsId": savingsId,
    };
  }
}