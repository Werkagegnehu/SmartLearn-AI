import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/ai_tutor/services/app_launcher_service.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

final appLauncherServiceProvider = Provider<AppLauncherService>((ref) {
  return AppLauncherService();
});

enum EduAppFilterTab { all, installed, favorites, recent }

class AppLaunchOutcome {
  final bool success;
  final bool openedPlayStoreFallback;
  final String? message;

  const AppLaunchOutcome({
    required this.success,
    this.openedPlayStoreFallback = false,
    this.message,
  });
}

class EduAppsStoreState {
  final List<EduAppCategoryModel> categories;
  final List<EduAppModel> apps;
  final Map<String, bool> installedPackages;
  final EduAppFilterTab activeFilter;
  final String searchQuery;
  final List<LibraryGradeModel> schoolGrades;
  final List<LibraryStreamModel> prepStreams;
  final List<LibrarySubjectModel> schoolSubjects;
  final bool isLoading;
  final bool isRefreshingInstalled;
  final String? errorMessage;

  const EduAppsStoreState({
    this.categories = const [],
    this.apps = const [],
    this.installedPackages = const {},
    this.activeFilter = EduAppFilterTab.all,
    this.searchQuery = '',
    this.schoolGrades = const [],
    this.prepStreams = const [],
    this.schoolSubjects = const [],
    this.isLoading = false,
    this.isRefreshingInstalled = false,
    this.errorMessage,
  });

  bool isInstalled(EduAppModel app) => installedPackages[app.androidPackageName] == true;

  List<EduAppModel> get recentApps {
    final opened = apps.where((a) => a.lastOpenedAt != null && a.lastOpenedAt!.isNotEmpty).toList();
    opened.sort((a, b) => (b.lastOpenedAt ?? '').compareTo(a.lastOpenedAt ?? ''));
    return opened;
  }

  List<EduAppModel> filteredApps({
    String? categorySlug,
    EduAppFilterTab? overrideFilter,
    String? overrideSearch,
    int? gradeNumber,
    int? streamId,
    int? subjectId,
  }) {
    final tab = overrideFilter ?? activeFilter;
    final query = (overrideSearch ?? searchQuery).trim().toLowerCase();

    Iterable<EduAppModel> list = apps;
    if (categorySlug != null && categorySlug.isNotEmpty && categorySlug != 'all') {
      list = list.where((a) => a.categorySlug == categorySlug);
    }

    if (query.isNotEmpty) {
      list = list.where((a) {
        final linksText = a.curriculumLinks
            .map((l) => '${l.gradeName ?? ""} ${l.streamName ?? ""} ${l.subjectName ?? ""}')
            .join(' ')
            .toLowerCase();
        return a.name.toLowerCase().contains(query) ||
            a.description.toLowerCase().contains(query) ||
            (a.developer ?? '').toLowerCase().contains(query) ||
            a.category.toLowerCase().contains(query) ||
            a.androidPackageName.toLowerCase().contains(query) ||
            linksText.contains(query);
      });
    }

    if (gradeNumber != null) {
      list = list.where((a) {
        final byFlag = switch (gradeNumber) {
          9 => a.supportsGrade9,
          10 => a.supportsGrade10,
          11 => a.supportsGrade11,
          12 => a.supportsGrade12,
          _ => false,
        };
        final byLink = a.curriculumLinks.any((l) => l.gradeNumber == gradeNumber);
        if (!byFlag && !byLink) return false;

        // Grade 9-10: NEVER filter by stream. Grade 11-12: filter by Natural/Social Science if selected.
        if ((gradeNumber == 11 || gradeNumber == 12) && streamId != null) {
          final stream = prepStreams.where((s) => s.id == streamId).firstOrNull;
          final byStreamFlag = stream == null
              ? false
              : (stream.slug == 'natural_science' && a.supportsNaturalScience) ||
                  (stream.slug == 'social_science' && a.supportsSocialScience);
          final byStreamLink = a.curriculumLinks.any(
            (l) => l.gradeNumber == gradeNumber && (l.streamId == streamId || l.streamId == null),
          );
          return byStreamFlag || byStreamLink;
        }
        return true;
      });
    }

    if (subjectId != null) {
      list = list.where((a) => a.curriculumLinks.any((l) => l.subjectId == subjectId));
    }

    switch (tab) {
      case EduAppFilterTab.all:
        break;
      case EduAppFilterTab.installed:
        list = list.where(isInstalled);
        break;
      case EduAppFilterTab.favorites:
        list = list.where((a) => a.isFavorite);
        break;
      case EduAppFilterTab.recent:
        final opened = list.where((a) => a.lastOpenedAt != null && a.lastOpenedAt!.isNotEmpty).toList();
        opened.sort((a, b) => (b.lastOpenedAt ?? '').compareTo(a.lastOpenedAt ?? ''));
        return opened;
    }

    return list.toList();
  }

