import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/app_localizations_delegates.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/localization/translations/auth_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/common_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/home_courses_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/library_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/messages_ai_translations.dart';
import 'package:smartlearn_ai/core/localization/translations/profile_tools_translations.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_provider.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_widgets.dart';

class _InMemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'fake-token';

  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthRepo implements AuthRepository {
  final UserAuthModel user;
  _StubAuthRepo(this.user);

  @override
  SecureStorageService get storage => _InMemStorage();

  @override
  Future<UserAuthModel> getCurrentUser() async => user;

  @override
  Future<UserAuthModel> login(String email, String password) async => user;

  @override
  Future<void> logout() async {}

  @override
  Future<UserAuthModel> register({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? institution,
    String? educationLevel,
    String? gradeOrYear,
    String? department,
    String? qualification,
  }) async =>
      user;
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user) : super(_StubAuthRepo(user)) {
    state = AuthState.authenticated(user);
  }

  @override
  Future<void> checkAuthStatus() async {}
}

class _OfflineLanguageProfileRepo implements ProfileRepository {
  FullProfileData stored;
  Completer<UserAuthModel?>? pendingSync;
  bool shouldThrowSync = false;

  _OfflineLanguageProfileRepo(this.stored);

  @override
  Future<FullProfileData> getFullProfile(UserAuthModel? fallbackUser) async => stored;

  @override
  Future<FullProfileData> updateProfile({
    required UserAuthModel currentUser,
    required String fullName,
    String? username,
    String? bio,
    String? phone,
    String? institution,
    String? educationLevel,
    String? gradeOrYear,
    String? department,
    String? qualification,
    String? learningGoals,
  }) async =>
      stored;

  @override
  Future<UserAuthModel?> syncPreferences({
    String? preferredLanguage,
    String? themeMode,
    String? profileVisibility,
    bool? notifyStudyReminders,
    bool? notifyQuizReminders,
    bool? notifyLearningUpdates,
  }) async {
    if (shouldThrowSync) {
      throw const SocketException('Offline backend');
    }
    if (pendingSync != null) {
      return pendingSync!.future;
    }
    return stored.user.copyWith(
      preferredLanguage: preferredLanguage ?? stored.user.preferredLanguage,
    );
  }

  @override
  Future<UserAuthModel> uploadAvatar(File imageFile) async => stored.user;

  @override
  Future<UserAuthModel> removeAvatar() async => stored.user;

  @override
  Future<SessionStatusModel?> getSessionStatus() async => null;

  @override
  Future<int> revokeOtherSessions() async => 0;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> deleteAccount({
    required String password,
    required String confirmation,
  }) async {}
}

