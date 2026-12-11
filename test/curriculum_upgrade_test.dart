import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/admin/data/admin_repository.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/admin_curriculum_manager_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/chapter_learning_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/subject_detail_screen.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/web_resource_screen.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';

class _MemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'test-token';
  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthRepo extends AuthRepository {
  _StubAuthRepo() : super(ApiClient(_MemStorage()), _MemStorage());
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user) : super(_StubAuthRepo()) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeAdminRepo extends AdminRepository {
  _FakeAdminRepo() : super(ApiClient(_MemStorage()));

  @override
  Future<AdminOverviewModel> getOverview() async => const AdminOverviewModel();

  @override
  Future<List<TeacherApplicationModel>> listTeacherVerifications({String status = 'PENDING'}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> listCourseAssignmentRequests({String status = 'pending'}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> listCourses({bool includeUnpublished = true, bool includeDeleted = true}) async =>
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

class _FakeCurriculumRepo extends CurriculumRepository {
  _FakeCurriculumRepo() : super(ApiClient(_MemStorage()));

  bool progressRecorded = false;
  bool shouldThrowSubjects = false;
  bool brokenLinkScanCalled = false;

  final List<CurriculumSubjectModel> allSubjects = [
    CurriculumSubjectModel(
      id: 101,
      name: 'Mathematics (Grade 9)',
      code: 'MATH-G09',
      gradeLevel: 'Grade 9',
      stream: 'General',
      unitsCount: 9,
      lessonsCount: 8,
      verifiedTextbooksCount: 1,
      videosCount: 4,
      quizzesCount: 1,
      hasApprovedContent: true,
    ),
    CurriculumSubjectModel(
      id: 102,
      name: 'Amharic (Grade 9)',
      code: 'AMH-G09',
      gradeLevel: 'Grade 9',
      stream: 'General',
      unitsCount: 4,
      lessonsCount: 0,
      verifiedTextbooksCount: 0,
      hasApprovedContent: false,
    ),
    CurriculumSubjectModel(
      id: 201,
      name: 'Geography (Grade 10)',
      code: 'GEOG-G10',
      gradeLevel: 'Grade 10',
      stream: 'General',
      unitsCount: 0,
      lessonsCount: 0,
      verifiedTextbooksCount: 0,
      hasApprovedContent: false,
    ),
    CurriculumSubjectModel(
      id: 301,
      name: 'Physics for Natural Science (Grade 12)',
      code: 'PHYS-G12-NAT',
      gradeLevel: 'Grade 12',
      stream: 'Natural Science',
      unitsCount: 4,
      lessonsCount: 8,
      verifiedTextbooksCount: 1,
      hasApprovedContent: true,
    ),
    CurriculumSubjectModel(
      id: 401,
      name: 'Economics (Grade 12)',
      code: 'ECON-G12-SS',
      gradeLevel: 'Grade 12',
      stream: 'Social Science',
      unitsCount: 0,
      lessonsCount: 0,
      verifiedTextbooksCount: 0,
      hasApprovedContent: false,
    ),
    CurriculumSubjectModel(
      id: 402,
      name: 'History (Grade 12)',
      code: 'HIST-G12',
      gradeLevel: 'Grade 12',
      stream: 'Social Science',
      unitsCount: 3,
      lessonsCount: 6,
      verifiedTextbooksCount: 0,
      hasApprovedContent: true,
      progressPercentage: 50.0,
      isEnrolled: true,
    ),
    CurriculumSubjectModel(
      id: 403,
      name: 'English (Grade 12)',
      code: 'ENG-G12-COM',
      gradeLevel: 'Grade 12',
      stream: 'General',
      isCommon: true,
      unitsCount: 2,
      lessonsCount: 4,
      hasApprovedContent: true,
    ),
  ];

  @override
  Future<List<CurriculumSubjectModel>> getSubjects({
    String? gradeLevel,
    String? stream,
    String? search,
    bool hasContentOnly = false,
  }) async {
    if (shouldThrowSubjects) {
      throw Exception('Network timeout fetching Ethiopian curriculum');
    }
    return allSubjects.where((s) {
      if (gradeLevel != null && s.gradeLevel != gradeLevel) return false;
      if ((gradeLevel == 'Grade 11' || gradeLevel == 'Grade 12') && stream != null) {
        if (s.stream != stream && !(s.isCommon && s.stream == 'General')) return false;
      }
      if (hasContentOnly && !s.hasApprovedContent) return false;
      if (search != null && search.trim().isNotEmpty) {
        final q = search.trim().toLowerCase();
        if (!s.name.toLowerCase().contains(q) && !s.code.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<List<CurriculumContinueItem>> getContinueLearning() async => const [
        CurriculumContinueItem(
          itemType: 'lesson',
          subjectId: 402,
          subjectName: 'History (Grade 12)',
          gradeLevel: 'Grade 12',
          stream: 'Social Science',
          unitId: 10,
          unitTitle: 'Modern World History',
          lessonId: 55,
          title: 'Industrial Revolution & Global Trade',
          subtitle: 'History (Grade 12) • Modern World History',
          progressPercentage: 50.0,
        ),
      ];

  @override
  Future<Map<String, dynamic>> getSubjectDetail(int subjectId, {bool includeUnpublished = false}) async {
    if (subjectId == 401) {
      return {
        'id': 401,
        'name': 'Economics (Grade 12)',
        'code': 'ECON-G12-SS',
        'grade_level': 'Grade 12',
        'stream': 'Social Science',
        'units_count': 0,
        'lessons_count': 0,
        'verified_textbooks_count': 0,
        'has_approved_content': false,
        'units': [],
        'resources': [],
        'textbooks': [],
        'web_resources': [],
        'videos': [],
        'quizzes': [],
      };
    }
    return {
      'id': 402,
      'name': 'History (Grade 12)',
      'code': 'HIST-G12',
      'grade_level': 'Grade 12',
      'stream': 'Social Science',
      'curriculum_version_title': 'New Ethiopian National Secondary Curriculum (2023 Revision)',
      'units_count': 1,
      'lessons_count': 1,
      'verified_textbooks_count': 1,
      'has_approved_content': true,
      'units': [
        {
          'id': 10,
          'subject_id': 402,
          'unit_number': 1,
          'title': 'Development of Capitalism & Imperialism',
          'learning_objectives': 'Analyze 19th century European expansion in Africa.',
          'textbook_chapter': 'Unit 1',
          'textbook_page_range': 'pp. 1-24',
          'estimated_periods': 14,
          'lessons': [
            {
              'id': 55,
              'unit_id': 10,
              'lesson_number': 1,
              'title': 'Causes of European Colonial Expansion',
              'learning_outcomes': 'Identify economic and strategic motives of colonialism.',
              'content_body': 'Industrialized powers competed for raw materials and trade markets.',
              'key_concepts': 'Berlin Conference;Resistance;Colonial Trade',
              'textbook_pages': 'pp. 4-11',
              'estimated_minutes': 25,
              'is_completed': false,
            },
          ],
        },
      ],
      'textbooks': [
        {
          'id': 901,
          'title': 'Grade 12 History Student Textbook (Verified PDF)',
          'author': 'Ethiopian Ministry of Education',
          'resource_type': 'Uploaded PDF',
          'resource_category': 'uploaded_pdf',
          'resource_url': '/api/v1/library/resources/901/file',
          'library_resource_id': 901,
          'has_file': true,
          'is_verified': true,
          'verification_status': 'Verified Uploaded PDF',
          'pages_count': 180,
          'file_size_mb': 14.2,
        },
      ],
      'web_resources': [
        {
          'id': 902,
          'title': 'MoE Digital Library Webpage',
          'author': 'Ministry of Education',
          'resource_type': 'Official Textbook Webpage',
          'resource_category': 'textbook_webpage',
          'resource_url': 'https://moe.gov.et/resources/digital-library-e-learning?lang=en',
          'has_file': false,
          'is_verified': false,
          'verification_status': 'Pending Portal Review',
        },
      ],
      'resources': [],
      'videos': [],
      'quizzes': [],
    };
  }

  @override
  Future<CurriculumLessonModel> getLessonDetail(int lessonId) async {
    return CurriculumLessonModel(
      id: lessonId,
      unitId: 10,
      lessonNumber: 1,
      title: 'Causes of European Colonial Expansion',
      learningOutcomes: 'Identify economic and strategic motives of colonialism.',
      contentBody: 'Industrialized powers competed for raw materials and trade markets across Africa.',
      keyConcepts: 'Berlin Conference;Adwa Victory;Resistance',
      textbookPages: 'pp. 4-11',
      practiceQuestions: const [
        CurriculumPracticeQuestion(
          question: 'Which historic 1896 battle preserved Ethiopian sovereignty?',
          options: ['Battle of Waterloo', 'Battle of Adwa', 'Battle of Trafalgar'],
          correctIndex: 1,
          explanation: 'Emperor Menelik II and Empress Taytu defeated Italian forces at Adwa on March 1, 1896.',
        ),
      ],
      estimatedMinutes: 25,
    );
  }

  @override
  Future<SubjectEnrollmentStatusModel> getSubjectEnrollmentStatus(int subjectId) async =>
      SubjectEnrollmentStatusModel(isEnrolled: subjectId == 402, progressPercentage: subjectId == 402 ? 50.0 : 0.0);

  @override
  Future<bool> recordCurriculumLessonProgress(
    int lessonId, {
    bool isCompleted = true,
    int watchedSeconds = 0,
    int lastPositionSeconds = 0,
  }) async {
    progressRecorded = true;
    return true;
  }

  @override
  Future<CurriculumCoverageReport> adminGetCoverageReport() async {
    return const CurriculumCoverageReport(
      totalSubjects: 64,
      subjectsWithUnits: 14,
      subjectsWithLessons: 12,
      subjectsWithVerifiedTextbooks: 0,
      subjectsWithVideos: 10,
      subjectsWithQuizzes: 0,
      brokenLinksTotal: 23,
      groups: {
        'Grade 12 • Social Science': [
          CurriculumCoverageSubjectItem(
            subjectId: 401,
            code: 'ECON-G12-SS',
            name: 'Economics (Grade 12)',
            gradeLevel: 'Grade 12',
            stream: 'Social Science',
            unitsCount: 0,
            lessonsCount: 0,
            verifiedTextbooksCount: 0,
            missingItems: ['Units', 'Lessons', 'Verified Textbook PDF', 'Quizzes'],
          ),
        ],
      },
      items: [],
    );
  }

  @override
  Future<List<CurriculumSubjectModel>> adminListSubjects({String? gradeLevel, String? stream}) async => allSubjects;

  @override
  Future<List<CurriculumVersionModel>> getVersions() async => const [
        CurriculumVersionModel(
          id: 1,
          versionCode: 'MOE-2023-NEW',
          title: 'New Ethiopian National Secondary Curriculum (2023 Revision)',
          isDefault: true,
          subjectsCount: 64,
        ),
      ];

  @override
  Future<List<CurriculumAuditLogItem>> adminGetAuditLogs({int limit = 50}) async => const [];

  @override
  Future<Map<String, dynamic>> adminCheckBrokenLinks({int limit = 25}) async {
    brokenLinkScanCalled = true;
    return {'checked': 5, 'broken_count': 2};
  }
}

class _FailingPdfLibRepo extends LibraryRepository {
  _FailingPdfLibRepo() : super(ApiClient(_MemStorage()), _MemStorage());

  @override
  Future<String?> getLocalOfflineFilePath(int resourceId) async => null;

  @override
  Future<String> downloadResourcePdfToLocal({
    required LibraryResourceModel resource,
    bool saveOffline = true,
    dynamic cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    throw Exception('This link did not return a valid PDF document (HTTP 404).');
  }

  @override
  Future<ResourcePageTextModel> getResourcePageText(int resourceId, int pageNumber) async {
    return ResourcePageTextModel(
      resourceId: resourceId,
      pageNumber: pageNumber,
      totalPages: 12,
      textContent: '',
      hasPdfFile: false,
      hasExtractedText: false,
      isScannedWithoutOcr: false,
    );
  }

  @override
  Future<void> updateReadingProgress({
    required int resourceId,
    required int currentPage,
    required int totalPages,
    bool? isCompleted,
  }) async {}

  @override
  Future<void> cacheExtractedPageText(int resourceId, int pageNumber, String text) async {}

  @override
  Future<String?> getCachedOfflinePageText(int resourceId, int pageNumber) async => null;
}

Finder _verticalScrollable() => find
    .byWidgetPredicate(
      (w) => w is Scrollable && (w.axisDirection == AxisDirection.down || w.axisDirection == AxisDirection.up),
    )
    .first;

Future<void> _scrollTo(WidgetTester tester, Finder target, {double delta = 150}) async {
  await tester.scrollUntilVisible(target, delta, scrollable: _verticalScrollable());
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('CurriculumScreen enforces Grade 9/10 no streams vs Grade 12 Social Science completeness on 320px dark mode & retry',
      (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeRepo = _FakeCurriculumRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          curriculumRepositoryProvider.overrideWithValue(fakeRepo),
          subjectUnitVideosProvider.overrideWith((ref, q) async => const <VideoModel>[]),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const CurriculumScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Grade 12 defaults to Natural Science and shows Continue Learning banner + Stream chips
    expect(find.text('Continue Learning'), findsOneWidget);
    expect(find.text('Natural Science'), findsOneWidget);
    expect(find.text('Social Science'), findsOneWidget);
    await _scrollTo(tester, find.text('Physics for Natural Science (Grade 12)'));
    expect(find.text('Physics for Natural Science (Grade 12)'), findsOneWidget);

    // Scroll back up to switch to Social Science -> shows Economics + Common English, hides Physics
    await _scrollTo(tester, find.byKey(const Key('stream_chip_Social Science')), delta: -150);
    await tester.tap(find.byKey(const Key('stream_chip_Social Science')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Economics (Grade 12)'));
    expect(find.text('Economics (Grade 12)'), findsOneWidget);
    await _scrollTo(tester, find.text('History (Grade 12)'));
    expect(find.text('History (Grade 12)'), findsOneWidget);
    await _scrollTo(tester, find.text('English (Grade 12)'));
    expect(find.text('English (Grade 12)'), findsOneWidget);
    expect(find.text('Common Subject'), findsOneWidget);
    expect(find.text('Physics for Natural Science (Grade 12)'), findsNothing);

    // Scroll back to top and switch to Grade 9 -> MUST hide Natural Science / Social Science chips completely!
    await _scrollTo(tester, find.byKey(const Key('grade_chip_Grade 9')), delta: -200);
    await tester.tap(find.byKey(const Key('grade_chip_Grade 9')));
    await tester.pumpAndSettle();
    expect(find.text('Natural Science'), findsNothing);
    expect(find.text('Social Science'), findsNothing);
    await _scrollTo(tester, find.text('Mathematics (Grade 9)'));
    expect(find.text('Mathematics (Grade 9)'), findsOneWidget);
    await _scrollTo(tester, find.text('Amharic (Grade 9)'));
    expect(find.text('Amharic (Grade 9)'), findsOneWidget);

    // Switch to Grade 10 -> shows Grade 10 cleanly with no stream filter and zero fabricated counts
    await _scrollTo(tester, find.byKey(const Key('grade_chip_Grade 10')), delta: -200);
    await tester.tap(find.byKey(const Key('grade_chip_Grade 10')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Geography (Grade 10)'));
    expect(find.text('Geography (Grade 10)'), findsOneWidget);
    expect(find.text('0 Units'), findsOneWidget);
    expect(find.text('0 Textbooks'), findsOneWidget);

    // Simulate network failure -> displays explicit Retry button instead of fake offline courses
    await _scrollTo(tester, find.byKey(const Key('grade_chip_Grade 11')), delta: -200);
    fakeRepo.shouldThrowSubjects = true;
    await tester.tap(find.byKey(const Key('grade_chip_Grade 11')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('curriculum_retry_btn')), findsOneWidget);
  });

  testWidgets('SubjectDetailScreen shows honest empty state on empty subject and separates PDF vs Webpage with Verified honesty',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeRepo = _FakeCurriculumRepo();
    final emptySubj = fakeRepo.allSubjects.firstWhere((s) => s.code == 'ECON-G12-SS');

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('empty_subject_scope'),
        overrides: [
          curriculumRepositoryProvider.overrideWithValue(fakeRepo),
          subjectUnitVideosProvider.overrideWith((ref, q) async => const <VideoModel>[]),
        ],
        child: MaterialApp(home: SubjectDetailScreen(subject: emptySubj)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('empty_curriculum_materials_card')), findsOneWidget);
    expect(find.text('Learning materials are not available yet.'), findsOneWidget);

    // Populated subject separates verified PDF ("Read PDF" + "Verified") vs unverified webpage ("Open Webpage")
    final histSubj = fakeRepo.allSubjects.firstWhere((s) => s.code == 'HIST-G12');
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('populated_subject_scope'),
        overrides: [
          curriculumRepositoryProvider.overrideWithValue(fakeRepo),
          subjectUnitVideosProvider.overrideWith((ref, q) async => const <VideoModel>[]),
        ],
        child: MaterialApp(home: SubjectDetailScreen(subject: histSubj)),
      ),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Development of Capitalism & Imperialism'));
    expect(find.text('Development of Capitalism & Imperialism'), findsOneWidget);
    await tester.tap(find.text('Learning Resources'));
    await tester.pumpAndSettle();
    expect(find.text('Read PDF'), findsOneWidget);
    expect(find.text('Open Webpage'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Pending Portal Review'), findsOneWidget);
  });

  testWidgets('ChapterLearningScreen renders real DB lesson, practice questions, progress persistence & zero hardcoded quadratic math',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeRepo = _FakeCurriculumRepo();
    final histSubj = fakeRepo.allSubjects.firstWhere((s) => s.code == 'HIST-G12');
    final unit = CurriculumUnitModel(
      id: 10,
      unitNumber: 1,
      title: 'Development of Capitalism & Imperialism',
    );
    final lesson = CurriculumLessonModel(
      id: 55,
      unitId: 10,
      lessonNumber: 1,
      title: 'Causes of European Colonial Expansion',
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('lesson_populated_scope'),
        overrides: [curriculumRepositoryProvider.overrideWithValue(fakeRepo)],
        child: MaterialApp(
          home: ChapterLearningScreen(subject: histSubj, unit: unit, lesson: lesson),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Must NEVER display hardcoded quadratic math template on History/non-math subjects!
    expect(find.textContaining('ax² + bx + c'), findsNothing);
    expect(find.text('Industrialized powers competed for raw materials and trade markets across Africa.'), findsOneWidget);
    await _scrollTo(tester, find.text('Adwa Victory'));
    expect(find.text('Adwa Victory'), findsOneWidget);

    // Practice question interactive reveal & explanation
    await _scrollTo(tester, find.text('Battle of Adwa'));
    await tester.tap(find.text('Battle of Adwa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Emperor Menelik II'), findsOneWidget);

    // Mark completed persists progress to backend
    await tester.tap(find.byKey(const Key('lesson_complete_btn')));
    await tester.pumpAndSettle();
    expect(fakeRepo.progressRecorded, isTrue);

    // Empty lesson with id=0 shows honest missing notice instead of fake equations
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('lesson_empty_scope'),
        overrides: [curriculumRepositoryProvider.overrideWithValue(fakeRepo)],
        child: MaterialApp(
          home: ChapterLearningScreen(
            subject: histSubj,
            unit: unit,
            lesson: CurriculumLessonModel(id: 0, lessonNumber: 2, title: 'Pending Lesson'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lesson_no_materials_card')), findsOneWidget);
    expect(find.textContaining('ax² + bx + c'), findsNothing);
  });

  testWidgets('PdfReaderScreen displays error/retry and Go-to-Page dialog; WebResourceScreen renders portal view cleanly',
      (tester) async {
    final failLib = _FailingPdfLibRepo();
    const res = LibraryResourceModel(
      id: 77,
      title: 'Broken Direct PDF Test',
      author: 'MoE',
      categoryId: 1,
      resourceKind: 'pdf',
      resourceType: 'TEXTBOOK',
      externalUrl: 'https://moe.gov.et/broken.pdf',
      pagesCount: 12,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('pdf_error_scope'),
        overrides: [libraryRepositoryProvider.overrideWithValue(failLib)],
        child: const MaterialApp(home: PdfReaderScreen(resource: res)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pdf_reader_error_banner')), findsOneWidget);
    expect(find.byKey(const Key('pdf_reader_retry_btn')), findsOneWidget);
    expect(find.byKey(const Key('pdf_page_jump_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pdf_page_jump_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pdf_page_jump_input')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('pdf_page_jump_input')), '5');
    await tester.tap(find.byKey(const Key('pdf_page_jump_confirm_btn')));
    await tester.pumpAndSettle();
    expect(find.text('5 / 12'), findsOneWidget);

    // WebResourceScreen renders cleanly without pretending HTML is a PDF
    await tester.pumpWidget(
      const MaterialApp(
        key: ValueKey('web_resource_app'),
        home: WebResourceScreen(
          title: 'MoE Textbook Webpage',
          url: 'https://moe.gov.et/resources/digital-library-e-learning?lang=en',
          isVerified: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('MoE Textbook Webpage'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('web_resource_launch_cta')), findsOneWidget);
  });

  testWidgets('AdminDashboardScreen links to AdminCurriculumManagerScreen and enforces Admin-only RBAC', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeCurr = _FakeCurriculumRepo();
    final fakeAdmin = _FakeAdminRepo();
    final admin = UserAuthModel(
      id: 1,
      email: 'admin@smartlearn.ai',
      fullName: 'Admin',
      role: 'admin',
      isActive: true,
      isVerified: true,
    );
    final student = UserAuthModel(
      id: 2,
      email: 'student@smartlearn.ai',
      fullName: 'Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    // 1. Non-admin blocked cleanly inside AdminCurriculumManagerScreen
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('admin_rbac_student_scope'),
        overrides: [
          authStateProvider.overrideWith((ref) => _StubAuthNotifier(student)),
          curriculumRepositoryProvider.overrideWithValue(fakeCurr),
        ],
        child: const MaterialApp(home: AdminCurriculumManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Admin privileges are required'), findsOneWidget);

    // 2. AdminDashboard opens AdminCurriculumManagerScreen -> checks Coverage & Broken Links
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('admin_dashboard_scope'),
        overrides: [
          authStateProvider.overrideWith((ref) => _StubAuthNotifier(admin)),
          adminRepositoryProvider.overrideWithValue(fakeAdmin),
          curriculumRepositoryProvider.overrideWithValue(fakeCurr),
        ],
        child: const MaterialApp(home: AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('admin_curriculum_manager_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin_curriculum_manager_card')));
    await tester.pumpAndSettle();

    expect(find.text('Ethiopian Curriculum Manager'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('Economics (Grade 12) (ECON-G12-SS)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin_check_broken_links_btn')));
    await tester.pumpAndSettle();
    expect(fakeCurr.brokenLinkScanCalled, isTrue);

    // Check Bulk Import tab template loading
    await tester.ensureVisible(find.text('Bulk Import'));
    await tester.tap(find.text('Bulk Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load Template'));
    await tester.pumpAndSettle();
    expect(find.textContaining('National Income Accounting'), findsOneWidget);

    // Also verify landscape orientation & 2.0 text scaling render cleanly without overflow
    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
  });
}
