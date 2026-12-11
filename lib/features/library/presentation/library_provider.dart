import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

enum LibraryExplorerStep {
  home,
  // School flow:
  // - High School (Grade 9-10): home -> gradeSelect -> subjectSelect -> subjectResources
  // - Preparatory (Grade 11-12): home -> gradeSelect -> streamSelect -> subjectSelect -> subjectResources
  gradeSelect,
  streamSelect,
  subjectSelect,
  subjectResources,
  // University flow:
  // home -> institutionSelect -> facultySelect -> departmentSelect -> yearSelect -> semesterSelect -> courseSelect -> courseResources
  institutionSelect,
  facultySelect,
  departmentSelect,
  yearSelect,
  semesterSelect,
  courseSelect,
  courseResources,
  // Online Resources (Websites / Online Books / PDFs / Documents / Videos + Disciplines & Sources)
  onlineResources,
  // Downloaded Books offline view
  downloadedBooks,
  // Dedicated global / saved filters
  searchResults,
  savedBookmarks,
}

class LibraryBreadcrumbItem {
  final String label;
  final LibraryExplorerStep step;

  const LibraryBreadcrumbItem({required this.label, required this.step});
}

class LibraryExplorerState {
  final LibraryExplorerStep step;
  final LibraryEducationLevelModel? selectedLevel;
  final LibraryGradeModel? selectedGrade;
  final LibraryStreamModel? selectedStream;
  final LibrarySubjectModel? selectedSubject;

  final LibraryInstitutionModel? selectedInstitution;
  final String? selectedProgramType; // null = All programs, or Undergraduate / Postgraduate / Diploma / TVET
  final LibraryFacultyModel? selectedFaculty;
  final LibraryDepartmentModel? selectedDepartment;
  final LibraryAcademicYearModel? selectedYear;
  final LibrarySemesterModel? selectedSemester;
  final LibraryCourseModel? selectedCourse;

  final String activeCategorySlug; // 'all' or category slug
  final String searchQuery;
  final String sortBy; // 'recent', 'title', 'popular'
  final String? selectedEdition;
  final String? filterResourceType; // e.g. 'TEXTBOOK', 'PDF', 'WEBSITE', 'VIDEO'
  final String? filterLanguage; // 'en', 'am', 'om', 'ti'
  final String? filterDiscipline;
  final int? filterSourceId;
  final bool isGridView;

  final List<LibraryEducationLevelModel> levels;
  final List<LibraryStreamModel> streams;
  final List<LibraryGradeModel> grades;
  final List<LibrarySubjectModel> subjects;
  final List<String> availableEditions;

  final List<LibraryInstitutionModel> institutions;
  final List<LibraryFacultyModel> faculties;
  final List<LibraryDepartmentModel> departments;
  final List<LibraryAcademicYearModel> years;
  final List<LibrarySemesterModel> semesters;
  final List<LibraryCourseModel> courses;

  final List<LibraryResourceCategoryModel> categories;
  final List<LibraryResourceModel> resources;
  final List<LibraryResourceModel> recentResources;
  final List<LibraryResourceModel> favoriteResources;
  final List<LibraryResourceModel> downloadedResources;
  final List<LibraryResourceSourceModel> sources;
  final List<LibraryDisciplineModel> disciplines;
  final List<LibrarySubjectModel> searchMatchedSubjects;
  final List<LibraryCourseModel> searchMatchedCourses;
  final List<EduAppModel> searchMatchedApps;
  final List<LibraryResourceSourceModel> searchMatchedSources;
  final int totalResources;
  final bool hasMoreResources;

  final List<LibraryResourceModel> readingHistory;
  final LibraryResourceModel? lastOpenedResource;
  final String? rememberedLevelSlug;

  final bool isLoading;
  final bool isLoadingMore;
  final bool isOffline;
  final String? errorMessage;

  const LibraryExplorerState({
    this.step = LibraryExplorerStep.home,
    this.selectedLevel,
    this.selectedGrade,
    this.selectedStream,
    this.selectedSubject,
    this.selectedInstitution,
    this.selectedProgramType,
    this.selectedFaculty,
    this.selectedDepartment,
    this.selectedYear,
    this.selectedSemester,
    this.selectedCourse,
    this.activeCategorySlug = 'all',
    this.searchQuery = '',
    this.sortBy = 'recent',
    this.selectedEdition,
    this.filterResourceType,
    this.filterLanguage,
    this.filterDiscipline,
    this.filterSourceId,
    this.isGridView = false,
    this.levels = const [],
    this.streams = const [],
    this.grades = const [],
    this.subjects = const [],
    this.availableEditions = const ['2023 MoE Edition'],
    this.institutions = const [],
    this.faculties = const [],
    this.departments = const [],
    this.years = const [],
    this.semesters = const [],
    this.courses = const [],
    this.categories = const [],
    this.resources = const [],
    this.recentResources = const [],
    this.favoriteResources = const [],
    this.downloadedResources = const [],
    this.sources = const [],
    this.disciplines = const [],
    this.searchMatchedSubjects = const [],
    this.searchMatchedCourses = const [],
    this.searchMatchedApps = const [],
    this.searchMatchedSources = const [],
    this.totalResources = 0,
    this.hasMoreResources = false,
    this.readingHistory = const [],
    this.lastOpenedResource,
    this.rememberedLevelSlug,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isOffline = false,
    this.errorMessage,
  });

