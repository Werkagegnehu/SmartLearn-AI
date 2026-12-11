import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/localization/app_localizations_delegates.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/splash_screen.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';

void main() {
  runApp(
    const ProviderScope(
      child: SmartLearnApp(),
    ),
  );
}

class SmartLearnApp extends ConsumerWidget {
  const SmartLearnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceSettingsProvider);
    final locale = ref.watch(languageProvider);
    final authState = ref.watch(authStateProvider);

    return MaterialApp(
      title: 'SmartLearn AI',
      debugShowCheckedModeBanner: false,
      theme: appearance.buildThemeData(Brightness.light),
      darkTheme: appearance.buildThemeData(Brightness.dark),
      themeMode: appearance.themeMode,
      locale: locale,
      supportedLocales: const [
        Locale('en', ''), // English
        Locale('am', ''), // Amharic
        Locale('om', ''), // Afaan Oromo
        Locale('ti', ''), // Tigrinya
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackMaterialLocalizationsDelegate(),
        FallbackCupertinoLocalizationsDelegate(),
        FallbackWidgetsLocalizationsDelegate(),
      ],
      localeResolutionCallback: (deviceLocale, supportedLocales) {
        if (deviceLocale != null) {
          final code = AppLocalizations.normalizeCode(deviceLocale.languageCode);
          for (final supported in supportedLocales) {
            if (supported.languageCode == code) {
              return supported;
            }
          }
        }
        return const Locale('en', '');
      },
      home: _buildHome(authState),
    );
  }

  Widget _buildHome(AuthState authState) {
    switch (authState.status) {
      case AuthStatus.authenticated:
        final role = authState.user?.role.toLowerCase().trim() ?? 'student';
        if (role == 'teacher') {
          return const TeacherDashboardScreen();
        }
        if (role == 'admin') {
          return const AdminDashboardScreen();
        }
        return const MainScaffold();
      case AuthStatus.unauthenticated:
        return const SplashScreen();
      case AuthStatus.loading:
      case AuthStatus.initial:
        return const Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.psychology, size: 80, color: Colors.indigo),
                SizedBox(height: 16),
                CircularProgressIndicator(),
              ],
            ),
          ),
        );
    }
  }
}
