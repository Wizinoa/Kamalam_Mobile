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
    try {
      final token = await LocalStorage.getToken();
      if (token == null) throw Exception("User not logged in");

      final response = await http.post(
        Uri.parse("${AppEnv.baseUrl}$path"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return data; // ✅ { success, order: { id: "order_xxx" }, deposit: {...} }
      }

      print("Create Order Error ($path): ${response.body}");
      return null;
    } catch (e) {
      return null;
    }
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
    try {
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

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return data;
      }
      print("Create Payment Error: ${response.body}");
      return null;
    } catch (e) {
      return null;
    }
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
