import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/admin/data/admin_repository.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/services/app_launcher_service.dart';
import 'package:smartlearn_ai/features/library/data/curriculum_picker_service.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/library_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/admin_library_manager_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_app_detail_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/edu_apps_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';

class _InMemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'test-token';

  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthRepo extends AuthRepository {
  _StubAuthRepo() : super(ApiClient(_InMemStorage()), _InMemStorage());

  @override
  Future<UserAuthModel> getCurrentUser() async => UserAuthModel(
        id: 1,
        email: 'student@smartlearn.et',
        fullName: 'Abebe Bikila',
        role: 'student',
        isActive: true,
        isVerified: true,
      );
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user) : super(_StubAuthRepo()) {
    state = AuthState.authenticated(user);
  }

  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeLibraryRepository extends LibraryRepository {
  _FakeLibraryRepository() : super(ApiClient(_InMemStorage()), _InMemStorage());

  final List<LibraryEducationLevelModel> _levels = const [
    LibraryEducationLevelModel(
      id: 2,
      slug: 'high_school',
      name: 'High School — Grade 9–10',
      shortName: 'High School',
      subtitle: 'Grade 9 & 10 • General Secondary Curriculum',
      accentColor: '#2563EB',
      displayOrder: 1,
      subjectsCount: 26,
      resourcesCount: 24,
    ),
    LibraryEducationLevelModel(
      id: 1,
      slug: 'preparatory',
      name: 'Preparatory — Grade 11–12',
      shortName: 'Preparatory',
      subtitle: 'Natural & Social Science • EUEE',
      accentColor: '#7C3AED',
      displayOrder: 2,
      subjectsCount: 36,
      resourcesCount: 12,
    ),
    LibraryEducationLevelModel(
      id: 3,
      slug: 'university',
      name: 'University / College',
      shortName: 'University / College',
      subtitle: 'Institutions • Faculties • Courses',
      accentColor: '#0891B2',
      displayOrder: 3,
      institutionsCount: 3,
      resourcesCount: 8,
    ),
  ];

  final List<LibraryStreamModel> _prepStreams = const [
    LibraryStreamModel(
      id: 10,
      educationLevelId: 1,
      slug: 'natural_science',
      name: 'Natural Science',
      description: 'Biology, Chemistry, Physics, Technical Drawing, Mathematics, English, ICT, Civics & PE',
      displayOrder: 1,
    ),
    LibraryStreamModel(
      id: 11,
      educationLevelId: 1,
      slug: 'social_science',
      name: 'Social Science',
      description: 'Geography, History, Economics, General Business, Mathematics, English, ICT, Civics & PE',
      displayOrder: 2,
    ),
  ];

  final List<LibraryGradeModel> _grades = const [
    LibraryGradeModel(
      id: 20,
      educationLevelId: 2,
      slug: 'grade_9',
      name: 'Grade 9',
      gradeNumber: 9,
      subjectsCount: 13,
      displayOrder: 1,
    ),
    LibraryGradeModel(
      id: 21,
      educationLevelId: 2,
      slug: 'grade_10',
      name: 'Grade 10',
      gradeNumber: 10,
      subjectsCount: 13,
      displayOrder: 2,
    ),
    LibraryGradeModel(
      id: 22,
      educationLevelId: 1,
      slug: 'grade_11',
      name: 'Grade 11',
      gradeNumber: 11,
      subjectsCount: 18,
      displayOrder: 1,
    ),
    LibraryGradeModel(
      id: 23,
      educationLevelId: 1,
      slug: 'grade_12',
      name: 'Grade 12',
      gradeNumber: 12,
      subjectsCount: 18,
      displayOrder: 2,
    ),
  ];

  final List<LibrarySubjectModel> _subjects = const [
    // High School Grade 9: streamId = null (NO streams in Grade 9-10)
    LibrarySubjectModel(
      id: 30,
      educationLevelId: 2,
      gradeId: 20,
      streamId: null,
      code: 'PHYS-G9',
      name: 'Physics',
      description: 'Measurement, kinematics and Newton laws.',
      gradeName: 'Grade 9',
      resourcesCount: 2,
      hasTextbook: false,
    ),
    LibrarySubjectModel(
      id: 31,
      educationLevelId: 2,
      gradeId: 20,
      streamId: null,
      code: 'CHEM-G9',
      name: 'Chemistry',
      description: 'Atomic structure and periodic table.',
      gradeName: 'Grade 9',
      resourcesCount: 0,
      hasTextbook: false,
    ),
    // Preparatory Grade 11 Natural Science
    LibrarySubjectModel(
      id: 40,
      educationLevelId: 1,
      gradeId: 22,
      streamId: 10,
      code: 'TD-G11-NS',
      name: 'Technical Drawing',
      description: 'Orthographic projection and isometric drafting.',
      gradeName: 'Grade 11',
      streamName: 'Natural Science',
      resourcesCount: 1,
      hasTextbook: false,
    ),
  ];

  final List<LibraryInstitutionModel> _institutions = const [
    LibraryInstitutionModel(
      id: 100,
      name: 'Addis Ababa University',
      code: 'AAU',
      institutionType: 'Public University',
      city: 'Addis Ababa',
      country: 'Ethiopia',
      facultiesCount: 1,
    ),
  ];

  final List<LibraryFacultyModel> _faculties = const [
    LibraryFacultyModel(
      id: 200,
      institutionId: 100,
      name: 'College of Natural & Computational Sciences',
      code: 'CNCS',
      departmentsCount: 1,
    ),
  ];

  final List<LibraryDepartmentModel> _departments = const [
    LibraryDepartmentModel(
      id: 300,
      institutionId: 100,
      facultyId: 200,
      programType: 'Undergraduate',
      name: 'Department of Computer Science',
      code: 'CS',
      degreeAwarded: 'BSc',
      durationYears: 4,
      coursesCount: 1,
    ),
  ];

  final List<LibraryAcademicYearModel> _years = const [
    LibraryAcademicYearModel(id: 400, departmentId: 300, yearNumber: 1, name: 'Freshman / Year 1'),
  ];

  final List<LibrarySemesterModel> _semesters = const [
    LibrarySemesterModel(id: 500, academicYearId: 400, semesterNumber: 1, name: 'Semester I'),
  ];

  final List<LibraryCourseModel> _courses = const [
    LibraryCourseModel(
      id: 600,
      departmentId: 300,
      academicYearId: 400,
      semesterId: 500,
      code: 'COSC1011',
      title: 'Introduction to Computer Science',
      creditHours: 3.0,
      resourcesCount: 1,
    ),
  ];

  final List<LibraryResourceCategoryModel> _categories = const [
    LibraryResourceCategoryModel(id: 1, slug: 'official_textbook', name: 'Official Textbook', scope: 'school'),
    LibraryResourceCategoryModel(id: 2, slug: 'revision_notes', name: 'Revision Notes', scope: 'both'),
    LibraryResourceCategoryModel(id: 3, slug: 'video_link', name: 'Video Lessons', scope: 'both'),
    LibraryResourceCategoryModel(id: 4, slug: 'lecture_slides', name: 'Lecture Slides', scope: 'university'),
  ];

  final List<LibraryResourceModel> _resources = const [
    LibraryResourceModel(
      id: 1001,
      title: 'Ethiopian Grade 9 Physics Mechanics Lesson',
      author: 'Ethiopian Ministry of Education Channel',
      categoryId: 3,
      categorySlug: 'video_link',
      categoryName: 'Video Lessons',
      educationLevelId: 2,
      educationLevelSlug: 'high_school',
      gradeId: 20,
      gradeName: 'Grade 9',
      subjectId: 30,
      subjectName: 'Physics',
      resourceKind: 'video',
      externalUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      isAuthorized: true,
    ),
    LibraryResourceModel(
      id: 1002,
      title: 'Physics Motion Revision Guide',
      author: 'SmartLearn Editorial',
      description: 'Summary notes on kinematics and Newton laws.',
      categoryId: 2,
      categorySlug: 'revision_notes',
      categoryName: 'Revision Notes',
      educationLevelId: 2,
      educationLevelSlug: 'high_school',
      gradeId: 20,
      gradeName: 'Grade 9',
      subjectId: 30,
      subjectName: 'Physics',
      resourceKind: 'pdf',
      hasFile: false,
      pagesCount: 2,
      currentPage: 1,
      isAuthorized: true,
    ),
    LibraryResourceModel(
      id: 1003,
      title: 'Grade 11 Technical Drawing Projection Notes',
      author: 'SmartLearn Engineering',
      categoryId: 2,
      categorySlug: 'revision_notes',
      categoryName: 'Revision Notes',
      educationLevelId: 1,
      educationLevelSlug: 'preparatory',
      gradeId: 22,
      gradeName: 'Grade 11',
      streamId: 10,
      streamName: 'Natural Science',
      subjectId: 40,
      subjectName: 'Technical Drawing',
      resourceKind: 'docx',
      hasFile: false,
      pagesCount: 4,
      isAuthorized: true,
    ),
    LibraryResourceModel(
      id: 1004,
      title: 'COSC1011 Algorithms & Flowcharts Lecture Slides',
      author: 'AAU CS Department',
      description: 'Unit 1 module for freshman CS students.',
      categoryId: 4,
      categorySlug: 'lecture_slides',
      categoryName: 'Lecture Slides',
      educationLevelId: 3,
      educationLevelSlug: 'university',
      institutionId: 100,
      institutionName: 'Addis Ababa University',
      departmentId: 300,
      courseId: 600,
      courseCode: 'COSC1011',
      courseTitle: 'Introduction to Computer Science',
      resourceKind: 'pptx',
      hasFile: false,
      pagesCount: 3,
      isAuthorized: true,
    ),
  ];

  final Set<int> bookmarkedIds = {};
  final List<LibraryResourceModel> offlineDownloaded = [];
  final List<Map<String, dynamic>> uploadedRequests = [];
  final Set<String> uploadedTitles = {};
  final Set<String> transientFailOnceTitles = {};
  int? lastProgressPage;

  final List<LibraryResourceSourceModel> _sources = [
    const LibraryResourceSourceModel(
      id: 1,
      slug: 'moe_lts_stjohn',
      name: 'Ministry Textbook Collection (St. John LTS)',
      sourceType: 'ethiopian_curriculum',
      collectionUrl: 'https://lts.stjohn.edu.et/find-borrow-request/moe-textbooks',
      ownerOrganization: 'Ethiopian Ministry of Education / St. John',
      licenseSummary: 'Educational Use — Verify Authorization Before Redistribution',
      verificationStatus: 'Verified Collection',
      httpStatusCode: 200,
    ),
    const LibraryResourceSourceModel(
      id: 2,
      slug: 'neaea_textbooks',
      name: 'Ethiopian Student Textbooks (NEAEA Portal)',
      sourceType: 'ethiopian_curriculum',
      collectionUrl: 'https://www.neaea.com/textbook/',
      licenseSummary: 'External Link Collection Only',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 3,
      slug: 'ethiopiatemari',
      name: 'EthiopiaTemari Textbook Listings',
      sourceType: 'ethiopian_curriculum',
      collectionUrl: 'https://ethiopiatemari.com/textbooks?category_id=3',
      licenseSummary: 'External Link Collection Only',
      verificationStatus: 'External Link Only',
    ),
    const LibraryResourceSourceModel(
      id: 4,
      slug: 'moe_digital_library',
      name: 'Ethiopian Ministry of Education Digital Library',
      sourceType: 'ethiopian_curriculum',
      collectionUrl: 'https://moe.gov.et/resources/digital-library-e-learning?lang=en',
      licenseSummary: 'Official MoE Educational Use',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 5,
      slug: 'ethiopian_ndl',
      name: 'Ethiopian National Academic Digital Library (NADL)',
      sourceType: 'ethiopian_curriculum',
      collectionUrl: 'https://ndl.ethernet.edu.et/',
      licenseSummary: 'Academic Repository Terms',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 6,
      slug: 'openstax',
      name: 'OpenStax',
      sourceType: 'international_oer',
      collectionUrl: 'https://openstax.org/subjects',
      licenseSummary: 'CC BY 4.0 Open License',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 7,
      slug: 'doab',
      name: 'Directory of Open Access Books (DOAB)',
      sourceType: 'international_oer',
      collectionUrl: 'https://doabooks.org/',
      licenseSummary: 'Open Access (Per-Book License)',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 8,
      slug: 'open_textbook_library',
      name: 'Open Textbook Library',
      sourceType: 'international_oer',
      collectionUrl: 'https://open.umn.edu/opentextbooks',
      licenseSummary: 'Creative Commons (Per-Book License)',
      verificationStatus: 'Verified Collection',
    ),
    const LibraryResourceSourceModel(
      id: 9,
      slug: 'project_gutenberg',
      name: 'Project Gutenberg',
      sourceType: 'international_oer',
      collectionUrl: 'https://www.gutenberg.org/',
      licenseSummary: 'Public Domain (US)',
      verificationStatus: 'Verified Collection',
    ),
  ];

  final List<LibraryDisciplineModel> _disciplines = const [
    LibraryDisciplineModel(slug: 'computer-science', name: 'Computer Science', resourcesCount: 3),
    LibraryDisciplineModel(slug: 'mathematics', name: 'Mathematics', resourcesCount: 2),
    LibraryDisciplineModel(slug: 'physics', name: 'Physics', resourcesCount: 4),
    LibraryDisciplineModel(slug: 'chemistry', name: 'Chemistry', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'biology', name: 'Biology', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'engineering', name: 'Engineering', resourcesCount: 2),
    LibraryDisciplineModel(slug: 'medicine-and-health-sciences', name: 'Medicine and Health Sciences', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'business-and-economics', name: 'Business and Economics', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'education', name: 'Education', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'social-sciences', name: 'Social Sciences', resourcesCount: 1),
    LibraryDisciplineModel(slug: 'language-and-literature', name: 'Language and Literature', resourcesCount: 2),
  ];

  @override
  Future<List<String>> getEditions() async => const ['2023 MoE Edition'];

  @override
  Future<List<LibraryEducationLevelModel>> getEducationLevels() async => _levels;

  @override
  Future<List<LibraryResourceModel>> getReadingHistory({int limit = 10}) async => [_resources[1]];

  @override
  Future<List<LibraryStreamModel>> getStreams({required int educationLevelId}) async {
    if (educationLevelId == 1) return _prepStreams;
    return const [];
  }

  @override
  Future<List<LibraryGradeModel>> getGrades({required int educationLevelId, int? streamId}) async =>
      _grades.where((g) => g.educationLevelId == educationLevelId).toList();

  @override
  Future<List<LibrarySubjectModel>> getSubjects({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    String? curriculumEdition,
    String? search,
  }) async {
    return _subjects.where((s) {
      if (educationLevelId != null && s.educationLevelId != educationLevelId) return false;
      if (gradeId != null && s.gradeId != gradeId) return false;
      if (streamId != null && s.streamId != streamId) return false;
      return true;
    }).toList();
  }

  @override
  Future<List<LibraryInstitutionModel>> getUniversityInstitutions() async => _institutions;

  @override
  Future<List<LibraryFacultyModel>> getFaculties({required int institutionId, String? programType}) async =>
      _faculties.where((f) => f.institutionId == institutionId).toList();

  @override
  Future<List<LibraryDepartmentModel>> getDepartments({
    required int institutionId,
    required int facultyId,
    String? programType,
  }) async =>
      _departments
          .where((d) => d.institutionId == institutionId && d.facultyId == facultyId)
          .toList();

  @override
  Future<List<LibraryAcademicYearModel>> getAcademicYears({required int departmentId}) async =>
      _years.where((y) => y.departmentId == departmentId).toList();

  @override
  Future<List<LibrarySemesterModel>> getSemesters({required int academicYearId}) async =>
      _semesters.where((s) => s.academicYearId == academicYearId).toList();

  @override
  Future<List<LibraryCourseModel>> getUniversityCourses({
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    String? search,
  }) async =>
      _courses.where((c) => semesterId == null || c.semesterId == semesterId).toList();

  @override
  Future<List<LibraryResourceCategoryModel>> getCategories({String? scope}) async {
    if (scope == null || scope.isEmpty) return _categories;
    return _categories.where((c) => c.scope == 'both' || c.scope == scope).toList();
  }

  @override
  Future<PaginatedLibraryResources> listResources({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    int? courseId,
    String? categorySlug,
    String? resourceKind,
    String? search,
    bool bookmarkedOnly = false,
    bool favoritesOnly = false,
    bool inProgressOnly = false,
    String sort = 'recent',
    int limit = 20,
    int offset = 0,
  }) async {
    final filtered = _resources.where((r) {
      if (subjectId != null && r.subjectId != subjectId) return false;
      if (courseId != null && r.courseId != courseId) return false;
      if (categorySlug != null && categorySlug.isNotEmpty && categorySlug != 'all' && r.categorySlug != categorySlug) {
        return false;
      }
      if (search != null && search.trim().isNotEmpty) {
        final q = search.trim().toLowerCase();
        final matches = r.title.toLowerCase().contains(q) ||
            r.author.toLowerCase().contains(q) ||
            (r.subjectName?.toLowerCase().contains(q) ?? false) ||
            (r.courseTitle?.toLowerCase().contains(q) ?? false) ||
            (r.courseCode?.toLowerCase().contains(q) ?? false);
        if (!matches) return false;
      }
      if (bookmarkedOnly && !bookmarkedIds.contains(r.id)) return false;
      return true;
    }).map((r) => bookmarkedIds.contains(r.id) ? r.copyWith(isBookmarked: true, isFavorite: true) : r).toList();

    return PaginatedLibraryResources(
      items: filtered,
      total: filtered.length,
      limit: limit,
      offset: offset,
      hasMore: false,
    );
  }

  @override
  Future<PaginatedLibraryResources> listResourcesFiltered({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    int? courseId,
    String? categorySlug,
    String? resourceKind,
    String? resourceType,
    String? discipline,
    int? sourceId,
    String? language,
    String? edition,
    String? search,
    bool bookmarkedOnly = false,
    bool favoritesOnly = false,
    bool inProgressOnly = false,
    String sort = 'recent',
    int limit = 20,
    int offset = 0,
  }) async {
    final base = await listResources(
      educationLevelId: educationLevelId,
      gradeId: gradeId,
      streamId: streamId,
      subjectId: subjectId,
      institutionId: institutionId,
      facultyId: facultyId,
      departmentId: departmentId,
      academicYearId: academicYearId,
      semesterId: semesterId,
      courseId: courseId,
      categorySlug: categorySlug,
      resourceKind: resourceKind,
      search: search,
      bookmarkedOnly: bookmarkedOnly,
      inProgressOnly: inProgressOnly,
      sort: sort,
      limit: limit,
      offset: offset,
    );
    final narrowed = base.items.where((r) {
      if (resourceType != null && resourceType.isNotEmpty && r.resourceType != resourceType) {
        return false;
      }
      if (discipline != null && discipline.isNotEmpty && r.discipline != discipline && r.subjectName != discipline) {
        return false;
      }
      if (sourceId != null && r.sourceId != sourceId) return false;
      if (language != null && language.isNotEmpty && r.language != language) return false;
      if (favoritesOnly && !bookmarkedIds.contains(r.id) && !r.isFavorite) return false;
      return true;
    }).toList();
    return PaginatedLibraryResources(
      items: narrowed,
      total: narrowed.length,
      limit: limit,
      offset: offset,
      hasMore: false,
    );
  }

  @override
  Future<List<LibraryResourceSourceModel>> getSources({String? sourceType}) async =>
      sourceType == null ? _sources : _sources.where((s) => s.sourceType == sourceType).toList();

  @override
  Future<List<LibraryDisciplineModel>> getDisciplines() async => _disciplines;

  @override
  Future<UnifiedLibrarySearchModel> unifiedSearch(String query, {int limit = 12}) async {
    final q = query.trim().toLowerCase();
    final res = await listResourcesFiltered(search: query, limit: limit);
    final subjs = _subjects.where((s) => s.name.toLowerCase().contains(q) || s.code.toLowerCase().contains(q)).toList();
    final crs = _courses.where((c) => c.title.toLowerCase().contains(q) || c.code.toLowerCase().contains(q)).toList();
    final apps = _eduApps.where((a) => a.name.toLowerCase().contains(q) || a.description.toLowerCase().contains(q)).toList();
    final srcs = _sources.where((s) => s.name.toLowerCase().contains(q) || s.collectionUrl.toLowerCase().contains(q)).toList();
    return UnifiedLibrarySearchModel(
      query: query,
      totalResources: res.total,
      resources: res.items,
      subjects: subjs,
      courses: crs,
      apps: apps,
      sources: srcs,
    );
  }

  @override
  Future<List<LibraryResourceModel>> listOfflineDownloadedResources() async => offlineDownloaded;

  @override
  Future<LibraryResourceModel> toggleResourceFavorite(int resourceId, bool isFavorite) async {
    if (isFavorite) {
      bookmarkedIds.add(resourceId);
    } else {
      bookmarkedIds.remove(resourceId);
    }
    final res = await getResourceDetail(resourceId);
    return res.copyWith(isBookmarked: isFavorite, isFavorite: isFavorite);
  }

  @override
  Future<ResourceTextSearchResultModel> searchInsideResource(int resourceId, String query) async {
    if (resourceId == 99) {
      return ResourceTextSearchResultModel(
        resourceId: resourceId,
        query: query,
        hasExtractedText: false,
        isScannedWithoutOcr: true,
        hits: const [],
      );
    }
    final q = query.toLowerCase();
    final hits = <ResourceTextSearchHitModel>[];
    for (final p in const [1, 2]) {
      final page = await getResourcePageText(resourceId, p);
      if (page.textContent.toLowerCase().contains(q)) {
        hits.add(ResourceTextSearchHitModel(pageNumber: p, snippet: page.textContent));
      }
    }
    return ResourceTextSearchResultModel(
      resourceId: resourceId,
      query: query,
      hasExtractedText: true,
      isScannedWithoutOcr: false,
      hits: hits,
    );
  }

  @override
  Future<PaginatedLibraryResources> adminListResources({
    String? search,
    int? subjectId,
    int? courseId,
    bool? isPublished,
    int limit = 50,
    int offset = 0,
  }) async =>
      listResources(
        search: search,
        subjectId: subjectId,
        courseId: courseId,
        limit: limit,
        offset: offset,
      );

  @override
  Future<void> upsertBookmark({
    required int resourceId,
    int pageNumber = 1,
    bool isFavorite = true,
    String? note,
  }) async {
    bookmarkedIds.add(resourceId);
  }

  @override
  Future<void> removeBookmark({required int resourceId, int? pageNumber}) async {
    bookmarkedIds.remove(resourceId);
  }

  @override
  Future<String?> getLocalOfflineFilePath(int resourceId) async => null;

  @override
  Future<LibraryResourceModel> getResourceDetail(int resourceId) async =>
      _resources.firstWhere((r) => r.id == resourceId, orElse: () => _resources.last);

  @override
  Future<ResourcePageTextModel> getResourcePageText(int resourceId, int pageNumber) async {
    if (resourceId == 99) {
      return ResourcePageTextModel(
        resourceId: 99,
        pageNumber: pageNumber,
        totalPages: 3,
        textContent: '',
        hasPdfFile: true,
        hasExtractedText: false,
        isScannedWithoutOcr: true,
        extractionNotice: 'Scanned image-only PDF without OCR text.',
      );
    }
    return ResourcePageTextModel(
      resourceId: resourceId,
      pageNumber: pageNumber,
      totalPages: 2,
      textContent: pageNumber == 1
          ? 'Page 1: Kinematics deals with displacement, velocity and acceleration.'
          : 'Page 2: Newton second law relates force, mass and acceleration (F = m * a).',
      hasPdfFile: false,
      hasExtractedText: true,
      isScannedWithoutOcr: false,
    );
  }

  @override
  Future<void> updateReadingProgress({
    required int resourceId,
    required int currentPage,
    required int totalPages,
    bool? isCompleted,
  }) async {
    lastProgressPage = currentPage;
  }

  @override
  Future<String> askAiAboutResource({
    required int resourceId,
    required String question,
    int? pageNumber,
  }) async =>
      'AI Tutor explanation for page ${pageNumber ?? 1}: Force equals mass times acceleration.';

  @override
  Future<ResourceAiAnswerModel> askAiAboutResourceDetailed({
    required int resourceId,
    required String question,
    int? pageNumber,
  }) async {
    final isScanned = resourceId == 99;
    return ResourceAiAnswerModel(
      answer: isScanned
          ? 'No selectable/OCR text is available on page ${pageNumber ?? 1}; answering only from verified metadata.'
          : 'AI Tutor explanation for page ${pageNumber ?? 1}: Force equals mass times acceleration.',
      resourceId: resourceId,
      resourceTitle: isScanned ? 'Scanned Archive PDF' : 'Physics Motion Revision Guide',
      pageNumber: pageNumber ?? 1,
      usedExtractedText: !isScanned,
      isScannedWithoutOcr: isScanned,
    );
  }

  @override
  Future<List<LibraryResourceSourceModel>> adminListSources() async => List.from(_sources);

  @override
  Future<LibraryResourceSourceModel> adminCreateSource({
    required String name,
    required String collectionUrl,
    String sourceType = 'ethiopian_curriculum',
    String? ownerOrganization,
    String licenseSummary = 'Verify license before redistribution',
    String? accessConditions,
    String? description,
  }) async {
    final created = LibraryResourceSourceModel(
      id: 100 + _sources.length,
      slug: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
      name: name.trim(),
      sourceType: sourceType,
      collectionUrl: collectionUrl.trim(),
      ownerOrganization: ownerOrganization?.trim(),
      licenseSummary: licenseSummary.trim(),
      verificationStatus: 'Verified Collection',
    );
    _sources.add(created);
    return created;
  }

  @override
  Future<void> adminDeleteSource(int sourceId) async {
    _sources.removeWhere((s) => s.id == sourceId);
  }

  @override
  Future<LibraryResourceModel> adminImportFromUrl({
    required String url,
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? resourceType,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
  }) async {
    final lower = url.toLowerCase();
    if (lower.contains('localhost') ||
        lower.contains('127.0.0.1') ||
        lower.contains('192.168.') ||
        lower.contains('http://10.') ||
        !lower.startsWith('http')) {
      throw Exception('Private or unsafe host blocked by server SSRF protection.');
    }
    uploadedRequests.add({
      'title': title,
      'url': url,
      'sourceId': sourceId,
      'license': license,
      'discipline': discipline,
      'resourceType': resourceType,
    });
    return LibraryResourceModel(
      id: 9500 + uploadedRequests.length,
      title: title,
      author: author,
      categoryId: categoryId,
      sourceId: sourceId,
      gradeId: gradeId,
      streamId: streamId,
      subjectId: subjectId,
      courseId: courseId,
      license: license,
      discipline: discipline,
      resourceKind: 'pdf',
      resourceType: resourceType ?? 'PDF',
      hasFile: true,
      isPublished: isPublished,
      isDownloadPermitted: isDownloadPermitted,
      isAuthorized: true,
    );
  }

  @override
  Future<LibraryResourceModel> adminCreateLinkResource({
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    required String resourceKind,
    String? resourceType,
    required String externalUrl,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
  }) async {
    return LibraryResourceModel(
      id: 9600 + uploadedRequests.length,
      title: title,
      author: author,
      categoryId: categoryId,
      sourceId: sourceId,
      externalUrl: externalUrl,
      resourceKind: resourceKind,
      resourceType: resourceType ?? 'WEBSITE',
      license: license,
      discipline: discipline,
      isPublished: isPublished,
      isAuthorized: true,
    );
  }

  @override
  Future<LibraryResourceModel> adminUploadDocumentWithMeta({
    required File file,
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? resourceType,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
    void Function(int sent, int total)? onProgress,
  }) =>
      adminUploadPdf(
        file: file,
        title: title,
        author: author,
        categoryId: categoryId,
        gradeId: gradeId,
        streamId: streamId,
        subjectId: subjectId,
        courseId: courseId,
        edition: edition,
        language: language,
        source: source,
        description: description,
        isDownloadPermitted: isDownloadPermitted,
        isPublished: isPublished,
        allowDuplicate: allowDuplicate,
        onProgress: onProgress,
      );

  @override
  Future<LibraryResourceModel> adminUploadPdf({
    required File file,
    required String title,
    required String author,
    required int categoryId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
    void Function(int sent, int total)? onProgress,
  }) async {
    onProgress?.call(50, 100);
    if (transientFailOnceTitles.remove(title)) {
      throw Exception('Network upload timeout for "$title".');
    }
    if (!allowDuplicate && uploadedTitles.contains(title.toLowerCase())) {
      throw Exception('Duplicate document detected: "$title" is already imported.');
    }
    onProgress?.call(100, 100);
    uploadedTitles.add(title.toLowerCase());
    uploadedRequests.add({
      'title': title,
      'gradeId': gradeId,
      'streamId': streamId,
      'subjectId': subjectId,
      'courseId': courseId,
    });
    return LibraryResourceModel(
      id: 9000 + uploadedRequests.length,
      title: title,
      author: author,
      categoryId: categoryId,
      categorySlug: 'official_textbook',
      categoryName: 'Official Textbook',
      gradeId: gradeId,
      streamId: streamId,
      subjectId: subjectId,
      courseId: courseId,
      resourceKind: 'pdf',
      isPublished: isPublished,
      isDownloadPermitted: isDownloadPermitted,
      isAuthorized: true,
    );
  }

  // Education App Store Catalog Fakes
  final List<EduAppCategoryModel> _appCategories = const [
    EduAppCategoryModel(
      id: 1,
      slug: 'ethiopian_textbooks',
      name: 'Ethiopian Grade 9–12 Textbooks',
      subtitle: 'Grade 9–12 textbook apps',
      icon: 'menu_book',
      accentColor: '#2563EB',
      displayOrder: 1,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 2,
      slug: 'university_learning',
      name: 'University and College Learning',
      icon: 'account_balance',
      accentColor: '#0891B2',
      displayOrder: 2,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 3,
      slug: 'books_pdf_readers',
      name: 'Books and PDF Readers',
      icon: 'picture_as_pdf',
      accentColor: '#4F46E5',
      displayOrder: 3,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 4,
      slug: 'math_science_tools',
      name: 'Mathematics and Science Tools',
      icon: 'calculate',
      accentColor: '#7C3AED',
      displayOrder: 4,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 5,
      slug: 'language_learning',
      name: 'Language Learning',
      icon: 'translate',
      accentColor: '#059669',
      displayOrder: 5,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 6,
      slug: 'video_online_learning',
      name: 'Video and Online Learning',
      icon: 'play_circle',
      accentColor: '#DC2626',
      displayOrder: 6,
      appCount: 1,
    ),
    EduAppCategoryModel(
      id: 7,
      slug: 'study_exam_prep',
      name: 'Study and Exam Preparation',
      icon: 'quiz',
      accentColor: '#D97706',
      displayOrder: 7,
      appCount: 1,
    ),
  ];

  final List<EduAppModel> _eduApps = [
    const EduAppModel(
      id: 1,
      name: 'Ethio Books: Grade 9-12',
      developer: 'Nayo Labs',
      description: 'External Android app for Ethiopian Grade 9–12 textbooks.',
      category: 'Ethiopian Grade 9–12 Textbooks',
      categorySlug: 'ethiopian_textbooks',
      iconName: 'menu_book',
      accentColor: '#2563EB',
      androidPackageName: 'com.ethio.edu',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.ethio.edu',
      supportsGrade9: true,
      supportsGrade10: true,
      supportsGrade11: true,
      supportsGrade12: true,
      supportsNaturalScience: true,
      supportsSocialScience: true,
      curriculumLinks: [
        EduAppCurriculumLinkModel(id: 1, gradeId: 20, gradeNumber: 9, gradeName: 'Grade 9', subjectId: 30, subjectName: 'Physics'),
        EduAppCurriculumLinkModel(id: 2, gradeId: 22, gradeNumber: 11, gradeName: 'Grade 11', streamId: 10, streamName: 'Natural Science', subjectId: 40, subjectName: 'Technical Drawing'),
      ],
    ),
    const EduAppModel(
      id: 2,
      name: 'Coursera: Grow your career',
      developer: 'Coursera, Inc.',
      description: 'University courses and online credentials.',
      category: 'University and College Learning',
      categorySlug: 'university_learning',
      iconName: 'school',
      accentColor: '#0056D2',
      androidPackageName: 'org.coursera.android',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=org.coursera.android',
      webAlternativeUrl: 'https://www.coursera.org',
    ),
    const EduAppModel(
      id: 3,
      name: 'Adobe Acrobat Reader: Edit PDF',
      developer: 'Adobe',
      description: 'Read and annotate local PDF files.',
      category: 'Books and PDF Readers',
      categorySlug: 'books_pdf_readers',
      iconName: 'picture_as_pdf',
      accentColor: '#DC2626',
      androidPackageName: 'com.adobe.reader',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.adobe.reader',
    ),
    const EduAppModel(
      id: 4,
      name: 'GeoGebra Calculator Suite',
      developer: 'GeoGebra',
      description: 'Interactive graphing and geometry calculator.',
      category: 'Mathematics and Science Tools',
      categorySlug: 'math_science_tools',
      iconName: 'functions',
      accentColor: '#6366F1',
      androidPackageName: 'org.geogebra.android.suite',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=org.geogebra.android.suite',
    ),
    const EduAppModel(
      id: 5,
      name: 'Duolingo: Language Lessons',
      developer: 'Duolingo',
      description: 'Interactive language practice lessons.',
      category: 'Language Learning',
      categorySlug: 'language_learning',
      iconName: 'translate',
      accentColor: '#58CC02',
      androidPackageName: 'com.duolingo',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.duolingo',
    ),
    const EduAppModel(
      id: 6,
      name: 'Khan Academy',
      developer: 'Khan Academy',
      description: 'Free video tutorials and mastery practice.',
      category: 'Video and Online Learning',
      categorySlug: 'video_online_learning',
      iconName: 'play_circle_filled',
      accentColor: '#14BF96',
      androidPackageName: 'org.khanacademy.android',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=org.khanacademy.android',
      webAlternativeUrl: 'https://www.khanacademy.org',
    ),
    const EduAppModel(
      id: 7,
      name: 'AnkiDroid Flashcards',
      developer: 'AnkiDroid Open Source Team',
      description: 'Spaced-repetition flashcards for exams.',
      category: 'Study and Exam Preparation',
      categorySlug: 'study_exam_prep',
      iconName: 'style',
      accentColor: '#0284C7',
      androidPackageName: 'com.ichi2.anki',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.ichi2.anki',
    ),
  ];

  @override
  Future<List<EduAppCategoryModel>> getAppCategories() async => _appCategories;

  @override
  Future<List<EduAppModel>> listEduApps({
    String? categorySlug,
    String? search,
    bool favoritesOnly = false,
    bool recentOnly = false,
    int? gradeId,
    int? streamId,
    int? subjectId,
  }) async =>
      _eduApps.where((a) => a.published).toList();

  @override
  Future<EduAppModel> setEduAppFavorite(int appId, bool isFavorite) async {
    final idx = _eduApps.indexWhere((a) => a.id == appId);
    _eduApps[idx] = _eduApps[idx].copyWith(isFavorite: isFavorite);
    return _eduApps[idx];
  }

  @override
  Future<EduAppModel> recordEduAppOpened(int appId) async {
    final idx = _eduApps.indexWhere((a) => a.id == appId);
    _eduApps[idx] = _eduApps[idx].copyWith(
      lastOpenedAt: '2026-11-27T01:00:00Z',
      openCount: _eduApps[idx].openCount + 1,
    );
    return _eduApps[idx];
  }

  @override
  Future<List<EduAppModel>> adminListEduApps() async => _eduApps;

  @override
  Future<EduAppModel> adminUpdateEduApp(int appId, Map<String, dynamic> payload) async {
    final idx = _eduApps.indexWhere((a) => a.id == appId);
    _eduApps[idx] = _eduApps[idx].copyWith(published: payload['published'] as bool?);
    return _eduApps[idx];
  }

  @override
  Future<void> adminDeleteEduApp(int appId) async {
    _eduApps.removeWhere((a) => a.id == appId);
  }
}

