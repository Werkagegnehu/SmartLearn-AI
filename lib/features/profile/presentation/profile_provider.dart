import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/profile/data/profile_repository.dart';

final userPreferencesProvider =
    StateNotifierProvider<UserPreferencesNotifier, UserPreferencesState>((ref) {
  final repo = ref.watch(profileRepositoryProvider);
  return UserPreferencesNotifier(repo);
});

class UserPreferencesNotifier extends StateNotifier<UserPreferencesState> {
  final ProfileRepository _repository;

  UserPreferencesNotifier(this._repository) : super(const UserPreferencesState()) {
    _load();
  }

  static const String _keyStudyReminders = 'pref_notify_study_reminders';
  static const String _keyQuizReminders = 'pref_notify_quiz_reminders';
  static const String _keyLearningUpdates = 'pref_notify_learning_updates';
  static const String _keyVisibility = 'pref_profile_visibility';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = UserPreferencesState(
      studyReminders: prefs.getBool(_keyStudyReminders) ?? true,
      quizReminders: prefs.getBool(_keyQuizReminders) ?? true,
      learningUpdates: prefs.getBool(_keyLearningUpdates) ?? true,
      profileVisibility: prefs.getString(_keyVisibility) ?? 'students_only',
    );
  }

  Future<void> hydrateFromServerIfUnset({
    required bool studyReminders,
    required bool quizReminders,
    required bool learningUpdates,
    required String visibility,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final nextStudy = prefs.containsKey(_keyStudyReminders)
        ? prefs.getBool(_keyStudyReminders)!
        : studyReminders;
    final nextQuiz = prefs.containsKey(_keyQuizReminders)
        ? prefs.getBool(_keyQuizReminders)!
        : quizReminders;
    final nextUpdates = prefs.containsKey(_keyLearningUpdates)
        ? prefs.getBool(_keyLearningUpdates)!
        : learningUpdates;
    final nextVis = prefs.containsKey(_keyVisibility)
        ? prefs.getString(_keyVisibility)!
        : visibility;

    state = UserPreferencesState(
      studyReminders: nextStudy,
      quizReminders: nextQuiz,
      learningUpdates: nextUpdates,
      profileVisibility: nextVis,
    );
  }

  Future<void> setStudyReminders(bool enabled) async {
    state = state.copyWith(studyReminders: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyStudyReminders, enabled);
    await _repository.syncPreferences(notifyStudyReminders: enabled);
  }

  Future<void> setQuizReminders(bool enabled) async {
    state = state.copyWith(quizReminders: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyQuizReminders, enabled);
    await _repository.syncPreferences(notifyQuizReminders: enabled);
  }

  Future<void> setLearningUpdates(bool enabled) async {
    state = state.copyWith(learningUpdates: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyLearningUpdates, enabled);
    await _repository.syncPreferences(notifyLearningUpdates: enabled);
  }

  Future<void> setProfileVisibility(String visibility) async {
    state = state.copyWith(profileVisibility: visibility);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyVisibility, visibility);
    await _repository.syncPreferences(profileVisibility: visibility);
  }
}

final profileControllerProvider =
    StateNotifierProvider<ProfileNotifier, AsyncValue<FullProfileData>>((ref) {
  final repo = ref.watch(profileRepositoryProvider);
  ref.watch(authStateProvider.select((s) => s.user?.id));
  return ProfileNotifier(ref, repo);
});

class ProfileNotifier extends StateNotifier<AsyncValue<FullProfileData>> {
  final Ref _ref;
  final ProfileRepository _repository;

  ProfileNotifier(this._ref, this._repository) : super(const AsyncValue.loading()) {
    loadProfile();
  }

