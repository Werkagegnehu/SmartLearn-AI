import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/courses/courses_screen.dart';
import 'package:smartlearn_ai/features/dashboard/dashboard_screen.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';
import 'package:smartlearn_ai/features/messages/presentation/messages_screen.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';
import 'package:smartlearn_ai/features/profile/presentation/appearance_settings_screen.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';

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

class _FakeProfileRepo implements ProfileRepository {
  FullProfileData stored;
  _FakeProfileRepo(this.stored);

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
  }) async =>
      stored.user.copyWith(themeMode: themeMode ?? stored.user.themeMode);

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

class _FakeSocket implements MessagingSocketService {
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _states = StreamController<bool>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Stream<bool> get connectionState => _states.stream;

  @override
  bool get isConnected => false;

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}

  @override
  void sendEvent(Map<String, dynamic> payload) {}
}

class _FakeMessagingRepo extends MessagingRepository {
  _FakeMessagingRepo() : super(ApiClient(_InMemStorage()), _InMemStorage());

  @override
  Future<MessagingSummaryModel> getSummary() async =>
      const MessagingSummaryModel();

  @override
  Future<List<ConversationSummaryModel>> listConversations({
    String tab = 'all',
    String? query,
    int limit = 30,
    int offset = 0,
  }) async =>
      const [];

  @override
  Future<List<InAppNotificationModel>> listNotifications() async => const [];

  @override
  Future<ChatAttachmentModel> uploadAttachment({
    required String filePath,
    required String filename,
    int? conversationId,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    throw UnimplementedError();
  }
}

class _ThemedAppHost extends ConsumerWidget {
  final Widget child;
  const _ThemedAppHost({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceSettingsProvider);
    return MaterialApp(
      theme: appearance.buildThemeData(Brightness.light),
      darkTheme: appearance.buildThemeData(Brightness.dark),
      themeMode: appearance.themeMode,
      home: child,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final testUser = UserAuthModel(
    id: 1,
    email: 'student@smartlearn.ai',
    username: 'abebe.s',
    fullName: 'Abebe Bikila',
    role: 'student',
    institution: 'Addis Ababa University',
    educationLevel: 'University / College',
    gradeOrYear: 'Year 2',
    department: 'Computer Science',
    isActive: true,
    isVerified: true,
  );

  group('Light Mode & Dark Mode adaptive screens', () {
    testWidgets('DashboardScreen and CoursesScreen adapt Scaffold background and text colors cleanly between Light and Dark modes', (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(testUser)),
        ],
      );
      addTearDown(container.dispose);

      // Start in Light Mode
      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.light);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _ThemedAppHost(child: DashboardScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      Scaffold lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(lightScaffold.backgroundColor, const Color(0xFFF6F8FC));
      Text lightHeader = tester.widget<Text>(find.text('Quick Learning Hub'));
      expect(lightHeader.style?.color, const Color(0xFF0F172A));

      // Switch dynamically to Dark Mode
      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      Scaffold darkScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(darkScaffold.backgroundColor, const Color(0xFF040814));
      Text darkHeader = tester.widget<Text>(find.text('Quick Learning Hub'));
      expect(darkHeader.style?.color, Colors.white);

      // Verify CoursesScreen adapts too
      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.light);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _ThemedAppHost(child: CoursesScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFFF6F8FC));
      expect(tester.widget<Text>(find.text('Grade 9 – 10 Subjects')).style?.color, const Color(0xFF0F172A));

      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFF040814));
      expect(tester.widget<Text>(find.text('Grade 9 – 10 Subjects')).style?.color, Colors.white);
    });

    testWidgets('MainScaffold, MessagesScreen, and AiTutorScreen switch between Light and Dark themes cleanly', (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(testUser)),
          messagingRepositoryProvider.overrideWithValue(_FakeMessagingRepo()),
          messagingSocketProvider.overrideWithValue(_FakeSocket()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.light);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _ThemedAppHost(child: MainScaffold()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // MainScaffold outer Scaffold uses light background in Light Mode
      final lightMainScaffold = tester.widgetList<Scaffold>(find.byType(Scaffold)).first;
      expect(lightMainScaffold.backgroundColor, const Color(0xFFF6F8FC));

      // Navigate to Messages tab and verify MessagesScreen adapts
      await tester.tap(find.text('Messages').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byType(MessagesScreen),
                matching: find.text('Messages'),
              ),
            )
            .style
            ?.color,
        const Color(0xFF0F172A),
      );

      // Navigate to AI Tutor tab and verify AiTutorScreen adapts
      final bottomNav = find.byKey(const Key('student_bottom_nav'));
      await tester.tap(find.descendant(of: bottomNav, matching: find.text('AI Tutor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .widget<Scaffold>(
              find.descendant(
                of: find.byType(AiTutorScreen),
                matching: find.byType(Scaffold),
              ),
            )
            .backgroundColor,
        const Color(0xFFF6F8FC),
      );

      // Switch to Dark Mode live
      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final darkMainScaffold = tester.widgetList<Scaffold>(find.byType(Scaffold)).first;
      expect(darkMainScaffold.backgroundColor, const Color(0xFF040814));
      expect(
        tester.widget<Scaffold>(find.descendant(of: find.byType(AiTutorScreen), matching: find.byType(Scaffold))).backgroundColor,
        const Color(0xFF040814),
      );
    });

    testWidgets('ProfileScreen and AppearanceQuickSheet toggle Light and Dark themes seamlessly', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeProfileRepo = _FakeProfileRepo(
        FullProfileData(
          user: testUser,
          stats: const ProfileStats(gpa: 3.9, totalStudyHours: 14.0, studyStreak: 4, xpPoints: 650),
          enrolledCourses: const [],
          completion: ProfileRepository.computeLocalCompletion(testUser),
          achievements: const [],
        ),
      );

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(testUser)),
          profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(appearanceSettingsProvider.notifier).setThemeMode(ThemeMode.dark);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _ThemedAppHost(child: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Initially Dark Mode
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFF040814));
      expect(tester.widget<Text>(find.text('Abebe Bikila')).style?.color, Colors.white);

      // Open Appearance Quick Sheet and select Light Mode
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_appearance')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_appearance')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();

      expect(container.read(appearanceSettingsProvider).themeMode, ThemeMode.light);

      // Close sheet and confirm ProfileScreen updated to Light Mode palette
      Navigator.of(tester.element(find.text('Open Advanced Theme Studio'))).pop();
      await tester.pumpAndSettle();

      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFFF6F8FC));
      await tester.scrollUntilVisible(
        find.text('Abebe Bikila'),
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text('Abebe Bikila')).style?.color, const Color(0xFF0F172A));
    });

    testWidgets('AppearanceSettingsScreen mode tabs switch Light, Dark, and System cleanly', (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _ThemedAppHost(child: AppearanceSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(container.read(appearanceSettingsProvider).themeMode, ThemeMode.light);
      expect(Theme.of(tester.element(find.text('Live Interface Preview'))).brightness, Brightness.light);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(appearanceSettingsProvider).themeMode, ThemeMode.dark);
      expect(Theme.of(tester.element(find.text('Live Interface Preview'))).brightness, Brightness.dark);

      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      expect(container.read(appearanceSettingsProvider).themeMode, ThemeMode.system);
    });
  });
}
