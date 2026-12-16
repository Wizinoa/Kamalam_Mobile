import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/savings_models.dart';
import 'package:my_app/Utils/local_storage.dart';

class SavingsApi {

  static Future<List<SavingsSummaryModel>>
      getSavingsSummary() async {

    try {

      final token =
          await LocalStorage.getToken();

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/summary",
      );

      final response = await http.get(
        url,
        headers: {
          "Content-Type":
              "application/json",

          "Authorization":
              "Bearer $token",
        },
      );

      final data =
          jsonDecode(response.body);

      if (response.statusCode == 200) {

        final List<dynamic> list =
            data["data"];

        return list
            .map(
              (e) =>
                  SavingsSummaryModel
                      .fromJson(e),
            )
            .toList();
      }

      return [];

    } catch (e) {

      print(e);

      return [];
    }
  }

  // ============================================================
  // POST /api/v1/savings  { schemeId }
  // Creates a UserSavings record. For monthly schemes this creates
  // the next "Monthly Scheme N" immediately; `data._id` is the
  // savingsId to send to POST /deposit/create. On HTTP errors the
  // body still contains { success:false, message }.
  // ============================================================
  static Future<Map<String, dynamic>?> addScheme(
    String schemeObjectId,
  ) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final response = await http.post(
        Uri.parse("${AppEnv.baseUrl}/api/v1/savings"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"schemeId": schemeObjectId}),
      );

      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) return data;
      return null;
    } catch (e) {
      print(e);
      return null;
    }
  }
}