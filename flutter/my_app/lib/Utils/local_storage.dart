import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage {
  static const String tokenKey = "auth_token";
   static const String emailKey = "user_email";
  static const String kycPromptedKey = "kyc_prompted";
  static const String welcomeBonusShowKey = "welcome_bonus_show";
  static const String welcomeBonusAmountKey = "welcome_bonus_amount";

  /// Save token
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(tokenKey, token);
  }

    static Future<void> saveEmail(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(emailKey, email);
  }


  /// Get token
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(tokenKey);
  }

    /// Get token
  static Future<String?> getEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(emailKey);
  }


  /// KYC prompt: true once the KYC screen has been shown to this user,
  /// so we don't keep redirecting them to it on every scheme tap.
  static Future<bool> wasKycPrompted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(kycPromptedKey) ?? false;
  }

  static Future<void> markKycPrompted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kycPromptedKey, true);
  }

  /// Welcome bonus cached from /api/v1/cashback/welcome-bonus so the
  /// rewards card renders instantly and survives offline launches.
  static Future<void> saveWelcomeBonus(bool show, num amount) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(welcomeBonusShowKey, show);
    await prefs.setDouble(welcomeBonusAmountKey, amount.toDouble());
  }

  /// Returns (show, amount) or null when never fetched.
  static Future<(bool, double)?> getWelcomeBonus() async {
    final prefs = await SharedPreferences.getInstance();
    final show = prefs.getBool(welcomeBonusShowKey);
    final amount = prefs.getDouble(welcomeBonusAmountKey);
    if (show == null || amount == null) return null;
    return (show, amount);
  }

  /// Remove token (logout)
  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(tokenKey);
    await prefs.remove(emailKey);
    await prefs.remove(kycPromptedKey);
    await prefs.remove(welcomeBonusShowKey);
    await prefs.remove(welcomeBonusAmountKey);
  }
}