class _FakeCurriculumPickerService extends CurriculumPickerService {
  final List<PickedCurriculumFile> multiFiles;
  final List<PickedCurriculumFile> folderFiles;

  const _FakeCurriculumPickerService({
    this.multiFiles = const [],
    this.folderFiles = const [],
  });

  @override
  Future<List<PickedCurriculumFile>> pickMultipleDocuments() async => multiFiles;

  @override
  Future<List<PickedCurriculumFile>> pickFolderDocuments() async => folderFiles;
}

UserAuthModel _studentUser() => UserAuthModel(
      id: 10,
      email: 'student@smartlearn.et',
      fullName: 'Abebe Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

UserAuthModel _teacherUser() => UserAuthModel(
      id: 5,
      email: 'teacher@smartlearn.et',
      fullName: 'Abebe Teacher',
      role: 'teacher',
      isActive: true,
      isVerified: true,
    );

UserAuthModel _adminUser() => UserAuthModel(
      id: 1,
      email: 'admin@smartlearn.et',
      fullName: 'Ministry Admin',
      role: 'admin',
      isActive: true,
      isVerified: true,
    );

class _FakeAdminRepository extends AdminRepository {
  _FakeAdminRepository() : super(ApiClient(_InMemStorage()));

  @override
  Future<AdminOverviewModel> getOverview() async => const AdminOverviewModel();

  @override
  Future<List<TeacherApplicationModel>> listTeacherVerifications({String status = 'PENDING'}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> listCourseAssignmentRequests({String status = 'pending'}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> listCourses({
    bool includeUnpublished = true,
    bool includeDeleted = true,
  }) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> listUsers({
    String? role,
    String? verificationStatus,
    bool? isSuspended,
    bool includeDeleted = false,
    String? search,
  }) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> listReports({String? status}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> listGroups() async => const [];

  @override
  Future<List<Map<String, dynamic>>> listAuditLogs({String? action, String? targetType}) async => const [];
}

Widget _wrapWithProviders({
  required Widget child,
  required _FakeLibraryRepository repo,
  required UserAuthModel user,
  CurriculumPickerService? pickerService,
}) {
  return ProviderScope(
    key: ValueKey('scope_${user.id}_${user.role}'),
    overrides: [
      libraryRepositoryProvider.overrideWithValue(repo),
      adminRepositoryProvider.overrideWithValue(_FakeAdminRepository()),
      appLauncherServiceProvider.overrideWithValue(AppLauncherService()),
      authStateProvider.overrideWith((ref) => _StubAuthNotifier(user)),
      if (pickerService != null) curriculumPickerServiceProvider.overrideWithValue(pickerService),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLauncherService.setMockInstalledPackages({});
  });

  tearDown(() {
    AppLauncherService.resetMocks();
  });

  testWidgets('Library Home renders Continue Reading, Explore Curriculum cards, and Recently Added covers', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final homeScroll = find.descendant(
      of: find.byKey(const Key('library_home_list_view')),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(find.text('Continue Reading'), 200, scrollable: homeScroll);
    await tester.pumpAndSettle();
    expect(find.text('Continue Reading'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Explore Curriculum'), 200, scrollable: homeScroll);
    await tester.pumpAndSettle();
    expect(find.text('Explore Curriculum'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_high_school')), 150, scrollable: homeScroll);
    expect(find.byKey(const Key('library_level_card_high_school')), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_preparatory')), 150, scrollable: homeScroll);
    expect(find.byKey(const Key('library_level_card_preparatory')), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_university')), 150, scrollable: homeScroll);
    expect(find.byKey(const Key('library_level_card_university')), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Recently Added'), 200, scrollable: homeScroll);
    await tester.pumpAndSettle();
    expect(find.text('Recently Added'), findsOneWidget);

    expect(find.byKey(const Key('library_admin_manage_button')), findsNothing);
  });

  testWidgets('High School workflow goes Grade 9 -> Subject -> Resources directly without streams', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final verticalScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_high_school')), 200, scrollable: verticalScroll);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library_level_card_high_school')));
    await tester.pumpAndSettle();

    // Grade 9 and Grade 10 appear directly — NEVER streams for High School!
    expect(find.text('Grade 9'), findsOneWidget);
    expect(find.text('Grade 10'), findsOneWidget);
    expect(find.text('Natural Science'), findsNothing);
    expect(find.text('Social Science'), findsNothing);

    await tester.tap(find.text('Grade 9'));
    await tester.pumpAndSettle();
    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);

    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();
    expect(find.text('Physics Motion Revision Guide'), findsAtLeastNWidgets(1));

    // Selecting Official Textbook tab with zero books must show honest empty message
    await tester.tap(find.text('Official Textbook'));
    await tester.pumpAndSettle();
    expect(find.text('No textbook available yet'), findsOneWidget);

    // Tapping breadcrumb "Grade 9" steps back cleanly to Subjects view
    await tester.tap(find.text('Grade 9').first);
    await tester.pumpAndSettle();
    expect(find.text('Chemistry'), findsOneWidget);
  });

  testWidgets('Preparatory workflow goes Grade 11 -> Stream (Natural Science) -> Subject -> Resources', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final verticalScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_preparatory')), 200, scrollable: verticalScroll);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library_level_card_preparatory')));
    await tester.pumpAndSettle();

    // Streams must NOT show before choosing Grade 11 or 12
    expect(find.text('Grade 11'), findsOneWidget);
    expect(find.text('Grade 12'), findsOneWidget);
    expect(find.text('Natural Science'), findsNothing);

    await tester.tap(find.text('Grade 11'));
    await tester.pumpAndSettle();
    expect(find.text('Natural Science'), findsOneWidget);
    expect(find.text('Social Science'), findsOneWidget);

    await tester.tap(find.text('Natural Science'));
    await tester.pumpAndSettle();
    expect(find.text('Technical Drawing'), findsOneWidget);

    await tester.tap(find.text('Technical Drawing'));
    await tester.pumpAndSettle();
    expect(find.text('Grade 11 Technical Drawing Projection Notes'), findsAtLeastNWidgets(1));
  });

  testWidgets('University hierarchy traverses Institution -> Faculty -> Department -> Year -> Semester -> Course', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final verticalScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(find.byKey(const Key('library_level_card_university')), 200, scrollable: verticalScroll);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library_level_card_university')));
    await tester.pumpAndSettle();
    expect(find.text('Addis Ababa University'), findsOneWidget);

    await tester.tap(find.text('Addis Ababa University'));
    await tester.pumpAndSettle();
    expect(find.text('All Programs'), findsOneWidget);
    await tester.tap(find.text('College of Natural & Computational Sciences'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Department of Computer Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Freshman / Year 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semester I'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('COSC1011: Introduction to Computer Science'));
    await tester.pumpAndSettle();

    expect(find.text('COSC1011 Algorithms & Flowcharts Lecture Slides'), findsAtLeastNWidgets(1));
  });

  testWidgets('Search, bookmark toggle, Admin Import screen workflow & RBAC work as expected', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _adminUser(),
    ));
    await tester.pumpAndSettle();

    // Admin sees Import button
    expect(find.byKey(const Key('library_admin_manage_button')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('library_search_field')), 'Motion');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Physics Motion Revision Guide'), findsAtLeastNWidgets(1));

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded).first);
    await tester.pumpAndSettle();
    expect(repo.bookmarkedIds.contains(1002), isTrue);

    // Admin opens AdminLibraryManagerScreen and sees Stream hidden for High School
    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(),
      repo: repo,
      user: _adminUser(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Stream (Grade 11–12)'), findsNothing);
    expect(find.textContaining('Curriculum/Grade 9/Physics/'), findsAtLeastNWidgets(1));

    // Student cannot access AdminLibraryManagerScreen directly
    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();
    expect(
      find.text('Administrator or Teacher authorization is required to manage library resources.'),
      findsOneWidget,
    );
  });

  testWidgets('PdfReaderScreen displays extracted page text and advances page with progress tracking', (tester) async {
    final repo = _FakeLibraryRepository();
    final doc = await repo.getResourceDetail(1002);

    await tester.pumpWidget(_wrapWithProviders(
      child: PdfReaderScreen(resource: doc),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Page 1: Kinematics'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Page 2: Newton second law'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(repo.lastProgressPage, 2);
  });

  test('CurriculumPickerService.inferMetadataFromPath distinguishes Grade 9-10 from Grade 11-12 streams', () {
    final g9 = CurriculumPickerService.inferMetadataFromPath('MoE_Export/Grade 9/Physics/grade_9_physics_textbook.pdf');
    expect(g9.gradeNumber, 9);
    expect(g9.streamSlug, isNull);
    expect(g9.subjectKeyword, 'Physics');
    expect(g9.suggestedTitle, 'grade 9 physics textbook');

    final g11Nat = CurriculumPickerService.inferMetadataFromPath(
      'Ethiopian_Books/Grade 11/Natural Science/Technical Drawing/g11_td_student_book.pdf',
    );
    expect(g11Nat.gradeNumber, 11);
    expect(g11Nat.streamSlug, 'natural_science');
    expect(g11Nat.subjectKeyword, 'Technical Drawing');

    final g12Soc = CurriculumPickerService.inferMetadataFromPath(
      'Books/Grade 12/Social/Economics/grade12_economics.pdf',
    );
    expect(g12Soc.gradeNumber, 12);
    expect(g12Soc.streamSlug, 'social_science');
    expect(g12Soc.subjectKeyword, 'Economics');
  });

  testWidgets('AdminDashboardScreen displays Import Curriculum Books button and opens manager', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminDashboardScreen(),
      repo: repo,
      user: _adminUser(),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('admin_import_curriculum_books_card')), findsOneWidget);
    expect(find.text('Import Curriculum Books'), findsAtLeastNWidgets(1));

    await tester.tap(find.byKey(const Key('admin_import_curriculum_books_card')));
    await tester.pumpAndSettle();

    final verticalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('admin_pick_folder_button')),
      200,
      scrollable: verticalScrollable,
    );
    expect(find.byKey(const Key('admin_pick_folder_button')), findsOneWidget);
    expect(find.byKey(const Key('admin_pick_pdfs_button')), findsOneWidget);
  });

  testWidgets('AdminLibraryManagerScreen multi-PDF & folder queue auto-assigns Grade 9>Subject, Grade 11>Stream>Subject, handles duplicates & retry', (tester) async {
    final repo = _FakeLibraryRepository();
    repo.uploadedTitles.add('duplicate chem');
    repo.transientFailOnceTitles.add('Td Retry Book');

    final folderItems = [
      PickedCurriculumFile(
        file: File('g9_physics_student.pdf'),
        name: 'g9_physics_student.pdf',
        relativePath: 'Grade 9/Physics/g9_physics_student.pdf',
        sizeBytes: 2048000,
        hint: CurriculumPickerService.inferMetadataFromPath('Grade 9/Physics/g9_physics_student.pdf'),
      ),
      PickedCurriculumFile(
        file: File('td_retry_book.pdf'),
        name: 'td_retry_book.pdf',
        relativePath: 'Grade 11/Natural Science/Technical Drawing/td_retry_book.pdf',
        sizeBytes: 1536000,
        hint: const CurriculumPathHint(
          gradeNumber: 11,
          streamSlug: 'natural_science',
          subjectKeyword: 'Technical Drawing',
          suggestedTitle: 'Td Retry Book',
        ),
      ),
    ];
    final singleItems = [
      PickedCurriculumFile(
        file: File('duplicate_chem.pdf'),
        name: 'duplicate_chem.pdf',
        relativePath: 'Grade 9/Chemistry/duplicate_chem.pdf',
        sizeBytes: 512000,
        hint: CurriculumPickerService.inferMetadataFromPath('Grade 9/Chemistry/duplicate_chem.pdf'),
      ),
    ];

    final fakePicker = _FakeCurriculumPickerService(
      folderFiles: folderItems,
      multiFiles: singleItems,
    );

    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(),
      repo: repo,
      user: _adminUser(),
      pickerService: fakePicker,
    ));
    await tester.pumpAndSettle();

    final verticalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('admin_pick_folder_button')),
      200,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('admin_pick_folder_button')));
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('admin_pick_pdfs_button')));
    await tester.pumpAndSettle();

    expect(find.text('Import Queue (3)'), findsOneWidget);
    // Grade 9 has NO stream, Grade 11 has Natural Science stream
    await tester.scrollUntilVisible(
      find.textContaining('Grade 9 > Physics'),
      150,
      scrollable: verticalScrollable,
    );
    expect(find.textContaining('Grade 9 > Physics'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Grade 11 > Natural Science > Technical Drawing'),
      150,
      scrollable: verticalScrollable,
    );
    expect(find.textContaining('Grade 11 > Natural Science > Technical Drawing'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Grade 9 > Chemistry'),
      150,
      scrollable: verticalScrollable,
    );
    expect(find.textContaining('Grade 9 > Chemistry'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('admin_start_import_button')),
      200,
      scrollable: verticalScrollable,
    );
    await tester.drag(verticalScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin_start_import_button')));
    await tester.pumpAndSettle();

    expect(find.text('Status: 1 Uploaded • 1 Duplicates • 1 Errors'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Imported'),
      -200,
      scrollable: verticalScrollable,
    );
    expect(find.text('Imported'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Error'),
      150,
      scrollable: verticalScrollable,
    );
    expect(find.text('Error'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Duplicate'),
      150,
      scrollable: verticalScrollable,
    );
    expect(find.text('Duplicate'), findsOneWidget);

    // Verify first successful upload recorded Grade 9 Physics with streamId = null
    expect(repo.uploadedRequests.length, 1);
    expect(repo.uploadedRequests.first['gradeId'], 20);
    expect(repo.uploadedRequests.first['streamId'], isNull);
    expect(repo.uploadedRequests.first['subjectId'], 30);

    // Retry failed upload and verify it resolves Grade 11 > Natural Science (streamId = 10)
    await tester.scrollUntilVisible(
      find.text('Retry Failed'),
      200,
      scrollable: verticalScrollable,
    );
    await tester.drag(verticalScrollable, const Offset(0, -120));
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry Failed'));
    await tester.pumpAndSettle();

    expect(find.text('Status: 2 Uploaded • 1 Duplicates • 0 Errors'), findsOneWidget);
    expect(repo.uploadedRequests.length, 2);
    expect(repo.uploadedRequests[1]['gradeId'], 22);
    expect(repo.uploadedRequests[1]['streamId'], 10);
    expect(repo.uploadedRequests[1]['subjectId'], 40);
  });

  testWidgets('Education App Store renders all 7 category folders, filters, Play Store & Open lifecycle refresh', (tester) async {
    final repo = _FakeLibraryRepository();
    String? openedPlayPkg;
    String? openedPlayUrl;
    String? launchedPkg;
    AppLauncherService.mockOnOpenPlayStore = (pkg, url) {
      openedPlayPkg = pkg;
      openedPlayUrl = url;
    };
    AppLauncherService.mockOnLaunchApp = (pkg) {
      launchedPkg = pkg;
    };

    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    // All 7 required App Store category folders appear cleanly
    for (final slug in [
      'ethiopian_textbooks',
      'university_learning',
      'books_pdf_readers',
      'math_science_tools',
      'language_learning',
      'video_online_learning',
      'study_exam_prep',
    ]) {
      expect(find.byKey(Key('edu_cat_folder_$slug')), findsOneWidget);
    }

    // Open Ethiopian Grade 9-12 Textbooks category
    await tester.tap(find.byKey(const Key('edu_cat_folder_ethiopian_textbooks')));
    await tester.pumpAndSettle();

    expect(find.text('Ethio Books: Grade 9-12'), findsOneWidget);
    expect(find.text('Get from Google Play'), findsOneWidget);

    // Grade 9 selection hides streams; Grade 11 shows Natural/Social Science streams
    await tester.tap(find.byKey(const Key('edu_cat_grade_9')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('edu_cat_stream_natural_science')), findsNothing);
    expect(find.byKey(const Key('edu_cat_stream_social_science')), findsNothing);

    await tester.tap(find.byKey(const Key('edu_cat_grade_11')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('edu_cat_stream_natural_science')), findsOneWidget);
    expect(find.byKey(const Key('edu_cat_stream_social_science')), findsOneWidget);

    final catScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('edu_app_action_1')),
      200,
      scrollable: catScroll,
    );
    await tester.pumpAndSettle();

    // Tapping Get from Google Play opens the verified Play Store URL
    await tester.tap(find.byKey(const Key('edu_app_action_1')));
    await tester.pumpAndSettle();
    expect(openedPlayPkg, 'com.ethio.edu');
    expect(openedPlayUrl, 'https://play.google.com/store/apps/details?id=com.ethio.edu');

    // Simulate returning from Google Play after installing the app -> resumes and updates to Open
    AppLauncherService.setMockInstalledPackages({'com.ethio.edu'});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('edu_app_card_1')),
        matching: find.text('Installed'),
      ),
      findsOneWidget,
    );

    // Tapping Open launches external app and records Recently Opened
    await tester.tap(find.byKey(const Key('edu_app_action_1')));
    await tester.pumpAndSettle();
    expect(launchedPkg, 'com.ethio.edu');

    // Tapping Favorite heart toggles favorite state
    await tester.scrollUntilVisible(
      find.byKey(const Key('edu_app_fav_1')),
      -120,
      scrollable: catScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edu_app_fav_1')));
    await tester.pumpAndSettle();

    // Return to Library Home and check Recently Opened Apps & Favorites filter
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Recently Opened Apps'), findsOneWidget);

    await tester.tap(find.byKey(const Key('edu_filter_favorites')));
    await tester.pumpAndSettle();
    expect(find.text('Ethio Books: Grade 9-12'), findsOneWidget);
  });

  testWidgets('EduAppDetailScreen shows Play Store URL, disclosure, and Admin App Store RBAC enforces admin only', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: EduAppDetailScreen(initialApp: repo._eduApps.first),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Ethio Books: Grade 9-12'), findsOneWidget);
    final detailScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(
      find.text('https://play.google.com/store/apps/details?id=com.ethio.edu'),
      200,
      scrollable: detailScroll,
    );
    expect(find.text('https://play.google.com/store/apps/details?id=com.ethio.edu'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('does not access'),
      150,
      scrollable: detailScroll,
    );
    expect(find.textContaining('does not access'), findsOneWidget);

    // Admin sees Add Educational App button on tab 4; Teacher sees admin-only block
    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(initialTabIndex: 4),
      repo: repo,
      user: _adminUser(),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin_add_edu_app_button')), findsOneWidget);

    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(initialTabIndex: 4),
      repo: repo,
      user: _teacherUser(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Only Administrators can edit the Education App Store catalog.'), findsOneWidget);
  });

  testWidgets('Online Resources displays Ethiopian sources, International OER sources, and 11 disciplines', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final homeScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('library_online_resources_card')),
      220,
      scrollable: homeScroll,
    );
    await tester.tap(find.byKey(const Key('library_online_resources_card')));
    await tester.pumpAndSettle();

    final onlineList = find.byKey(const Key('library_online_resources_view'));
    expect(onlineList, findsOneWidget);

    expect(find.text('Computer Science (3)'), findsOneWidget);
    expect(find.text('Mathematics (2)'), findsOneWidget);
    expect(find.textContaining('Physics'), findsAtLeastNWidgets(1));

    final onlineScrollable = find.descendant(
      of: onlineList,
      matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
    ).first;
    await tester.scrollUntilVisible(
      find.text('Ministry Textbook Collection (St. John LTS)'),
      220,
      scrollable: onlineScrollable,
    );
    expect(find.text('Ministry Textbook Collection (St. John LTS)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ethiopian National Academic Digital Library (NADL)'),
      220,
      scrollable: onlineScrollable,
    );
    expect(find.text('Ethiopian National Academic Digital Library (NADL)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('OpenStax'),
      220,
      scrollable: onlineScrollable,
    );
    expect(find.text('OpenStax'), findsOneWidget);
    expect(find.text('Project Gutenberg'), findsOneWidget);
  });

  testWidgets('Unified search returns matching courses & resources and Grid/List toggle switches view', (tester) async {
    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('library_search_field')), 'COSC1011');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('COSC1011 Algorithms & Flowcharts Lecture Slides'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Introduction to Computer Science'), findsAtLeastNWidgets(1));

    await tester.tap(find.byKey(const Key('library_back_button')));
    await tester.pumpAndSettle();

    final homeScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('library_level_card_high_school')),
      180,
      scrollable: homeScroll,
    );
    await tester.tap(find.byKey(const Key('library_level_card_high_school')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grade 9'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library_resources_list')), findsOneWidget);
    expect(find.byKey(const Key('library_resources_grid')), findsNothing);

    await tester.tap(find.byKey(const Key('library_grid_list_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('library_resources_grid')), findsOneWidget);
    expect(find.byKey(const Key('library_resources_list')), findsNothing);
  });

  testWidgets('Downloaded Books, in-doc search, scanned no-OCR honesty & AI Tutor handoff work properly', (tester) async {
    final repo = _FakeLibraryRepository();
    final extractedDoc = await repo.getResourceDetail(1002);
    repo.offlineDownloaded.add(extractedDoc);

    await tester.pumpWidget(_wrapWithProviders(
      child: const LibraryScreen(),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    final homeScroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('library_downloaded_books_card')),
      220,
      scrollable: homeScroll,
    );
    await tester.tap(find.byKey(const Key('library_downloaded_books_card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('library_downloaded_books_view')), findsOneWidget);
    expect(find.text('Physics Motion Revision Guide'), findsAtLeastNWidgets(1));

    // Extracted PDF search + AI Tutor handoff
    await tester.pumpWidget(_wrapWithProviders(
      child: PdfReaderScreen(resource: extractedDoc),
      repo: repo,
      user: _studentUser(),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pdf_reader_search_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pdf_search_input')), 'Newton');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('Page 2'), findsOneWidget);
    await tester.tap(find.text('Page 2'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pdf_reader_ask_ai_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_in_ai_tutor_btn')));
    await tester.pumpAndSettle();

    expect(find.byType(AiTutorScreen), findsOneWidget);
    expect(find.textContaining('Physics Motion Revision Guide'), findsAtLeastNWidgets(1));

    // Scanned PDF without OCR shows honest warning instead of fake extracted text
    const scannedDoc = LibraryResourceModel(
      id: 99,
      title: 'Scanned Archive PDF',
      author: 'Archive',
      categoryId: 1,
      pagesCount: 3,
      hasFile: false,
      isAuthorized: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('scope_scanned_pdf'),
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repo),
          appLauncherServiceProvider.overrideWithValue(AppLauncherService()),
          authStateProvider.overrideWith((ref) => _StubAuthNotifier(_studentUser())),
        ],
        child: const MaterialApp(
          home: PdfReaderScreen(key: Key('scanned_pdf_reader'), resource: scannedDoc),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('scanned_no_ocr_banner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pdf_reader_ask_ai_btn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('without OCR'), findsAtLeastNWidgets(1));
  });

  testWidgets('Admin Resource Manager validates SSRF-safe URL import and Source Collections CRUD', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeLibraryRepository();
    await tester.pumpWidget(_wrapWithProviders(
      child: const AdminLibraryManagerScreen(initialTabIndex: 1),
      repo: repo,
      user: _adminUser(),
    ));
    await tester.pumpAndSettle();

    Future<void> focusAndTap(Finder finder) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(finder);
    }

    Future<void> focusAndType(Finder finder, String text) async {
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.enterText(finder, text);
    }

    await focusAndTap(find.byKey(const Key('admin_import_url_switch')));
    await tester.pumpAndSettle();

    await focusAndType(find.byKey(const Key('admin_online_title_field')), 'Private Localhost PDF');
    await focusAndType(find.byKey(const Key('admin_online_url_field')), 'http://127.0.0.1/internal.pdf');

    await focusAndTap(find.byKey(const Key('admin_save_online_resource_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('SSRF protection'), findsOneWidget);

    await focusAndType(find.byKey(const Key('admin_online_url_field')), 'https://openstax.org/calculus_vol1.pdf');
    await focusAndTap(find.byKey(const Key('admin_save_online_resource_btn')));
    await tester.pumpAndSettle();

    expect(repo.uploadedRequests.any((r) => r['url'] == 'https://openstax.org/calculus_vol1.pdf'), isTrue);

    await focusAndTap(find.byKey(const Key('admin_manage_sources_tile')));
    await tester.pumpAndSettle();

    await focusAndType(find.byKey(const Key('admin_source_name_field')), 'Addis Open Textbook Mirror');
    await focusAndType(find.byKey(const Key('admin_source_url_field')), 'https://example.org/oer');
    await focusAndTap(find.byKey(const Key('admin_create_source_btn')));
    await tester.pumpAndSettle();

    final updatedSources = await repo.adminListSources();
    expect(updatedSources.any((s) => s.name == 'Addis Open Textbook Mirror'), isTrue);
  });

  testWidgets('Library Home displays Video Lessons card and opens VideosScreen', (tester) async {
    final repo = _FakeLibraryRepository();
    final vidRepo = _StubVideoRepoForLibrary();
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('lib_to_videos_scope'),
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repo),
          videoRepositoryProvider.overrideWithValue(vidRepo),
          appLauncherServiceProvider.overrideWithValue(AppLauncherService()),
          authStateProvider.overrideWith((ref) => _StubAuthNotifier(_studentUser())),
        ],
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final homeScroll = find.descendant(
      of: find.byKey(const Key('library_home_list_view')),
      matching: find.byType(Scrollable),
    ).first;
    final videoCard = find.byKey(const Key('library_video_lessons_card'));
    await tester.scrollUntilVisible(videoCard, 200, scrollable: homeScroll);
    await tester.pumpAndSettle();
    expect(videoCard, findsOneWidget);

    await tester.tap(videoCard);
    await tester.pumpAndSettle();
    expect(find.byType(VideosScreen), findsOneWidget);
  });
}

class _StubVideoRepoForLibrary extends VideoRepository {
  _StubVideoRepoForLibrary() : super(ApiClient(_InMemStorage()).dio);

  @override
  Future<VideoBrowseTree> getVideoBrowseTree({
    String gradeLevel = 'Grade 9',
    int? streamId,
    int? subjectId,
  }) async =>
      VideoBrowseTree(
        gradeLevel: gradeLevel,
        totalSubjects: 0,
        totalVideos: 0,
        subjects: const [],
      );

  @override
  Future<List<VideoModel>> getVideos({
    String? gradeLevel,
    int? gradeId,
    int? streamId,
    int? subjectId,
    String? subject,
    String? unit,
    String? category,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    String? departmentName,
    int? academicYearId,
    int? semesterId,
    int? libraryCourseId,
    int? sourceId,
    String? language,
    bool? isVerified = true,
    bool? published,
    bool includeUnavailable = false,
    bool favoritesOnly = false,
    String? search,
    int skip = 0,
    int limit = 100,
  }) async =>
      const [];

  @override
  Future<List<VideoSourceModel>> getSources({String? sourceType}) async => const [];

  @override
  Future<List<VideoDepartmentTrackModel>> getDepartmentTracks() async => const [];

  @override
  Future<List<VideoModel>> getContinueWatching({int limit = 12}) async => const [];

  @override
  Future<List<VideoModel>> getRecentlyWatched({int limit = 12}) async => const [];

  @override
  Future<List<VideoModel>> getFavoriteVideos({int limit = 40}) async => const [];
}
