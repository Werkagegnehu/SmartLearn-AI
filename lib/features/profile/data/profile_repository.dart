import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return ProfileRepository(apiClient, storage);
});

class ProfileStats {
  final double? gpa;
  final double completedCredits;
  final int semestersCount;
  final double totalStudyHours;
  final int studyStreak;
  final int xpPoints;
  final int level;
  final int completedLessons;
  final int quizzesCompleted;
  final int enrolledCoursesCount;

  const ProfileStats({
    this.gpa,
    this.completedCredits = 0.0,
    this.semestersCount = 0,
    this.totalStudyHours = 0.0,
    this.studyStreak = 0,
    this.xpPoints = 0,
    this.level = 1,
    this.completedLessons = 0,
    this.quizzesCompleted = 0,
    this.enrolledCoursesCount = 0,
  });

  factory ProfileStats.fromJson(Map<String, dynamic> json) {
    return ProfileStats(
      gpa: (json['gpa'] as num?)?.toDouble(),
      completedCredits: (json['completed_credits'] as num?)?.toDouble() ?? 0.0,
      semestersCount: json['semesters_count'] as int? ?? 0,
      totalStudyHours: (json['total_study_hours'] as num?)?.toDouble() ?? 0.0,
      studyStreak: json['study_streak'] as int? ?? 0,
      xpPoints: json['xp_points'] as int? ?? 0,
      level: json['level'] as int? ?? 1,
      completedLessons: json['completed_lessons'] as int? ?? 0,
      quizzesCompleted: json['quizzes_completed'] as int? ?? 0,
      enrolledCoursesCount: json['enrolled_courses_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'gpa': gpa,
        'completed_credits': completedCredits,
        'semesters_count': semestersCount,
        'total_study_hours': totalStudyHours,
        'study_streak': studyStreak,
        'xp_points': xpPoints,
        'level': level,
        'completed_lessons': completedLessons,
        'quizzes_completed': quizzesCompleted,
        'enrolled_courses_count': enrolledCoursesCount,
      };
}

class EnrolledCourseItem {
  final int id;
  final String type;
  final String title;
  final String? codeOrLevel;
  final double progressPercentage;
  final bool isCompleted;

  const EnrolledCourseItem({
    required this.id,
    required this.type,
    required this.title,
    this.codeOrLevel,
    this.progressPercentage = 0.0,
    this.isCompleted = false,
  });

  factory EnrolledCourseItem.fromJson(Map<String, dynamic> json) {
    return EnrolledCourseItem(
      id: json['id'] as int? ?? 0,
      type: json['type'] as String? ?? 'course',
      title: json['title'] as String? ?? '',
      codeOrLevel: json['code_or_level'] as String?,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'code_or_level': codeOrLevel,
        'progress_percentage': progressPercentage,
        'is_completed': isCompleted,
      };
}

class ProfileCompletion {
  final int percentage;
  final int completedFields;
  final int totalFields;
  final List<String> missingFields;

  const ProfileCompletion({
    this.percentage = 0,
    this.completedFields = 0,
    this.totalFields = 9,
    this.missingFields = const [],
  });

  factory ProfileCompletion.fromJson(Map<String, dynamic> json) {
    final rawMissing = json['missing_fields'] as List? ?? [];
    return ProfileCompletion(
      percentage: json['percentage'] as int? ?? 0,
      completedFields: json['completed_fields'] as int? ?? 0,
      totalFields: json['total_fields'] as int? ?? 9,
      missingFields: rawMissing.map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'percentage': percentage,
        'completed_fields': completedFields,
        'total_fields': totalFields,
        'missing_fields': missingFields,
      };
}

class ProfileAchievement {
  final String badgeKey;
  final String title;
  final String description;
  final String iconName;
  final bool isUnlocked;
  final int xpReward;
  final DateTime? earnedAt;

  const ProfileAchievement({
    required this.badgeKey,
    required this.title,
    required this.description,
    required this.iconName,
    required this.isUnlocked,
    this.xpReward = 0,
    this.earnedAt,
  });

  factory ProfileAchievement.fromJson(Map<String, dynamic> json) {
    return ProfileAchievement(
      badgeKey: json['badge_key'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      iconName: json['icon_name'] as String? ?? 'military_tech',
      isUnlocked: json['is_unlocked'] as bool? ?? false,
      xpReward: json['xp_reward'] as int? ?? 0,
      earnedAt: json['earned_at'] != null
          ? DateTime.tryParse(json['earned_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'badge_key': badgeKey,
        'title': title,
        'description': description,
        'icon_name': iconName,
        'is_unlocked': isUnlocked,
        'xp_reward': xpReward,
        'earned_at': earnedAt?.toIso8601String(),
      };
}

class SessionStatusModel {
  final int userId;
  final String email;
  final String role;
  final int tokenVersion;
  final DateTime? lastActive;
  final DateTime? createdAt;

  const SessionStatusModel({
    required this.userId,
    required this.email,
    required this.role,
    this.tokenVersion = 1,
    this.lastActive,
    this.createdAt,
  });

  factory SessionStatusModel.fromJson(Map<String, dynamic> json) {
    return SessionStatusModel(
      userId: json['user_id'] as int? ?? 0,
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'student',
      tokenVersion: json['token_version'] as int? ?? 1,
      lastActive: json['last_active'] != null
          ? DateTime.tryParse(json['last_active'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class UserPreferencesState {
  final bool studyReminders;
  final bool quizReminders;
  final bool learningUpdates;
  final String profileVisibility; // public, students_only, private

  const UserPreferencesState({
    this.studyReminders = true,
    this.quizReminders = true,
    this.learningUpdates = true,
    this.profileVisibility = 'students_only',
  });

  UserPreferencesState copyWith({
    bool? studyReminders,
    bool? quizReminders,
    bool? learningUpdates,
    String? profileVisibility,
  }) {
    return UserPreferencesState(
      studyReminders: studyReminders ?? this.studyReminders,
      quizReminders: quizReminders ?? this.quizReminders,
      learningUpdates: learningUpdates ?? this.learningUpdates,
      profileVisibility: profileVisibility ?? this.profileVisibility,
    );
  }
}

class FullProfileData {
  final UserAuthModel user;
  final ProfileStats stats;
  final List<EnrolledCourseItem> enrolledCourses;
  final ProfileCompletion completion;
  final List<ProfileAchievement> achievements;
  final bool fromCache;

  const FullProfileData({
    required this.user,
    required this.stats,
    this.enrolledCourses = const [],
    required this.completion,
    this.achievements = const [],
    this.fromCache = false,
  });

  factory FullProfileData.fromJson(Map<String, dynamic> json, {bool fromCache = false}) {
    final rawCourses = json['enrolled_courses'] as List? ?? [];
    final rawAchievements = json['achievements'] as List? ?? [];
    return FullProfileData(
      user: UserAuthModel.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      stats: ProfileStats.fromJson(
        Map<String, dynamic>.from((json['stats'] as Map?) ?? {}),
      ),
      enrolledCourses: rawCourses
          .map((c) => EnrolledCourseItem.fromJson(Map<String, dynamic>.from(c as Map)))
          .toList(),
      completion: ProfileCompletion.fromJson(
        Map<String, dynamic>.from((json['profile_completion'] as Map?) ?? {}),
      ),
      achievements: rawAchievements
          .map((a) => ProfileAchievement.fromJson(Map<String, dynamic>.from(a as Map)))
          .toList(),
      fromCache: fromCache,
    );
  }

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'stats': stats.toJson(),
        'enrolled_courses': enrolledCourses.map((c) => c.toJson()).toList(),
        'profile_completion': completion.toJson(),
        'achievements': achievements.map((a) => a.toJson()).toList(),
      };

  FullProfileData copyWith({
    UserAuthModel? user,
    ProfileStats? stats,
    List<EnrolledCourseItem>? enrolledCourses,
    ProfileCompletion? completion,
    List<ProfileAchievement>? achievements,
    bool? fromCache,
  }) {
    return FullProfileData(
      user: user ?? this.user,
      stats: stats ?? this.stats,
      enrolledCourses: enrolledCourses ?? this.enrolledCourses,
      completion: completion ?? this.completion,
      achievements: achievements ?? this.achievements,
      fromCache: fromCache ?? this.fromCache,
    );
  }
}

class ProfileRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  ProfileRepository(this._apiClient, this._storage);

  static const int maxAvatarBytes = 5 * 1024 * 1024;
  static const List<String> allowedAvatarExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static String? resolveMediaUrl(String? rawUrl) {
    return ApiClient.resolveMediaUrl(rawUrl);
  }

  static String? validateFullName(String? value) {
    final cleaned = (value ?? '').trim();
    if (cleaned.length < 2) return 'Display name must be at least 2 characters.';
    if (cleaned.length > 80) return 'Display name cannot exceed 80 characters.';
    return null;
  }

  static String? validateUsername(String? value) {
    final raw = (value ?? '').trim().replaceFirst(RegExp(r'^@+'), '');
    if (raw.isEmpty) return null;
    if (!RegExp(r'^[a-zA-Z0-9._]{3,30}$').hasMatch(raw)) {
      return 'Use 3-30 letters, numbers, dots, or underscores.';
    }
    return null;
  }

  static String? validateAvatarFile(String filePath, int fileBytes) {
    final lower = filePath.toLowerCase();
    final dotIdx = lower.lastIndexOf('.');
    final ext = dotIdx >= 0 ? lower.substring(dotIdx + 1) : '';
    if (!allowedAvatarExtensions.contains(ext)) {
      return 'Unsupported image format. Choose a JPG, PNG, or WEBP image.';
    }
    if (fileBytes <= 0) {
      return 'Selected image file appears to be empty.';
    }
    if (fileBytes > maxAvatarBytes) {
      return 'Image exceeds the 5 MB limit. Please select a smaller photo.';
    }
    return null;
  }

  static ProfileCompletion computeLocalCompletion(UserAuthModel user) {
    final checks = <MapEntry<String, bool>>[
      MapEntry('Full Name', user.fullName.trim().isNotEmpty),
      MapEntry('Username', (user.username ?? '').trim().isNotEmpty),
      MapEntry('Profile Photo', (user.avatarUrl ?? '').trim().isNotEmpty),
      MapEntry('Bio', (user.bio ?? '').trim().isNotEmpty),
      MapEntry('Institution', (user.institution ?? '').trim().isNotEmpty),
      MapEntry('Education Level', (user.educationLevel ?? '').trim().isNotEmpty),
      MapEntry(
        user.role == 'teacher' ? 'Qualification' : 'Year / Grade',
        ((user.role == 'teacher' ? user.qualification : user.gradeOrYear) ?? '')
            .trim()
            .isNotEmpty,
      ),
      MapEntry('Department / Stream', (user.department ?? '').trim().isNotEmpty),
      MapEntry('Learning Goals', (user.learningGoals ?? '').trim().isNotEmpty),
    ];
    final completed = checks.where((c) => c.value).length;
    final missing = checks.where((c) => !c.value).map((c) => c.key).toList();
    final pct = ((completed / checks.length) * 100).round();
    return ProfileCompletion(
      percentage: pct,
      completedFields: completed,
      totalFields: checks.length,
      missingFields: missing,
    );
  }

  String _cacheKey(int userId) => 'smartlearn_full_profile_$userId';

  Future<void> _saveProfileCache(FullProfileData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(data.user.id), jsonEncode(data.toJson()));
  }

  Future<FullProfileData?> _loadProfileCache(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      return FullProfileData.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
        fromCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<FullProfileData> getFullProfile(UserAuthModel? fallbackUser) async {
    try {
      final response = await _apiClient.dio.get('/users/me/profile');
      if (response.data is Map) {
        final full = FullProfileData.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
        await _saveProfileCache(full);
        return full;
      }
    } catch (_) {}

    if (fallbackUser != null) {
      final cached = await _loadProfileCache(fallbackUser.id);
      if (cached != null) return cached;

      return FullProfileData(
        user: fallbackUser,
        stats: ProfileStats(
          gpa: null,
          totalStudyHours: fallbackUser.totalStudyHours,
          studyStreak: fallbackUser.studyStreak,
          xpPoints: fallbackUser.xpPoints,
          level: (fallbackUser.xpPoints ~/ 500) + 1,
        ),
        completion: computeLocalCompletion(fallbackUser),
        fromCache: true,
      );
    }

    throw Exception('Unable to load user profile.');
  }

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
    final payload = {
      'full_name': fullName.trim(),
      'username': (username ?? '').trim().isEmpty
          ? null
          : username!.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase(),
      'bio': (bio ?? '').trim().isEmpty ? null : bio!.trim(),
      'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
      'institution': (institution ?? '').trim().isEmpty ? null : institution!.trim(),
      'education_level': (educationLevel ?? '').trim().isEmpty ? null : educationLevel!.trim(),
      'grade_or_year': (gradeOrYear ?? '').trim().isEmpty ? null : gradeOrYear!.trim(),
      'department': (department ?? '').trim().isEmpty ? null : department!.trim(),
      'qualification': (qualification ?? '').trim().isEmpty ? null : qualification!.trim(),
      'learning_goals': (learningGoals ?? '').trim().isEmpty ? null : learningGoals!.trim(),
    };

    try {
      final response = await _apiClient.dio.patch('/users/me/profile', data: payload);
      if (response.data is Map) {
        final updated = FullProfileData.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
        await _saveProfileCache(updated);
        return updated;
      }
      throw Exception('Unexpected response from server.');
    } on DioException catch (e) {
      if (e.response != null) {
        throw Exception(_extractErrorDetail(e, 'Failed to update profile.'));
      }
      rethrow;
    }
  }

  Future<UserAuthModel> uploadAvatar(File imageFile) async {
    final bytes = await imageFile.length();
    final validationError = validateAvatarFile(imageFile.path, bytes);
    if (validationError != null) {
      throw Exception(validationError);
    }

    final fileName = imageFile.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(imageFile.path, filename: fileName),
    });

    try {
      final response = await _apiClient.dio.post(
        '/users/me/avatar',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      if (response.data is Map && response.data['user'] is Map) {
        return UserAuthModel.fromJson(
          Map<String, dynamic>.from(response.data['user'] as Map),
        );
      }
      throw Exception('Unexpected server response during upload.');
    } on DioException catch (e) {
      throw Exception(_extractErrorDetail(e, 'Could not upload profile photo.'));
    }
  }

  Future<UserAuthModel> removeAvatar() async {
    try {
      final response = await _apiClient.dio.delete('/users/me/avatar');
      if (response.data is Map && response.data['user'] is Map) {
        return UserAuthModel.fromJson(
          Map<String, dynamic>.from(response.data['user'] as Map),
        );
      }
      throw Exception('Unexpected server response.');
    } on DioException catch (e) {
      throw Exception(_extractErrorDetail(e, 'Could not remove profile photo.'));
    }
  }

  Future<UserAuthModel?> syncPreferences({
    String? preferredLanguage,
    String? themeMode,
    String? profileVisibility,
    bool? notifyStudyReminders,
    bool? notifyQuizReminders,
    bool? notifyLearningUpdates,
  }) async {
    final data = <String, dynamic>{};
    if (preferredLanguage != null) data['preferred_language'] = preferredLanguage;
    if (themeMode != null) data['theme_mode'] = themeMode;
    if (profileVisibility != null) data['profile_visibility'] = profileVisibility;
    if (notifyStudyReminders != null) data['notify_study_reminders'] = notifyStudyReminders;
    if (notifyQuizReminders != null) data['notify_quiz_reminders'] = notifyQuizReminders;
    if (notifyLearningUpdates != null) data['notify_learning_updates'] = notifyLearningUpdates;

    if (data.isEmpty) return null;

    try {
      final response = await _apiClient.dio.patch('/users/me/preferences', data: data);
      if (response.data is Map) {
        return UserAuthModel.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/users/me/change-password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      if (response.data is Map) {
        final map = Map<String, dynamic>.from(response.data as Map);
        final access = map['access_token']?.toString();
        final refresh = map['refresh_token']?.toString();
        if (access != null && refresh != null) {
          await _storage.saveTokens(accessToken: access, refreshToken: refresh);
        }
      }
    } on DioException catch (e) {
      throw Exception(_extractErrorDetail(e, 'Could not change password.'));
    }
  }

  Future<SessionStatusModel?> getSessionStatus() async {
    try {
      final response = await _apiClient.dio.get('/users/me/sessions');
      if (response.data is Map) {
        return SessionStatusModel.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<int> revokeOtherSessions() async {
    try {
      final response = await _apiClient.dio.post('/users/me/sessions/revoke-others');
      if (response.data is Map) {
        final map = Map<String, dynamic>.from(response.data as Map);
        final access = map['access_token']?.toString();
        final refresh = map['refresh_token']?.toString();
        if (access != null && refresh != null) {
          await _storage.saveTokens(accessToken: access, refreshToken: refresh);
        }
        return map['token_version'] as int? ?? 1;
      }
      return 1;
    } on DioException catch (e) {
      throw Exception(_extractErrorDetail(e, 'Could not sign out other sessions.'));
    }
  }

  Future<void> deleteAccount({
    required String password,
    required String confirmation,
  }) async {
    try {
      await _apiClient.dio.delete(
        '/users/me',
        data: {
          'password': password,
          'confirmation': confirmation.trim(),
        },
      );
      final prefs = await SharedPreferences.getInstance();
      final keysToRemove = prefs
          .getKeys()
          .where((k) => k.startsWith('smartlearn_full_profile_'))
          .toList();
      for (final k in keysToRemove) {
        await prefs.remove(k);
      }
    } on DioException catch (e) {
      throw Exception(_extractErrorDetail(e, 'Could not delete account.'));
    }
  }

  String _extractErrorDetail(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg'];
        if (msg != null) return msg.toString();
      }
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Server unreachable. Please verify your internet or local server connection.';
    }
    return fallback;
  }
}
