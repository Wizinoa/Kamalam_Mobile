import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/receipt_models.dart';

import 'package:my_app/Utils/local_storage.dart';

class ReceiptsApi {
  /// GET /api/v1/savings/:savingsId/receipts
  /// Response: { success, totalDiscount, scheme: {...}, data: [...] }.
  /// [savingsId] accepts the "SAV..." display code (or the UserSavings id).
  static Future<ReceiptsResult> fetchReceipts(String savingsId) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return const ReceiptsResult(
        totalDiscount: 0,
        scheme: null,
        receipts: [],
      );

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/$savingsId/receipts",
      );

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          return const ReceiptsResult(
            totalDiscount: 0,
            scheme: null,
            receipts: [],
          );
        }

        final List list = decoded['data'] ?? [];
        final schemeJson = decoded['scheme'];

        return ReceiptsResult(
          totalDiscount: decoded['totalDiscount'] is num
              ? (decoded['totalDiscount'] as num).toDouble()
              : 0,
          scheme: schemeJson is Map<String, dynamic>
              ? ReceiptSchemeInfo.fromJson(schemeJson)
              : null,
          receipts:
              list.map((e) => ReceiptModel.fromJson(e)).toList(),
        );
      }

      return const ReceiptsResult(
        totalDiscount: 0,
        scheme: null,
        receipts: [],
      );
    } catch (e) {
      print("Receipts API Error: $e");
      return const ReceiptsResult(
        totalDiscount: 0,
        scheme: null,
        receipts: [],
      );
    }
  }
}
