import 'package:flutter/material.dart';
import 'package:my_app/Api/savings_details_api.dart';
import 'package:my_app/Models/savings_common_models.dart';
import 'package:my_app/Models/savings_models.dart';


class SavingsProvider
    extends ChangeNotifier {

  bool isLoading = false;

  List<SavingsSummaryModel>
      savingsList = [];

  /// Unfiltered per-join counts from /savings/summary `joinTabs`
  /// (shown before any join/status filter is applied).
  List<SavingsJoinTab> joinTabs = [];

  /// Currently applied filters (null = all).
  int? selectedJoin;
  String? selectedStatus;

  Future<void>
      fetchSavingsDetails({
    int? join,
    String? status,
  }) async {

    isLoading = true;

    selectedJoin = join;
    selectedStatus = status;

    notifyListeners();

    final res = await SavingsApi
        .getSavingsSummary(join: join, status: status);

    savingsList = res?.data ?? [];
    // joinTabs counts are unfiltered — keep the latest non-empty set.
    if (res != null && res.joinTabs.isNotEmpty) {
      joinTabs = res.joinTabs;
    } else if (join == null && (status == null || status.isEmpty)) {
      joinTabs = const [];
    }

    isLoading = false;

    notifyListeners();
  }
}
