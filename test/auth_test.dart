import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/presentation/login_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';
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
}
