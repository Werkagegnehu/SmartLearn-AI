import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';

enum AuthStatus { initial, authenticated, unauthenticated, loading }

class AuthState {
  final AuthStatus status;
  final UserAuthModel? user;
  final String? errorMessage;
  final String? errorCode;

  AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.errorCode,
  });

  factory AuthState.initial() => AuthState(status: AuthStatus.initial);
  factory AuthState.loading() => AuthState(status: AuthStatus.loading);
  factory AuthState.authenticated(UserAuthModel user) =>
      AuthState(status: AuthStatus.authenticated, user: user);
  factory AuthState.unauthenticated([String? message, String? errorCode]) =>
      AuthState(status: AuthStatus.unauthenticated, errorMessage: message, errorCode: errorCode);
}

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthNotifier(repository);
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthNotifier(this._repository) : super(AuthState.initial()) {
    checkAuthStatus();
  }

  Future<void> checkAuthStatus() async {
    final rememberMe = await _repository.storage.getRememberMe();
    if (!rememberMe) {
      await _repository.logout();
      state = AuthState.unauthenticated();
      return;
    }

    final token = await _repository.storage.getAccessToken();
    if (token == null || token.isEmpty) {
      await CredentialManager.clearCachedUserProfile();
      state = AuthState.unauthenticated();
      return;
    }

    // Optimistic restore only when a remembered secure session token exists
    final cached = await CredentialManager.getCachedUserProfile();
    if (cached != null) {
      state = AuthState.authenticated(UserAuthModel.fromJson(cached));
    } else {
      state = AuthState.loading();
    }

    // Verify or refresh session cleanly with backend
    try {
      final freshUser = await _repository.getCurrentUser();
      state = AuthState.authenticated(freshUser);
      await CredentialManager.cacheUserProfile(freshUser.toJson());
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('Session expired') || cached == null) {
        await _repository.logout();
        state = AuthState.unauthenticated();
      }
    }
  }

  Future<void> login(String email, String password) async {
    state = AuthState.loading();
    try {
      final user = await _repository.login(email, password);
      state = AuthState.authenticated(user);
    } on EmailNotVerifiedException catch (e) {
      state = AuthState.unauthenticated(e.message, 'EMAIL_NOT_VERIFIED');
    } catch (e) {
      state = AuthState.unauthenticated(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> register({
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
    state = AuthState.loading();
    try {
      final user = await _repository.register(
        email: email,
        password: password,
        fullName: fullName,
        role: role,
        institution: institution,
        educationLevel: educationLevel,
        gradeOrYear: gradeOrYear,
        department: department,
        qualification: qualification,
      );
      state = AuthState.authenticated(user);
    } catch (e) {
      state = AuthState.unauthenticated(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> updateUser(UserAuthModel user) async {
    state = AuthState.authenticated(user);
    try {
      await CredentialManager.cacheUserProfile(user.toJson());
      await CredentialManager.addAccountToLocalList(
        email: user.email,
        fullName: user.fullName,
        role: user.role,
      );
    } catch (_) {}
  }

  Future<void> refreshUser() async {
    try {
      final user = await _repository.getCurrentUser();
      await updateUser(user);
    } catch (_) {}
  }

  Future<void> logout() async {
    await _repository.logout();
    state = AuthState.unauthenticated();
  }
}
