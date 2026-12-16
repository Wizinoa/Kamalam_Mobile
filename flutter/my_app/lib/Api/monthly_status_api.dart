import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/monthly_status_models.dart';
import 'package:my_app/Utils/local_storage.dart';

class MonthlyStatusApi {
  /// GET /api/v1/monthly/status/`<schemeId>`
  ///
  ///  - no savingsId -> level "schemes" (monthly: one entry per
  ///    "Monthly Scheme N" instance; daily/anytime may return details).
  ///  - savingsId     -> level "details" (payment rows of that instance).
  /// Optional [status] filter: paid / due / missed.
  static Future<SavingsStatusData> fetchStatus(
    String schemeId, {
    String? savingsId,
    String? status,
  }) async {
    final token = await LocalStorage.getToken();
    if (token == null) {
      throw Exception("User not logged in");


      
    }

    final query = <String, String>{
      if (savingsId != null && savingsId.isNotEmpty) 'savingsId': savingsId,
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final uri = Uri.parse(
      "${AppEnv.baseUrl}/api/v1/monthly/status/$schemeId",
    ).replace(queryParameters: query.isEmpty ? null : query);

    final response = await http.get(
      uri,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return SavingsStatusData.fromJson(
        data is Map<String, dynamic> ? data : const {},
      );
    } else {
      String message = "Failed to load status";
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['message'] != null) {
          message = body['message'].toString();
        }
      } catch (_) {}
      throw Exception("$message (${response.statusCode})");
    }
  }
}
