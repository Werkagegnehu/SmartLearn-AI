import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';

enum AuthStatus { initial, authenticated, unauthenticated, loading }

class AuthState {
  final AuthStatus status;
  final UserAuthModel? user;
  final String? errorMessage;

  AuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  factory AuthState.initial() => AuthState(status: AuthStatus.initial);
  factory AuthState.loading() => AuthState(status: AuthStatus.loading);
  factory AuthState.authenticated(UserAuthModel user) =>
      AuthState(status: AuthStatus.authenticated, user: user);
  factory AuthState.unauthenticated([String? message]) =>
      AuthState(status: AuthStatus.unauthenticated, errorMessage: message);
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
    // 1. Instant auto-login from local cached session if present
    final cached = await CredentialManager.getCachedUserProfile();
    if (cached != null) {
      state = AuthState.authenticated(UserAuthModel.fromJson(cached));
    } else {
      state = AuthState.loading();
    }

    // 2. Silently verify or refresh session in the background
    try {
      final token = await _repository.storage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final freshUser = await _repository.getCurrentUser();
        state = AuthState.authenticated(freshUser);
        await CredentialManager.cacheUserProfile(freshUser.toJson());
      } else if (cached == null) {
        state = AuthState.unauthenticated();
      }
    } catch (_) {
      // If server is offline, keep cached user session so app doesn't log user out
      if (cached == null) {
        state = AuthState.unauthenticated();
      }
    }
  }

  Future<void> login(String email, String password) async {
    state = AuthState.loading();
    try {
      final user = await _repository.login(email, password);
      state = AuthState.authenticated(user);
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

  Future<void> logout() async {
    await _repository.logout();
    state = AuthState.unauthenticated();
  }
}
