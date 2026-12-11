import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists non-secret convenience session metadata (saved email, Remember Me flag,
/// and cached user summary). Plaintext passwords are NEVER stored.
class CredentialManager {
  static const String _keyEmail = 'smartlearn_saved_email';
  static const String _legacyPasswordKey = 'smartlearn_saved_password';
  static const String _keyRememberMe = 'smartlearn_remember_me';
  static const String _keyCachedUser = 'smartlearn_cached_user';
  static const String _keyLocalAccounts = 'smartlearn_local_accounts_list';

  static Future<void> saveCredentials({
    required String email,
    String? password,
    required bool rememberMe,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    // Always purge any legacy stored password for security compliance
    await prefs.remove(_legacyPasswordKey);
    await prefs.setBool(_keyRememberMe, rememberMe);
    if (rememberMe && email.trim().isNotEmpty) {
      await prefs.setString(_keyEmail, email.trim());
    } else {
      await prefs.remove(_keyEmail);
    }
  }

  static Future<Map<String, dynamic>> loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyPasswordKey);
    final rememberMe = prefs.getBool(_keyRememberMe) ?? true;
    final email = rememberMe ? (prefs.getString(_keyEmail) ?? '') : '';
    return {
      'email': email,
      'rememberMe': rememberMe,
    };
  }

  static Future<void> cacheUserProfile(Map<String, dynamic> userJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCachedUser, jsonEncode(userJson));
  }

  static Future<Map<String, dynamic>?> getCachedUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyCachedUser);
    if (str != null && str.isNotEmpty) {
      try {
        return jsonDecode(str) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  static Future<void> clearCachedUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCachedUser);
  }

  static Future<void> addAccountToLocalList({
    required String email,
    required String fullName,
    required String role,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getLocalAccountsList();
    list.removeWhere((item) => item['email']?.toLowerCase() == email.toLowerCase());
    list.insert(0, {
      'email': email,
      'fullName': fullName,
      'role': role,
    });
    if (list.length > 6) list.removeLast();
    await prefs.setString(_keyLocalAccounts, jsonEncode(list));
  }

  static Future<List<Map<String, String>>> getLocalAccountsList() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyLocalAccounts);
    if (str != null && str.isNotEmpty) {
      try {
        final raw = jsonDecode(str) as List;
        return raw.map((e) => Map<String, String>.from(e as Map)).toList();
      } catch (_) {}
    }
    return const [];
  }
}
