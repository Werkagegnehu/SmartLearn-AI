import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(apiClientProvider));
});

class AdminOverviewModel {
  final String databaseEngine;
  final int totalUsers;
  final int studentsCount;
  final int teachersCount;
  final int pendingTeachersCount;
  final int approvedTeachersCount;
  final int rejectedTeachersCount;
  final int suspendedUsersCount;
  final int coursesTotal;
  final int coursesPublished;
  final int videosTotal;
  final int libraryResourcesTotal;
  final int studyGroupsTotal;
  final int quizzesTotal;
  final int pendingTeacherVerifications;
  final int openReports;
  final int pendingAssignmentRequests;
  final String defaultAiProvider;
  final List<Map<String, dynamic>> aiProviders;

  const AdminOverviewModel({
    this.databaseEngine = 'PostgreSQL',
    this.totalUsers = 0,
    this.studentsCount = 0,
    this.teachersCount = 0,
    this.pendingTeachersCount = 0,
    this.approvedTeachersCount = 0,
    this.rejectedTeachersCount = 0,
    this.suspendedUsersCount = 0,
    this.coursesTotal = 0,
    this.coursesPublished = 0,
    this.videosTotal = 0,
    this.libraryResourcesTotal = 0,
    this.studyGroupsTotal = 0,
    this.quizzesTotal = 0,
    this.pendingTeacherVerifications = 0,
    this.openReports = 0,
    this.pendingAssignmentRequests = 0,
    this.defaultAiProvider = 'openrouter',
    this.aiProviders = const [],
  });

