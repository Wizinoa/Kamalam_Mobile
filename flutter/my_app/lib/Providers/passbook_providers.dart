import 'package:flutter/material.dart';
import 'package:my_app/Api/passbook_api.dart';
import 'package:my_app/Models/passbook_models.dart';

class PassbookProviders extends ChangeNotifier {
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Scheme products ("schemes" level) for all three types, merged.
  /// Each row carries [PassbookModels.schemeCount] = number of the user's
  /// savings rows (enrollments) in that scheme.
  List<PassbookModels> _schemes = [];
  List<PassbookModels> get schemes => _schemes;

  Future<void> fetchSavingsDetails() async {
    _isLoading = true;
    notifyListeners();

    try {
      final results = await Future.wait([
        PassbookApi.fetchPassbook(schemeType: 'daily'),
        PassbookApi.fetchPassbook(schemeType: 'monthly'),
        PassbookApi.fetchPassbook(schemeType: 'anytime'),
      ]);

      _schemes = [
        for (final r in results)
          if (r != null) ...r.data,
      ];
    } catch (e) {
      debugPrint("Error: $e");
      _schemes = [];
    }

    _isLoading = false;
    notifyListeners();
  }
}
