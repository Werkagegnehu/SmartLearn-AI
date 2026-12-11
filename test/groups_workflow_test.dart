import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/groups/data/study_group_repository.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_group_detail_screen.dart';
import 'package:smartlearn_ai/features/groups/presentation/study_groups_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class _MemStorageG extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'test-token';
  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthRepoG extends AuthRepository {
  _StubAuthRepoG() : super(ApiClient(_MemStorageG()), _MemStorageG());
}

class _StubAuthNotifierG extends AuthNotifier {
  _StubAuthNotifierG(UserAuthModel user) : super(_StubAuthRepoG()) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeTeacherRepoNoCourses extends TeacherRepository {
  _FakeTeacherRepoNoCourses() : super(ApiClient(_MemStorageG()), _MemStorageG());

  @override
  Future<List<Map<String, dynamic>>> getMyAssignedCourses() async => const [];
}

class _FakeStudyGroupRepoG extends StudyGroupRepository {
  _FakeStudyGroupRepoG() : super(ApiClient(_MemStorageG()));

  final List<StudyGroupSummary> groups = [];
  final List<GroupMemberItem> members = [
    const GroupMemberItem(
      userId: 5,
      fullName: 'Abebe Teacher',
      username: 'abebe_t',
      userRole: 'teacher',
      groupRole: 'owner',
      status: 'active',
    ),
  ];
  final List<GroupMemberItem> pending = [
    const GroupMemberItem(
      userId: 21,
      fullName: 'Dawit Pending',
      username: 'dawit_s',
      userRole: 'student',
      groupRole: 'student',
      status: 'pending',
    ),
  ];
  final List<GroupMemberCandidateItem> candidates = [
    const GroupMemberCandidateItem(
      userId: 22,
      fullName: 'Selamawit Candidate',
      username: 'selam_s',
      userRole: 'student',
    ),
  ];

  bool approvedDawit = false;
  bool addedSelamawit = false;
  bool addedHanna = false;
  String? joinedCodeUsed;

  @override
  Future<List<StudyGroupSummary>> listGroups() async => List<StudyGroupSummary>.from(groups);

  @override
  Future<StudyGroupSummary> createGroup({
    required String name,
    String? description,
    int? courseId,
    bool requiresApproval = true,
    bool autoCreateInvite = true,
    List<int> memberUserIds = const [],
  }) async {
    final created = StudyGroupSummary(
      id: 99,
      conversationId: 199,
      courseId: courseId,
      ownerTeacherId: 5,
      ownerName: 'Abebe Teacher',
      name: name.trim(),
      description: description?.trim(),
      requiresApproval: requiresApproval,
      myRole: 'owner',
      myStatus: 'active',
      membersCount: 1,
      activeInviteCode: 'SLG-PHYSICS1',
    );
    groups.add(created);
    return created;
  }

  @override
  Future<StudyGroupDetail> getGroupDetail(int groupId) async {
    return StudyGroupDetail(
      group: StudyGroupSummary(
        id: groupId,
        conversationId: 199,
        ownerTeacherId: 5,
        ownerName: 'Abebe Teacher',
        name: 'Grade 12 Physics Coaching',
        myRole: 'owner',
        myStatus: 'active',
        membersCount: members.length,
        requiresApproval: true,
        activeInviteCode: 'SLG-PHYSICS1',
      ),
      members: List<GroupMemberItem>.from(members),
      pendingRequests: List<GroupMemberItem>.from(pending),
      invitations: [
        GroupInvitationItem(
          id: 1,
          groupId: groupId,
          inviteCode: 'SLG-PHYSICS1',
          inviteLink: 'smartlearn://group-join/SLG-PHYSICS1',
          useCount: 1,
          maxUses: 100,
          expiresAt: DateTime.now().add(const Duration(days: 7)),
        ),
      ],
    );
  }

  @override
  Future<List<GroupMemberCandidateItem>> listMemberCandidates(int groupId, {String q = ''}) async {
    final term = q.trim().toLowerCase();
    return candidates
        .where((c) => term.isEmpty || c.fullName.toLowerCase().contains(term) || (c.username ?? '').contains(term))
        .toList();
  }

  @override
  Future<List<GroupMemberItem>> addMembers(
    int groupId, {
    int? userId,
    List<int> userIds = const [],
    String? identifier,
    String role = 'student',
  }) async {
    if (userId == 22) {
      addedSelamawit = true;
      candidates.removeWhere((c) => c.userId == 22);
      const item = GroupMemberItem(userId: 22, fullName: 'Selamawit Candidate', username: 'selam_s');
      members.add(item);
      return [item];
    }
    if (identifier != null && identifier.contains('hanna')) {
      addedHanna = true;
      const item = GroupMemberItem(userId: 23, fullName: 'Hanna Student', username: 'hanna_s');
      members.add(item);
      return [item];
    }
    return const [];
  }

