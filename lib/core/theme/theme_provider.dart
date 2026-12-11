import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/theme/appearance_settings.dart';

final appearanceSettingsProvider = StateNotifierProvider<AppearanceSettingsNotifier, AppearanceSettings>((ref) {
  return AppearanceSettingsNotifier();
});

// Legacy themeModeProvider for components reading ThemeMode directly
final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(appearanceSettingsProvider).themeMode;
});

class AppearanceSettingsNotifier extends StateNotifier<AppearanceSettings> {
  AppearanceSettingsNotifier() : super(const AppearanceSettings()) {
    _loadPreferences();
  }

  bool _hasManualMutation = false;

  static const String _keyThemeMode = 'app_theme_mode';
  static const String _keyColorPreset = 'app_color_preset';
  static const String _keyAmoled = 'app_amoled_mode';
  static const String _keyCardRadius = 'app_card_radius';
  static const String _keyFontChoice = 'app_font_choice';
  static const String _keyAnimations = 'app_enable_animations';
  static const String _keySpeed = 'app_animation_speed';

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (_hasManualMutation) return;

    final modeStr = prefs.getString(_keyThemeMode);
    ThemeMode mode = ThemeMode.system;
    if (modeStr == 'light') mode = ThemeMode.light;
    if (modeStr == 'dark') mode = ThemeMode.dark;

    final presetStr = prefs.getString(_keyColorPreset);
    AppColorPreset preset = AppColorPreset.indigo;
    for (final p in AppColorPreset.values) {
      if (p.name == presetStr) {
        preset = p;
        break;
      }
    }

    final fontStr = prefs.getString(_keyFontChoice);
    AppFontChoice font = AppFontChoice.plusJakartaSans;
    for (final f in AppFontChoice.values) {
      if (f.name == fontStr) {
        font = f;
        break;
      }
    }

    final isAmoled = prefs.getBool(_keyAmoled) ?? false;
    final cardRadius = prefs.getDouble(_keyCardRadius) ?? 20.0;
    final enableAnimations = prefs.getBool(_keyAnimations) ?? true;
    final speed = prefs.getDouble(_keySpeed) ?? 1.0;

    state = AppearanceSettings(
      themeMode: mode,
      colorPreset: preset,
      isAmoledBlack: isAmoled,
      cardRadius: cardRadius,
      fontChoice: font,
      enableAnimations: enableAnimations,
      animationSpeed: speed,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _hasManualMutation = true;
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode.name);
  }

  Future<void> setColorPreset(AppColorPreset preset) async {
    _hasManualMutation = true;
    state = state.copyWith(colorPreset: preset);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyColorPreset, preset.name);
  }

  Future<void> setAmoledBlack(bool enabled) async {
    state = state.copyWith(isAmoledBlack: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAmoled, enabled);
  }

  Future<void> setCardRadius(double radius) async {
    state = state.copyWith(cardRadius: radius);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyCardRadius, radius);
  }

  Future<void> setFontChoice(AppFontChoice font) async {
    state = state.copyWith(fontChoice: font);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyFontChoice, font.name);
  }

  Future<void> setEnableAnimations(bool enabled) async {
    state = state.copyWith(enableAnimations: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAnimations, enabled);
  }

  Future<void> setAnimationSpeed(double speed) async {
    state = state.copyWith(animationSpeed: speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keySpeed, speed);
  }

  Future<void> setThemeModeFromString(String modeName) async {
    ThemeMode mode = ThemeMode.system;
    if (modeName == 'light') mode = ThemeMode.light;
    if (modeName == 'dark') mode = ThemeMode.dark;
    await setThemeMode(mode);
  }
}
