import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';

final languageProvider = StateNotifierProvider<LanguageNotifier, Locale>((ref) {
  return LanguageNotifier();
});

class LanguageNotifier extends StateNotifier<Locale> {
  LanguageNotifier() : super(const Locale('en')) {
    _loadLanguage();
  }

  static const String _langKey = 'app_language_code';
  bool _hasManualMutation = false;

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (_hasManualMutation || !mounted) return;
    final raw = prefs.getString(_langKey);
    if (raw != null && raw.trim().isNotEmpty) {
      state = Locale(AppLocalizations.normalizeCode(raw));
    }
  }

  Future<void> setLanguage(String languageCode) async {
    final normalized = AppLocalizations.normalizeCode(languageCode);
    _hasManualMutation = true;
    state = Locale(normalized);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, normalized);
  }

  String translate(String key, [Map<String, String>? args]) {
    return AppLocalizations(state).tr(key, args);
  }
}

final translationProvider = Provider.family<String, String>((ref, key) {
  final locale = ref.watch(languageProvider);
  return AppLocalizations(locale).tr(key);
});
