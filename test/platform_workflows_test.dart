import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/admin/data/admin_repository.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:smartlearn_ai/features/calls/data/call_repository.dart';
import 'package:smartlearn_ai/features/calls/presentation/video_call_screen.dart';
import 'package:smartlearn_ai/features/groups/data/study_group_repository.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_groups_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/teacher_quiz_builder_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_public_profile_screen.dart';

class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(UserAuthModel user)
      : super(AuthRepository(ApiClient(SecureStorageService()), SecureStorageService())) {
    state = AuthState.authenticated(user);
  }
  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeTeacherRepo extends TeacherRepository {
  final String status;
  final String? rejectionReason;

  _FakeTeacherRepo({this.status = 'APPROVED', this.rejectionReason})
      : super(ApiClient(SecureStorageService()), SecureStorageService());

  @override
  Future<TeacherDashboardData> getDashboard() async {
    return TeacherDashboardData(
      verificationStatus: status,
      isApproved: status == 'APPROVED',
      rejectionReason: rejectionReason,
      assignedCourses: status == 'APPROVED'
          ? const [
              TeacherAssignedCourseModel(
                id: 11,
                title: 'Grade 12 Physics',
                level: 'Grade 12',
                enrolledStudentsCount: 24,
              ),
            ]
          : const [],
      uniqueStudentsCount: status == 'APPROVED' ? 24 : 0,
      analytics: const {'assigned_courses_count': 1},
    );
  }

  @override
  Future<TeacherPrivateProfileModel> getMyProfile() async {
    return TeacherPrivateProfileModel(
      userId: 5,
      email: 'teacher_private@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      username: 'prof_abebe',
      phone: '+251911223344',
      verificationStatus: status,
      professionalTitle: 'Senior Physics Lecturer',
      institution: 'AAU',
      department: 'Physics',
      teachingSubjects: const ['Physics'],
      qualifications: 'PhD',
    );
  }

  @override
  Future<TeacherPublicProfileModel> getPublicProfile(int teacherId) async {
    return const TeacherPublicProfileModel(
      userId: 5,
      fullName: 'Dr. Abebe Bekele',
      username: 'prof_abebe',
      professionalTitle: 'Senior Physics Lecturer',
      bio: 'Classical mechanics & optics specialist.',
      institution: 'AAU',
      department: 'Physics',
      teachingSubjects: ['Physics', 'Astrophysics'],
      qualifications: 'PhD Physics',
      languages: ['English', 'Amharic'],
      isVerifiedTeacher: true,
      verificationStatus: 'APPROVED',
      assignedCourses: [
        TeacherAssignedCourseModel(
          id: 11,
          title: 'Grade 12 Physics',
          level: 'Grade 12',
          enrolledStudentsCount: 24,
        ),
      ],
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getMyAssignedCourses() async => [
        {'id': 11, 'title': 'Grade 12 Physics', 'level': 'Grade 12'},
      ];
}

class _FakeGroupRepo extends StudyGroupRepository {
  _FakeGroupRepo() : super(ApiClient(SecureStorageService()));

  @override
  Future<List<StudyGroupSummary>> listGroups() async => const [
        StudyGroupSummary(
          id: 3,
          conversationId: 30,
          courseId: 11,
          courseTitle: 'Grade 12 Physics',
          ownerTeacherId: 5,
          name: 'Physics Problem Solvers',
          description: 'Private study room',
          membersCount: 15,
          myRole: 'owner',
          myStatus: 'active',
        ),
      ];
}

void main() {
  testWidgets('Pending teacher sees verification banner and locked teaching tabs', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final pendingUser = UserAuthModel(
      id: 5,
      email: 'pending@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'PENDING',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(pendingUser)),
          teacherRepositoryProvider.overrideWithValue(_FakeTeacherRepo(status: 'PENDING')),
        ],
        child: const MaterialApp(home: TeacherDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teacher Verification Portal'), findsOneWidget);
    expect(find.text('PENDING'), findsOneWidget);
    expect(find.text('Create New Course'), findsNothing);

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('Messaging Locked Pending Verification'), findsOneWidget);
  });

  testWidgets('Rejected teacher sees rejection reason and resubmit button', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final rejectedUser = UserAuthModel(
      id: 5,
      email: 'rej@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'REJECTED',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(rejectedUser)),
          teacherRepositoryProvider.overrideWithValue(
            _FakeTeacherRepo(
              status: 'REJECTED',
              rejectionReason: 'Please upload stamped degree document.',
            ),
          ),
        ],
        child: const MaterialApp(home: TeacherDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Please upload stamped degree document.'), findsOneWidget);
    expect(find.text('Resubmit for Approval'), findsOneWidget);
  });

  testWidgets('Student-facing TeacherPublicProfileScreen hides private contact details', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherRepositoryProvider.overrideWithValue(_FakeTeacherRepo()),
        ],
        child: const MaterialApp(
          home: TeacherPublicProfileScreen(teacherId: 5, initialName: 'Dr. Abebe Bekele'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dr. Abebe Bekele'), findsAtLeastNWidgets(1));
    expect(find.text('@prof_abebe'), findsOneWidget);
    expect(find.text('Grade 12 Physics'), findsOneWidget);
    expect(find.textContaining('teacher_private@aau.edu.et'), findsNothing);
    expect(find.textContaining('+251911223344'), findsNothing);
  });

  testWidgets('StudyGroupsScreen renders private teacher groups cleanly', (tester) async {
    final approvedTeacher = UserAuthModel(
      id: 5,
      email: 'teacher@aau.edu.et',
      fullName: 'Dr. Abebe Bekele',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(approvedTeacher)),
          studyGroupRepositoryProvider.overrideWithValue(_FakeGroupRepo()),
        ],
        child: const MaterialApp(home: StudyGroupsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private Study Groups'), findsOneWidget);
    expect(find.text('Physics Problem Solvers'), findsOneWidget);
  });

  testWidgets('VideoCallScreen displays honest unavailable UI when WebRTC ICE/TURN not configured', (tester) async {
    final student = UserAuthModel(
      id: 9,
      email: 's@aau.edu.et',
      fullName: 'Hanna',
      role: 'student',
      isActive: true,
      isVerified: true,
    );
    const session = CallSessionModel(
      id: 77,
      roomCode: 'SL-77',
      callType: 'direct',
      mediaMode: 'video',
      initiatedById: 5,
      initiatorName: 'Dr. Abebe',
      status: 'ringing',
      iceServers: [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(student)),
        ],
        child: const MaterialApp(home: VideoCallScreen(session: session)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Video Call Unavailable'), findsOneWidget);
    expect(find.text('Unable to Connect Call'), findsOneWidget);
  });

  testWidgets('TeacherQuizBuilderScreen renders AI Quiz draft generator and manual controls', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherRepositoryProvider.overrideWithValue(_FakeTeacherRepo()),
        ],
        child: const MaterialApp(home: TeacherQuizBuilderScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teacher-Controlled AI Quiz Generator'), findsOneWidget);
    expect(find.text('Generate AI Quiz Draft'), findsOneWidget);
    expect(find.text('Save Draft'), findsOneWidget);
  });

  testWidgets('AdminDashboardScreen displays pending teacher approvals, reject reason dialog & audit logs', (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final adminRepo = _FakeAdminRepoWorkflow();
    final adminUser = UserAuthModel(
      id: 1,
      email: 'admin@smartlearn.ai',
      fullName: 'System Admin',
      role: 'admin',
      isActive: true,
      isVerified: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifier(adminUser)),
          adminRepositoryProvider.overrideWithValue(adminRepo),
        ],
        child: const MaterialApp(home: AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Approvals (1)'), findsOneWidget);
    await tester.tap(find.text('Approvals (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Prof. Selamawit Tesfaye'), findsOneWidget);

    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Rejection Reason (Required)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Audit Logs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit Logs'));
    await tester.pumpAndSettle();
    expect(find.textContaining('teacher_verification.approve'), findsOneWidget);
  });
}


class _FakeAdminRepoWorkflow extends AdminRepository {
  bool approvedCalled = false;

  _FakeAdminRepoWorkflow() : super(ApiClient(SecureStorageService()));

  @override
  Future<AdminOverviewModel> getOverview() async => const AdminOverviewModel(
        databaseEngine: 'PostgreSQL',
        totalUsers: 42,
        studentsCount: 30,
        teachersCount: 10,
        pendingTeachersCount: 1,
        approvedTeachersCount: 9,
        pendingTeacherVerifications: 1,
      );

  @override
  Future<List<TeacherApplicationModel>> listTeacherVerifications({String status = 'PENDING'}) async =>
      const [
        TeacherApplicationModel(
          userId: 12,
          fullName: 'Prof. Selamawit Tesfaye',
          email: 'selamawit@aau.edu.et',
          institution: 'AAU',
          department: 'Mathematics',
          qualification: 'PhD',
          verificationStatus: 'PENDING',
        ),
      ];

  @override
  Future<void> approveTeacher(int userId, {String? adminNotes}) async {
    approvedCalled = true;
  }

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
  Future<List<Map<String, dynamic>>> listAuditLogs({String? action, String? targetType}) async => const [
        {
          'id': 1,
          'action': 'teacher_verification.approve',
          'decision': 'APPROVED',
          'actor_email': 'admin@smartlearn.ai',
          'target_type': 'teacher_verification',
          'target_id': 12,
        }
      ];
}
