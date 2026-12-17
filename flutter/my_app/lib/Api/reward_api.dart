import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:my_app/Environment/env.dart';
import 'package:my_app/Models/reward_models.dart';
import 'package:my_app/Utils/local_storage.dart';

/// GET /api/v1/savings/:savingsId/rewards
/// Note: the endpoint returns ALL of the user's rewards (no per-join
/// filter); [savingsId] only scopes the URL.
class RewardsResult {
  final double totalTransactionDiscount;
  final List<RewardModel> rewards;

  const RewardsResult({
    required this.totalTransactionDiscount,
    required this.rewards,
  });
}

class RewardApi {

  static Future<RewardsResult> getRewards(
    String savingsId,
  ) async {

    try {

      final token = await LocalStorage.getToken();
      if (token == null) {
        return const RewardsResult(
          totalTransactionDiscount: 0,
          rewards: [],
        );
      }

      final url = Uri.parse(
        "${AppEnv.baseUrl}/api/v1/savings/$savingsId/rewards",
      );

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 &&
          data is Map<String, dynamic> &&
          data['success'] == true) {

        final total = data['totalTransactionDiscount'];
        return RewardsResult(
          totalTransactionDiscount: total is num
              ? total.toDouble()
              : double.tryParse('$total') ?? 0,
          rewards: (data['data'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(RewardModel.fromJson)
              .toList(),
        );
      } else {
        return const RewardsResult(
          totalTransactionDiscount: 0,
          rewards: [],
        );
      }

    } catch (e) {
      throw Exception(
        "Failed to fetch rewards: $e",
      );
    }
  }
}
