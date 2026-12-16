import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/savings_overview_models.dart';
import 'package:my_app/Utils/local_storage.dart';

/// Client for the hierarchical GET /api/v1/savings/overview endpoint.
/// The dashboard only needs the "schemes" level (scheme names); the
/// instance cards keep coming from /savings/summary.
class SavingsOverviewApi {
  /// Returns the scheme products of [schemeType] (level "schemes"),
  /// or null on failure.
  static Future<List<SavingsOverviewScheme>?> getSchemes(
    String schemeType,
  ) async {
    try {
      final token = await LocalStorage.getToken();

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/overview",
      ).replace(queryParameters: {'schemeType': schemeType});

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> &&
            data['level'] == 'schemes' &&
            data['data'] is List) {
          return (data['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map(SavingsOverviewScheme.fromJson)
              .toList();
        }
      }

      print("Savings Overview Schemes Failed: ${response.statusCode} ${response.body}");
      return null;
    } catch (e) {
      print("Savings Overview Schemes Error: $e");
      return null;
    }
  }

  /// Returns the savings instances of one scheme product
  /// (level "instances"), or null on failure.
  static Future<List<SavingsOverviewInstance>?> getInstances(
    String schemeType,
    String schemeId,
  ) async {
    try {
      final token = await LocalStorage.getToken();

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/overview",
      ).replace(
        queryParameters: {'schemeType': schemeType, 'schemeId': schemeId},
      );

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> &&
            data['level'] == 'instances' &&
            data['data'] is List) {
          return (data['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map(SavingsOverviewInstance.fromJson)
              .toList();
        }
      }

      print("Savings Overview Instances Failed: ${response.statusCode} ${response.body}");
      return null;
    } catch (e) {
      print("Savings Overview Instances Error: $e");
      return null;
    }
  }
}
