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
  ///
  /// Common filters (all levels):
  ///   assetType = gold | silver   (history only)
  ///   join      = 1 | 2 | ...     ("Nth time joined" records only)
  ///   status    = active | completed | closed | cancelled
  /// `joinTabs` always carries the unfiltered per-join counts; the
  /// "instances" level also returns `currentCycle` / `history`.
  static Future<SavingsHistoryDrilldown?> getDrilldown({
    String? assetType,
    String? schemeType,
    String? schemeId,
    int? join,
    String? status,
  }) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final params = <String, String>{};
      if (assetType != null && assetType.isNotEmpty) {
        params['assetType'] = assetType;
      }
      if (schemeType != null && schemeType.isNotEmpty) {
        params['schemeType'] = schemeType;
      }
      if (schemeId != null && schemeId.isNotEmpty) {
        params['schemeId'] = schemeId;
      }
      if (join != null) params['join'] = '$join';
      if (status != null && status.isNotEmpty) params['status'] = status;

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

      print("Savings History Drilldown Failed: ${response.statusCode} ${response.body}");
      return null;
    } catch (e) {
      print("Savings History Drilldown Error: $e");
      return null;
    }
  }

  /// Flattens every successful transaction of [assetType] across all
  /// scheme types / schemes / instances. Used by the home screen's
  /// "paid today / paid this month" checks — the history endpoint is
  /// hierarchical now, so this walks types -> schemes -> instances.
  /// Returns null on failure, an empty list when there is no data.
  static Future<List<SavingsTransaction>?> getAllTransactions(
    String? assetType,
  ) async {
    try {
      // Level "types" — which scheme types does the user have?
      final typesRes = await getDrilldown(assetType: assetType);
      if (typesRes == null) return null;

      final types = typesRes.types
          .map((t) => t.schemeType)
          .where((t) => t.isNotEmpty)
          .toList();
      if (types.isEmpty) return const [];

      final transactions = <SavingsTransaction>[];

      for (final type in types) {
        // Level "schemes" for this type (+ asset filter).
        final schemesRes = await getDrilldown(
          assetType: assetType,
          schemeType: type,
        );
        if (schemesRes == null || schemesRes.level != 'schemes') continue;

        for (final scheme in schemesRes.schemes) {
          // Level "instances" — transactions are embedded per instance.
          final instRes = await getDrilldown(
            assetType: assetType,
            schemeType: type,
            schemeId: scheme.schemeId,
          );
          if (instRes == null || instRes.level != 'instances') continue;

          for (final inst in instRes.instances) {
            for (final tx in inst.transactions) {
              transactions.add(
                SavingsTransaction(
                  id: tx.id,
                  scheme: TransactionScheme(
                    id: scheme.schemeId,
                    schemeId: scheme.schemeId,
                    name: scheme.schemeName,
                    assetType: scheme.assetType,
                    schemaType: type,
                    durationDays: 0,
                    lockInPeriod: 0,
                  ),
                  user: TransactionUser.empty(),
                  amount: tx.amount,
                  grams: tx.grams,
                  paymentMethod: tx.paymentMethod,
                  // History transactions are completed payments only.
                  paymentStatus: 'success',
                  createdAt: tx.createdAt ?? DateTime.now(),
                  transactionId: tx.transactionId,
                ),
              );
            }
          }
        }
      }

      return transactions;
    } catch (e) {
      print("Savings History Flatten Error: $e");
      return null;
    }
  }
}
