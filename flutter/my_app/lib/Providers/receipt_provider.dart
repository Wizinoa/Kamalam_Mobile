import 'package:flutter/material.dart';
import 'package:my_app/Api/receipt_api.dart';
import 'package:my_app/Models/receipt_models.dart';

class ReceiptsProvider extends ChangeNotifier {
  bool isLoading = false;
  ReceiptsResult result = const ReceiptsResult(
    totalDiscount: 0,
    scheme: null,
    receipts: [],
  );

  /// Convenience: the receipt rows only.
  List<ReceiptModel> get receipts => result.receipts;

  /// Scheme-level completion/claim info from the receipts payload.
  ReceiptSchemeInfo? get scheme => result.scheme;

  double get totalDiscount => result.totalDiscount;

  Future<void> fetchReceipts(String savingsId) async {
    isLoading = true;
    notifyListeners();

    try {
      result = await ReceiptsApi.fetchReceipts(savingsId);
    } catch (e) {
      debugPrint("Receipts Error: $e");
      result = const ReceiptsResult(
        totalDiscount: 0,
        scheme: null,
        receipts: [],
      );
    }

    isLoading = false;
    notifyListeners();
  }

  void clear() {
    result = const ReceiptsResult(
      totalDiscount: 0,
      scheme: null,
      receipts: [],
    );
    isLoading = false; // ← Show spinner immediately, not old data
    notifyListeners();
  }
}
