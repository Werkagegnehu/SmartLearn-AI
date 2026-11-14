import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class CredentialManager {
  static const String _keyEmail = 'smartlearn_saved_email';
  static const String _keyPassword = 'smartlearn_saved_password';
  static const String _keyRememberMe = 'smartlearn_remember_me';
  static const String _keyCachedUser = 'smartlearn_cached_user';
  static const String _keyLocalAccounts = 'smartlearn_local_accounts_list';

  static const String defaultEmail = 'werkagegnehugeletaw@gmail.com';
  static const String defaultPassword = 'password123';

  static Future<void> saveCredentials({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (rememberMe) {
      await prefs.setString(_keyEmail, email);
      await prefs.setString(_keyPassword, password);
      await prefs.setBool(_keyRememberMe, true);
    } else {
      await prefs.remove(_keyEmail);
      await prefs.remove(_keyPassword);
      await prefs.setBool(_keyRememberMe, false);
    }
  }

  static Future<Map<String, dynamic>> loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberMe = prefs.getBool(_keyRememberMe) ?? true;
    final email = prefs.getString(_keyEmail) ?? defaultEmail;
    final password = prefs.getString(_keyPassword) ?? defaultPassword;
    return {
      'email': email,
      'password': password,
      'rememberMe': rememberMe,
    };
  }

  // --- Persistent User Profile for Instant Auto-Login ---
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

  // --- Local Accounts List for One-Tap Account Switcher ---
  static Future<void> addAccountToLocalList({
    required String email,
    required String fullName,
    required String role,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getLocalAccountsList();
    // Avoid duplicate emails
    list.removeWhere((item) => item['email']?.toLowerCase() == email.toLowerCase());
    list.insert(0, {
      'email': email,
      'fullName': fullName,
      'role': role,
    });
    // Keep up to 6 accounts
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
    // Default system accounts available on every install
    return [
      {
        'email': 'werkagegnehugeletaw@gmail.com',
        'fullName': 'Werkagegnehu Geletaw',
        'role': 'Student',
      },
      {
        'email': 'student@smartlearn.ai',
        'fullName': 'Abebe Bikila',
        'role': 'Student',
      },
      {
        'email': 'teacher@smartlearn.ai',
        'fullName': 'Prof. Abebe Bekele',
        'role': 'Instructor',
      },
      {
        'email': 'admin@smartlearn.ai',
        'fullName': 'System Administrator',
        'role': 'Admin',
      },
    ];
  }
}
