import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final languageProvider = StateNotifierProvider<LanguageNotifier, Locale>((ref) {
  return LanguageNotifier();
});

class LanguageNotifier extends StateNotifier<Locale> {
  LanguageNotifier() : super(const Locale('en')) {
    _loadLanguage();
  }

  static const String _langKey = 'app_language_code';

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_langKey) ?? 'en';
    state = Locale(code);
  }

  Future<void> setLanguage(String languageCode) async {
    if (['en', 'am', 'om', 'ti'].contains(languageCode)) {
      state = Locale(languageCode);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_langKey, languageCode);
    }
  }

  String translate(String key) {
    // Simple localization dictionary for demonstration and multilingual support across en, am, om, ti
    final Map<String, Map<String, String>> translations = {
      'en': {
        'app_title': 'SmartLearn AI',
        'home': 'Home',
        'courses': 'Courses',
        'ai_tutor': 'AI Tutor',
        'library': 'Library',
        'profile': 'Profile',
        'welcome': 'Welcome Back!',
        'learning_plan': "Today's Learning Plan",
        'continue_learning': 'Continue Learning',
        'gpa_overview': 'GPA Overview',
        'study_streak': 'Study Streak',
        'quick_actions': 'Quick Actions',
        'settings': 'Settings',
        'language': 'Language',
        'theme': 'Theme',
        'logout': 'Logout',
      },
      'am': {
        'app_title': 'ስማርት ለርን ኤአይ',
        'home': 'መነሻ',
        'courses': 'ኮርሶች',
        'ai_tutor': 'የAI አስተማሪ',
        'library': 'ቤተ መጻሕፍት',
        'profile': 'መገለጫ',
        'welcome': 'እንኳን ደህና መጡ!',
        'learning_plan': 'የዛሬው የትምህርት እቅድ',
        'continue_learning': 'ትምህርቱን ይቀጥሉ',
        'gpa_overview': 'የውጤት (GPA) እይታ',
        'study_streak': 'የጥናት ቀናት',
        'quick_actions': 'ፈጣን ድርጊቶች',
        'settings': 'ቅንብሮች',
        'language': 'ቋንቋ',
        'theme': 'ገጽታ',
        'logout': 'ውጣ',
      },
      'om': {
        'app_title': 'SmartLearn AI',
        'home': 'Fuula Dura',
        'courses': 'Koorsoota',
        'ai_tutor': 'Barsiisaa AI',
        'library': 'Mana Kitaabaa',
        'profile': 'Proofaayilii',
        'welcome': 'Baga Nagaan Dhuftan!',
        'learning_plan': 'Karoora Barumsaa Har\'aa',
        'continue_learning': 'Barachuu Itti Fufi',
        'gpa_overview': 'Ilaalcha GPA',
        'study_streak': 'Walitti Fufiinsa Qorannoo',
        'quick_actions': 'Tarii Saffisaa',
        'settings': 'Qindaa\'inoota',
        'language': 'Afaan',
        'theme': 'Bifa',
        'logout': 'Ba\'i',
      },
      'ti': {
        'app_title': 'ስማርት ለርን ኤአይ',
        'home': 'መበገሪ',
        'courses': 'ኮርሳት',
        'ai_tutor': 'ናይ AI መምህር',
        'library': 'ቤተ መጻሕፍቲ',
        'profile': 'መገለጺ',
        'welcome': 'እንቋዕ ብደሓን መጻእኹም!',
        'learning_plan': ' ናይ ሎሚ ትምህርቲ መደብ',
        'continue_learning': 'ትምህርቲ ቀጽል',
        'gpa_overview': 'GPA ሓፈሻዊ ትሕዝቶ',
        'study_streak': 'ናይ መጽናዕቲ ሰሙን',
        'quick_actions': 'ቅልጡፍ ተግባራት',
        'settings': 'ምዕራዛት',
        'language': 'ቋንቋ',
        'theme': 'ቅርጺ',
        'logout': 'ውጻእ',
      },
    };

    return translations[state.languageCode]?[key] ?? translations['en']?[key] ?? key;
  }
}

final translationProvider = Provider.family<String, String>((ref, key) {
  final notifier = ref.watch(languageProvider.notifier);
  // Watch languageProvider so it rebuilds when language changes
  ref.watch(languageProvider);
  return notifier.translate(key);
});
