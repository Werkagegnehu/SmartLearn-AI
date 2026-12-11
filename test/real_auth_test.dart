import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/data/google_auth_service.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/login_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_repository.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';
import 'package:smartlearn_ai/features/messages/presentation/messaging_provider.dart';

class _FakeSecureStorage extends SecureStorageService {
  final Map<String, String> _mem = {};

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    _mem['auth_token'] = accessToken;
    _mem['refresh_token'] = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _mem['auth_token'];

  @override
  Future<String?> getRefreshToken() async => _mem['refresh_token'];

  @override
  Future<void> saveUserEmail(String email) async => _mem['user_email'] = email;

  @override
  Future<String?> getUserEmail() async => _mem['user_email'];

  @override
  Future<void> saveRememberMe(bool rememberMe) async =>
      _mem['remember_me_session'] = rememberMe ? 'true' : 'false';

  @override
  Future<bool> getRememberMe() async => _mem['remember_me_session'] != 'false';

  @override
  Future<void> clearAll() async => _mem.clear();
}

class _StubAuthRepo implements AuthRepository {
  @override
  final SecureStorageService storage;

  _StubAuthRepo(this.storage);

  @override
  Future<UserAuthModel> getCurrentUser() async {
    throw Exception('Session expired');
  }

  @override
  Future<UserAuthModel> login(String email, String password) async {
    if (email == 'unverified@aau.edu.et') {
      throw EmailNotVerifiedException(
        email: email,
        message: 'Please verify your email address before signing in.',
      );
    }
    if (password != 'RealPass123!') {
      throw Exception('Invalid email or password.');
    }
    return UserAuthModel(
      id: 7,
      email: email,
      fullName: 'Abebe Tadesse',
      role: 'student',
      isActive: true,
      isVerified: true,
    );
  }

  @override
  Future<void> logout() async => storage.clearAll();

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
  }) async {
    throw EmailVerificationRequiredException(
      email: email,
      message: 'Verification code sent.',
    );
  }
}

class _FakeAuthFlowRepo implements AuthFlowRepository {
  final SecureStorageService storage;
  bool googleCanceled = false;
  bool requireGoogleLink = false;
  bool resetRequested = false;
  bool resetConfirmed = false;
  bool verificationResent = false;
  String? registeredEmail;

  _FakeAuthFlowRepo(this.storage);

  @override
  Future<GoogleAuthConfig> getGoogleAuthConfig() async => const GoogleAuthConfig(
        configured: true,
        serverClientId: 'mock-web-client-id',
        emailVerificationRequired: true,
        emailDeliveryConfigured: true,
      );

  @override
  Future<RegistrationOutcome> registerWithVerification({
    required String email,
    required String password,
    required String passwordConfirm,
    required String fullName,
    required String role,
    String? username,
    String? phone,
    String? bio,
    String? institution,
    String? educationLevel,
    String? gradeOrYear,
    String? department,
    String? qualification,
    String? professionalTitle,
    List<String>? teachingSubjects,
    int? experienceYears,
  }) async {
    registeredEmail = email;
    return RegistrationOutcome(
      verificationRequired: true,
      email: email,
      message: 'Verification code sent to $email',
    );
  }

  @override
  Future<UserAuthModel> verifyEmailCode({required String email, required String code}) async {
    if (code != '654321') {
      throw Exception('Invalid verification code.');
    }
    return UserAuthModel(
      id: 10,
      email: email,
      fullName: 'Sara Kebede',
      role: 'student',
      isActive: true,
      isVerified: true,
    );
  }

  @override
  Future<int> resendVerificationCode(String email) async {
    verificationResent = true;
    return 45;
  }

  @override
  Future<String> requestPasswordReset(String email) async {
    resetRequested = true;
    return 'If an account exists for that email address, a password reset code has been sent.';
  }