  EduAppsStoreState copyWith({
    List<EduAppCategoryModel>? categories,
    List<EduAppModel>? apps,
    Map<String, bool>? installedPackages,
    EduAppFilterTab? activeFilter,
    String? searchQuery,
    List<LibraryGradeModel>? schoolGrades,
    List<LibraryStreamModel>? prepStreams,
    List<LibrarySubjectModel>? schoolSubjects,
    bool? isLoading,
    bool? isRefreshingInstalled,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EduAppsStoreState(
      categories: categories ?? this.categories,
      apps: apps ?? this.apps,
      installedPackages: installedPackages ?? this.installedPackages,
      activeFilter: activeFilter ?? this.activeFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      schoolGrades: schoolGrades ?? this.schoolGrades,
      prepStreams: prepStreams ?? this.prepStreams,
      schoolSubjects: schoolSubjects ?? this.schoolSubjects,
      isLoading: isLoading ?? this.isLoading,
      isRefreshingInstalled: isRefreshingInstalled ?? this.isRefreshingInstalled,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final eduAppsStoreProvider = StateNotifierProvider<EduAppsStoreNotifier, EduAppsStoreState>((ref) {
  final repo = ref.watch(libraryRepositoryProvider);
  final launcher = ref.watch(appLauncherServiceProvider);
  return EduAppsStoreNotifier(repo, launcher)..loadStore();
});

class EduAppsStoreNotifier extends StateNotifier<EduAppsStoreState> {
  final LibraryRepository _repo;
  final AppLauncherService _launcher;

  EduAppsStoreNotifier(this._repo, this._launcher) : super(const EduAppsStoreState());

  Future<void> loadStore() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _repo.getAppCategories(),
        _repo.listEduApps(),
      ]);
      final cats = results[0] as List<EduAppCategoryModel>;
      final apps = results[1] as List<EduAppModel>;

      // Optional curriculum metadata for Grade 9-12 filtering
      List<LibraryGradeModel> grades = const [];
      List<LibraryStreamModel> streams = const [];
      List<LibrarySubjectModel> subjects = const [];
      try {
        final lvls = await _repo.getEducationLevels();
        final gradeAccum = <LibraryGradeModel>[];
        for (final lvl in lvls.where((l) => l.slug != 'university')) {
          try {
            gradeAccum.addAll(await _repo.getGrades(educationLevelId: lvl.id));
          } catch (_) {}
          if (lvl.slug == 'preparatory') {
            try {
              streams = await _repo.getStreams(educationLevelId: lvl.id);
            } catch (_) {}
          }
        }
        gradeAccum.sort((a, b) => a.gradeNumber.compareTo(b.gradeNumber));
        grades = gradeAccum;
        subjects = await _repo.getSubjects();
      } catch (_) {}

      final pkgStatus = await _launcher.checkInstalledPackages(
        apps.map((a) => a.androidPackageName).toList(),
      );

      if (!mounted) return;
      state = state.copyWith(
        categories: cats,
        apps: apps,
        installedPackages: pkgStatus,
        schoolGrades: grades,
        prepStreams: streams,
        schoolSubjects: subjects,
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Refreshes Android installation status cleanly (e.g. when returning from Google Play Store).
  /// Returns names of any newly detected apps since the previous check.
  Future<List<String>> refreshInstalledStates() async {
    if (state.apps.isEmpty || state.isRefreshingInstalled) return const [];
    state = state.copyWith(isRefreshingInstalled: true);
    final prev = Map<String, bool>.from(state.installedPackages);
    final next = await _launcher.checkInstalledPackages(
      state.apps.map((a) => a.androidPackageName).toList(),
    );
    if (!mounted) return const [];

    final newlyInstalled = <String>[];
    if (prev.isNotEmpty) {
      for (final app in state.apps) {
        if (prev[app.androidPackageName] != true && next[app.androidPackageName] == true) {
          newlyInstalled.add(app.name);
        }
      }
    }

    state = state.copyWith(
      installedPackages: next,
      isRefreshingInstalled: false,
    );
    return newlyInstalled;
  }

  void setFilter(EduAppFilterTab filter) {
    state = state.copyWith(activeFilter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<void> toggleFavorite(EduAppModel app) async {
    final nextFav = !app.isFavorite;
    final optimistic = state.apps
        .map((a) => a.id == app.id ? a.copyWith(isFavorite: nextFav) : a)
        .toList();
    state = state.copyWith(apps: optimistic);

    try {
      final updated = await _repo.setEduAppFavorite(app.id, nextFav);
      if (!mounted) return;
      state = state.copyWith(
        apps: state.apps.map((a) => a.id == updated.id ? updated : a).toList(),
      );
    } catch (e) {
      if (!mounted) return;
      // Roll back cleanly on API failure
      state = state.copyWith(
        apps: state.apps.map((a) => a.id == app.id ? a.copyWith(isFavorite: app.isFavorite) : a).toList(),
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<AppLaunchOutcome> openAppOrGetFromStore(EduAppModel app) async {
    final isAndroidDevice = !kIsWeb && Platform.isAndroid;
    final hasMockStatus = await _launcher.isAppInstalled(app.androidPackageName);

    // Refresh single-app state first so status reflects reality
    if (hasMockStatus || state.isInstalled(app)) {
      final launched = await _launcher.launchApp(app.androidPackageName);
      if (launched) {
        try {
          final updated = await _repo.recordEduAppOpened(app.id);
          if (mounted) {
            state = state.copyWith(
              apps: state.apps.map((a) => a.id == updated.id ? updated : a).toList(),
            );
          }
        } catch (_) {}
        return AppLaunchOutcome(success: true, message: 'Opened ${app.name}');
      }
      // App failed to launch even though marked installed: re-sync and offer Play Store fallback
      await refreshInstalledStates();
      return AppLaunchOutcome(
        success: false,
        openedPlayStoreFallback: true,
        message: 'Unable to launch ${app.name} directly. Check Google Play to verify or reinstall it.',
      );
    }

    if (!isAndroidDevice && !kIsWeb && Platform.isIOS) {
      if ((app.iosAppStoreUrl ?? '').isNotEmpty) {
        final ok = await _launcher.launchExternalUrl(app.iosAppStoreUrl!);
        if (ok) {
          return AppLaunchOutcome(success: true, message: 'Opened App Store for ${app.name}');
        }
      }
      if ((app.webAlternativeUrl ?? '').isNotEmpty) {
        final ok = await _launcher.launchExternalUrl(app.webAlternativeUrl!);
        if (ok) {
          return AppLaunchOutcome(success: true, message: 'Opened web resource for ${app.name}');
        }
      }
      return const AppLaunchOutcome(
        success: false,
        message: 'This Android app is distributed on Google Play and has no installed iOS/web alternative configured.',
      );
    }

    // Not installed -> open official Google Play listing URL
    final opened = await _launcher.openPlayStore(
      app.androidPackageName,
      webFallbackUrl: app.playStoreUrl,
    );
    if (opened) {
      return AppLaunchOutcome(
        success: true,
        message: 'Opening Google Play for ${app.name}. Return to SmartLearn AI to refresh status.',
      );
    }
    return const AppLaunchOutcome(
      success: false,
      openedPlayStoreFallback: true,
      message: 'Could not open Google Play Store on this device. Use the listing URL below in your browser.',
    );
  }

  Future<bool> openGooglePlayListing(EduAppModel app) async {
    return _launcher.openPlayStore(
      app.androidPackageName,
      webFallbackUrl: app.playStoreUrl,
    );
  }

  Future<bool> openWebAlternative(EduAppModel app) async {
    final target = (app.webAlternativeUrl ?? '').isNotEmpty ? app.webAlternativeUrl! : app.playStoreUrl;
    return _launcher.launchExternalUrl(target);
  }
}