  factory AdminOverviewModel.fromJson(Map<String, dynamic> json) {
    final users = json['users'] is Map ? Map<String, dynamic>.from(json['users'] as Map) : <String, dynamic>{};
    final content = json['content'] is Map ? Map<String, dynamic>.from(json['content'] as Map) : <String, dynamic>{};
    final pending = json['pending_actions'] is Map
        ? Map<String, dynamic>.from(json['pending_actions'] as Map)
        : <String, dynamic>{};
    final ai = json['ai_providers'] is Map
        ? Map<String, dynamic>.from(json['ai_providers'] as Map)
        : <String, dynamic>{};

    return AdminOverviewModel(
      databaseEngine: json['database_engine']?.toString() ?? 'PostgreSQL',
      totalUsers: (users['total'] as num?)?.toInt() ?? 0,
      studentsCount: (users['students'] as num?)?.toInt() ?? 0,
      teachersCount: (users['teachers'] as num?)?.toInt() ?? 0,
      pendingTeachersCount: (users['pending_teachers'] as num?)?.toInt() ?? 0,
      approvedTeachersCount: (users['approved_teachers'] as num?)?.toInt() ?? 0,
      rejectedTeachersCount: (users['rejected_teachers'] as num?)?.toInt() ?? 0,
      suspendedUsersCount: (users['suspended'] as num?)?.toInt() ?? 0,
      coursesTotal: (content['courses_total'] as num?)?.toInt() ?? 0,
      coursesPublished: (content['courses_published'] as num?)?.toInt() ?? 0,
      videosTotal: (content['videos_total'] as num?)?.toInt() ?? 0,
      libraryResourcesTotal: (content['library_resources_total'] as num?)?.toInt() ?? 0,
      studyGroupsTotal: (content['study_groups_total'] as num?)?.toInt() ?? 0,
      quizzesTotal: (content['quizzes_total'] as num?)?.toInt() ?? 0,
      pendingTeacherVerifications: (pending['teacher_verifications'] as num?)?.toInt() ?? 0,
      openReports: (pending['open_reports'] as num?)?.toInt() ?? 0,
      pendingAssignmentRequests: (pending['course_assignment_requests'] as num?)?.toInt() ?? 0,
      defaultAiProvider: ai['default_provider']?.toString() ?? 'openrouter',
      aiProviders: (ai['providers'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

class TeacherApplicationModel {
  final int userId;
  final String fullName;
  final String email;
  final String? username;
  final String? phone;
  final String? institution;
  final String? department;
  final String? qualification;
  final String? bio;
  final String? educationLevel;
  final String? gradeOrYear;
  final String? learningGoals;
  final String? avatarUrl;
  final DateTime? createdAt;
  final String? adminNotes;
  final String verificationStatus;
  final int submissionCount;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? rejectionReason;
  final List<TeacherDocumentModel> documents;

  const TeacherApplicationModel({
    required this.userId,
    required this.fullName,
    required this.email,
    this.username,
    this.phone,
    this.institution,
    this.department,
    this.qualification,
    this.bio,
    this.educationLevel,
    this.gradeOrYear,
    this.learningGoals,
    this.avatarUrl,
    this.createdAt,
    this.adminNotes,
    required this.verificationStatus,
    this.submissionCount = 1,
    this.submittedAt,
    this.reviewedAt,
    this.rejectionReason,
    this.documents = const [],
  });

  factory TeacherApplicationModel.fromJson(Map<String, dynamic> json) {
    return TeacherApplicationModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: json['full_name']?.toString() ?? 'Teacher',
      email: json['email']?.toString() ?? '',
      username: json['username']?.toString(),
      phone: json['phone']?.toString(),
      institution: json['institution']?.toString(),
      department: json['department']?.toString(),
      qualification: json['qualification']?.toString(),
      bio: json['bio']?.toString(),
      educationLevel: json['education_level']?.toString(),
      gradeOrYear: json['grade_or_year']?.toString(),
      learningGoals: json['learning_goals']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      adminNotes: json['admin_notes']?.toString(),
      verificationStatus: (json['verification_status']?.toString() ?? 'PENDING').toUpperCase(),
      submissionCount: (json['submission_count'] as num?)?.toInt() ?? 1,
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString())
          : null,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString())
          : null,
      rejectionReason: json['rejection_reason']?.toString(),
      documents: (json['documents'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherDocumentModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class AdminRepository {
  final ApiClient _apiClient;

  AdminRepository(this._apiClient);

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

  Future<AdminOverviewModel> getOverview() async {
    try {
      final res = await _apiClient.dio.get('/admin/overview');
      return AdminOverviewModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load admin overview.'));
    }
  }

  Future<List<TeacherApplicationModel>> listTeacherVerifications({String status = 'PENDING'}) async {
    try {
      final res = await _apiClient.dio.get(
        '/admin/teacher-verifications',
        queryParameters: {'status': status},
      );
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => TeacherApplicationModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load teacher applications.'));
    }
  }

  Future<TeacherApplicationModel> getTeacherDetails(int userId) async {
    try {
      final res = await _apiClient.dio.get('/admin/teacher-verifications/$userId');
      return TeacherApplicationModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load teacher details.'));
    }
  }

  Future<void> approveTeacher(int userId, {String? adminNotes}) async {
    try {
      await _apiClient.dio.post(
        '/admin/teacher-verifications/$userId/approve',
        data: {if (adminNotes != null && adminNotes.trim().isNotEmpty) 'admin_notes': adminNotes.trim()},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to approve teacher.'));
    }
  }

  Future<void> rejectTeacher(int userId, {required String reason, String? adminNotes}) async {
    try {
      await _apiClient.dio.post(
        '/admin/teacher-verifications/$userId/reject',
        data: {
          'reason': reason.trim(),
          if (adminNotes != null && adminNotes.trim().isNotEmpty) 'admin_notes': adminNotes.trim(),
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to reject teacher application.'));
    }
  }

  Future<List<Map<String, dynamic>>> listUsers({
    String? role,
    String? verificationStatus,
    bool? isSuspended,
    bool includeDeleted = false,
    String? search,
  }) async {
    try {
      final res = await _apiClient.dio.get('/admin/users', queryParameters: {
        if (role != null && role != 'all') 'role': role,
        if (verificationStatus != null && verificationStatus != 'all')
          'verification_status': verificationStatus,
        if (isSuspended != null) 'is_suspended': isSuspended,
        'include_deleted': includeDeleted,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'limit': 100,
      });
      final map = Map<String, dynamic>.from(res.data as Map);
      return (map['items'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load users.'));
    }
  }

  Future<void> suspendUser(int userId, {required bool isSuspended, String? reason}) async {
    try {
      await _apiClient.dio.post('/admin/users/$userId/suspend', data: {
        'is_suspended': isSuspended,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to update account suspension.'));
    }
  }

  Future<void> softDeleteUser(int userId) async {
    try {
      await _apiClient.dio.delete('/admin/users/$userId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to deactivate user.'));
    }
  }

  Future<void> restoreUser(int userId) async {
    try {
      await _apiClient.dio.post('/admin/users/$userId/restore');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to restore user.'));
    }
  }

  Future<List<Map<String, dynamic>>> listCourses({
    bool includeUnpublished = true,
    bool includeDeleted = true,
  }) async {
    try {
      final res = await _apiClient.dio.get('/courses/', queryParameters: {
        'include_unpublished': includeUnpublished,
        'include_deleted': includeDeleted,
      });
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load courses.'));
    }
  }

  Future<Map<String, dynamic>> createCourse({
    required String title,
    required String description,
    String level = 'Grade 12',
    String? gradeLevel,
    String? stream,
    bool isPublished = false,
    int? assignedTeacherId,
  }) async {
    try {
      final res = await _apiClient.dio.post('/courses/', data: {
        'title': title.trim(),
        'description': description.trim(),
        'level': level,
        if (gradeLevel != null && gradeLevel.isNotEmpty) 'grade_level': gradeLevel,
        if (stream != null && stream.isNotEmpty) 'stream': stream,
        'is_published': isPublished,
        if (assignedTeacherId != null) 'assigned_teacher_id': assignedTeacherId,
      });
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to create course.'));
    }
  }

  Future<Map<String, dynamic>> updateCourse(
    int courseId, {
    String? title,
    String? description,
    String? level,
    String? gradeLevel,
    String? stream,
    bool? isPublished,
  }) async {
    try {
      final res = await _apiClient.dio.patch('/courses/$courseId', data: {
        if (title != null) 'title': title.trim(),
        if (description != null) 'description': description.trim(),
        if (level != null) 'level': level,
        if (gradeLevel != null) 'grade_level': gradeLevel,
        if (stream != null) 'stream': stream,
        if (isPublished != null) 'is_published': isPublished,
      });
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to update course.'));
    }
  }

  Future<void> softDeleteCourse(int courseId) async {
    try {
      await _apiClient.dio.delete('/courses/$courseId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove course.'));
    }
  }

  Future<void> restoreCourse(int courseId) async {
    try {
      await _apiClient.dio.post('/courses/$courseId/restore');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to restore course.'));
    }
  }

  Future<void> assignTeacherToCourse(
    int courseId,
    int teacherId, {
    String roleInCourse = 'primary',
  }) async {
    try {
      await _apiClient.dio.post('/courses/$courseId/assign-teacher', data: {
        'teacher_id': teacherId,
        'role_in_course': roleInCourse,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to assign teacher to course.'));
    }
  }

  Future<void> unassignTeacherFromCourse(int courseId, int teacherId) async {
    try {
      await _apiClient.dio.delete('/courses/$courseId/assign-teacher/$teacherId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove teacher assignment.'));
    }
  }

  Future<void> enrollStudentInCourse(int courseId, int studentId) async {
    try {
      await _apiClient.dio.post(
        '/courses/$courseId/admin/enroll-student',
        data: {'student_id': studentId},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to enroll student.'));
    }
  }

  Future<void> removeStudentFromCourse(int courseId, int studentId) async {
    try {
      await _apiClient.dio.delete('/courses/$courseId/admin/enroll-student/$studentId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove student from course.'));
    }
  }

  Future<List<Map<String, dynamic>>> listCourseAssignmentRequests({String status = 'pending'}) async {
    try {
      final res = await _apiClient.dio.get(
        '/admin/course-assignment-requests',
        queryParameters: {'status': status},
      );
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load assignment requests.'));
    }
  }

  Future<void> decideAssignmentRequest(
    int reqId, {
    required String decision,
    String? reviewNote,
  }) async {
    try {
      await _apiClient.dio.post('/admin/course-assignment-requests/$reqId/decide', data: {
        'decision': decision,
        if (reviewNote != null && reviewNote.trim().isNotEmpty) 'review_note': reviewNote.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to process assignment request.'));
    }
  }

  Future<List<Map<String, dynamic>>> listReports({String? status}) async {
    try {
      final res = await _apiClient.dio.get('/admin/reports', queryParameters: {
        if (status != null && status != 'all') 'status': status,
      });
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load reports.'));
    }
  }

  Future<void> resolveReport(
    int reportId, {
    required String status,
    String source = 'report',
    String? resolutionNote,
  }) async {
    try {
      await _apiClient.dio.post(
        '/admin/reports/$reportId/resolve',
        queryParameters: {'source': source},
        data: {
          'status': status,
          if (resolutionNote != null && resolutionNote.trim().isNotEmpty)
            'resolution_note': resolutionNote.trim(),
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to resolve report.'));
    }
  }

  Future<List<Map<String, dynamic>>> listGroups() async {
    try {
      final res = await _apiClient.dio.get('/admin/groups');
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load study groups.'));
    }
  }

  Future<void> updateGroupStatus(int groupId, String status) async {
    try {
      await _apiClient.dio.patch('/admin/groups/$groupId', data: {'status': status});
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to update study group status.'));
    }
  }

  Future<List<Map<String, dynamic>>> listAuditLogs({String? action, String? targetType}) async {
    try {
      final res = await _apiClient.dio.get('/admin/audit-logs', queryParameters: {
        if (action != null && action.isNotEmpty) 'action': action,
        if (targetType != null && targetType.isNotEmpty) 'target_type': targetType,
        'limit': 80,
      });
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load audit logs.'));
    }
  }

  Future<int> broadcastNotification({
    required String title,
    required String body,
    String? targetRole,
  }) async {
    try {
      final res = await _apiClient.dio.post('/admin/notifications/broadcast', data: {
        'title': title.trim(),
        'body': body.trim(),
        if (targetRole != null && targetRole != 'all') 'target_role': targetRole,
      });
      return ((res.data as Map)['sent_count'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to broadcast notification.'));
    }
  }

  Future<String> downloadProtectedTeacherDocument(String downloadUrl, String filename) async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final targetDir = Directory('${docsDir.path}/smartlearn_admin_review');
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final destPath = '${targetDir.path}/${DateTime.now().millisecondsSinceEpoch}_$safeName';
      final resolved = ApiClient.resolveMediaUrl(downloadUrl) ?? downloadUrl;
      await _apiClient.dio.download(resolved, destPath);
      return destPath;
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to download verification document.'));
    }
  }
}
