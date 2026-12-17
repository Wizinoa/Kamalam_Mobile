import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/savings_overview_models.dart';
import 'package:my_app/Utils/local_storage.dart';

/// Client for the hierarchical GET /api/v1/savings/overview endpoint.
///   no params                        -> level "types"
///   ?schemeType=daily|monthly|anytime -> level "schemes"
///   &schemeId=<id>                    -> level "instances"
/// Every level accepts the common filters `join` (1|2|...) and
/// `status` (active|completed|closed|cancelled); `joinTabs` in the
/// response always shows the unfiltered per-join counts.
class SavingsOverviewApi {
  /// Full hierarchical call. Returns null on failure.
  static Future<SavingsOverviewResponse?> getOverview({
    String? schemeType,
    String? schemeId,
    int? join,
    String? status,
    String? assetType,
  }) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final params = <String, String>{};
      if (schemeType != null && schemeType.isNotEmpty) {
        params['schemeType'] = schemeType;
      }
      if (schemeId != null && schemeId.isNotEmpty) {
        params['schemeId'] = schemeId;
      }
      if (join != null) params['join'] = '$join';
      if (status != null && status.isNotEmpty) params['status'] = status;
      if (assetType != null && assetType.isNotEmpty) {
        params['assetType'] = assetType;
      }

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/overview",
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
          return SavingsOverviewResponse.fromJson(data);
        }
      }

      print("Savings Overview Failed: ${response.statusCode} ${response.body}");
      return null;
    } catch (e) {
      print("Savings Overview Error: $e");
      return null;
    }
  }

  /// Returns the scheme products of [schemeType] (level "schemes"),
  /// or null on failure.
  static Future<List<SavingsOverviewScheme>?> getSchemes(
    String schemeType, {
    int? join,
    String? status,
    String? assetType,
  }) async {
    final res = await getOverview(
      schemeType: schemeType,
      join: join,
      status: status,
      assetType: assetType,
    );
    return res?.level == 'schemes' ? res!.schemes : null;
  }

  /// Returns the savings instances of one scheme product
  /// (level "instances" — current cycle + history merged),
  /// or null on failure.
  static Future<List<SavingsOverviewInstance>?> getInstances(
    String schemeType,
    String schemeId, {
    int? join,
    String? status,
    String? assetType,
  }) async {
    final res = await getOverview(
      schemeType: schemeType,
      schemeId: schemeId,
      join: join,
      status: status,
      assetType: assetType,
    );
    return res?.level == 'instances' ? res!.instances : null;
  }
}