  Future<void> loadProfile() async {
    final authUser = _ref.read(authStateProvider).user;
    if (authUser == null) {
      return;
    }

    if (state is! AsyncData<FullProfileData>) {
      state = const AsyncValue.loading();
    }

    try {
      final full = await _repository.getFullProfile(authUser);
      if (!mounted) return;
      state = AsyncValue.data(full);

      await _ref.read(authStateProvider.notifier).updateUser(full.user);
      await _ref.read(userPreferencesProvider.notifier).hydrateFromServerIfUnset(
            studyReminders: full.user.notifyStudyReminders,
            quizReminders: full.user.notifyQuizReminders,
            learningUpdates: full.user.notifyLearningUpdates,
            visibility: full.user.profileVisibility,
          );

      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey('app_language_code')) {
        await _ref.read(languageProvider.notifier).setLanguage(full.user.preferredLanguage);
      }
      if (!prefs.containsKey('app_theme_mode')) {
        await _ref
            .read(appearanceSettingsProvider.notifier)
            .setThemeModeFromString(full.user.themeMode);
      }
    } catch (e, st) {
      if (mounted) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<FullProfileData> updateProfile({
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
    final current = state.valueOrNull?.user ?? _ref.read(authStateProvider).user;
    if (current == null) {
      throw Exception('Not signed in.');
    }

    final updated = await _repository.updateProfile(
      currentUser: current,
      fullName: fullName,
      username: username,
      bio: bio,
      phone: phone,
      institution: institution,
      educationLevel: educationLevel,
      gradeOrYear: gradeOrYear,
      department: department,
      qualification: qualification,
      learningGoals: learningGoals,
    );

    if (mounted) {
      state = AsyncValue.data(updated);
    }
    await _ref.read(authStateProvider.notifier).updateUser(updated.user);
    return updated;
  }

  Future<void> uploadAvatar(File imageFile) async {
    final updatedUser = await _repository.uploadAvatar(imageFile);
    final current = state.valueOrNull;
    if (current != null && mounted) {
      state = AsyncValue.data(
        current.copyWith(
          user: updatedUser,
          completion: ProfileRepository.computeLocalCompletion(updatedUser),
          fromCache: false,
        ),
      );
    }
    await _ref.read(authStateProvider.notifier).updateUser(updatedUser);
    await loadProfile();
  }

  Future<void> removeAvatar() async {
    final updatedUser = await _repository.removeAvatar();
    final current = state.valueOrNull;
    if (current != null && mounted) {
      state = AsyncValue.data(
        current.copyWith(
          user: updatedUser,
          completion: ProfileRepository.computeLocalCompletion(updatedUser),
          fromCache: false,
        ),
      );
    }
    await _ref.read(authStateProvider.notifier).updateUser(updatedUser);
    await loadProfile();
  }

  Future<void> setLanguagePreference(String languageCode) async {
    final normalized = AppLocalizations.normalizeCode(languageCode);
    await _ref.read(languageProvider.notifier).setLanguage(normalized);

    final authNotifier = _ref.read(authStateProvider.notifier);
    final currentAuth = _ref.read(authStateProvider).user;
    if (currentAuth != null) {
      await authNotifier.updateUser(currentAuth.copyWith(preferredLanguage: normalized));
    }
    final currentProfile = state.valueOrNull;
    if (mounted && currentProfile != null) {
      state = AsyncValue.data(
        currentProfile.copyWith(
          user: currentProfile.user.copyWith(preferredLanguage: normalized),
        ),
      );
    }

    // Sync backend non-blocking so offline phones or unreachable LAN hosts never
    // freeze the language picker UI.
    unawaited(() async {
      try {
        final updated = await _repository.syncPreferences(preferredLanguage: normalized);
        if (updated != null && mounted) {
          await _ref.read(authStateProvider.notifier).updateUser(updated);
          final latest = state.valueOrNull;
          if (mounted && latest != null) {
            state = AsyncValue.data(latest.copyWith(user: updated));
          }
        }
      } catch (_) {}
    }());
  }

  Future<void> setThemePreference(ThemeMode mode) async {
    await _ref.read(appearanceSettingsProvider.notifier).setThemeMode(mode);
    final updated = await _repository.syncPreferences(themeMode: mode.name);
    if (updated != null) {
      await _ref.read(authStateProvider.notifier).updateUser(updated);
      final current = state.valueOrNull;
      if (mounted && current != null) {
        state = AsyncValue.data(current.copyWith(user: updated));
      }
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<SessionStatusModel?> fetchSessionStatus() {
    return _repository.getSessionStatus();
  }

  Future<int> revokeOtherSessions() {
    return _repository.revokeOtherSessions();
  }

  Future<void> deleteAccount({
    required String password,
    required String confirmation,
  }) async {
    await _repository.deleteAccount(
      password: password,
      confirmation: confirmation,
    );
    await _ref.read(authStateProvider.notifier).logout();
  }
}
