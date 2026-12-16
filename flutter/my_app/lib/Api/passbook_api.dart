import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/passbook_models.dart';
import 'package:my_app/Utils/local_storage.dart';

/// Result of GET /api/v1/savings/passbook — the endpoint is hierarchical:
///   no params        -> level "types"     (schemeType totals)
///   ?schemeType=...  -> level "schemes"   (scheme products)
///   &schemeId=...    -> level "instances" (enrollments of that scheme)
class PassbookLevelResult {
  final String level;
  final List<PassbookModels> data;

  const PassbookLevelResult({required this.level, required this.data});
}

class PassbookApi {
  static Future<PassbookLevelResult?> fetchPassbook({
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
        "${AppEnv.baseUrl}/api/v1/savings/passbook",
      ).replace(queryParameters: params.isEmpty ? null : params);

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        final level = (decoded['level'] ?? '').toString();
        final List data = decoded['data'] ?? [];

        final rows = data.map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          // The "schemes" level does not repeat schemeType — inject the
          // requested one so filters (e.g. monthly scheme form) still work.
          if (level == 'schemes' &&
              schemeType != null &&
              (map['schemeType'] ?? '').toString().isEmpty) {
            map['schemeType'] = schemeType;
          }
          return PassbookModels.fromJson(map);
        }).toList();

        return PassbookLevelResult(level: level, data: rows);
      }

      print("Passbook API Failed: ${response.body}");
      return null;
    } catch (e) {
      print("Passbook API Error: $e");
      return null;
    }
  }
}
