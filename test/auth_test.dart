import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/presentation/login_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

class MockAuthRepo implements AuthRepository {
  @override
  SecureStorageService get storage => SecureStorageService();

  @override
  Future<UserAuthModel> getCurrentUser() async =>
      UserAuthModel(id: 1, email: 'user@test.com', fullName: 'Test', role: 'student', isActive: true);

  @override
  Future<UserAuthModel> login(String email, String password) async =>
      UserAuthModel(id: 1, email: email, fullName: 'Test', role: 'student', isActive: true);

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
      UserAuthModel(id: 1, email: email, fullName: fullName, role: role, isActive: true);
}

void main() {
  testWidgets('LoginScreen renders email, password fields and Sign In button', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2)); // Email & Password
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Register Now'), findsOneWidget);

    // Verify backend IP / server dialogs are NEVER displayed
    expect(find.textContaining('192.168.'), findsNothing);
    expect(find.textContaining('127.0.0.1'), findsNothing);
    expect(find.textContaining('Custom Server IP'), findsNothing);
  });

  testWidgets('RegisterScreen displays ONLY Student and Teacher roles (Never Admin)', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Teacher'), findsOneWidget);

    // Verify Admin is NEVER present in registration UI
    expect(find.text('Admin'), findsNothing);
    expect(find.text('Administrator'), findsNothing);

    // Toggle to Teacher role
    await tester.tap(find.text('Teacher'));
    await tester.pumpAndSettle();

    expect(find.text('Highest Qualification'), findsOneWidget);
    expect(find.text('Teacher / Instructor Name'), findsOneWidget);
  });

  testWidgets('Teacher registration supports expanded departments and custom Other input', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Teacher role
    await tester.tap(find.text('Teacher'));
    await tester.pumpAndSettle();

    // Custom 'Other' text field should NOT be visible initially
    expect(find.text('Specify Department / Subject *'), findsNothing);

    // Open the Department / Subject Specialization dropdown
    final deptDropdown = find.widgetWithText(DropdownButtonFormField<String>, 'Department / Subject Specialization');
    await tester.ensureVisible(deptDropdown);
    await tester.tap(deptDropdown);
    await tester.pumpAndSettle();

    // Verify expanded departments and Other option are present in the dropdown overlay
    expect(find.text('Software Engineering'), findsWidgets);
    final menuScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Other (Specify below)'),
      200,
      scrollable: menuScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other (Specify below)').last);
    await tester.pumpAndSettle();

    // Verify custom input appears when Other is selected and accepts input
    expect(find.text('Specify Department / Subject *'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Specify Department / Subject *'),
      'Biomedical Engineering',
    );
    expect(find.text('Biomedical Engineering'), findsOneWidget);
  });

  testWidgets('WelcomeScreen renders reference UI correctly with branding, features, and auth cards', (WidgetTester tester) async {
    // Set a realistic mobile screen size (420 x 920)
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: WelcomeScreen(),
        ),
      ),
    );
    await tester.pump();

    // 1. Branding
    expect(find.text('Learn • Practice • Excel'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);

    // 2. Hero Headings
    expect(find.text('Welcome '), findsOneWidget);
    expect(find.text('Back!'), findsOneWidget);
    expect(find.text('Your Smart Study Companion'), findsOneWidget);
    expect(find.text('for a Brighter Future'), findsOneWidget);

    // 3. Learning Features Bar
    expect(find.text('AI Tutor'), findsOneWidget);
    expect(find.text('24/7'), findsOneWidget);
    expect(find.text('Video Lessons'), findsOneWidget);
    expect(find.text('& Resources'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Quizzes'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);

    // 4. Authentication Card
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    // 5. Must NOT have Guest Login or Facebook Login
    expect(find.text('Continue as Guest'), findsNothing);
    expect(find.text('Guest Login'), findsNothing);
    expect(find.text('Facebook'), findsNothing);

    // 6. Footer
    expect(find.text('Dream Big  •  Learn More  •  Achieve More'), findsOneWidget);

    // 7. Test Language Selector Menu toggle
    await tester.tap(find.text('Language'));
    await tester.pump();

    expect(find.text('English'), findsOneWidget);
    expect(find.text('አማርኛ'), findsOneWidget);
    expect(find.text('Afaan Oromo'), findsOneWidget);
    expect(find.text('ትግርኛ'), findsOneWidget);
  });
}
