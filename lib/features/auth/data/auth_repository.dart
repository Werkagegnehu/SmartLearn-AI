import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthRepository(apiClient, storage);
});

class UserAuthModel {
  final int id;
  final String email;
  final String fullName;
  final String role;
  final bool isActive;

  UserAuthModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
  });

  factory UserAuthModel.fromJson(Map<String, dynamic> json) {
    return UserAuthModel(
      id: json['id'],
      email: json['email'],
      fullName: json['full_name'],
      role: json['role'] ?? 'student',
      isActive: json['is_active'] ?? true,
    );
  }
}

class AuthRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  AuthRepository(this._apiClient, this._storage);

  Future<UserAuthModel> login(String email, String password) async {
    try {
      final response = await _apiClient.dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });

      final accessToken = response.data['access_token'];
      final refreshToken = response.data['refresh_token'];

      await _storage.saveTokens(accessToken: accessToken, refreshToken: refreshToken);
      await _storage.saveUserEmail(email);

      return await getCurrentUser();
    } on DioException catch (e) {
      final message = e.response?.data['detail'] ?? 'Login failed. Please check credentials.';
      throw Exception(message);
    }
  }

  Future<UserAuthModel> register({
    required String email,
    required String password,
    required String fullName,
    required String role,
  }) async {
    try {
      await _apiClient.dio.post('/auth/register', data: {
        'email': email,
        'password': password,
        'full_name': fullName,
        'role': role,
      });

      // Auto login after registration
      return await login(email, password);
    } on DioException catch (e) {
      final message = e.response?.data['detail'] ?? 'Registration failed.';
      throw Exception(message);
    }
  }

  Future<UserAuthModel> getCurrentUser() async {
    try {
      final response = await _apiClient.dio.get('/auth/me');
      return UserAuthModel.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['detail'] ?? 'Session expired');
    }
  }

  Future<void> logout() async {
    await _storage.clearAll();
  }
}