Set<String> _extractPlaceholders(String value) {
  return RegExp(r'\{([a-zA-Z0-9_]+)\}')
      .allMatches(value)
      .map((m) => m.group(1)!)
      .toSet();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final testUser = UserAuthModel(
    id: 7,
    email: 'learner@smartlearn.ai',
    username: 'mekdes.t',
    fullName: 'Mekdes Tadesse',
    role: 'student',
    institution: 'Addis Ababa University',
    educationLevel: 'University / College',
    gradeOrYear: 'Year 2',
    department: 'Computer Science',
    isActive: true,
    isVerified: true,
  );

  group('Translation dictionaries completeness & placeholder parity', () {
    final modules = <String, Map<String, Map<String, String>>>{
      'commonTranslations': commonTranslations,
      'authTranslations': authTranslations,
      'homeCoursesTranslations': homeCoursesTranslations,
      'libraryTranslations': libraryTranslations,
      'messagesAiTranslations': messagesAiTranslations,
      'profileToolsTranslations': profileToolsTranslations,
    };

    for (final entry in modules.entries) {
      test('${entry.key} has non-empty en, am, om, ti translations and matching placeholders', () {
        final dict = entry.value;
        final enMap = dict['en'];
        expect(enMap, isNotNull, reason: '${entry.key} missing en');

        for (final lang in ['am', 'om', 'ti']) {
          final langMap = dict[lang];
          expect(langMap, isNotNull, reason: '${entry.key} missing $lang');

          for (final kv in enMap!.entries) {
            final translated = langMap![kv.key];
            expect(
              translated,
              isNotNull,
              reason: '${entry.key}[$lang] missing key "${kv.key}"',
            );
            expect(
              translated!.trim().isNotEmpty,
              isTrue,
              reason: '${entry.key}[$lang]["${kv.key}"] is empty',
            );
            expect(
              _extractPlaceholders(translated),
              equals(_extractPlaceholders(kv.value)),
              reason: '${entry.key}[$lang]["${kv.key}"] placeholder mismatch',
            );
          }
        }
      });
    }

    test('dynamicDomainTranslations has parity across am, om, and ti', () {
      final amKeys = dynamicDomainTranslations['am']!.keys.toSet();
      final omKeys = dynamicDomainTranslations['om']!.keys.toSet();
      final tiKeys = dynamicDomainTranslations['ti']!.keys.toSet();

      expect(omKeys, equals(amKeys));
      expect(tiKeys, equals(amKeys));

      for (final lang in ['am', 'om', 'ti']) {
        for (final kv in dynamicDomainTranslations[lang]!.entries) {
          expect(
            kv.value.trim().isNotEmpty,
            isTrue,
            reason: 'dynamicDomainTranslations[$lang]["${kv.key}"] is empty',
          );
        }
      }
    });
  });

  group('Real-device locale delegate resolution & normalization', () {
    test('normalizeCode resolves regional locales safely to supported codes', () {
      expect(AppLocalizations.normalizeCode('en_US'), 'en');
      expect(AppLocalizations.normalizeCode('am_ET'), 'am');
      expect(AppLocalizations.normalizeCode('om_ET'), 'om');
      expect(AppLocalizations.normalizeCode('ti-ER'), 'ti');
      expect(AppLocalizations.normalizeCode('unknown'), 'en');
      expect(AppLocalizations.normalizeCode(null), 'en');
    });

    testWidgets('MaterialApp with fallback delegates loads Material, Widgets, and Cupertino for en, am, om, ti', (tester) async {
      for (final code in ['en', 'am', 'om', 'ti']) {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(code),
            supportedLocales: const [
              Locale('en', ''),
              Locale('am', ''),
              Locale('om', ''),
              Locale('ti', ''),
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
            home: Builder(
              builder: (ctx) {
                capturedContext = ctx;
                return Scaffold(
                  body: Column(
                    children: [
                      Text(ctx.tr('welcome_back_word')),
                      Text(ctx.tr('language_name_$code')),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        expect(AppLocalizations.of(capturedContext).languageCode, code);
        expect(MaterialLocalizations.of(capturedContext), isNotNull);
        expect(WidgetsLocalizations.of(capturedContext), isNotNull);
        expect(CupertinoLocalizations.of(capturedContext), isNotNull);
        expect(find.text(commonTranslations[code]!['language_name_$code']!), findsOneWidget);
        expect(find.text(authTranslations[code]!['welcome_back_word']!), findsOneWidget);
      }
    });
  });

  group('LanguageNotifier & live offline switching', () {
    test('manual setLanguage is never overwritten by slow initial load', () async {
      SharedPreferences.setMockInitialValues({'app_language_code': 'am'});
      final notifier = LanguageNotifier();
      await notifier.setLanguage('om');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state.languageCode, 'om');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_language_code'), 'om');
    });

    testWidgets('LanguageSelectorSheet updates all 4 languages immediately even when backend sync stalls or fails', (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final completer = Completer<UserAuthModel?>();
      addTearDown(() {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });

      final repo = _OfflineLanguageProfileRepo(
        FullProfileData(
          user: testUser,
          stats: const ProfileStats(gpa: 3.8, totalStudyHours: 10.0, studyStreak: 3, xpPoints: 400),
          enrolledCourses: const [],
          completion: ProfileRepository.computeLocalCompletion(testUser),
          achievements: const [],
        ),
      )..pendingSync = completer;

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(testUser)),
          profileRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) {
              final locale = ref.watch(languageProvider);
              return MaterialApp(
                locale: locale,
                supportedLocales: const [
                  Locale('en', ''),
                  Locale('am', ''),
                  Locale('om', ''),
                  Locale('ti', ''),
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
                home: Scaffold(
                  body: Builder(
                    builder: (ctx) => Column(
                      children: [
                        Text(ctx.tr('app_language')),
                        ElevatedButton(
                          onPressed: () => showModalBottomSheet<void>(
                            context: ctx,
                            builder: (_) => const LanguageSelectorSheet(),
                          ),
                          child: const Text('Open Picker'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Afaan Oromo while backend sync never finishes yet
      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afaan Oromo'));
      await tester.pumpAndSettle();

      expect(container.read(languageProvider).languageCode, 'om');
      expect(
        container.read(profileControllerProvider).valueOrNull?.user.preferredLanguage ??
            container.read(authStateProvider).user?.preferredLanguage,
        'om',
      );
      expect(find.text(commonTranslations['om']!['app_language']!), findsOneWidget);
      expect(completer.isCompleted, isFalse);

      // Now simulate hard network failure while switching to Tigrinya and Amharic
      repo.pendingSync = null;
      repo.shouldThrowSync = true;

      for (final target in [
        ('ti', 'ትግርኛ'),
        ('am', 'አማርኛ'),
        ('en', 'English'),
      ]) {
        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(target.$2));
        await tester.pumpAndSettle();

        expect(container.read(languageProvider).languageCode, target.$1);
        expect(find.text(commonTranslations[target.$1]!['app_language']!), findsOneWidget);
      }
    });

    testWidgets('WelcomeScreen switches UI strings live across en, am, om, ti', (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) {
              final locale = ref.watch(languageProvider);
              return MaterialApp(
                locale: locale,
                supportedLocales: const [
                  Locale('en', ''),
                  Locale('am', ''),
                  Locale('om', ''),
                  Locale('ti', ''),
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
                home: const WelcomeScreen(),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      for (final code in ['am', 'om', 'ti', 'en']) {
        await container.read(languageProvider.notifier).setLanguage(code);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(commonTranslations[code]!['app_tagline']!), findsOneWidget);
        expect(find.text(authTranslations[code]!['create_account']!), findsOneWidget);
      }
    });

    testWidgets(
      'LanguageSelectorSheet renders without overflow on small Android screens, landscape, cutouts, nav bars, and large text scale in Light/Dark modes',
      (tester) async {
        final recordedErrors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          recordedErrors.add(details);
        };
        addTearDown(() {
          FlutterError.onError = prevOnError;
        });

        final user = UserAuthModel(
          id: 501,
          email: 'mobile_ui@smartlearn.ai',
          fullName: 'Abebe Kebede',
          role: 'student',
          isActive: true,
          isVerified: true,
        );
        final repo = _OfflineLanguageProfileRepo(
          FullProfileData(
            user: user,
            stats: const ProfileStats(gpa: 3.7, totalStudyHours: 14, studyStreak: 4, xpPoints: 250),
            completion: ProfileRepository.computeLocalCompletion(user),
          ),
        );

        Future<void> pumpAndVerifyScenario({
          required Size physicalSize,
          required double textScale,
          required Brightness brightness,
          required bool scrollControlled,
          required String targetCode,
          required String targetNativeLabel,
          required EdgeInsets systemViewPadding,
        }) async {
          recordedErrors.clear();
          tester.view.physicalSize = physicalSize;
          tester.view.devicePixelRatio = 1.0;
          tester.view.viewPadding = FakeViewPadding(
            left: systemViewPadding.left,
            top: systemViewPadding.top,
            right: systemViewPadding.right,
            bottom: systemViewPadding.bottom,
          );
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetViewPadding();
          });

          final container = ProviderContainer(
            overrides: [
              authStateProvider.overrideWith((_) => _StubAuthNotifier(user)),
              profileRepositoryProvider.overrideWithValue(repo),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: Consumer(
                builder: (context, ref, _) {
                  final locale = ref.watch(languageProvider);
                  return MaterialApp(
                    locale: locale,
                    theme: ThemeData(brightness: brightness, useMaterial3: true),
                    supportedLocales: const [
                      Locale('en', ''),
                      Locale('am', ''),
                      Locale('om', ''),
                      Locale('ti', ''),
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
                    builder: (ctx, child) => MediaQuery(
                      data: MediaQuery.of(ctx).copyWith(
                        textScaler: TextScaler.linear(textScale),
                      ),
                      child: child!,
                    ),
                    home: Scaffold(
                      body: Builder(
                        builder: (ctx) => Center(
                          child: ElevatedButton(
                            key: const Key('open_lang_sheet_btn'),
                            onPressed: () => showModalBottomSheet<void>(
                              context: ctx,
                              isScrollControlled: scrollControlled,
                              useSafeArea: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => const LanguageSelectorSheet(),
                            ),
                            child: const Text('Open Language Sheet'),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('open_lang_sheet_btn')));
          await tester.pumpAndSettle();

          expect(find.byType(LanguageSelectorSheet), findsOneWidget);
          expect(find.byKey(const Key('language_selector_list')), findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(recordedErrors, isEmpty, reason: 'Unexpected layout/overflow error on $physicalSize textScale=$textScale');

          // Ensure every language option (especially the 4th option Tigrinya) is reachable via scroll
          final optionFinder = find.byKey(Key('language_option_$targetCode'));
          await tester.scrollUntilVisible(
            optionFinder,
            120,
            scrollable: find.descendant(
              of: find.byKey(const Key('language_selector_list')),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.pumpAndSettle();

          expect(optionFinder, findsOneWidget);
          expect(find.text(targetNativeLabel), findsOneWidget);
          expect(recordedErrors, isEmpty);

          // Select target language and confirm sheet closes safely & updates locale immediately
          await tester.tap(optionFinder);
          await tester.pumpAndSettle();

          expect(find.byType(LanguageSelectorSheet), findsNothing);
          expect(container.read(languageProvider).languageCode, targetCode);
          expect(recordedErrors, isEmpty);
        }

        // 1. Small Android portrait screen (360x640) with nav bar + cutout + large text scale (Dark)
        await pumpAndVerifyScenario(
          physicalSize: const Size(360, 640),
          textScale: 1.6,
          brightness: Brightness.dark,
          scrollControlled: true,
          targetCode: 'ti',
          targetNativeLabel: 'ትግርኛ',
          systemViewPadding: const EdgeInsets.only(top: 32, bottom: 48),
        );

        // 2. Small Android portrait even when caller omits isScrollControlled (9/16 cap)
        await pumpAndVerifyScenario(
          physicalSize: const Size(360, 640),
          textScale: 1.35,
          brightness: Brightness.light,
          scrollControlled: false,
          targetCode: 'om',
          targetNativeLabel: 'Afaan Oromo',
          systemViewPadding: const EdgeInsets.only(top: 24, bottom: 48),
        );

        // 3. Landscape small phone orientation (640x360) with large text scale (1.5x)
        await pumpAndVerifyScenario(
          physicalSize: const Size(640, 360),
          textScale: 1.5,
          brightness: Brightness.dark,
          scrollControlled: true,
          targetCode: 'am',
          targetNativeLabel: 'አማርኛ',
          systemViewPadding: const EdgeInsets.only(left: 24, bottom: 24),
        );

        // 4. Portrait switch back to English
        await pumpAndVerifyScenario(
          physicalSize: const Size(320, 568),
          textScale: 1.4,
          brightness: Brightness.light,
          scrollControlled: true,
          targetCode: 'en',
          targetNativeLabel: 'English',
          systemViewPadding: const EdgeInsets.only(top: 24, bottom: 36),
        );
      },
    );

    testWidgets(
      'Language choice persists across app restart and double-tap selection never pops twice',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final delayedCompleter = Completer<UserAuthModel?>();
        addTearDown(() {
          if (!delayedCompleter.isCompleted) {
            delayedCompleter.complete(null);
          }
        });

        final user = UserAuthModel(
          id: 502,
          email: 'persist@smartlearn.ai',
          fullName: 'Marta Tesfaye',
          role: 'student',
          isActive: true,
          isVerified: true,
        );
        final repo = _OfflineLanguageProfileRepo(
          FullProfileData(
            user: user,
            stats: const ProfileStats(),
            completion: ProfileRepository.computeLocalCompletion(user),
          ),
        )..pendingSync = delayedCompleter;

        final container1 = ProviderContainer(
          overrides: [
            authStateProvider.overrideWith((_) => _StubAuthNotifier(user)),
            profileRepositoryProvider.overrideWithValue(repo),
          ],
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container1,
            child: MaterialApp(
              supportedLocales: const [Locale('en'), Locale('am'), Locale('om'), Locale('ti')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                FallbackMaterialLocalizationsDelegate(),
                FallbackCupertinoLocalizationsDelegate(),
                FallbackWidgetsLocalizationsDelegate(),
              ],
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => ElevatedButton(
                    key: const Key('open_for_persist_btn'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: ctx,
                      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const LanguageSelectorSheet(),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_for_persist_btn')));
        await tester.pumpAndSettle();

        // Rapid double-tap on Tigrinya option must update locale once and close cleanly
        final tiOption = find.byKey(const Key('language_option_ti'));
        await tester.tap(tiOption);
        await tester.tap(tiOption, warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(find.byType(LanguageSelectorSheet), findsNothing);
        expect(find.byKey(const Key('open_for_persist_btn')), findsOneWidget);
        expect(container1.read(languageProvider).languageCode, 'ti');
        container1.dispose();

        // Simulate cold restart with brand new ProviderContainer reading persisted SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('app_language_code'), 'ti');

        final restartedContainer = ProviderContainer();
        addTearDown(restartedContainer.dispose);
        // Trigger LanguageNotifier construction and allow _loadLanguage async read to complete
        restartedContainer.read(languageProvider);
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        expect(restartedContainer.read(languageProvider).languageCode, 'ti');
      },
    );

    testWidgets(
      'Other settings sheets (Appearance, Notifications, Privacy) render without overflow on small landscape screens with large text scale',
      (tester) async {
        final recordedErrors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => recordedErrors.add(details);
        addTearDown(() => FlutterError.onError = prevOnError);

        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final user = UserAuthModel(
          id: 503,
          email: 'sheets@smartlearn.ai',
          fullName: 'Dawit Hailu',
          role: 'student',
          isActive: true,
          isVerified: true,
        );
        final repo = _OfflineLanguageProfileRepo(
          FullProfileData(
            user: user,
            stats: const ProfileStats(),
            completion: ProfileRepository.computeLocalCompletion(user),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith((_) => _StubAuthNotifier(user)),
              profileRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                FallbackMaterialLocalizationsDelegate(),
                FallbackCupertinoLocalizationsDelegate(),
                FallbackWidgetsLocalizationsDelegate(),
              ],
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1.6)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Column(
                    children: [
                      ElevatedButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: ctx,
                          isScrollControlled: true,
                          useSafeArea: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const AppearanceQuickSheet(),
                        ),
                        child: const Text('Appearance'),
                      ),
                      ElevatedButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: ctx,
                          isScrollControlled: true,
                          useSafeArea: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const NotificationsSettingsSheet(),
                        ),
                        child: const Text('Notifications'),
                      ),
                      ElevatedButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: ctx,
                          isScrollControlled: true,
                          useSafeArea: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => PrivacyDataSheet(onDeleteAccountRequested: () {}),
                        ),
                        child: const Text('Privacy'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sheetChecks = <(String, Type)>[
          ('Appearance', AppearanceQuickSheet),
          ('Notifications', NotificationsSettingsSheet),
          ('Privacy', PrivacyDataSheet),
        ];
        for (final (label, sheetType) in sheetChecks) {
          recordedErrors.clear();
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(find.byType(sheetType), findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(recordedErrors, isEmpty, reason: 'Overflow in $label sheet on small landscape screen');
          Navigator.of(tester.element(find.byType(sheetType))).pop();
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
