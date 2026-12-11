import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final studyGroupRepositoryProvider = Provider<StudyGroupRepository>((ref) {
  return StudyGroupRepository(ref.watch(apiClientProvider));
});

class StudyGroupSummary {
  final int id;
  final int conversationId;
  final int? courseId;
  final String? courseTitle;
  final int ownerTeacherId;
  final String? ownerName;
  final String name;
  final String? description;
  final String? photoUrl;
  final String status;
  final bool isPrivate;
  final bool requiresApproval;
  final String myRole;
  final String myStatus;
  final int membersCount;
  final int pendingRequestsCount;
  final int unreadCount;
  final int? pinnedMessageId;
  final String? activeInviteCode;
  final bool notifyMessages;
  final bool notifyAnnouncements;
  final bool notifyCalls;
  final DateTime? createdAt;

  const StudyGroupSummary({
    required this.id,
    required this.conversationId,
    this.courseId,
    this.courseTitle,
    required this.ownerTeacherId,
    this.ownerName,
    required this.name,
    this.description,
    this.photoUrl,
    this.status = 'active',
    this.isPrivate = true,
    this.requiresApproval = true,
    this.myRole = 'student',
    this.myStatus = 'active',
    this.membersCount = 1,
    this.pendingRequestsCount = 0,
    this.unreadCount = 0,
    this.pinnedMessageId,
    this.activeInviteCode,
    this.notifyMessages = true,
    this.notifyAnnouncements = true,
    this.notifyCalls = true,
    this.createdAt,
  });

  bool get isModerator => myRole == 'owner' || myRole == 'co_teacher';

