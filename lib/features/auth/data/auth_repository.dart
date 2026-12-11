import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/storage/credential_manager.dart';
import 'package:smartlearn_ai/features/auth/data/google_auth_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthRepository(apiClient, storage);
});

final authFlowRepositoryProvider = Provider<AuthFlowRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  final googleAuth = ref.watch(googleAuthServiceProvider);
  return AuthFlowRepository(apiClient, storage, googleAuth);
});

class EmailNotVerifiedException implements Exception {
  final String email;
  final String message;
  EmailNotVerifiedException({required this.email, required this.message});
  @override
  String toString() => message;
}

class EmailVerificationRequiredException implements Exception {
  final String email;
  final String message;
  final bool unverifiedExistingAccount;
  EmailVerificationRequiredException({
    required this.email,
    required this.message,
    this.unverifiedExistingAccount = false,
  });
  @override
  String toString() => message;
}

class RegistrationOutcome {
  final UserAuthModel? user;
  final bool verificationRequired;
  final bool unverifiedExists;
  final int expiresInMinutes;
  final String email;
  final String message;

  const RegistrationOutcome({
    this.user,
    required this.verificationRequired,
    this.unverifiedExists = false,
    this.expiresInMinutes = 15,
    required this.email,
    required this.message,
  });
}

class GoogleAuthOutcome {
  final UserAuthModel? user;
  final bool linkingRequired;
  final String? email;
  final String? linkingToken;
  final String? message;

  const GoogleAuthOutcome._({
    this.user,
    required this.linkingRequired,
    this.email,
    this.linkingToken,
    this.message,
  });

  factory GoogleAuthOutcome.authenticated(UserAuthModel user) =>
      GoogleAuthOutcome._(user: user, linkingRequired: false);

  factory GoogleAuthOutcome.linkingRequired({
    required String email,
    required String linkingToken,
    required String message,
  }) =>
      GoogleAuthOutcome._(
        linkingRequired: true,
        email: email,
        linkingToken: linkingToken,
        message: message,
      );
}

class GoogleAuthConfig {
  final bool configured;
  final String? serverClientId;
  final bool emailVerificationRequired;
  final bool emailDeliveryConfigured;

  const GoogleAuthConfig({
    this.configured = false,
    this.serverClientId,
    this.emailVerificationRequired = true,
    this.emailDeliveryConfigured = false,
  });

  factory GoogleAuthConfig.fromJson(Map<String, dynamic> json) {
    return GoogleAuthConfig(
      configured: json['configured'] as bool? ?? false,
      serverClientId: json['server_client_id'] as String?,
      emailVerificationRequired: json['email_verification_required'] as bool? ?? true,
      emailDeliveryConfigured: json['email_delivery_configured'] as bool? ?? false,
    );
  }
}

class UserAuthModel {
  final int id;
  final String email;
  final String? username;
  final String fullName;
  final String role;
  final String authProvider;
  final String? institution;
  final String? educationLevel;
  final String? gradeOrYear;
  final String? department;
  final String? qualification;
  final String? avatarUrl;
  final String? bio;
  final String? phone;
  final String? learningGoals;
  final String preferredLanguage;
  final String profileVisibility;
  final String themeMode;
  final bool notifyStudyReminders;
  final bool notifyQuizReminders;
  final bool notifyLearningUpdates;
  final int xpPoints;
  final int studyStreak;
  final double totalStudyHours;
  final bool isVerified;
  final bool isActive;
  final bool isSuspended;
  final String? suspensionReason;
  final String verificationStatus;
  final DateTime? lastActive;
  final DateTime? createdAt;

  UserAuthModel({
    required this.id,
    required this.email,
    this.username,
    required this.fullName,
    required this.role,
    this.authProvider = 'email',
    this.institution,
    this.educationLevel,
    this.gradeOrYear,
    this.department,
    this.qualification,
    this.avatarUrl,
    this.bio,
    this.phone,
    this.learningGoals,
    this.preferredLanguage = 'en',
    this.profileVisibility = 'students_only',
    this.themeMode = 'system',
    this.notifyStudyReminders = true,
    this.notifyQuizReminders = true,
    this.notifyLearningUpdates = true,
    this.xpPoints = 0,
    this.studyStreak = 0,
    this.totalStudyHours = 0.0,
    this.isVerified = false,
    required this.isActive,
    this.isSuspended = false,
    this.suspensionReason,
    this.verificationStatus = 'APPROVED',
    this.lastActive,
    this.createdAt,
  });

