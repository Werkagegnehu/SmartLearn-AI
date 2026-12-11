import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/localization/translations/auth_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/common_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/home_courses_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/library_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/messages_ai_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/profile_tools_translations.dart';

/// Application-wide localization service supporting:
/// - `en` (English)
/// - `am` (አማርኛ / Amharic)
/// - `om` (Afaan Oromo)
/// - `ti` (ትግርኛ / Tigrinya)
class AppLocalizations {
  final Locale locale;

  const AppLocalizations(this.locale);

  static const List<String> supportedCodes = ['en', 'am', 'om', 'ti'];

  static const AppLocalizations english = AppLocalizations(Locale('en'));

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static final List<Map<String, Map<String, String>>> _modules = [
    commonTranslations,
    authTranslations,
    homeCoursesTranslations,
    libraryTranslations,
    messagesAiTranslations,
    profileToolsTranslations,
  ];

  /// Registers modular feature translation maps cleanly without cyclical imports.
  static void registerModule(Map<String, Map<String, String>> module) {
    if (!_modules.contains(module)) {
      _modules.add(module);
    }
  }

  static String normalizeCode(String? rawCode) {
    if (rawCode == null) return 'en';
    final base = rawCode.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return supportedCodes.contains(base) ? base : 'en';
  }

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ?? english;
  }

  String get languageCode => normalizeCode(locale.languageCode);

  /// Looks up a static key across all registered modules with `{param}` substitution.
  String tr(String key, [Map<String, String>? args]) {
    final code = languageCode;
    String? value;

    for (final module in _modules) {
      value = module[code]?[key];
      if (value != null) break;
    }
    if (value == null && code != 'en') {
      for (final module in _modules) {
        value = module['en']?[key];
        if (value != null) break;
      }
    }
    var result = value ?? key;
    if (args != null && args.isNotEmpty) {
      args.forEach((argKey, argVal) {
        result = result.replaceAll('{$argKey}', argVal);
      });
    }
    return result;
  }

  /// Translates dynamic domain strings (subjects, grades, streams, categories,
  /// roles, resource types) while keeping `'en'` and unknown strings untouched.
  String translateDynamic(String label) {
    final code = languageCode;
    if (code == 'en' || label.trim().isEmpty) return label;
    final map = dynamicDomainTranslations[code];
    if (map == null) return label;
    final exact = map[label];
    if (exact != null) return exact;

    final trimmed = label.trim();
    final trimmedExact = map[trimmed];
    if (trimmedExact != null) return trimmedExact;

    return label;
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedCodes.contains(AppLocalizations.normalizeCode(locale.languageCode));

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(
      AppLocalizations(Locale(AppLocalizations.normalizeCode(locale.languageCode))),
    );
  }

  @override
  bool shouldReload(covariant _AppLocalizationsDelegate old) => false;
}

extension BuildContextLocalizationExt on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  String tr(String key, [Map<String, String>? args]) => AppLocalizations.of(this).tr(key, args);

  String trLabel(String englishLabel) => AppLocalizations.of(this).translateDynamic(englishLabel);
}
