import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/savings_history_drilldown_models.dart';
import 'package:my_app/Models/savings_history_models.dart';
import 'package:my_app/Utils/local_storage.dart';

class SavingsHistoryApi {
  /// Hierarchical savings history:
  ///   no params          -> level "types"     (schemeType totals)
  ///   ?schemeType=...    -> level "schemes"   (schemes of that type)
  ///   &schemeId=...      -> level "instances" (enrollments + transactions)
  static Future<SavingsHistoryDrilldown?> getDrilldown({
    String? schemeType,
    String? schemeId,
  }) async {
    try {
      final token = await LocalStorage.getToken();

      final params = <String, String>{};
      if (schemeType != null && schemeType.isNotEmpty) {
        params['schemeType'] = schemeType;
      }
      if (schemeId != null && schemeId.isNotEmpty) {
        params['schemeId'] = schemeId;
      }

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/history",
      ).replace(queryParameters: params.isEmpty ? null : params);

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return SavingsHistoryDrilldown.fromJson(data);
        }
      }

      print("Savings History Drilldown Failed: ${response.body}");
      return null;
    } catch (e) {
      print("Savings History Drilldown Error: $e");
      return null;
    }
  }

  static Future<SavingsHistoryResponse?> getSavingsHistory(
    String assetType,
  ) async {
    try {
      final token = await LocalStorage.getToken();
      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/history?assetType=$assetType",
      );

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      final data = jsonDecode(response.body);

      // If success is false, return null (no data for this asset type)
      if (data['success'] == false) {
        return null;
      }

      if (response.statusCode == 200) {
        return SavingsHistoryResponse.fromJson(data);
      }

      throw Exception(data['message'] ?? 'Failed to fetch savings history');
    } catch (e) {
      throw Exception(e.toString());
    }
  }
}