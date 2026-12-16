import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Utils/local_storage.dart';

class WelcomeBonus {
  final bool show;
  final num amount;

  const WelcomeBonus({required this.show, required this.amount});
}

class CashbackApi {
  /// GET /api/v1/cashback/welcome-bonus
  /// -> { "success": true, "data": { "show": true, "amount": 500 } }
  static Future<WelcomeBonus> fetchWelcomeBonus() async {
    final token = await LocalStorage.getToken();
    if (token == null) {
      throw Exception("User not logged in");
    }

    final url = Uri.parse(
      "${AppEnv.baseUrl}/api/v1/cashback/welcome-bonus",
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
      final inner = data is Map<String, dynamic> ? data['data'] : null;
      if (inner is Map<String, dynamic>) {
        return WelcomeBonus(
          show: inner['show'] == true,
          amount: num.tryParse('${inner['amount']}') ?? 0,
        );
      }
      return const WelcomeBonus(show: false, amount: 0);
    } else {
      throw Exception("Failed to load welcome bonus");
    }
  }
}
