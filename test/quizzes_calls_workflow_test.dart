import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/theme/appearance_settings.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/incoming_call_screen.dart';
import 'package:smartlearn_ai/features/calls/presentation/video_call_screen.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_ws_service.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_taking_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quizzes_hub_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/teacher_quiz_builder_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class _InMemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'fake-token';
}

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user)
      : super(AuthRepository(ApiClient(_InMemStorage()), _InMemStorage())) {
    state = AuthState.authenticated(user);
  }
  @override
  Future<void> checkAuthStatus() async {}
}

class _NoopWsService implements MessagingSocketService {
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _conn = StreamController<bool>.broadcast();
  @override
  Stream<Map<String, dynamic>> get events => _events.stream;
  @override
  Stream<bool> get connectionState => _conn.stream;
  @override
  bool get isConnected => false;
  @override
  Future<void> connect() async {}
  @override
  Future<void> disconnect() async {}
  @override
  void sendEvent(Map<String, dynamic> payload) {}
}

class _FakeQuizRepo extends QuizRepository {
  _FakeQuizRepo() : super(ApiClient(_InMemStorage()));

  String? lastSubmittedFeedback;
  int? lastGradedAttemptId;

  @override
  Future<List<QuizModel>> getQuizzes({int? courseId}) async => [
        QuizModel(
          id: 1,
          courseId: 11,
          courseTitle: 'Grade 12 Physics',
          teacherName: 'Dr. Abebe Bekele',
          title: 'Kinematics Mastery Quiz',
          timeLimitMinutes: 20,
          passPercentage: 70,
          maxAttempts: 2,
          effectiveMaxAttempts: 2,
          attemptsUsed: 0,
          canAttempt: true,
          questions: [
            QuizQuestionModel(
              id: 10,
              questionText: 'What is acceleration?',
              questionType: 'short_answer',
              marks: 5,
              options: const [],
            ),
          ],
        ),
        QuizModel(
          id: 2,
          courseId: 11,
          courseTitle: 'Grade 12 Physics',
          teacherName: 'Dr. Abebe Bekele',
          title: 'Optics Unit Quiz',
          timeLimitMinutes: 15,
          passPercentage: 70,
          maxAttempts: 1,
          effectiveMaxAttempts: 1,
          attemptsUsed: 1,
          lastAttemptId: 91,
          lastAttemptStatus: 'graded',
          lastAttemptPercentage: 90.0,
          canAttempt: false,
          questions: [
            QuizQuestionModel(
              id: 20,
              questionText: 'Law of reflection angle equals?',
              questionType: 'single_choice',
              marks: 5,
              options: [
                QuizOptionModel(id: 201, optionText: 'Angle of incidence'),
                QuizOptionModel(id: 202, optionText: '90 degrees'),
              ],
            ),
          ],
        ),
      ];

  @override
  Future<List<QuizResultModel>> getMyAttempts() async => [
        QuizResultModel(
          id: 91,
          quizId: 2,
          quizTitle: 'Optics Unit Quiz',
          courseTitle: 'Grade 12 Physics',
          studentId: 9,
          studentName: 'Hanna Student',
          status: 'graded',
          score: 9,
          maxScore: 10,
          percentage: 90.0,
          isPassed: true,
          teacherFeedback: 'Great optics work!',
        ),
      ];

  @override
  Future<List<TeacherQuizModel>> getTeacherQuizzes({int? courseId}) async => [
        TeacherQuizModel(
          id: 1,
          courseId: 11,
          courseTitle: 'Grade 12 Physics',
          title: 'Kinematics Mastery Quiz',
          status: 'published',
          isPublished: true,
          versionNumber: 2,
          timeLimitMinutes: 20,
          passPercentage: 70,
          maxAttempts: 2,
          submissionsCount: 1,
          pendingReviewsCount: 1,
          assignedTargetsSummary: const ['Grade 12 Physics'],
          questions: [
            TeacherQuizQuestionDraft(
              id: 10,
              questionText: 'What is acceleration?',
              questionType: 'short_answer',
              marks: 5,
            ),
          ],
        ),
      ];

  @override
  Future<List<QuizResultModel>> getTeacherGradingQueue({String statusFilter = 'all'}) async => [
        QuizResultModel(
          id: 92,
          quizId: 1,
          quizTitle: 'Kinematics Mastery Quiz',
          courseTitle: 'Grade 12 Physics',
          studentId: 9,
          studentName: 'Hanna Tadesse',
          status: 'needs_review',
          score: 0,
          maxScore: 5,
          percentage: 0,
          isPassed: false,
          answers: const [
            QuizAttemptAnswerDetail(
              id: 501,
              questionId: 10,
              questionText: 'What is acceleration?',
              questionType: 'short_answer',
              textAnswer: 'Rate of change of velocity',
              marksObtained: 0,
              maxMarks: 5,
              needsManualReview: true,
              correctAnswerText: 'dv/dt',
            ),
          ],
        ),
      ];

  @override
  Future<QuizResultModel> getAttemptDetail(int attemptId) async {
    return (await getTeacherGradingQueue()).first;
  }

  @override
  Future<QuizResultModel> gradeAttempt(
    int attemptId, {
    required List<Map<String, dynamic>> grades,
    String? overallFeedback,
  }) async {
    lastGradedAttemptId = attemptId;
    lastSubmittedFeedback = overallFeedback;
    return QuizResultModel(
      id: attemptId,
      quizId: 1,
      quizTitle: 'Kinematics Mastery Quiz',
      studentId: 9,
      studentName: 'Hanna Tadesse',
      status: 'graded',
      score: 5,
      maxScore: 5,
      percentage: 100,
      isPassed: true,
      teacherFeedback: overallFeedback,
    );
  }
}

