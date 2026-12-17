import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/passbook_models.dart';
import 'package:my_app/Models/savings_common_models.dart';
import 'package:my_app/Utils/local_storage.dart';

/// Result of GET /api/v1/savings/passbook — the endpoint is hierarchical:
///   no params        -> level "types"     (schemeType totals)
///   ?schemeType=...  -> level "schemes"   (scheme products)
///   &schemeId=...    -> level "instances" (enrollments of that scheme)
///
/// Common filters on every level: `join` (1|2|...) and
/// `status` (active|completed|closed|cancelled). `joinTabs` always
/// carries the unfiltered per-join counts.
/// Level "instances" also returns `count`, `currentCycle` and `history`.
class PassbookLevelResult {
  final String level;
  final List<SavingsJoinTab> joinTabs;

  /// level "instances" only: number of matching rows.
  final int count;

  /// Rows of `data` (every level fills this).
  final List<PassbookModels> data;

  /// level "instances": latest-cycle rows (isCurrentCycle == true).
  final List<PassbookModels> currentCycle;

  /// level "instances": previous cycles / closed records.
  final List<PassbookModels> history;

  const PassbookLevelResult({
    required this.level,
    required this.data,
    this.joinTabs = const [],
    this.count = 0,
    this.currentCycle = const [],
    this.history = const [],
  });
}

class PassbookApi {
  static Future<PassbookLevelResult?> fetchPassbook({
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
        if (decoded is! Map<String, dynamic>) return null;

        final level = (decoded['level'] ?? '').toString().toLowerCase();
        final List data = decoded['data'] ?? [];

        List<PassbookModels> parse(dynamic raw) =>
            (raw as List? ?? [])
                .whereType<Map>()
                .map((e) {
                  final map = Map<String, dynamic>.from(e);
                  // The "schemes" level does not repeat schemeType —
                  // inject the requested one so filters (e.g. monthly
                  // scheme form) still work.
                  if (level == 'schemes' &&
                      schemeType != null &&
                      (map['schemeType'] ?? '').toString().isEmpty) {
                    map['schemeType'] = schemeType;
                  }
                  return PassbookModels.fromJson(map);
                })
                .toList();

        final rows = parse(data);
        final current = parse(decoded['currentCycle']);
        final history = parse(decoded['history']);

        // Fall back to deriving the split from isCurrentCycle when the
        // backend omits the arrays.
        final hasSplit = current.isNotEmpty || history.isNotEmpty;

        num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

        return PassbookLevelResult(
          level: level,
          joinTabs: SavingsJoinTab.listFrom(decoded['joinTabs']),
          count: toNum(decoded['count']).toInt(),
          data: rows,
          currentCycle: hasSplit
              ? current
              : rows.where((e) => e.isCurrentCycle).toList(),
          history: hasSplit
              ? history
              : rows.where((e) => !e.isCurrentCycle).toList(),
        );
      }

      print("Passbook API Failed: ${response.statusCode} ${response.body}");
      return null;
    } catch (e) {
      print("Passbook API Error: $e");
      return null;
    }
  }
}
