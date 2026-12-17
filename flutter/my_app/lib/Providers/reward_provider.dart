import 'package:flutter/material.dart';
import 'package:my_app/Api/reward_api.dart';
import 'package:my_app/Models/reward_models.dart';

class RewardProvider extends ChangeNotifier {
  List<RewardModel> _rewards = [];
  double _totalTransactionDiscount = 0;
  bool _isLoading = false;

  List<RewardModel> get rewards => _rewards;
  bool get isLoading => _isLoading;
  double get totalTransactionDiscount => _totalTransactionDiscount;

  Future<void> fetchRewards(String savingsId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await RewardApi.getRewards(savingsId);
      _rewards = result.rewards;
      _totalTransactionDiscount = result.totalTransactionDiscount;
    } catch (e) {
      debugPrint("Reward Error: $e");
      _rewards = [];
      _totalTransactionDiscount = 0;
    }

    _isLoading = false;
    notifyListeners();
  }

  void clear() {
    _rewards = [];
    _totalTransactionDiscount = 0;
    _isLoading = false; // ← Show spinner immediately, not old data
    notifyListeners();
  }
}