  @override
  Future<void> approveMember(int groupId, int userId) async {
    if (userId == 21) {
      approvedDawit = true;
      pending.removeWhere((p) => p.userId == 21);
      members.add(const GroupMemberItem(userId: 21, fullName: 'Dawit Pending', username: 'dawit_s'));
    }
  }

  @override
  Future<StudyGroupSummary> joinByCode(String inviteCode) async {
    joinedCodeUsed = inviteCode.trim();
    const joined = StudyGroupSummary(
      id: 99,
      conversationId: 199,
      ownerTeacherId: 5,
      name: 'Grade 12 Physics Coaching',
      myRole: 'student',
      myStatus: 'active',
      membersCount: 4,
    );
    groups.add(joined);
    return joined;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Teacher without assigned courses can create group & see invite code; Student can join by invite code on 360px phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeStudyGroupRepoG();
    final teacher = UserAuthModel(
      id: 5,
      email: 'abebe@smartlearn.ai',
      fullName: 'Abebe Teacher',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );
    final student = UserAuthModel(
      id: 30,
      email: 'student@smartlearn.ai',
      fullName: 'Kidist Student',
      role: 'student',
      isActive: true,
      isVerified: true,
    );

    // 1. Teacher creates a group without any assigned courses
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('teacher_groups_scope'),
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifierG(teacher)),
          teacherRepositoryProvider.overrideWithValue(_FakeTeacherRepoNoCourses()),
          studyGroupRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: StudyGroupsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('create_study_group_fab')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('create_group_name_input')), 'Grade 12 Physics Coaching');
    await tester.tap(find.byKey(const Key('create_group_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Grade 12 Physics Coaching'), findsOneWidget);
    expect(find.text('Code: SLG-PHYSICS1'), findsOneWidget);
    expect(find.byKey(const Key('manage_members_btn_99')), findsOneWidget);

    // 2. Student joins group by entering invite code
    repo.groups.clear();
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('student_groups_scope'),
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifierG(student)),
          studyGroupRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: StudyGroupsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('join_group_code_banner')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('join_invite_code_input')), '  SLG-PHYSICS1  ');
    await tester.tap(find.byKey(const Key('join_invite_submit_btn')));
    await tester.pumpAndSettle();

    expect(repo.joinedCodeUsed, 'SLG-PHYSICS1');
    expect(find.text('Grade 12 Physics Coaching'), findsOneWidget);
  });

  testWidgets('Teacher can approve pending join request and directly add members via search & @username', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeStudyGroupRepoG();
    final teacher = UserAuthModel(
      id: 5,
      email: 'abebe@smartlearn.ai',
      fullName: 'Abebe Teacher',
      role: 'teacher',
      isActive: true,
      isVerified: true,
      verificationStatus: 'APPROVED',
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('teacher_detail_scope'),
        overrides: [
          authStateProvider.overrideWith((_) => _StubAuthNotifierG(teacher)),
          studyGroupRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const StudyGroupDetailScreen(groupId: 99),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pending join request is visible & approvable!
    await tester.scrollUntilVisible(
      find.byKey(const Key('approve_member_btn_21')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('approve_member_btn_21')));
    await tester.pumpAndSettle();
    expect(find.text('Pending Join Requests (1)'), findsOneWidget);
    expect(find.text('Dawit Pending'), findsOneWidget);
    await tester.tap(find.byKey(const Key('approve_member_btn_21')));
    await tester.pumpAndSettle();
    expect(repo.approvedDawit, isTrue);

    // Teacher opens Add Member sheet & adds candidate + identifier
    await tester.scrollUntilVisible(
      find.byKey(const Key('add_group_member_btn')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('add_group_member_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_group_member_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Selamawit Candidate'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add_candidate_btn_22')));
    await tester.pumpAndSettle();
    expect(repo.addedSelamawit, isTrue);

    await tester.enterText(find.byKey(const Key('add_member_identifier_input')), '@hanna_s');
    await tester.tap(find.byKey(const Key('add_member_identifier_btn')));
    await tester.pumpAndSettle();
    expect(repo.addedHanna, isTrue);

    await tester.tap(find.byKey(const Key('add_member_done_btn')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Members (4)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Members (4)'), findsOneWidget);
  });
}
