import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/savings_models.dart';
import 'package:my_app/Utils/local_storage.dart';

class SavingsApi {

  /// GET /api/v1/savings/summary
  /// Optional filters:
  ///   join   = 1 | 2 | ...  -> only that "Nth time joined" records
  ///   status = active | completed | closed | cancelled
  /// `joinTabs` in the response always counts ALL joins (unfiltered).
  static Future<SavingsSummaryResponse?> getSavingsSummary({
    int? join,
    String? status,
  }) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final params = <String, String>{
        if (join != null) 'join': '$join',
        if (status != null && status.isNotEmpty) 'status': status,
      };

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/summary",
      ).replace(queryParameters: params.isEmpty ? null : params);

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return SavingsSummaryResponse.fromJson(data);
      }

      print("Savings Summary Failed: ${response.statusCode} $data");
      return null;
    } catch (e) {
      print("Savings Summary Error: $e");
      return null;
    }
  }

  /// GET /api/v1/savings/:savingsId/details
  /// [savingsId] is the display code (e.g. "SAV000021").
  /// Unknown id -> 404 { success:false, message:"Savings not found" }.
  static Future<SavingsDetailsModel?> getSavingsDetails(
    String savingsId,
  ) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final response = await http.get(
        Uri.parse("${AppEnv.baseUrl}/api/v1/savings/$savingsId/details"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          data is Map<String, dynamic> &&
          data['data'] is Map<String, dynamic>) {
        return SavingsDetailsModel.fromJson(
          Map<String, dynamic>.from(data['data']),
        );
      }

      print("Savings Details Failed: ${response.statusCode} $data");
      return null;
    } catch (e) {
      print("Savings Details Error: $e");
      return null;
    }
  }

  /// GET /api/v1/savings/:savingsId/monthly-payments
  /// Monthly schemes only — a daily id returns
  /// 400 { success:false, message:"Not a monthly scheme" }.
  static Future<MonthlyPaymentsData?> getMonthlyPayments(
    String savingsId,
  ) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final response = await http.get(
        Uri.parse(
          "${AppEnv.baseUrl}/api/v1/savings/$savingsId/monthly-payments",
        ),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return MonthlyPaymentsData.fromJson(data);
      }

      print("Monthly Payments Failed: ${response.statusCode} $data");
      return null;
    } catch (e) {
      print("Monthly Payments Error: $e");
      return null;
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
