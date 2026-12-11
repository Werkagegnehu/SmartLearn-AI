import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/core/widgets/user_avatar.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_provider.dart';
import 'package:smartlearn_ai/features/profile/presentation/profile_widgets.dart';
import 'package:smartlearn_ai/features/profile/profile_screen.dart';

class _StubAuthRepository implements AuthRepository {
  @override
  SecureStorageService get storage => SecureStorageService();

  @override
  Future<UserAuthModel> getCurrentUser() async => UserAuthModel(
        id: 1,
        email: 'student@smartlearn.ai',
        fullName: 'Marta Bekele',
        role: 'student',
        isActive: true,
      );

  @override
  Future<UserAuthModel> login(String email, String password) async => getCurrentUser();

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
      getCurrentUser();
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel initialUser) : super(_StubAuthRepository()) {
    state = AuthState.authenticated(initialUser);
  }

  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeProfileRepository implements ProfileRepository {
  FullProfileData stored;
  String? lastChangedPassword;
  bool accountDeleted = false;
  bool revokedOthers = false;

  _FakeProfileRepository(this.stored);

  @override
  Future<FullProfileData> getFullProfile(UserAuthModel? fallbackUser) async {
    return stored;
  }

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
  }) async {
    if (username?.trim().toLowerCase() == 'taken_user') {
      throw Exception('This username is already taken.');
    }
    final nextUser = stored.user.copyWith(
      fullName: fullName.trim(),
      username: (username ?? '').trim().isEmpty ? null : username!.trim().toLowerCase(),
      clearUsername: (username ?? '').trim().isEmpty,
      bio: bio,
      phone: phone,
      institution: institution,
      educationLevel: educationLevel,
      gradeOrYear: gradeOrYear,
      department: department,
      qualification: qualification,
      learningGoals: learningGoals,
    );
    stored = stored.copyWith(
      user: nextUser,
      completion: ProfileRepository.computeLocalCompletion(nextUser),
    );
    return stored;
  }

  @override
  Future<UserAuthModel?> syncPreferences({
    String? preferredLanguage,
    String? themeMode,
    String? profileVisibility,
    bool? notifyStudyReminders,
    bool? notifyQuizReminders,
    bool? notifyLearningUpdates,
  }) async {
    final nextUser = stored.user.copyWith(
      preferredLanguage: preferredLanguage ?? stored.user.preferredLanguage,
      themeMode: themeMode ?? stored.user.themeMode,
      profileVisibility: profileVisibility ?? stored.user.profileVisibility,
      notifyStudyReminders: notifyStudyReminders ?? stored.user.notifyStudyReminders,
      notifyQuizReminders: notifyQuizReminders ?? stored.user.notifyQuizReminders,
      notifyLearningUpdates: notifyLearningUpdates ?? stored.user.notifyLearningUpdates,
    );
    stored = stored.copyWith(user: nextUser);
    return nextUser;
  }

  @override
  Future<UserAuthModel> uploadAvatar(File imageFile) async {
    final nextUser = stored.user.copyWith(avatarUrl: '/api/v1/users/avatars/test.png');
    stored = stored.copyWith(user: nextUser);
    return nextUser;
  }

  @override
  Future<UserAuthModel> removeAvatar() async {
    final nextUser = stored.user.copyWith(clearAvatarUrl: true);
    stored = stored.copyWith(user: nextUser);
    return nextUser;
  }

  @override
  Future<SessionStatusModel?> getSessionStatus() async {
    return SessionStatusModel(
      userId: stored.user.id,
      email: stored.user.email,
      role: stored.user.role,
      tokenVersion: 2,
    );
  }

  @override
  Future<int> revokeOtherSessions() async {
    revokedOthers = true;
    return 3;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword != 'Current123!') {
      throw Exception('Current password is incorrect.');
    }
    lastChangedPassword = newPassword;
  }

  @override
  Future<void> deleteAccount({
    required String password,
    required String confirmation,
  }) async {
    if (confirmation.toUpperCase() != 'DELETE') {
      throw Exception('Please type DELETE to confirm.');
    }
    accountDeleted = true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ProfileRepository validations & URL helpers', () {
    test('validates display names, usernames, and avatar files strictly', () {
      expect(ProfileRepository.validateFullName('A'), isNotNull);
      expect(ProfileRepository.validateFullName('Abebe Bikila'), isNull);

      expect(ProfileRepository.validateUsername('ab'), isNotNull);
      expect(ProfileRepository.validateUsername('invalid space!'), isNotNull);
      expect(ProfileRepository.validateUsername('@hanna.tesfaye'), isNull);
      expect(ProfileRepository.validateUsername(''), isNull);

      expect(ProfileRepository.validateAvatarFile('doc.pdf', 1024), isNotNull);
      expect(ProfileRepository.validateAvatarFile('photo.jpg', 0), isNotNull);
      expect(ProfileRepository.validateAvatarFile('huge.png', 6 * 1024 * 1024), isNotNull);
      expect(ProfileRepository.validateAvatarFile('avatar.webp', 512 * 1024), isNull);
    });

    test('resolves server-relative avatar path against ApiClient origin and keeps local paths', () {
      ApiClient.activeHost = '192.168.3.18';
      expect(
        ProfileRepository.resolveMediaUrl('/api/v1/users/avatars/u1_abc.png'),
        'http://192.168.3.18:8000/api/v1/users/avatars/u1_abc.png',
      );
      expect(
        ProfileRepository.resolveMediaUrl('api/v1/users/avatars/u2_def.jpg'),
        'http://192.168.3.18:8000/api/v1/users/avatars/u2_def.jpg',
      );
      expect(
        ProfileRepository.resolveMediaUrl('https://lh3.googleusercontent.com/a/photo'),
        'https://lh3.googleusercontent.com/a/photo',
      );
      expect(
        ProfileRepository.resolveMediaUrl('/data/user/0/com.smartlearn/cache/picked.jpg'),
        '/data/user/0/com.smartlearn/cache/picked.jpg',
      );
      expect(
        ProfileRepository.resolveMediaUrl('/storage/emulated/0/DCIM/photo.png'),
        '/storage/emulated/0/DCIM/photo.png',
      );
      expect(
        ProfileRepository.resolveMediaUrl('file:///data/user/0/com.smartlearn/photo.webp'),
        'file:///data/user/0/com.smartlearn/photo.webp',
      );
      ApiClient.activeHost = '127.0.0.1';
      expect(
        ProfileRepository.resolveMediaUrl('/api/v1/users/avatars/u1_abc.png'),
        'http://127.0.0.1:8000/api/v1/users/avatars/u1_abc.png',
      );
      expect(ProfileRepository.resolveMediaUrl(null), isNull);
    });

    testWidgets('SmartUserAvatar builds NetworkImage from /api avatar path and updates on host change', (tester) async {
      ApiClient.activeHost = '192.168.3.18';
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SmartUserAvatar(
                avatarUrl: '/api/v1/users/avatars/u12_photo.jpg',
                fullName: 'Werkabi Student',
                size: 80,
              ),
            ),
          ),
        ),
      );

      final initialImg = tester.widget<Image>(find.byType(Image));
      expect(initialImg.image, isA<NetworkImage>());
      expect(
        (initialImg.image as NetworkImage).url,
        'http://192.168.3.18:8000/api/v1/users/avatars/u12_photo.jpg',
      );

      ApiClient.activeHost = '127.0.0.1';
      await tester.pump();

      final updatedImg = tester.widget<Image>(find.byType(Image));
      expect(updatedImg.image, isA<NetworkImage>());
      expect(
        (updatedImg.image as NetworkImage).url,
        'http://127.0.0.1:8000/api/v1/users/avatars/u12_photo.jpg',
      );
    });
  });

  group('ProfileScreen UI & interactive settings flows', () {
    Widget buildHarness(FullProfileData profile, _FakeProfileRepository fakeRepo) {
      return ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _StubAuthNotifier(profile.user)),
          profileRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const MaterialApp(
          home: ProfileScreen(),
        ),
      );
    }

    testWidgets('renders real zero/empty stats cleanly with zero fake placeholders', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final user = UserAuthModel(
        id: 11,
        email: 'liya@smartlearn.ai',
        username: 'liya.k',
        fullName: 'Liya Kebede',
        role: 'student',
        institution: 'Hawassa Secondary School',
        educationLevel: 'Preparatory (Grade 11-12)',
        gradeOrYear: 'Grade 12',
        department: 'Natural Science',
        isActive: true,
      );
      final data = FullProfileData(
        user: user,
        stats: const ProfileStats(gpa: null, totalStudyHours: 0.0, studyStreak: 0, xpPoints: 0),
        enrolledCourses: const [],
        completion: ProfileRepository.computeLocalCompletion(user),
        achievements: const [
          ProfileAchievement(
            badgeKey: 'first_step',
            title: 'First Step',
            description: 'Complete your first lesson',
            iconName: 'school',
            isUnlocked: false,
          ),
        ],
      );
      final fakeRepo = _FakeProfileRepository(data);

      await tester.pumpWidget(buildHarness(data, fakeRepo));
      await tester.pumpAndSettle();

      expect(find.text('Liya Kebede'), findsOneWidget);
      expect(find.text('@liya.k'), findsOneWidget);
      expect(find.text('Student'), findsOneWidget);
      expect(find.text('—'), findsOneWidget); // No GPA yet
      expect(find.text('0.0h'), findsOneWidget);
      expect(find.text('0d'), findsOneWidget);
      expect(find.text('No grades yet'), findsOneWidget);
      expect(find.text('Hawassa Secondary School'), findsOneWidget);
      expect(find.text('Admin Panel'), findsNothing);
    });

    testWidgets('renders real academic stats, enrolled courses, and edits profile', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final user = UserAuthModel(
        id: 22,
        email: 'samuel@smartlearn.ai',
        username: 'samuel_g',
        fullName: 'Samuel Girma',
        role: 'student',
        institution: 'Addis Ababa University',
        educationLevel: 'University / College',
        gradeOrYear: 'Year 3',
        department: 'Computer Science',
        bio: 'Building Ethiopian AI study tools.',
        isActive: true,
      );
      final data = FullProfileData(
        user: user,
        stats: const ProfileStats(
          gpa: 3.78,
          completedCredits: 19,
          semestersCount: 2,
          totalStudyHours: 14.5,
          studyStreak: 5,
          xpPoints: 650,
          level: 2,
          completedLessons: 8,
          enrolledCoursesCount: 1,
        ),
        enrolledCourses: const [
          EnrolledCourseItem(
            id: 5,
            type: 'course',
            title: 'Calculus II & Differential Equations',
            codeOrLevel: 'MATH-202',
            progressPercentage: 65.0,
          ),
        ],
        completion: ProfileRepository.computeLocalCompletion(user),
        achievements: const [
          ProfileAchievement(
            badgeKey: 'academic_planner',
            title: 'Academic Planner',
            description: 'Recorded semester courses for GPA tracking',
            iconName: 'calculate',
            isUnlocked: true,
          ),
        ],
      );
      final fakeRepo = _FakeProfileRepository(data);

      await tester.pumpWidget(buildHarness(data, fakeRepo));
      await tester.pumpAndSettle();

      expect(find.text('3.78'), findsOneWidget);
      expect(find.text('14.5h'), findsOneWidget);
      expect(find.text('5d'), findsOneWidget);
      await tester.ensureVisible(find.text('Calculus II & Differential Equations'));
      expect(find.text('Calculus II & Differential Equations'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Academic Planner'), 200);
      await tester.ensureVisible(find.text('Academic Planner'));
      expect(find.text('Academic Planner'), findsOneWidget);

      // Open Edit Profile sheet and save updated name
      await tester.scrollUntilVisible(find.byKey(const Key('edit_profile_button')), -200);
      await tester.ensureVisible(find.byKey(const Key('edit_profile_button')));
      await tester.tap(find.byKey(const Key('edit_profile_button')));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Display Name'), 'Samuel T. Girma');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Samuel T. Girma'), findsOneWidget);
    });

    testWidgets('language selector shows zero flags and persists selection cleanly', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final user = UserAuthModel(
        id: 33,
        email: 'teacher_h@smartlearn.ai',
        fullName: 'Dr. Hanna Tadesse',
        role: 'teacher',
        institution: 'ASTU',
        department: 'Physics',
        qualification: 'PhD',
        isActive: true,
      );
      final data = FullProfileData(
        user: user,
        stats: const ProfileStats(),
        completion: ProfileRepository.computeLocalCompletion(user),
      );
      final fakeRepo = _FakeProfileRepository(data);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _StubAuthNotifier(user)),
            profileRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const MaterialApp(home: ProfileScreen());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Teacher UI exposes Instructor Studio & Qualification, NOT Admin Panel
      expect(find.text('Qualification'), findsOneWidget);
      expect(find.text('PhD'), findsOneWidget);
      expect(find.text('Instructor Studio'), findsOneWidget);
      expect(find.text('Admin Panel'), findsNothing);

      // Scroll to Language tile & open sheet
      await tester.scrollUntilVisible(find.byKey(const Key('settings_language')), 200);
      await tester.ensureVisible(find.byKey(const Key('settings_language')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_language')));
      await tester.pumpAndSettle();

      expect(find.text('English'), findsAtLeastNWidgets(1));
      expect(find.text('አማርኛ'), findsOneWidget);
      expect(find.text('Afaan Oromo'), findsOneWidget);
      expect(find.text('ትግርኛ'), findsOneWidget);

      // Ensure zero flag emojis are rendered
      expect(find.textContaining('🇪🇹'), findsNothing);
      expect(find.textContaining('🇺🇸'), findsNothing);
      expect(find.textContaining('🇬🇧'), findsNothing);

      await tester.tap(find.text('አማርኛ'));
      await tester.pumpAndSettle();

      expect(container.read(languageProvider).languageCode, 'am');

      // Test Appearance switching (Light / Dark / System)
      await tester.scrollUntilVisible(find.byKey(const Key('settings_appearance')), 200);
      await tester.ensureVisible(find.byKey(const Key('settings_appearance')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_appearance')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(container.read(appearanceSettingsProvider).themeMode, ThemeMode.light);

      // Dismiss Appearance sheet and test Notifications toggle
      Navigator.of(tester.element(find.text('Appearance & Theme'))).pop();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const Key('settings_notifications')), 200);
      await tester.ensureVisible(find.byKey(const Key('settings_notifications')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_notifications')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Study Reminders'));
      await tester.pumpAndSettle();
      expect(container.read(userPreferencesProvider).studyReminders, isFalse);

      // Dismiss Notifications sheet and verify Privacy & Confirmed Account Deletion dialog
      Navigator.of(tester.element(find.text('Notification Preferences'))).pop();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const Key('settings_privacy_data')), 200);
      await tester.ensureVisible(find.byKey(const Key('settings_privacy_data')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_privacy_data')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Private'));
      await tester.pumpAndSettle();
      expect(container.read(userPreferencesProvider).profileVisibility, 'private');
    });

    testWidgets('Account & Security and Delete Account workflows validate and execute cleanly', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final user = UserAuthModel(
        id: 44,
        email: 'security_ui@smartlearn.ai',
        fullName: 'Kebede Mikael',
        role: 'student',
        isActive: true,
      );
      final data = FullProfileData(
        user: user,
        stats: const ProfileStats(),
        completion: ProfileRepository.computeLocalCompletion(user),
      );
      final fakeRepo = _FakeProfileRepository(data);
      bool deleteCallbackTriggered = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => _StubAuthNotifier(user)),
            profileRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => AccountSecuritySheet(
                          user: user,
                          onSignedOut: () {},
                        ),
                      ),
                      child: const Text('Open Security'),
                    ),
                    ElevatedButton(
                      onPressed: () => showDeleteAccountDialog(
                        context,
                        ref,
                        onAccountDeleted: () => deleteCallbackTriggered = true,
                      ),
                      child: const Text('Open Delete Dialog'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Account & Security: revoke sessions + change password
      await tester.tap(find.text('Open Security'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign Out Other Sessions'));
      await tester.pumpAndSettle();
      expect(fakeRepo.revokedOthers, isTrue);

      await tester.tap(find.text('Change Password'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Current Password'), 'Current123!');
      await tester.enterText(find.widgetWithText(TextFormField, 'New Password (min 8 characters)'), 'BrandNew789!');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm New Password'), 'BrandNew789!');
      await tester.ensureVisible(find.text('Update Password'));
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastChangedPassword, 'BrandNew789!');
      Navigator.of(tester.element(find.text('Account & Security'))).pop();
      await tester.pumpAndSettle();

      // 2. Delete Account confirmation requires exact DELETE + password
      await tester.tap(find.text('Open Delete Dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Type DELETE to confirm'), 'WRONG');
      await tester.enterText(find.widgetWithText(TextFormField, 'Current Password'), 'SecretPass123!');
      await tester.tap(find.text('Delete Forever'));
      await tester.pumpAndSettle();
      expect(fakeRepo.accountDeleted, isFalse);
      expect(find.text('Please type DELETE exactly.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Type DELETE to confirm'), 'DELETE');
      await tester.tap(find.text('Delete Forever'));
      await tester.pumpAndSettle();

      expect(fakeRepo.accountDeleted, isTrue);
      expect(deleteCallbackTriggered, isTrue);
    });
  });
}