class _FakeCallRepo extends CallRepository {
  bool declinedCalled = false;
  _FakeCallRepo() : super(ApiClient(_InMemStorage()));
  @override
  Future<void> declineCall(int callId) async {
    declinedCalled = true;
  }
}

class _FakeTeacherRepo extends TeacherRepository {
  _FakeTeacherRepo() : super(ApiClient(_InMemStorage()), _InMemStorage());

  @override
  Future<List<Map<String, dynamic>>> getMyAssignedCourses() async => [
        {'id': 11, 'title': 'Grade 12 Physics', 'level': 'Grade 12'},
      ];

  @override
  Future<List<Map<String, dynamic>>> listCoursesCatalog() async =>
      getMyAssignedCourses();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Student QuizzesHubScreen renders rich cards, attempt limits, and named attempts on 360x640 phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final student = UserAuthModel(
      id: 9,
      email: 'hanna@aau.edu.et',
      fullName: 'Hanna Tadesse',
      role: 'student',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );
    final repo = _FakeQuizRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          quizRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: const QuizzesHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('My Attempts'), findsOneWidget);
    expect(find.text('Kinematics Mastery Quiz'), findsOneWidget);
    expect(find.text('Start Quiz'), findsOneWidget);
    expect(find.text('Optics Unit Quiz'), findsOneWidget);
    expect(find.text('View Result'), findsOneWidget);

    await tester.tap(find.text('My Attempts'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Optics Unit Quiz'), findsOneWidget);
    expect(find.textContaining('Great optics work!'), findsOneWidget);
  });

  testWidgets('Teacher QuizzesHubScreen shows Manage Quizzes & Grading Queue and saves teacher feedback',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final teacher = UserAuthModel(
      id: 5,
      email: 'teacher@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );
    final repo = _FakeQuizRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(teacher)),
          quizRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: const QuizzesHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Manage Quizzes'), findsOneWidget);
    expect(find.text('Grading Queue'), findsOneWidget);
    expect(find.text('1 submission(s) waiting for manual review'), findsOneWidget);

    await tester.tap(find.text('Grading Queue'));
    await tester.pumpAndSettle();
    expect(find.text('Hanna Tadesse'), findsOneWidget);

    await tester.tap(find.text('Grade'));
    await tester.pumpAndSettle();

    final marksField = find.widgetWithText(TextField, 'Marks (max 5.0)');
    await tester.enterText(marksField, '5');
    await tester.enterText(find.widgetWithText(TextField, 'Overall Teacher Feedback'), 'Well done');
    await tester.tap(find.text('Save Grades'));
    await tester.pumpAndSettle();

    expect(repo.lastGradedAttemptId, 92);
    expect(repo.lastSubmittedFeedback, 'Well done');
  });

  testWidgets('QuizTakingScreen supports short answer scrolling and submit confirmation cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final quiz = QuizModel(
      id: 1,
      title: 'Physics Quick Check',
      timeLimitMinutes: 10,
      passPercentage: 60,
      questions: [
        QuizQuestionModel(
          id: 10,
          questionText: 'Define inertia concisely.',
          questionType: 'short_answer',
          marks: 5,
          options: const [],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quizRepositoryProvider.overrideWithValue(_FakeQuizRepo()),
        ],
        child: MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: QuizTakingScreen(quiz: quiz),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'Resistance to change in motion');
    await tester.tap(find.text('submit_quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Submit Quiz?'), findsOneWidget);
  });

  testWidgets('IncomingCallScreen & VideoCallScreen render without overflow on small 320x568 phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final student = UserAuthModel(
      id: 9,
      email: 'hanna@aau.edu.et',
      fullName: 'Hanna Tadesse',
      role: 'student',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );
    final callRepo = _FakeCallRepo();
    const session = CallSessionModel(
      id: 88,
      roomCode: 'slcall-abc123',
      callType: 'direct',
      mediaMode: 'video',
      initiatedById: 5,
      initiatorName: 'Dr. Abebe Bekele',
      status: 'ringing',
      participants: [
        CallParticipantModel(userId: 5, fullName: 'Dr. Abebe Bekele', role: 'teacher'),
        CallParticipantModel(userId: 9, fullName: 'Hanna Tadesse', role: 'student'),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          callRepositoryProvider.overrideWithValue(callRepo),
          messagingSocketProvider.overrideWithValue(_NoopWsService()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(builder: (_) => const IncomingCallScreen(session: session)),
                ),
                child: const Text('OpenIncoming'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OpenIncoming'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
    expect(find.text('Dr. Abebe Bekele'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);

    await tester.tap(find.text('Decline'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(callRepo.declinedCalled, isTrue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
          callRepositoryProvider.overrideWithValue(callRepo),
          messagingSocketProvider.overrideWithValue(_NoopWsService()),
        ],
        child: const MaterialApp(
          home: VideoCallScreen(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    expect(find.text('Video Call Unavailable'), findsOneWidget);
  });

  testWidgets(
      'TeacherQuizBuilderScreen adds and saves question via _QuestionEditorDialog without controller disposal error',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final teacher = UserAuthModel(
      id: 5,
      email: 'abebe@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(teacher)),
          quizRepositoryProvider.overrideWithValue(_FakeQuizRepo()),
          teacherRepositoryProvider.overrideWithValue(_FakeTeacherRepo()),
        ],
        child: MaterialApp(
          theme: const AppearanceSettings().buildThemeData(Brightness.dark),
          home: const TeacherQuizBuilderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add Question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Question'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Question Text'),
      'What is velocity?',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Option 1'),
      'Speed with direction',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Option 2'),
      'Mass times acceleration',
    );
    await tester.tap(find.text('Save Question'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Questions (1)'), findsOneWidget);
    expect(find.text('1. What is velocity?'), findsOneWidget);
  });
}