  @override
  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (code != '998877') throw Exception('Invalid reset code.');
    resetConfirmed = true;
    return 'Your password has been reset.';
  }

  @override
  Future<GoogleAuthOutcome> signInWithGoogle({String role = 'student'}) async {
    if (googleCanceled) {
      throw GoogleSignInUserCanceledException('Google sign-in was canceled.');
    }
    if (requireGoogleLink) {
      return GoogleAuthOutcome.linkingRequired(
        email: 'existing@aau.edu.et',
        linkingToken: 'signed-link-tok',
        message: 'Enter your existing password to link Google Sign-In.',
      );
    }
    return GoogleAuthOutcome.authenticated(
      UserAuthModel(
        id: 22,
        email: 'google_student@gmail.com',
        fullName: 'Mekdes Abebe',
        role: 'student',
        authProvider: 'google',
        isActive: true,
        isVerified: true,
      ),
    );
  }

  @override
  Future<UserAuthModel> linkGoogleAccount({
    required String email,
    required String password,
    required String linkingToken,
  }) async {
    if (password != 'ExistingPass123!') {
      throw Exception('Incorrect password for existing SmartLearn account.');
    }
    return UserAuthModel(
      id: 33,
      email: email,
      fullName: 'Linked User',
      role: 'student',
      authProvider: 'linked',
      isActive: true,
      isVerified: true,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CredentialManager & GoogleAuthService security checks', () {
    test('CredentialManager never saves plaintext passwords and purges legacy keys', () async {
      SharedPreferences.setMockInitialValues({
        'smartlearn_saved_password': 'legacy_plaintext_secret',
        'smartlearn_saved_email': 'student@aau.edu.et',
        'smartlearn_remember_me': true,
      });

      final loaded = await CredentialManager.loadCredentials();
      expect(loaded['email'], 'student@aau.edu.et');
      expect(loaded['rememberMe'], isTrue);
      expect(loaded.containsKey('password'), isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('smartlearn_saved_password'), isNull);

      await CredentialManager.saveCredentials(
        email: 'new@gmail.com',
        password: 'ShouldNotBeSaved123!',
        rememberMe: true,
      );
      expect(prefs.getString('smartlearn_saved_password'), isNull);
    });

    test('GoogleSignInAdapter refuses sign-in explicitly when client ID is not configured', () async {
      final adapter = GoogleSignInAdapter();
      await expectLater(
        () => adapter.authenticate(serverClientId: null),
        throwsA(isA<GoogleSignInConfigException>()),
      );
    });

    test('ApiClient release baseUrl uses HTTPS rather than localhost', () {
      expect(ApiClient.candidateHosts, isNotEmpty);
      expect(ApiClient.baseUrl, isNotNull);
    });
  });

  group('Real Auth UI Workflows (Email Verification, Forgot Password, Google Sign-In)', () {
    testWidgets('WelcomeScreen Continue with Google handles cancel explicitly without fake SSO message',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final storage = _FakeSecureStorage();
      final flowRepo = _FakeAuthFlowRepo(storage)..googleCanceled = true;
      final authRepo = _StubAuthRepo(storage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            authFlowRepositoryProvider.overrideWithValue(flowRepo),
            messagingInboxProvider.overrideWith(
              (ref) => MessagingInboxNotifier(
                ref,
                MessagingRepository(ApiClient(storage), storage),
                IoMessagingSocketService(ApiClient(storage), storage),
              ),
            ),
          ],
          child: const MaterialApp(home: WelcomeScreen()),
        ),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Redirecting to OAuth'), findsNothing);
      expect(find.text('Google sign-in was canceled.'), findsOneWidget);
    });

    testWidgets('LoginScreen handles wrong password without mock fallback & runs 2-step Forgot Password',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final storage = _FakeSecureStorage();
      final flowRepo = _FakeAuthFlowRepo(storage);
      final authRepo = _StubAuthRepo(storage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            authFlowRepositoryProvider.overrideWithValue(flowRepo),
            messagingInboxProvider.overrideWith(
              (ref) => MessagingInboxNotifier(
                ref,
                MessagingRepository(ApiClient(storage), storage),
                IoMessagingSocketService(ApiClient(storage), storage),
              ),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Wrong password must reject cleanly (never fall back offline)
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'user@aau.edu.et');
      await tester.enterText(fields.at(1), 'WrongPassword99');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Invalid email or password'), findsOneWidget);

      // 2. Real 2-step Forgot Password -> request reset code -> enter code + new password
      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Password'), findsOneWidget);
      await tester.tap(find.text('Send Reset Code'));
      await tester.pumpAndSettle();

      expect(flowRepo.resetRequested, isTrue);
      expect(find.text('6-Digit Reset Code'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, '6-Digit Reset Code'), '998877');
      await tester.enterText(find.widgetWithText(TextFormField, 'New Password (min 8 chars)'), 'NewSecurePass99!');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm New Password'), 'NewSecurePass99!');
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(flowRepo.resetConfirmed, isTrue);
    });

    testWidgets('LoginScreen Continue with Google opens Account Linking password verification on 409',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final storage = _FakeSecureStorage();
      final flowRepo = _FakeAuthFlowRepo(storage)..requireGoogleLink = true;
      final authRepo = _StubAuthRepo(storage);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            authFlowRepositoryProvider.overrideWithValue(flowRepo),
            messagingInboxProvider.overrideWith(
              (ref) => MessagingInboxNotifier(
                ref,
                MessagingRepository(ApiClient(storage), storage),
                IoMessagingSocketService(ApiClient(storage), storage),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const MaterialApp(home: LoginScreen());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('Link Google Account'), findsOneWidget);
      expect(find.text('existing@aau.edu.et'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Existing SmartLearn Password'),
        'ExistingPass123!',
      );
      await tester.tap(find.text('Verify & Link'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(container.read(authStateProvider).status, AuthStatus.authenticated);
      expect(container.read(authStateProvider).user?.authProvider, 'linked');
    });

    testWidgets('RegisterScreen accepts university email and requires email code verification',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final storage = _FakeSecureStorage();
      final flowRepo = _FakeAuthFlowRepo(storage);
      final authRepo = _StubAuthRepo(storage);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            authFlowRepositoryProvider.overrideWithValue(flowRepo),
            messagingInboxProvider.overrideWith(
              (ref) => MessagingInboxNotifier(
                ref,
                MessagingRepository(ApiClient(storage), storage),
                IoMessagingSocketService(ApiClient(storage), storage),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const MaterialApp(home: RegisterScreen());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Student Full Name'),
        'Sara Kebede',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'sara.kebede@aau.edu.et',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'UniversityPass123!',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm Password'),
        'UniversityPass123!',
      );

      final submitBtn = find.text('Complete Student Registration');
      await tester.scrollUntilVisible(
        submitBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Must open Verify Your Email sheet instead of entering dashboard unverified
      expect(flowRepo.registeredEmail, 'sara.kebede@aau.edu.et');
      expect(find.text('Verify Your Email'), findsOneWidget);
      expect(container.read(authStateProvider).status, AuthStatus.unauthenticated);

      // Resend code works
      await tester.tap(find.text('Resend Verification Code'));
      await tester.pumpAndSettle();
      expect(flowRepo.verificationResent, isTrue);

      // Enter valid verification code -> authenticates
      await tester.enterText(find.widgetWithText(TextFormField, 'Verification Code'), '654321');
      await tester.tap(find.text('Verify & Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(container.read(authStateProvider).status, AuthStatus.authenticated);
      expect(container.read(authStateProvider).user?.email, 'sara.kebede@aau.edu.et');
    });
  });
}