  bool get canGoBack => step != LibraryExplorerStep.home;

  bool get isPreparatory => selectedLevel?.slug == 'preparatory';
  bool get isHighSchool => selectedLevel?.slug == 'high_school';
  bool get isUniversity => selectedLevel?.slug == 'university';

  List<LibraryBreadcrumbItem> get breadcrumbs {
    final items = <LibraryBreadcrumbItem>[
      const LibraryBreadcrumbItem(label: 'Library', step: LibraryExplorerStep.home),
    ];
    if (step == LibraryExplorerStep.searchResults) {
      items.add(const LibraryBreadcrumbItem(label: 'Search Results', step: LibraryExplorerStep.searchResults));
      return items;
    }
    if (step == LibraryExplorerStep.savedBookmarks) {
      items.add(const LibraryBreadcrumbItem(label: 'Favorites & History', step: LibraryExplorerStep.savedBookmarks));
      return items;
    }
    if (step == LibraryExplorerStep.onlineResources) {
      items.add(const LibraryBreadcrumbItem(label: 'Online Resources', step: LibraryExplorerStep.onlineResources));
      return items;
    }
    if (step == LibraryExplorerStep.downloadedBooks) {
      items.add(const LibraryBreadcrumbItem(label: 'Downloaded Books', step: LibraryExplorerStep.downloadedBooks));
      return items;
    }
    if (selectedLevel != null) {
      items.add(LibraryBreadcrumbItem(
        label: selectedLevel!.shortName,
        step: isUniversity ? LibraryExplorerStep.institutionSelect : LibraryExplorerStep.gradeSelect,
      ));
    }
    if (isUniversity) {
      if (selectedInstitution != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedInstitution!.code,
          step: LibraryExplorerStep.facultySelect,
        ));
      }
      if (selectedFaculty != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedFaculty!.code ?? selectedFaculty!.name,
          step: LibraryExplorerStep.departmentSelect,
        ));
      }
      if (selectedDepartment != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedDepartment!.name,
          step: LibraryExplorerStep.yearSelect,
        ));
      }
      if (selectedYear != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedYear!.name,
          step: LibraryExplorerStep.semesterSelect,
        ));
      }
      if (selectedSemester != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedSemester!.name,
          step: LibraryExplorerStep.courseSelect,
        ));
      }
      if (selectedCourse != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedCourse!.code,
          step: LibraryExplorerStep.courseResources,
        ));
      }
    } else if (isPreparatory) {
      if (selectedGrade != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedGrade!.name,
          step: LibraryExplorerStep.streamSelect,
        ));
      }
      if (selectedStream != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedStream!.name,
          step: LibraryExplorerStep.subjectSelect,
        ));
      }
      if (selectedSubject != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedSubject!.name,
          step: LibraryExplorerStep.subjectResources,
        ));
      }
    } else {
      // High School (Grade 9-10): No streams — Grade -> Subject -> Resources
      if (selectedGrade != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedGrade!.name,
          step: LibraryExplorerStep.subjectSelect,
        ));
      }
      if (selectedSubject != null) {
        items.add(LibraryBreadcrumbItem(
          label: selectedSubject!.name,
          step: LibraryExplorerStep.subjectResources,
        ));
      }
    }
    return items;
  }

  LibraryExplorerState copyWith({
    LibraryExplorerStep? step,
    LibraryEducationLevelModel? selectedLevel,
    bool clearLevel = false,
    LibraryGradeModel? selectedGrade,
    bool clearGrade = false,
    LibraryStreamModel? selectedStream,
    bool clearStream = false,
    LibrarySubjectModel? selectedSubject,
    bool clearSubject = false,
    LibraryInstitutionModel? selectedInstitution,
    bool clearInstitution = false,
    String? selectedProgramType,
    bool clearProgramType = false,
    LibraryFacultyModel? selectedFaculty,
    bool clearFaculty = false,
    LibraryDepartmentModel? selectedDepartment,
    bool clearDepartment = false,
    LibraryAcademicYearModel? selectedYear,
    bool clearYear = false,
    LibrarySemesterModel? selectedSemester,
    bool clearSemester = false,
    LibraryCourseModel? selectedCourse,
    bool clearCourse = false,
    String? activeCategorySlug,
    String? searchQuery,
    String? sortBy,
    String? selectedEdition,
    bool clearEdition = false,
    String? filterResourceType,
    bool clearFilterResourceType = false,
    String? filterLanguage,
    bool clearFilterLanguage = false,
    String? filterDiscipline,
    bool clearFilterDiscipline = false,
    int? filterSourceId,
    bool clearFilterSourceId = false,
    bool? isGridView,
    List<LibraryEducationLevelModel>? levels,
    List<LibraryStreamModel>? streams,
    List<LibraryGradeModel>? grades,
    List<LibrarySubjectModel>? subjects,
    List<String>? availableEditions,
    List<LibraryInstitutionModel>? institutions,
    List<LibraryFacultyModel>? faculties,
    List<LibraryDepartmentModel>? departments,
    List<LibraryAcademicYearModel>? years,
    List<LibrarySemesterModel>? semesters,
    List<LibraryCourseModel>? courses,
    List<LibraryResourceCategoryModel>? categories,
    List<LibraryResourceModel>? resources,
    List<LibraryResourceModel>? recentResources,
    List<LibraryResourceModel>? favoriteResources,
    List<LibraryResourceModel>? downloadedResources,
    List<LibraryResourceSourceModel>? sources,
    List<LibraryDisciplineModel>? disciplines,
    List<LibrarySubjectModel>? searchMatchedSubjects,
    List<LibraryCourseModel>? searchMatchedCourses,
    List<EduAppModel>? searchMatchedApps,
    List<LibraryResourceSourceModel>? searchMatchedSources,
    int? totalResources,
    bool? hasMoreResources,
    List<LibraryResourceModel>? readingHistory,
    LibraryResourceModel? lastOpenedResource,
    String? rememberedLevelSlug,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isOffline,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LibraryExplorerState(
      step: step ?? this.step,
      selectedLevel: clearLevel ? null : (selectedLevel ?? this.selectedLevel),
      selectedGrade: clearGrade ? null : (selectedGrade ?? this.selectedGrade),
      selectedStream: clearStream ? null : (selectedStream ?? this.selectedStream),
      selectedSubject: clearSubject ? null : (selectedSubject ?? this.selectedSubject),
      selectedInstitution: clearInstitution ? null : (selectedInstitution ?? this.selectedInstitution),
      selectedProgramType: clearProgramType ? null : (selectedProgramType ?? this.selectedProgramType),
      selectedFaculty: clearFaculty ? null : (selectedFaculty ?? this.selectedFaculty),
      selectedDepartment: clearDepartment ? null : (selectedDepartment ?? this.selectedDepartment),
      selectedYear: clearYear ? null : (selectedYear ?? this.selectedYear),
      selectedSemester: clearSemester ? null : (selectedSemester ?? this.selectedSemester),
      selectedCourse: clearCourse ? null : (selectedCourse ?? this.selectedCourse),
      activeCategorySlug: activeCategorySlug ?? this.activeCategorySlug,
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
      selectedEdition: clearEdition ? null : (selectedEdition ?? this.selectedEdition),
      filterResourceType: clearFilterResourceType ? null : (filterResourceType ?? this.filterResourceType),
      filterLanguage: clearFilterLanguage ? null : (filterLanguage ?? this.filterLanguage),
      filterDiscipline: clearFilterDiscipline ? null : (filterDiscipline ?? this.filterDiscipline),
      filterSourceId: clearFilterSourceId ? null : (filterSourceId ?? this.filterSourceId),
      isGridView: isGridView ?? this.isGridView,
      levels: levels ?? this.levels,
      streams: streams ?? this.streams,
      grades: grades ?? this.grades,
      subjects: subjects ?? this.subjects,
      availableEditions: availableEditions ?? this.availableEditions,
      institutions: institutions ?? this.institutions,
      faculties: faculties ?? this.faculties,
      departments: departments ?? this.departments,
      years: years ?? this.years,
      semesters: semesters ?? this.semesters,
      courses: courses ?? this.courses,
      categories: categories ?? this.categories,
      resources: resources ?? this.resources,
      recentResources: recentResources ?? this.recentResources,
      favoriteResources: favoriteResources ?? this.favoriteResources,
      downloadedResources: downloadedResources ?? this.downloadedResources,
      sources: sources ?? this.sources,
      disciplines: disciplines ?? this.disciplines,
      searchMatchedSubjects: searchMatchedSubjects ?? this.searchMatchedSubjects,
      searchMatchedCourses: searchMatchedCourses ?? this.searchMatchedCourses,
      searchMatchedApps: searchMatchedApps ?? this.searchMatchedApps,
      searchMatchedSources: searchMatchedSources ?? this.searchMatchedSources,
      totalResources: totalResources ?? this.totalResources,
      hasMoreResources: hasMoreResources ?? this.hasMoreResources,
      readingHistory: readingHistory ?? this.readingHistory,
      lastOpenedResource: lastOpenedResource ?? this.lastOpenedResource,
      rememberedLevelSlug: rememberedLevelSlug ?? this.rememberedLevelSlug,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isOffline: isOffline ?? this.isOffline,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final libraryExplorerProvider =
    StateNotifierProvider<LibraryExplorerNotifier, LibraryExplorerState>((ref) {
  final repo = ref.watch(libraryRepositoryProvider);
  return LibraryExplorerNotifier(repo);
});

class LibraryExplorerNotifier extends StateNotifier<LibraryExplorerState> {
  final LibraryRepository _repo;

  LibraryExplorerNotifier(this._repo) : super(const LibraryExplorerState()) {
    initialize();
  }

  Future<void> initialize() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prefs = await _repo.loadExplorerPrefs();
      final levels = await _repo.getEducationLevels();

      List<LibraryResourceModel> history = const [];
      try {
        history = await _repo.getReadingHistory(limit: 6);
      } catch (_) {}

      List<LibraryResourceModel> recent = const [];
      try {
        final recentPage = await _repo.listResources(sort: 'recent', limit: 8, offset: 0);
        recent = recentPage.items;
      } catch (_) {}

      List<LibraryResourceModel> favs = const [];
      try {
        final favPage = await _repo.listResourcesFiltered(favoritesOnly: true, limit: 8, offset: 0);
        favs = favPage.items;
      } catch (_) {}

      List<LibraryResourceModel> downloaded = const [];
      try {
        downloaded = await _repo.listOfflineDownloadedResources();
      } catch (_) {}

      List<LibraryResourceSourceModel> sources = const [];
      try {
        sources = await _repo.getSources();
      } catch (_) {}

      List<LibraryDisciplineModel> disciplines = const [];
      try {
        disciplines = await _repo.getDisciplines();
      } catch (_) {}

      List<String> editions = const ['2023 MoE Edition'];
      try {
        final fetchedEditions = await _repo.getEditions();
        if (fetchedEditions.isNotEmpty) editions = fetchedEditions;
      } catch (_) {}

      LibraryResourceModel? lastRes = history.isNotEmpty ? history.first : null;
      if (lastRes == null && prefs.lastOpenedResourceId != null) {
        try {
          lastRes = await _repo.getResourceDetail(prefs.lastOpenedResourceId!);
        } catch (_) {}
      }

      if (!mounted) return;
      state = state.copyWith(
        levels: levels,
        availableEditions: editions,
        readingHistory: history,
        recentResources: recent,
        favoriteResources: favs,
        downloadedResources: downloaded,
        sources: sources,
        disciplines: disciplines,
        lastOpenedResource: lastRes,
        rememberedLevelSlug: prefs.lastEducationLevelSlug,
        isLoading: false,
        isOffline: false,
      );
    } catch (e) {
      List<LibraryResourceModel> downloaded = const [];
      try {
        downloaded = await _repo.listOfflineDownloadedResources();
      } catch (_) {}
      if (!mounted) return;
      state = state.copyWith(
        downloadedResources: downloaded,
        isLoading: false,
        isOffline: e.toString().contains('Offline'),
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> selectEducationLevel(LibraryEducationLevelModel level) async {
    await _repo.saveLastSelectedLevel(level.slug);
    if (level.slug == 'university') {
      state = state.copyWith(
        step: LibraryExplorerStep.institutionSelect,
        selectedLevel: level,
        rememberedLevelSlug: level.slug,
        clearGrade: true,
        clearStream: true,
        clearSubject: true,
        clearInstitution: true,
        clearProgramType: true,
        clearFaculty: true,
        clearDepartment: true,
        clearYear: true,
        clearSemester: true,
        clearCourse: true,
        isLoading: true,
        clearError: true,
      );
      try {
        final insts = await _repo.getUniversityInstitutions();
        if (!mounted) return;
        state = state.copyWith(institutions: insts, isLoading: false, isOffline: false);
      } catch (e) {
        if (!mounted) return;
        state = state.copyWith(
          isLoading: false,
          isOffline: e.toString().contains('Offline'),
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        );
      }
      return;
    }

    // Both High School (9-10) and Preparatory (11-12) select Grade FIRST!
    // Never show streams before Grade 11 or 12, and never show streams for Grade 9-10.
    state = state.copyWith(
      step: LibraryExplorerStep.gradeSelect,
      selectedLevel: level,
      rememberedLevelSlug: level.slug,
      clearGrade: true,
      clearStream: true,
      clearSubject: true,
      clearInstitution: true,
      clearProgramType: true,
      clearFaculty: true,
      clearDepartment: true,
      clearYear: true,
      clearSemester: true,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final grades = await _repo.getGrades(educationLevelId: level.id);
      if (!mounted) return;
      state = state.copyWith(grades: grades, isLoading: false, isOffline: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        isOffline: e.toString().contains('Offline'),
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> selectGrade(LibraryGradeModel grade) async {
    final level = state.selectedLevel;
    if (level == null) return;

    if (level.slug == 'preparatory') {
      // Preparatory (Grade 11 or Grade 12): Grade -> Stream (Natural Science / Social Science) -> Subjects
      state = state.copyWith(
        step: LibraryExplorerStep.streamSelect,
        selectedGrade: grade,
        clearStream: true,
        clearSubject: true,
        isLoading: true,
        clearError: true,
      );
      try {
        final streams = await _repo.getStreams(educationLevelId: level.id);
        if (!mounted) return;
        state = state.copyWith(streams: streams, isLoading: false);
      } catch (e) {
        if (!mounted) return;
        state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
      }
      return;
    }

    // High School (Grade 9 or Grade 10): Grade -> General Subjects directly (NO streams)
    state = state.copyWith(
      step: LibraryExplorerStep.subjectSelect,
      selectedGrade: grade,
      clearStream: true,
      clearSubject: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final subjs = await _repo.getSubjects(
        educationLevelId: level.id,
        gradeId: grade.id,
        curriculumEdition: state.selectedEdition,
      );
      if (!mounted) return;
      state = state.copyWith(subjects: subjs, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectStream(LibraryStreamModel stream) async {
    final level = state.selectedLevel;
    final grade = state.selectedGrade;
    if (level == null || grade == null) return;
    state = state.copyWith(
      step: LibraryExplorerStep.subjectSelect,
      selectedStream: stream,
      clearSubject: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final subjs = await _repo.getSubjects(
        educationLevelId: level.id,
        gradeId: grade.id,
        streamId: stream.id,
        curriculumEdition: state.selectedEdition,
      );
      if (!mounted) return;
      state = state.copyWith(subjects: subjs, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectEditionFilter(String? edition) async {
    final level = state.selectedLevel;
    final grade = state.selectedGrade;
    if (level == null || grade == null) return;
    state = state.copyWith(
      selectedEdition: edition,
      clearEdition: edition == null || edition.isEmpty,
      isLoading: true,
    );
    try {
      final subjs = await _repo.getSubjects(
        educationLevelId: level.id,
        gradeId: grade.id,
        streamId: state.selectedStream?.id,
        curriculumEdition: edition,
      );
      if (!mounted) return;
      state = state.copyWith(subjects: subjs, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectSubject(LibrarySubjectModel subject, {String categorySlug = 'all'}) async {
    state = state.copyWith(
      step: LibraryExplorerStep.subjectResources,
      selectedSubject: subject,
      activeCategorySlug: categorySlug,
      isLoading: true,
      clearError: true,
    );
    try {
      final cats = await _repo.getCategories(scope: 'school');
      final hasExtraFilter = (state.filterResourceType != null && state.filterResourceType != 'ALL') ||
          (state.filterLanguage != null && state.filterLanguage != 'all');
      final resPage = hasExtraFilter
          ? await _repo.listResourcesFiltered(
              subjectId: subject.id,
              categorySlug: categorySlug,
              resourceType: state.filterResourceType,
              language: state.filterLanguage,
              sort: state.sortBy,
              limit: 20,
              offset: 0,
            )
          : await _repo.listResources(
              subjectId: subject.id,
              categorySlug: categorySlug,
              sort: state.sortBy,
              limit: 20,
              offset: 0,
            );
      if (!mounted) return;
      state = state.copyWith(
        categories: cats,
        resources: resPage.items,
        totalResources: resPage.total,
        hasMoreResources: resPage.hasMore,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectInstitution(LibraryInstitutionModel inst) async {
    // Directly advance: Institution -> Faculty (with inline Program Type filter pills)
    state = state.copyWith(
      step: LibraryExplorerStep.facultySelect,
      selectedInstitution: inst,
      clearProgramType: true,
      clearFaculty: true,
      clearDepartment: true,
      clearYear: true,
      clearSemester: true,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final facs = await _repo.getFaculties(institutionId: inst.id);
      if (!mounted) return;
      state = state.copyWith(faculties: facs, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> setUniversityProgramFilter(String? programType) async {
    final inst = state.selectedInstitution;
    if (inst == null) return;
    state = state.copyWith(
      selectedProgramType: programType,
      clearProgramType: programType == null || programType.isEmpty,
      isLoading: true,
    );
    try {
      if (state.step == LibraryExplorerStep.facultySelect) {
        final facs = await _repo.getFaculties(
          institutionId: inst.id,
          programType: programType,
        );
        if (!mounted) return;
        state = state.copyWith(faculties: facs, isLoading: false);
      } else if (state.step == LibraryExplorerStep.departmentSelect && state.selectedFaculty != null) {
        final depts = await _repo.getDepartments(
          institutionId: inst.id,
          facultyId: state.selectedFaculty!.id,
          programType: programType,
        );
        if (!mounted) return;
        state = state.copyWith(departments: depts, isLoading: false);
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectFaculty(LibraryFacultyModel faculty) async {
    final inst = state.selectedInstitution;
    if (inst == null) return;
    state = state.copyWith(
      step: LibraryExplorerStep.departmentSelect,
      selectedFaculty: faculty,
      clearDepartment: true,
      clearYear: true,
      clearSemester: true,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final depts = await _repo.getDepartments(
        institutionId: inst.id,
        facultyId: faculty.id,
        programType: state.selectedProgramType,
      );
      if (!mounted) return;
      state = state.copyWith(departments: depts, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectDepartment(LibraryDepartmentModel department) async {
    state = state.copyWith(
      step: LibraryExplorerStep.yearSelect,
      selectedDepartment: department,
      clearYear: true,
      clearSemester: true,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final yrs = await _repo.getAcademicYears(departmentId: department.id);
      if (!mounted) return;
      state = state.copyWith(years: yrs, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectYear(LibraryAcademicYearModel year) async {
    state = state.copyWith(
      step: LibraryExplorerStep.semesterSelect,
      selectedYear: year,
      clearSemester: true,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final sems = await _repo.getSemesters(academicYearId: year.id);
      if (!mounted) return;
      state = state.copyWith(semesters: sems, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectSemester(LibrarySemesterModel semester) async {
    final dept = state.selectedDepartment;
    final yr = state.selectedYear;
    state = state.copyWith(
      step: LibraryExplorerStep.courseSelect,
      selectedSemester: semester,
      clearCourse: true,
      isLoading: true,
      clearError: true,
    );
    try {
      final courses = await _repo.getUniversityCourses(
        departmentId: dept?.id,
        academicYearId: yr?.id,
        semesterId: semester.id,
      );
      if (!mounted) return;
      state = state.copyWith(courses: courses, isLoading: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectCourse(LibraryCourseModel course, {String categorySlug = 'all'}) async {
    state = state.copyWith(
      step: LibraryExplorerStep.courseResources,
      selectedCourse: course,
      activeCategorySlug: categorySlug,
      isLoading: true,
      clearError: true,
    );
    try {
      final cats = await _repo.getCategories(scope: 'university');
      final hasExtraFilter = (state.filterResourceType != null && state.filterResourceType != 'ALL') ||
          (state.filterLanguage != null && state.filterLanguage != 'all');
      final resPage = hasExtraFilter
          ? await _repo.listResourcesFiltered(
              courseId: course.id,
              categorySlug: categorySlug,
              resourceType: state.filterResourceType,
              language: state.filterLanguage,
              sort: state.sortBy,
              limit: 20,
              offset: 0,
            )
          : await _repo.listResources(
              courseId: course.id,
              categorySlug: categorySlug,
              sort: state.sortBy,
              limit: 20,
              offset: 0,
            );
      if (!mounted) return;
      state = state.copyWith(
        categories: cats,
        resources: resPage.items,
        totalResources: resPage.total,
        hasMoreResources: resPage.hasMore,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> selectCategoryFilter(String slug) async {
    if (state.step == LibraryExplorerStep.subjectResources && state.selectedSubject != null) {
      await selectSubject(state.selectedSubject!, categorySlug: slug);
      return;
    }
    if (state.step == LibraryExplorerStep.courseResources && state.selectedCourse != null) {
      await selectCourse(state.selectedCourse!, categorySlug: slug);
      return;
    }
  }

  Future<void> setSortBy(String sortBy) async {
    state = state.copyWith(sortBy: sortBy);
    await refreshCurrentResources();
  }

  void toggleGridView() {
    state = state.copyWith(isGridView: !state.isGridView);
  }

  Future<void> openOnlineResources({
    String? resourceType,
    String? discipline,
    int? sourceId,
    String? language,
  }) async {
    state = state.copyWith(
      step: LibraryExplorerStep.onlineResources,
      filterResourceType: resourceType,
      clearFilterResourceType: resourceType == null,
      filterDiscipline: discipline,
      clearFilterDiscipline: discipline == null,
      filterSourceId: sourceId,
      clearFilterSourceId: sourceId == null,
      filterLanguage: language,
      clearFilterLanguage: language == null,
      isLoading: true,
      clearError: true,
    );
    try {
      final sources = await _repo.getSources();
      final disciplines = await _repo.getDisciplines();
      final page = await _repo.listResourcesFiltered(
        resourceType: resourceType,
        discipline: discipline,
        sourceId: sourceId,
        language: language,
        sort: state.sortBy,
        limit: 25,
        offset: 0,
      );
      if (!mounted) return;
      state = state.copyWith(
        sources: sources,
        disciplines: disciplines,
        resources: page.items,
        totalResources: page.total,
        hasMoreResources: page.hasMore,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> setOnlineFilters({
    String? resourceType,
    bool clearResourceType = false,
    String? discipline,
    bool clearDiscipline = false,
    int? sourceId,
    bool clearSourceId = false,
    String? language,
    bool clearLanguage = false,
  }) async {
    final nextType = clearResourceType ? null : (resourceType ?? state.filterResourceType);
    final nextDisc = clearDiscipline ? null : (discipline ?? state.filterDiscipline);
    final nextSrc = clearSourceId ? null : (sourceId ?? state.filterSourceId);
    final nextLang = clearLanguage ? null : (language ?? state.filterLanguage);
    state = state.copyWith(
      filterResourceType: nextType,
      clearFilterResourceType: nextType == null,
      filterDiscipline: nextDisc,
      clearFilterDiscipline: nextDisc == null,
      filterSourceId: nextSrc,
      clearFilterSourceId: nextSrc == null,
      filterLanguage: nextLang,
      clearFilterLanguage: nextLang == null,
    );
    await refreshCurrentResources();
  }

  Future<void> openDownloadedBooks() async {
    state = state.copyWith(
      step: LibraryExplorerStep.downloadedBooks,
      isLoading: true,
      clearError: true,
    );
    final offline = await _repo.listOfflineDownloadedResources();
    if (!mounted) return;
    state = state.copyWith(
      downloadedResources: offline,
      resources: offline,
      totalResources: offline.length,
      hasMoreResources: false,
      isLoading: false,
      isOffline: false,
    );
  }

  Future<void> refreshOfflineDownloads() async {
    final offline = await _repo.listOfflineDownloadedResources();
    if (!mounted) return;
    state = state.copyWith(
      downloadedResources: offline,
      resources: state.step == LibraryExplorerStep.downloadedBooks ? offline : null,
      totalResources: state.step == LibraryExplorerStep.downloadedBooks ? offline.length : null,
    );
  }

  Future<void> openRecentResourcesView() async {
    state = state.copyWith(
      step: LibraryExplorerStep.searchResults,
      searchQuery: 'Recent',
      searchMatchedSubjects: const [],
      searchMatchedCourses: const [],
      searchMatchedApps: const [],
      searchMatchedSources: const [],
      isLoading: true,
      clearError: true,
    );
    try {
      final page = await _repo.listResources(sort: 'recent', limit: 30, offset: 0);
      if (!mounted) return;
      state = state.copyWith(
        resources: page.items,
        totalResources: page.total,
        hasMoreResources: page.hasMore,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> searchResources(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      goHome();
      return;
    }
    state = state.copyWith(
      step: LibraryExplorerStep.searchResults,
      searchQuery: trimmed,
      searchMatchedSubjects: const [],
      searchMatchedCourses: const [],
      searchMatchedApps: const [],
      searchMatchedSources: const [],
      isLoading: true,
      clearError: true,
    );
    try {
      final unified = await _repo.unifiedSearch(trimmed, limit: 20);
      if (!mounted) return;
      state = state.copyWith(
        resources: unified.resources,
        totalResources: unified.totalResources,
        searchMatchedSubjects: unified.subjects,
        searchMatchedCourses: unified.courses,
        searchMatchedApps: unified.apps,
        searchMatchedSources: unified.sources,
        hasMoreResources: false,
        isLoading: false,
      );
    } catch (_) {
      try {
        final page = await _repo.listResources(search: trimmed, sort: state.sortBy, limit: 20, offset: 0);
        if (!mounted) return;
        state = state.copyWith(
          resources: page.items,
          totalResources: page.total,
          hasMoreResources: page.hasMore,
          isLoading: false,
        );
      } catch (e) {
        if (!mounted) return;
        state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> openBookmarksView() async {
    state = state.copyWith(
      step: LibraryExplorerStep.savedBookmarks,
      isLoading: true,
      clearError: true,
    );
    try {
      final page = await _repo.listResources(bookmarkedOnly: true, limit: 30, offset: 0);
      List<LibraryResourceModel> history = state.readingHistory;
      try {
        history = await _repo.getReadingHistory(limit: 10);
      } catch (_) {}
      if (!mounted) return;
      state = state.copyWith(
        resources: page.items,
        readingHistory: history,
        totalResources: page.total,
        hasMoreResources: page.hasMore,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> loadMoreResources() async {
    if (state.isLoadingMore || !state.hasMoreResources) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = (state.step == LibraryExplorerStep.onlineResources ||
              state.filterResourceType != null ||
              state.filterLanguage != null ||
              state.filterDiscipline != null ||
              state.filterSourceId != null)
          ? await _repo.listResourcesFiltered(
              subjectId: state.step == LibraryExplorerStep.subjectResources ? state.selectedSubject?.id : null,
              courseId: state.step == LibraryExplorerStep.courseResources ? state.selectedCourse?.id : null,
              categorySlug: (state.step == LibraryExplorerStep.subjectResources ||
                      state.step == LibraryExplorerStep.courseResources)
                  ? state.activeCategorySlug
                  : null,
              resourceType: state.filterResourceType,
              language: state.filterLanguage,
              discipline: state.filterDiscipline,
              sourceId: state.filterSourceId,
              search: state.step == LibraryExplorerStep.searchResults ? state.searchQuery : null,
              bookmarkedOnly: state.step == LibraryExplorerStep.savedBookmarks,
              sort: state.sortBy,
              limit: 20,
              offset: state.resources.length,
            )
          : await _repo.listResources(
              subjectId: state.step == LibraryExplorerStep.subjectResources ? state.selectedSubject?.id : null,
              courseId: state.step == LibraryExplorerStep.courseResources ? state.selectedCourse?.id : null,
              categorySlug: (state.step == LibraryExplorerStep.subjectResources ||
                      state.step == LibraryExplorerStep.courseResources)
                  ? state.activeCategorySlug
                  : null,
              search: state.step == LibraryExplorerStep.searchResults ? state.searchQuery : null,
              bookmarkedOnly: state.step == LibraryExplorerStep.savedBookmarks,
              sort: state.sortBy,
              limit: 20,
              offset: state.resources.length,
            );
      if (!mounted) return;
      state = state.copyWith(
        resources: [...state.resources, ...page.items],
        totalResources: page.total,
        hasMoreResources: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> toggleBookmark(LibraryResourceModel resource) async {
    final nextVal = !resource.isBookmarked;
    state = state.copyWith(
      resources: state.resources
          .map((r) => r.id == resource.id ? r.copyWith(isBookmarked: nextVal, isFavorite: nextVal) : r)
          .toList(),
      recentResources: state.recentResources
          .map((r) => r.id == resource.id ? r.copyWith(isBookmarked: nextVal, isFavorite: nextVal) : r)
          .toList(),
    );
    try {
      if (nextVal) {
        await _repo.upsertBookmark(
          resourceId: resource.id,
          pageNumber: resource.currentPage,
          isFavorite: true,
        );
      } else {
        await _repo.removeBookmark(resourceId: resource.id);
      }
    } catch (_) {}
  }

  Future<void> recordOpenedResource(LibraryResourceModel resource) async {
    await _repo.saveLastOpenedResource(resource);
    final updatedHistory = [
      resource,
      ...state.readingHistory.where((r) => r.id != resource.id),
    ].take(6).toList();
    state = state.copyWith(
      lastOpenedResource: resource,
      readingHistory: updatedHistory,
    );
  }

  Future<void> refreshCurrentResources() async {
    if (state.step == LibraryExplorerStep.subjectResources && state.selectedSubject != null) {
      await selectSubject(state.selectedSubject!, categorySlug: state.activeCategorySlug);
    } else if (state.step == LibraryExplorerStep.courseResources && state.selectedCourse != null) {
      await selectCourse(state.selectedCourse!, categorySlug: state.activeCategorySlug);
    } else if (state.step == LibraryExplorerStep.onlineResources) {
      await openOnlineResources(
        resourceType: state.filterResourceType,
        discipline: state.filterDiscipline,
        sourceId: state.filterSourceId,
        language: state.filterLanguage,
      );
    } else if (state.step == LibraryExplorerStep.downloadedBooks) {
      await openDownloadedBooks();
    } else if (state.step == LibraryExplorerStep.searchResults) {
      await searchResources(state.searchQuery);
    } else if (state.step == LibraryExplorerStep.savedBookmarks) {
      await openBookmarksView();
    } else {
      await initialize();
    }
  }

  void goHome() {
    state = state.copyWith(
      step: LibraryExplorerStep.home,
      clearLevel: true,
      clearGrade: true,
      clearStream: true,
      clearSubject: true,
      clearInstitution: true,
      clearProgramType: true,
      clearFaculty: true,
      clearDepartment: true,
      clearYear: true,
      clearSemester: true,
      clearCourse: true,
      clearFilterResourceType: true,
      clearFilterLanguage: true,
      clearFilterDiscipline: true,
      clearFilterSourceId: true,
      searchQuery: '',
      activeCategorySlug: 'all',
      clearError: true,
    );
  }

  void jumpToStep(LibraryExplorerStep target) {
    switch (target) {
      case LibraryExplorerStep.home:
        goHome();
        break;
      case LibraryExplorerStep.gradeSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.gradeSelect,
          clearGrade: true,
          clearStream: true,
          clearSubject: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.streamSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.streamSelect,
          clearStream: true,
          clearSubject: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.subjectSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.subjectSelect,
          clearSubject: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.institutionSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.institutionSelect,
          clearInstitution: true,
          clearProgramType: true,
          clearFaculty: true,
          clearDepartment: true,
          clearYear: true,
          clearSemester: true,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.facultySelect:
        state = state.copyWith(
          step: LibraryExplorerStep.facultySelect,
          clearFaculty: true,
          clearDepartment: true,
          clearYear: true,
          clearSemester: true,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.departmentSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.departmentSelect,
          clearDepartment: true,
          clearYear: true,
          clearSemester: true,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.yearSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.yearSelect,
          clearYear: true,
          clearSemester: true,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.semesterSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.semesterSelect,
          clearSemester: true,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.courseSelect:
        state = state.copyWith(
          step: LibraryExplorerStep.courseSelect,
          clearCourse: true,
          clearError: true,
        );
        break;
      case LibraryExplorerStep.subjectResources:
      case LibraryExplorerStep.courseResources:
        case LibraryExplorerStep.onlineResources:
        case LibraryExplorerStep.downloadedBooks:
        case LibraryExplorerStep.searchResults:
        case LibraryExplorerStep.savedBookmarks:
          break;
    }
  }

  void goBack() {
    switch (state.step) {
      case LibraryExplorerStep.home:
        break;
      case LibraryExplorerStep.gradeSelect:
      case LibraryExplorerStep.institutionSelect:
      case LibraryExplorerStep.onlineResources:
      case LibraryExplorerStep.downloadedBooks:
      case LibraryExplorerStep.searchResults:
      case LibraryExplorerStep.savedBookmarks:
        goHome();
        break;
      case LibraryExplorerStep.streamSelect:
        jumpToStep(LibraryExplorerStep.gradeSelect);
        break;
      case LibraryExplorerStep.subjectSelect:
        if (state.isPreparatory) {
          jumpToStep(LibraryExplorerStep.streamSelect);
        } else {
          jumpToStep(LibraryExplorerStep.gradeSelect);
        }
        break;
      case LibraryExplorerStep.subjectResources:
        jumpToStep(LibraryExplorerStep.subjectSelect);
        break;
      case LibraryExplorerStep.facultySelect:
        jumpToStep(LibraryExplorerStep.institutionSelect);
        break;
      case LibraryExplorerStep.departmentSelect:
        jumpToStep(LibraryExplorerStep.facultySelect);
        break;
      case LibraryExplorerStep.yearSelect:
        jumpToStep(LibraryExplorerStep.departmentSelect);
        break;
      case LibraryExplorerStep.semesterSelect:
        jumpToStep(LibraryExplorerStep.yearSelect);
        break;
      case LibraryExplorerStep.courseSelect:
        jumpToStep(LibraryExplorerStep.semesterSelect);
        break;
      case LibraryExplorerStep.courseResources:
        jumpToStep(LibraryExplorerStep.courseSelect);
        break;
    }
  }
}