  factory StudyGroupSummary.fromJson(Map<String, dynamic> json) {
    return StudyGroupSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      conversationId: (json['conversation_id'] as num?)?.toInt() ?? 0,
      courseId: (json['course_id'] as num?)?.toInt(),
      courseTitle: json['course_title']?.toString(),
      ownerTeacherId: (json['owner_teacher_id'] as num?)?.toInt() ?? 0,
      ownerName: json['owner_name']?.toString(),
      name: json['name']?.toString() ?? 'Study Group',
      description: json['description']?.toString(),
      photoUrl: json['photo_url']?.toString(),
      status: json['status']?.toString() ?? 'active',
      isPrivate: json['is_private'] as bool? ?? true,
      requiresApproval: json['requires_approval'] as bool? ?? true,
      myRole: json['my_role']?.toString() ?? 'student',
      myStatus: json['my_status']?.toString() ?? 'active',
      membersCount: (json['members_count'] as num?)?.toInt() ?? 1,
      pendingRequestsCount: (json['pending_requests_count'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      pinnedMessageId: (json['pinned_message_id'] as num?)?.toInt(),
      activeInviteCode: json['active_invite_code']?.toString(),
      notifyMessages: json['notify_messages'] as bool? ?? true,
      notifyAnnouncements: json['notify_announcements'] as bool? ?? true,
      notifyCalls: json['notify_calls'] as bool? ?? true,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }
}

class GroupMemberItem {
  final int userId;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String userRole;
  final String groupRole;
  final String status;
  final DateTime? joinedAt;

  const GroupMemberItem({
    required this.userId,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.userRole = 'student',
    this.groupRole = 'student',
    this.status = 'active',
    this.joinedAt,
  });

  factory GroupMemberItem.fromJson(Map<String, dynamic> json) {
    return GroupMemberItem(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: json['full_name']?.toString() ?? 'Member',
      username: json['username']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      userRole: json['user_role']?.toString() ?? 'student',
      groupRole: json['group_role']?.toString() ?? 'student',
      status: json['status']?.toString() ?? 'active',
      joinedAt: json['joined_at'] != null ? DateTime.tryParse(json['joined_at'].toString()) : null,
    );
  }
}

class GroupMemberCandidateItem {
  final int userId;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String userRole;
  final bool isEnrolled;

  const GroupMemberCandidateItem({
    required this.userId,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.userRole = 'student',
    this.isEnrolled = false,
  });

  factory GroupMemberCandidateItem.fromJson(Map<String, dynamic> json) {
    return GroupMemberCandidateItem(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: json['full_name']?.toString() ?? 'Student',
      username: json['username']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      userRole: json['user_role']?.toString() ?? 'student',
      isEnrolled: json['is_enrolled'] == true,
    );
  }
}

class GroupInvitationItem {
  final int id;
  final int groupId;
  final int? invitedUserId;
  final String inviteCode;
  final String inviteLink;
  final String status;
  final int? maxUses;
  final int useCount;
  final DateTime expiresAt;
  final DateTime? createdAt;

  const GroupInvitationItem({
    required this.id,
    required this.groupId,
    this.invitedUserId,
    required this.inviteCode,
    required this.inviteLink,
    this.status = 'active',
    this.maxUses,
    this.useCount = 0,
    required this.expiresAt,
    this.createdAt,
  });

  factory GroupInvitationItem.fromJson(Map<String, dynamic> json) {
    return GroupInvitationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      groupId: (json['group_id'] as num?)?.toInt() ?? 0,
      invitedUserId: (json['invited_user_id'] as num?)?.toInt(),
      inviteCode: json['invite_code']?.toString() ?? '',
      inviteLink: json['invite_link']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      maxUses: (json['max_uses'] as num?)?.toInt(),
      useCount: (json['use_count'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? '') ?? DateTime.now(),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }
}

class ScheduledSessionItem {
  final int id;
  final String title;
  final String? description;
  final DateTime scheduledStart;
  final int durationMinutes;
  final String status;
  final String? roomCode;

  const ScheduledSessionItem({
    required this.id,
    required this.title,
    this.description,
    required this.scheduledStart,
    this.durationMinutes = 45,
    this.status = 'scheduled',
    this.roomCode,
  });

  factory ScheduledSessionItem.fromJson(Map<String, dynamic> json) {
    return ScheduledSessionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? 'Live Session',
      description: json['description']?.toString(),
      scheduledStart: DateTime.tryParse(json['scheduled_start']?.toString() ?? '') ?? DateTime.now(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 45,
      status: json['status']?.toString() ?? 'scheduled',
      roomCode: json['room_code']?.toString(),
    );
  }
}

class StudyGroupDetail {
  final StudyGroupSummary group;
  final List<GroupMemberItem> members;
  final List<GroupMemberItem> pendingRequests;
  final List<GroupInvitationItem> invitations;
  final List<ScheduledSessionItem> upcomingSessions;

  const StudyGroupDetail({
    required this.group,
    this.members = const [],
    this.pendingRequests = const [],
    this.invitations = const [],
    this.upcomingSessions = const [],
  });

  factory StudyGroupDetail.fromJson(Map<String, dynamic> json) {
    final rawSessions = (json['scheduled_sessions'] ?? json['upcoming_sessions']) as List<dynamic>? ?? [];
    return StudyGroupDetail(
      group: StudyGroupSummary.fromJson(
        Map<String, dynamic>.from(json['group'] as Map? ?? {}),
      ),
      members: (json['members'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => GroupMemberItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      pendingRequests: (json['pending_requests'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => GroupMemberItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      invitations: (json['invitations'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => GroupInvitationItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      upcomingSessions: rawSessions
          .whereType<Map>()
          .map((e) => ScheduledSessionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class StudyGroupRepository {
  final ApiClient _apiClient;

  StudyGroupRepository(this._apiClient);

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is Map && detail['detail'] != null) return detail['detail'].toString();
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg']?.toString();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  Future<List<StudyGroupSummary>> listGroups() async {
    try {
      final res = await _apiClient.dio.get('/groups/');
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => StudyGroupSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load study groups.'));
    }
  }

  Future<StudyGroupSummary> createGroup({
    required String name,
    String? description,
    int? courseId,
    bool requiresApproval = true,
    bool autoCreateInvite = true,
    List<int> memberUserIds = const [],
  }) async {
    try {
      final res = await _apiClient.dio.post('/groups/', data: {
        'name': name.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        if (courseId != null) 'course_id': courseId,
        'requires_approval': requiresApproval,
        'auto_create_invite': autoCreateInvite,
        'member_user_ids': memberUserIds,
      });
      return StudyGroupSummary.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create study group.'));
    }
  }

  Future<StudyGroupDetail> getGroupDetail(int groupId) async {
    try {
      final res = await _apiClient.dio.get('/groups/$groupId');
      return StudyGroupDetail.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load study group details.'));
    }
  }

  Future<StudyGroupSummary> updateGroup(
    int groupId, {
    String? name,
    String? description,
    bool? requiresApproval,
    String? status,
  }) async {
    try {
      final res = await _apiClient.dio.patch('/groups/$groupId', data: {
        if (name != null) 'name': name.trim(),
        if (description != null) 'description': description.trim(),
        if (requiresApproval != null) 'requires_approval': requiresApproval,
        if (status != null) 'status': status,
      });
      return StudyGroupSummary.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update study group.'));
    }
  }

  Future<void> uploadGroupPhoto(int groupId, String filePath, String filename) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: filename),
      });
      await _apiClient.dio.post(
        '/groups/$groupId/photo',
        data: form,
        options: Options(contentType: 'multipart/form-data'),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not upload group photo.'));
    }
  }

  Future<List<GroupMemberCandidateItem>> listMemberCandidates(int groupId, {String q = ''}) async {
    try {
      final res = await _apiClient.dio.get('/groups/$groupId/member-candidates', queryParameters: {
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'limit': 40,
      });
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => GroupMemberCandidateItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load member candidates.'));
    }
  }

  Future<List<GroupMemberItem>> addMembers(
    int groupId, {
    int? userId,
    List<int> userIds = const [],
    String? identifier,
    String role = 'student',
  }) async {
    try {
      final res = await _apiClient.dio.post('/groups/$groupId/members', data: {
        if (userId != null) 'user_id': userId,
        if (userIds.isNotEmpty) 'user_ids': userIds,
        if (identifier != null && identifier.trim().isNotEmpty) 'identifier': identifier.trim(),
        'role': role,
      });
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => GroupMemberItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not add member to study group.'));
    }
  }

  Future<GroupInvitationItem> createInvitation(
    int groupId, {
    int expiresInHours = 168,
    int maxUses = 100,
    int? invitedUserId,
  }) async {
    try {
      final res = await _apiClient.dio.post('/groups/$groupId/invitations', data: {
        'expires_in_hours': expiresInHours,
        'max_uses': maxUses,
        if (invitedUserId != null) 'invited_user_id': invitedUserId,
      });
      return GroupInvitationItem.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create invite code.'));
    }
  }

  Future<void> revokeInvitation(int groupId, int invitationId) async {
    try {
      await _apiClient.dio.delete('/groups/$groupId/invitations/$invitationId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not revoke invitation.'));
    }
  }

  Future<StudyGroupSummary> joinByCode(String inviteCode) async {
    try {
      final res = await _apiClient.dio.post('/groups/join-by-code', data: {
        'invite_code': inviteCode.trim(),
      });
      return StudyGroupSummary.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not join study group with that code.'));
    }
  }

  Future<void> approveMember(int groupId, int userId) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/members/$userId/approve');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to approve member.'));
    }
  }

  Future<void> rejectMember(int groupId, int userId) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/members/$userId/reject');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to reject member request.'));
    }
  }

  Future<void> removeMember(int groupId, int userId) async {
    try {
      await _apiClient.dio.delete('/groups/$groupId/members/$userId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove member.'));
    }
  }

  Future<void> setMemberRole(int groupId, int userId, String role) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/members/$userId/role', data: {'role': role});
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to update member role.'));
    }
  }

  Future<void> leaveGroup(int groupId) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/leave');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not leave group.'));
    }
  }

  Future<void> updateNotificationPrefs(
    int groupId, {
    bool? notifyMessages,
    bool? notifyAnnouncements,
    bool? notifyCalls,
  }) async {
    try {
      await _apiClient.dio.patch('/groups/$groupId/notifications', data: {
        if (notifyMessages != null) 'notify_messages': notifyMessages,
        if (notifyAnnouncements != null) 'notify_announcements': notifyAnnouncements,
        if (notifyCalls != null) 'notify_calls': notifyCalls,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update group notification preferences.'));
    }
  }

  Future<void> postAnnouncement(
    int groupId, {
    required String title,
    required String body,
    bool pin = false,
  }) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/announcements', data: {
        'title': title.trim(),
        'body': body.trim(),
        'pin': pin,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not post announcement.'));
    }
  }

  Future<ScheduledSessionItem> scheduleSession(
    int groupId, {
    required String title,
    String? description,
    required DateTime scheduledStart,
    int durationMinutes = 45,
  }) async {
    try {
      final res = await _apiClient.dio.post('/groups/$groupId/sessions', data: {
        'title': title.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        'scheduled_start': scheduledStart.toUtc().toIso8601String(),
        'duration_minutes': durationMinutes,
      });
      return ScheduledSessionItem.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not schedule class session.'));
    }
  }

  Future<void> reportGroup(
    int groupId, {
    required String reason,
    String? details,
  }) async {
    try {
      await _apiClient.dio.post('/groups/$groupId/report', data: {
        'reason': reason.trim(),
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not submit group report.'));
    }
  }
}
