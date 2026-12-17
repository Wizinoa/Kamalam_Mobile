import 'package:flutter/material.dart';
import 'package:my_app/Api/payment_api.dart';
import 'package:my_app/Models/instant_payment_models.dart';
import 'package:my_app/Models/payment_models.dart';

class PaymentProvider extends ChangeNotifier {
  bool isLoading = false;

  /// Backend error message from the last failed order/instant call
  /// (e.g. "Scheme completed (400)"). Null on success.
  String? lastError;

  /// Strips the "Exception: " prefix for display.
  static String _cleanError(Object e) {
    var msg = e.toString();
    if (msg.startsWith('Exception: ')) msg = msg.substring(11);
    return msg;
  }

  // ✅ Returns full map so screen can read order.id
  Future<Map<String, dynamic>?> createPayment({
    required String amount,
    required String paymentMethod,
    required String schemeId,
    int? schemeInstance,
    String? savingsId,
  }) async {
    isLoading = true;
    lastError = null;
    notifyListeners();

    final model = PaymentModel(
      amount: amount,
      paymentMethod: paymentMethod,
      schemeId: schemeId,
      schemeInstance: schemeInstance,
      savingsId: savingsId,
    );

    Map<String, dynamic>? data;
    try {
      data = await PaymentApi.createPayment(model);
    } catch (e) {
      lastError = _cleanError(e);
    }

    isLoading = false;
    notifyListeners();

    return data;
  }

  /// Monthly scheme JOIN -> POST /api/v1/monthly/join (new instance).
  Future<Map<String, dynamic>?> joinMonthlyScheme({
    required String schemeId,
    required String amount,
  }) async {
    isLoading = true;
    lastError = null;
    notifyListeners();

    Map<String, dynamic>? data;
    try {
      data = await PaymentApi.joinMonthlyScheme(
        schemeId: schemeId,
        amount: amount,
      );
    } catch (e) {
      lastError = _cleanError(e);
    }

    isLoading = false;
    notifyListeners();

    return data;
  }

  /// Monthly scheme payment on an EXISTING instance ->
  /// POST /api/v1/monthly/pay (userSavingsId = UserSavings _id).
  Future<Map<String, dynamic>?> payMonthlyScheme({
    required String userSavingsId,
    required String amount,
  }) async {
    isLoading = true;
    lastError = null;
    notifyListeners();

    Map<String, dynamic>? data;
    try {
      data = await PaymentApi.payMonthlyScheme(
        userSavingsId: userSavingsId,
        amount: amount,
      );
    } catch (e) {
      lastError = _cleanError(e);
    }

    isLoading = false;
    notifyListeners();

    return data;
  }

    Future<Map<String, dynamic>?> instantPayment({
    required String assetType,
    required String grams,
    required String paymentMethod,
  }) async {
    isLoading = true;
    lastError = null;
    notifyListeners();

    final model = InstantPaymentModels(
      assetType: assetType,
      grams: grams,
      paymentMethod: paymentMethod,
    );

    Map<String, dynamic>? data;
    try {
      data = await PaymentApi.instantPayment(model);
    } catch (e) {
      lastError = _cleanError(e);
    }

    isLoading = false;
    notifyListeners();

    return data;
  }

  // ============================================================
  // VERIFY + SYNC PENDING
  // verify* returns HTTP status: 200 success, 202 not captured yet.
  // ============================================================

  Future<int?> verifyDepositPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    return PaymentApi.verifyDepositPayment(
      orderId: orderId,
      paymentId: paymentId,
      signature: signature,
    );
  }

  Future<int?> verifyInstantPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    return PaymentApi.verifyInstantPayment(
      orderId: orderId,
      paymentId: paymentId,
      signature: signature,
    );
  }

  /// Safety net: backend checks Razorpay for non-success payments and
  /// credits anything that was captured while the app/webhook missed it.
  Future<void> syncPendingPayments() async {
    await Future.wait([
      PaymentApi.syncPendingDeposits(),
      PaymentApi.syncPendingInstantPurchases(),
    ]);
  }
}