import 'package:flutter/material.dart';
import 'package:my_app/Api/savings_history_api.dart';
import 'package:my_app/Models/savings_history_models.dart';

class SavingsHistoryProvider extends ChangeNotifier {
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Flattened successful transactions of the selected metal, used by
  /// the home screen's "already paid today / this month" checks.
  /// The history endpoint is hierarchical now, so the API walks
  /// types -> schemes -> instances and merges every transaction.
  List<SavingsTransaction> _transactions = [];
  List<SavingsTransaction> get transactions => _transactions;

  // Track if the asset has no savings data
  bool _hasNoData = false;
  bool get hasNoData => _hasNoData;

  Future<void> fetchSavingsHistory(String assetType) async {
    try {
      _isLoading = true;
      _hasNoData = false;
      // Clear previous data before fetching new
      _transactions = [];
      notifyListeners();

      final txs = await SavingsHistoryApi.getAllTransactions(
        assetType.isEmpty ? null : assetType,
      );

      if (txs == null) {
        _hasNoData = true;
        _transactions = [];
      } else {
        _hasNoData = txs.isEmpty;
        _transactions = txs;
      }
    } catch (e) {
      debugPrint('Savings History Error: $e');
      _hasNoData = true;
      _transactions = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