  UserAuthModel copyWith({
    int? id,
    String? email,
    String? username,
    bool clearUsername = false,
    String? fullName,
    String? role,
    String? authProvider,
    String? institution,
    String? educationLevel,
    String? gradeOrYear,
    String? department,
    String? qualification,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? bio,
    String? phone,
    String? learningGoals,
    String? preferredLanguage,
    String? profileVisibility,
    String? themeMode,
    bool? notifyStudyReminders,
    bool? notifyQuizReminders,
    bool? notifyLearningUpdates,
    int? xpPoints,
    int? studyStreak,
    double? totalStudyHours,
    bool? isVerified,
    bool? isActive,
    bool? isSuspended,
    String? suspensionReason,
    String? verificationStatus,
    DateTime? lastActive,
    DateTime? createdAt,
  }) {
    return UserAuthModel(
      id: id ?? this.id,
      email: email ?? this.email,
      username: clearUsername ? null : (username ?? this.username),
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      authProvider: authProvider ?? this.authProvider,
      institution: institution ?? this.institution,
      educationLevel: educationLevel ?? this.educationLevel,
      gradeOrYear: gradeOrYear ?? this.gradeOrYear,
      department: department ?? this.department,
      qualification: qualification ?? this.qualification,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      bio: bio ?? this.bio,
      phone: phone ?? this.phone,
      learningGoals: learningGoals ?? this.learningGoals,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      profileVisibility: profileVisibility ?? this.profileVisibility,
      themeMode: themeMode ?? this.themeMode,
      notifyStudyReminders: notifyStudyReminders ?? this.notifyStudyReminders,
      notifyQuizReminders: notifyQuizReminders ?? this.notifyQuizReminders,
      notifyLearningUpdates: notifyLearningUpdates ?? this.notifyLearningUpdates,
      xpPoints: xpPoints ?? this.xpPoints,
      studyStreak: studyStreak ?? this.studyStreak,
      totalStudyHours: totalStudyHours ?? this.totalStudyHours,
      isVerified: isVerified ?? this.isVerified,
      isActive: isActive ?? this.isActive,
      isSuspended: isSuspended ?? this.isSuspended,
      suspensionReason: suspensionReason ?? this.suspensionReason,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      lastActive: lastActive ?? this.lastActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserAuthModel.fromJson(Map<String, dynamic> json) {
    return UserAuthModel(
      id: json['id'] as int? ?? 1,
      email: json['email'] as String? ?? 'student@smartlearn.ai',
      username: json['username'] as String?,
      fullName: json['full_name'] as String? ?? 'Student',
      role: json['role'] as String? ?? 'student',
      authProvider: json['auth_provider'] as String? ?? 'email',
      institution: json['institution'] as String?,
      educationLevel: json['education_level'] as String?,
      gradeOrYear: json['grade_or_year'] as String?,
      department: json['department'] as String?,
      qualification: json['qualification'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      phone: json['phone'] as String?,
      learningGoals: json['learning_goals'] as String?,
      preferredLanguage: json['preferred_language'] as String? ?? 'en',
      profileVisibility: json['profile_visibility'] as String? ?? 'students_only',
      themeMode: json['theme_mode'] as String? ?? 'system',
      notifyStudyReminders: json['notify_study_reminders'] as bool? ?? true,
      notifyQuizReminders: json['notify_quiz_reminders'] as bool? ?? true,
      notifyLearningUpdates: json['notify_learning_updates'] as bool? ?? true,
      xpPoints: json['xp_points'] as int? ?? 0,
      studyStreak: json['study_streak'] as int? ?? 0,
      totalStudyHours: (json['total_study_hours'] as num?)?.toDouble() ?? 0.0,
      isVerified: json['is_verified'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      isSuspended: json['is_suspended'] as bool? ?? false,
      suspensionReason: json['suspension_reason']?.toString(),
      verificationStatus: (json['verification_status']?.toString() ?? 'APPROVED').toUpperCase(),
      lastActive: json['last_active'] != null
          ? DateTime.tryParse(json['last_active'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'username': username,
        'full_name': fullName,
        'role': role,
        'auth_provider': authProvider,
        'institution': institution,
        'education_level': educationLevel,
        'grade_or_year': gradeOrYear,
        'department': department,
        'qualification': qualification,
        'avatar_url': avatarUrl,
        'bio': bio,
        'phone': phone,
        'learning_goals': learningGoals,
        'preferred_language': preferredLanguage,
        'profile_visibility': profileVisibility,
        'theme_mode': themeMode,
        'notify_study_reminders': notifyStudyReminders,
        'notify_quiz_reminders': notifyQuizReminders,
        'notify_learning_updates': notifyLearningUpdates,
        'xp_points': xpPoints,
        'study_streak': studyStreak,
        'total_study_hours': totalStudyHours,
        'is_verified': isVerified,
        'is_active': isActive,
        'is_suspended': isSuspended,
        'suspension_reason': suspensionReason,
        'verification_status': verificationStatus,
        'last_active': lastActive?.toIso8601String(),
        'created_at': createdAt?.toIso8601String(),
      };
}

class AuthRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  AuthRepository(this._apiClient, this._storage);

  SecureStorageService get storage => _storage;

  Future<UserAuthModel> login(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/login', data: {
        'email': normalizedEmail,
        'password': password,
      });

      if (response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final accessToken = data['access_token']?.toString();
        final refreshToken = data['refresh_token']?.toString();
        if (accessToken == null || accessToken.isEmpty || refreshToken == null || refreshToken.isEmpty) {
          throw Exception('Authentication server returned an incomplete session.');
        }

        await _storage.saveTokens(accessToken: accessToken, refreshToken: refreshToken);
        await _storage.saveUserEmail(normalizedEmail);

        UserAuthModel user;
        if (data['user'] is Map) {
          user = UserAuthModel.fromJson(Map<String, dynamic>.from(data['user'] as Map));
        } else {
          user = await getCurrentUser();
        }
        await CredentialManager.cacheUserProfile(user.toJson());
        return user;
      }
      throw Exception('Invalid response received from authentication server.');
    } on DioException catch (e) {
      throw _mapAuthDioError(e, fallbackEmail: normalizedEmail, fallbackMsg: 'Sign in failed.');
    }
  }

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
    try {
      final response = await _apiClient.dio.post('/auth/register', data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'full_name': fullName.trim(),
        'role': role.toLowerCase().trim(),
        'institution': institution,
        'education_level': educationLevel,
        'grade_or_year': gradeOrYear,
        'department': department,
        'qualification': qualification,
      });

      if (response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        if (data['verification_required'] == true) {
          throw EmailVerificationRequiredException(
            email: email.trim().toLowerCase(),
            message: data['message']?.toString() ?? 'Please verify your email to continue.',
          );
        }
        return await login(email.trim().toLowerCase(), password);
      }
      throw Exception('Registration failed.');
    } on DioException catch (e) {
      throw _mapAuthDioError(
        e,
        fallbackEmail: email.trim().toLowerCase(),
        fallbackMsg: 'Registration failed.',
      );
    }
  }

  Future<UserAuthModel> getCurrentUser() async {
    try {
      final response = await _apiClient.dio.get('/auth/me');
      if (response.data is Map) {
        final user = UserAuthModel.fromJson(Map<String, dynamic>.from(response.data as Map));
        await CredentialManager.cacheUserProfile(user.toJson());
        return user;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        final refreshed = await _tryRefreshSession();
        if (refreshed != null) {
          return refreshed;
        }
        await _storage.clearAll();
        await CredentialManager.clearCachedUserProfile();
        throw Exception('Session expired');
      }
      final token = await _storage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final cached = await CredentialManager.getCachedUserProfile();
        if (cached != null) {
          return UserAuthModel.fromJson(cached);
        }
      }
      throw Exception('Unable to connect to authentication server.');
    }
    throw Exception('Session expired');
  }

