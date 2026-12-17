import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:my_app/Models/instant_payment_models.dart';
import 'package:my_app/Models/payment_models.dart';
import 'package:my_app/Utils/local_storage.dart';
import 'package:my_app/Environment/env.dart';

class PaymentApi {
  // ✅ Shared POST for order-creating endpoints. Returns the full
  // response map so the screen can read order.id + deposit.userSavingsId.
  static Future<Map<String, dynamic>?> _createOrder(
    String path,
    Map<String, dynamic> body,
  ) async {
    final token = await LocalStorage.getToken();
    if (token == null) throw Exception("User not logged in");

    http.Response response;
    try {
      response = await http.post(
        Uri.parse("${AppEnv.baseUrl}$path"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );
    } catch (_) {
      throw Exception("Network error. Please check your connection.");
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      data = decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      data = {};
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      return data; // ✅ { success, order: { id: "order_xxx" }, deposit: {...} }
    }

    // Surface the backend's own error message (e.g. "Scheme completed",
    // "Already paid this month") instead of a generic failure.
    final message =
        data['message']?.toString() ?? 'Failed to create order';
    throw Exception('$message (${response.statusCode})');
  }

  // ✅ Daily / Anytime schemes (and generic deposit create)
  static Future<Map<String, dynamic>?> createPayment(PaymentModel model) {
    return _createOrder("/api/v1/deposit/create", model.toJson());
  }

  // ✅ Monthly scheme JOIN — always a NEW "Monthly Scheme N".
  // POST /api/v1/monthly/join { schemeId, amount, paymentMethod }
  // Backend strips savingsId itself; record is created on payment success.
  static Future<Map<String, dynamic>?> joinMonthlyScheme({
    required String schemeId,
    required String amount,
    String paymentMethod = "upi",
  }) {
    return _createOrder("/api/v1/monthly/join", {
      "schemeId": schemeId,
      "amount": num.tryParse(amount) ?? amount,
      "paymentMethod": paymentMethod,
    });
  }

  // ✅ Monthly scheme payment on an EXISTING "Monthly Scheme N"
  // (e.g. next month's installment).
  // POST /api/v1/monthly/pay { userSavingsId, amount, paymentMethod }
  // userSavingsId = UserSavings _id (= userSavingsObjectId from
  // GET /api/v1/savings/summary).
  static Future<Map<String, dynamic>?> payMonthlyScheme({
    required String userSavingsId,
    required String amount,
    String paymentMethod = "upi",
  }) {
    return _createOrder("/api/v1/monthly/pay", {
      "userSavingsId": userSavingsId,
      "amount": num.tryParse(amount) ?? amount,
      "paymentMethod": paymentMethod,
    });
  }

  static Future<Map<String, dynamic>?> instantPayment(
    InstantPaymentModels model,
  ) async {
    final token = await LocalStorage.getToken();

    if (token == null) {
      throw Exception("User not logged in");
    }

    final url = Uri.parse("${AppEnv.baseUrl}/api/v1/instant/create");
    final body = {
      "assetType": model.assetType,
      "grams": num.parse(model.grams.toString()),
      "paymentMethod": model.paymentMethod,
    };

    http.Response response;
    try {
      response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );
    } catch (_) {
      throw Exception("Network error. Please check your connection.");
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      data = decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      data = {};
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      return data;
    }
    final message =
        data['message']?.toString() ?? 'Failed to create payment';
    throw Exception('$message (${response.statusCode})');
  }

  // ============================================================
  // VERIFY + SYNC
  // Backend: POST /api/v1/deposit/verify-payment
  //          POST /api/v1/instant/verify-payment
  //          POST /api/v1/deposit/sync-pending
  //          POST /api/v1/instant/sync-pending
  // verify returns the HTTP status code: 200 = success, 202 = not
  // captured yet (retry), 400 = bad signature, null = network error.
  // ============================================================

  static Future<int?> _post(String path, Map<String, dynamic> body) async {
    try {
      final token = await LocalStorage.getToken();
      if (token == null) return null;

      final response = await http.post(
        Uri.parse("${AppEnv.baseUrl}$path"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      return response.statusCode;
    } catch (e) {
      return null;
    }
  }

  static Future<int?> verifyDepositPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    return _post("/api/v1/deposit/verify-payment", {
      "razorpay_order_id": orderId,
      "razorpay_payment_id": paymentId,
      "razorpay_signature": signature,
    });
  }

  static Future<int?> verifyInstantPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    return _post("/api/v1/instant/verify-payment", {
      "razorpay_order_id": orderId,
      "razorpay_payment_id": paymentId,
      "razorpay_signature": signature,
    });
  }

  static Future<bool> syncPendingDeposits() async {
    final status = await _post("/api/v1/deposit/sync-pending", {});
    return status == 200;
  }

  static Future<bool> syncPendingInstantPurchases() async {
    final status = await _post("/api/v1/instant/sync-pending", {});
    return status == 200;
  }
}
