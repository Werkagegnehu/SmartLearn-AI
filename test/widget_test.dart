import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/main.dart';

import 'package:smartlearn_ai/core/storage/secure_storage.dart';

void main() {
  testWidgets('SmartLearnApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => FakeAuthNotifier()),
        ],
        child: const SmartLearnApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}

class FakeAuthNotifier extends AuthNotifier {
  FakeAuthNotifier() : super(FakeAuthRepository()) {
    state = AuthState.unauthenticated();
  }
}

class FakeAuthRepository implements AuthRepository {
  @override
  SecureStorageService get storage => SecureStorageService();

  @override
  Future<UserAuthModel> getCurrentUser() async {
    throw Exception('Not logged in');
  }

  @override
  Future<UserAuthModel> login(String email, String password) async {
    return UserAuthModel(id: 1, email: email, fullName: 'Test User', role: 'student', isActive: true);
  }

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
  }) async {
    return UserAuthModel(id: 1, email: email, fullName: fullName, role: role, isActive: true);
  }
}