  Future<UserAuthModel?> _tryRefreshSession() async {
    final refreshToken = await _storage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final response = await _apiClient.dio.post('/auth/refresh', data: {
        'refresh_token': refreshToken,
      });
      if (response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final access = data['access_token']?.toString();
        final nextRefresh = data['refresh_token']?.toString();
        if (access != null && nextRefresh != null) {
          await _storage.saveTokens(accessToken: access, refreshToken: nextRefresh);
          if (data['user'] is Map) {
            final user = UserAuthModel.fromJson(Map<String, dynamic>.from(data['user'] as Map));
            await CredentialManager.cacheUserProfile(user.toJson());
            return user;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> logout() async {
    try {
      await _storage.clearAll();
      await CredentialManager.clearCachedUserProfile();
      await GoogleSignInAdapter().signOut();
    } catch (_) {}
  }

  Exception _mapAuthDioError(
    DioException e, {
    required String fallbackEmail,
    required String fallbackMsg,
  }) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return Exception(
        'Cannot reach SmartLearn server. Check your Wi-Fi / internet connection and try again.',
      );
    }
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is Map) {
        final code = detail['code']?.toString();
        final msg = detail['detail']?.toString() ?? fallbackMsg;
        final targetEmail = detail['email']?.toString() ?? fallbackEmail;
        if (code == 'EMAIL_NOT_VERIFIED' || code == 'EMAIL_VERIFICATION_REQUIRED_BEFORE_LINK') {
          return EmailNotVerifiedException(email: targetEmail, message: msg);
        }
        if (code == 'UNVERIFIED_ACCOUNT_EXISTS') {
          return EmailVerificationRequiredException(
            email: targetEmail,
            message: msg,
            unverifiedExistingAccount: true,
          );
        }
        return Exception(msg);
      }
      if (detail is String && detail.isNotEmpty) {
        return Exception(detail);
      }
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg']?.toString();
        if (msg != null && msg.isNotEmpty) {
          return Exception(msg);
        }
      }
    }
    return Exception(fallbackMsg);
  }
}

class AuthFlowRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;
  final GoogleAuthService _googleAuthService;

  AuthFlowRepository(this._apiClient, this._storage, this._googleAuthService);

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
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/register', data: {
        'email': normalizedEmail,
        'password': password,
        'password_confirm': passwordConfirm,
        'full_name': fullName.trim(),
        'role': role.toLowerCase().trim(),
        if (username != null && username.trim().isNotEmpty) 'username': username.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (bio != null && bio.trim().isNotEmpty) 'bio': bio.trim(),
        'institution': institution,
        'education_level': educationLevel,
        'grade_or_year': gradeOrYear,
        'department': department,
        'qualification': qualification,
        if (professionalTitle != null && professionalTitle.trim().isNotEmpty)
          'professional_title': professionalTitle.trim(),
        if (teachingSubjects != null && teachingSubjects.isNotEmpty)
          'teaching_subjects': teachingSubjects,
        if (experienceYears != null) 'experience_years': experienceYears,
      });

      final data = Map<String, dynamic>.from(response.data as Map);
      final reqVerify = data['verification_required'] as bool? ?? true;
      final expires = data['expires_in_minutes'] as int? ?? 15;
      final msg = data['message']?.toString() ?? 'Verification code sent.';

      if (!reqVerify) {
        final authRepo = AuthRepository(_apiClient, _storage);
        final loggedInUser = await authRepo.login(normalizedEmail, password);
        return RegistrationOutcome(
          user: loggedInUser,
          verificationRequired: false,
          email: normalizedEmail,
          message: msg,
        );
      }

      return RegistrationOutcome(
        verificationRequired: true,
        expiresInMinutes: expires,
        email: normalizedEmail,
        message: msg,
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 && data is Map && data['detail'] is Map) {
        final detailMap = Map<String, dynamic>.from(data['detail'] as Map);
        if (detailMap['code'] == 'UNVERIFIED_ACCOUNT_EXISTS') {
          return RegistrationOutcome(
            verificationRequired: true,
            unverifiedExists: true,
            email: detailMap['email']?.toString() ?? normalizedEmail,
            message: detailMap['detail']?.toString() ??
                'This email is already pending verification.',
          );
        }
      }
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Registration failed.',
      );
    }
  }

  Future<UserAuthModel> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/verify-email', data: {
        'email': normalizedEmail,
        'code': code.trim(),
      });
      return await _persistTokenResponse(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Email verification failed.',
      );
    }
  }

  Future<int> resendVerificationCode(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/resend-verification', data: {
        'email': normalizedEmail,
      });
      if (response.data is Map) {
        return (response.data as Map)['cooldown_seconds'] as int? ?? 45;
      }
      return 45;
    } on DioException catch (e) {
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Unable to resend verification code.',
      );
    }
  }

  Future<String> requestPasswordReset(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/forgot-password', data: {
        'email': normalizedEmail,
      });
      if (response.data is Map && response.data['message'] != null) {
        return response.data['message'].toString();
      }
      return 'If an account exists for that email address, a password reset code has been sent.';
    } on DioException catch (e) {
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Unable to process password reset request.',
      );
    }
  }

  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/reset-password', data: {
        'email': normalizedEmail,
        'code': code.trim(),
        'new_password': newPassword,
        'new_password_confirm': confirmPassword,
      });
      if (response.data is Map && response.data['message'] != null) {
        return response.data['message'].toString();
      }
      return 'Your password has been reset.';
    } on DioException catch (e) {
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Password reset failed.',
      );
    }
  }

  Future<GoogleAuthConfig> getGoogleAuthConfig() async {
    try {
      final response = await _apiClient.dio.get('/auth/google/config');
      if (response.data is Map) {
        return GoogleAuthConfig.fromJson(Map<String, dynamic>.from(response.data as Map));
      }
    } catch (_) {}
    return const GoogleAuthConfig();
  }

  Future<GoogleAuthOutcome> signInWithGoogle({String role = 'student'}) async {
    final config = await getGoogleAuthConfig();
    final googleCred = await _googleAuthService.authenticate(
      serverClientId: config.serverClientId,
    );

    try {
      final response = await _apiClient.dio.post('/auth/google', data: {
        'id_token': googleCred.idToken,
        'role': role,
      });
      final user = await _persistTokenResponse(Map<String, dynamic>.from(response.data as Map));
      return GoogleAuthOutcome.authenticated(user);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 && data is Map && data['detail'] is Map) {
        final detail = Map<String, dynamic>.from(data['detail'] as Map);
        if (detail['code'] == 'ACCOUNT_LINK_REQUIRED') {
          return GoogleAuthOutcome.linkingRequired(
            email: detail['email']?.toString() ?? googleCred.email,
            linkingToken: detail['linking_token']?.toString() ?? '',
            message: detail['detail']?.toString() ??
                'Enter your existing password to link Google Sign-In.',
          );
        }
      }
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: googleCred.email,
        fallbackMsg: 'Google Sign-In verification failed on server.',
      );
    }
  }

  Future<UserAuthModel> linkGoogleAccount({
    required String email,
    required String password,
    required String linkingToken,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.dio.post('/auth/google/link', data: {
        'email': normalizedEmail,
        'password': password,
        'linking_token': linkingToken,
      });
      return await _persistTokenResponse(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw AuthRepository(_apiClient, _storage)._mapAuthDioError(
        e,
        fallbackEmail: normalizedEmail,
        fallbackMsg: 'Could not link Google account.',
      );
    }
  }

  Future<UserAuthModel> _persistTokenResponse(Map<String, dynamic> data) async {
    final accessToken = data['access_token']?.toString();
    final refreshToken = data['refresh_token']?.toString();
    if (accessToken == null || accessToken.isEmpty || refreshToken == null || refreshToken.isEmpty) {
      throw Exception('Authentication server returned incomplete tokens.');
    }

    await _storage.saveTokens(accessToken: accessToken, refreshToken: refreshToken);
    await _storage.saveRememberMe(true);

    UserAuthModel user;
    if (data['user'] is Map) {
      user = UserAuthModel.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    } else {
      user = await AuthRepository(_apiClient, _storage).getCurrentUser();
    }

    await _storage.saveUserEmail(user.email);
    await CredentialManager.saveCredentials(email: user.email, rememberMe: true);
    await CredentialManager.cacheUserProfile(user.toJson());
    return user;
  }
}
