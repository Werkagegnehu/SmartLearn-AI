import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

/// Fallback Material Localizations Delegate that ensures unsupported locales
/// like 'om' (Oromo) and 'ti' (Tigrinya) safely fall back to DefaultMaterialLocalizations
/// instead of crashing Flutter with a red & black error screen.
class FallbackMaterialLocalizationsDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    return DefaultMaterialLocalizations.load(locale);
  }

  @override
  bool shouldReload(FallbackMaterialLocalizationsDelegate old) => false;
}

/// Fallback Cupertino Localizations Delegate that ensures 'am', 'om', and 'ti'
/// safely fall back to DefaultCupertinoLocalizations instead of crashing Flutter.
class FallbackCupertinoLocalizationsDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    return DefaultCupertinoLocalizations.load(locale);
  }

  @override
  bool shouldReload(FallbackCupertinoLocalizationsDelegate old) => false;
}
