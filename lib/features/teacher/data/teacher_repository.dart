import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

final teacherRepositoryProvider = Provider<TeacherRepository>((ref) {
  return TeacherRepository(
    ref.watch(apiClientProvider),
    ref.watch(secureStorageProvider),
  );
});

class TeacherDocumentModel {
  final int id;
  final String docType;
  final String originalFilename;
  final String mimeType;
  final int fileSize;
  final bool isPublic;
  final String downloadUrl;
  final DateTime? createdAt;

  const TeacherDocumentModel({
    required this.id,
    required this.docType,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSize,
    this.isPublic = false,
    required this.downloadUrl,
    this.createdAt,
  });

  factory TeacherDocumentModel.fromJson(Map<String, dynamic> json) {
    return TeacherDocumentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      docType: json['doc_type']?.toString() ?? 'cv',
      originalFilename: json['original_filename']?.toString() ?? 'document',
      mimeType: json['mime_type']?.toString() ?? 'application/octet-stream',
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      isPublic: json['is_public'] as bool? ?? false,
      downloadUrl: json['download_url']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class TeacherVerificationModel {
  final int id;
  final int userId;
  final String status;
  final int submissionCount;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final int? reviewerId;
  final String? rejectionReason;
  final String? adminNotes;

  const TeacherVerificationModel({
    required this.id,
    required this.userId,
    required this.status,
    this.submissionCount = 1,
    this.submittedAt,
    this.reviewedAt,
    this.reviewerId,
    this.rejectionReason,
    this.adminNotes,
  });

  factory TeacherVerificationModel.fromJson(Map<String, dynamic> json) {
    return TeacherVerificationModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      status: (json['status']?.toString() ?? 'PENDING').toUpperCase(),
      submissionCount: (json['submission_count'] as num?)?.toInt() ?? 1,
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString())
          : null,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString())
          : null,
      reviewerId: (json['reviewer_id'] as num?)?.toInt(),
      rejectionReason: json['rejection_reason']?.toString(),
      adminNotes: json['admin_notes']?.toString(),
    );
  }
}

class TeacherAssignedCourseModel {
  final int id;
  final String title;
  final String level;
  final String? gradeLevel;
  final String roleInCourse;
  final bool isPublished;
  final int enrolledStudentsCount;

  const TeacherAssignedCourseModel({
    required this.id,
    required this.title,
    required this.level,
    this.gradeLevel,
    this.roleInCourse = 'primary',
    this.isPublished = true,
    this.enrolledStudentsCount = 0,
  });

  factory TeacherAssignedCourseModel.fromJson(Map<String, dynamic> json) {
    return TeacherAssignedCourseModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? 'Course',
      level: json['level']?.toString() ?? 'General',
      gradeLevel: json['grade_level']?.toString(),
      roleInCourse: json['role_in_course']?.toString() ?? 'primary',
      isPublished: json['is_published'] as bool? ?? true,
      enrolledStudentsCount: (json['enrolled_students_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class TeacherPrivateProfileModel {
  final int userId;
  final String email;
  final String fullName;
  final String? username;
  final String? phone;
  final String? avatarUrl;
  final String verificationStatus;
  final String? professionalTitle;
  final String? bio;
  final String? institution;
  final String? department;
  final List<String> teachingSubjects;
  final int experienceYears;
  final String? qualifications;
  final List<String> languages;
  final bool isPublicProfileEnabled;
  final int? publicCvDocumentId;
  final TeacherVerificationModel? latestVerification;
  final List<TeacherDocumentModel> documents;
  final List<TeacherAssignedCourseModel> assignedCourses;

  const TeacherPrivateProfileModel({
    required this.userId,
    required this.email,
    required this.fullName,
    this.username,
    this.phone,
    this.avatarUrl,
    required this.verificationStatus,
    this.professionalTitle,
    this.bio,
    this.institution,
    this.department,
    this.teachingSubjects = const [],
    this.experienceYears = 0,
    this.qualifications,
    this.languages = const ['English'],
    this.isPublicProfileEnabled = true,
    this.publicCvDocumentId,
    this.latestVerification,
    this.documents = const [],
    this.assignedCourses = const [],
  });

  bool get isApproved => verificationStatus.toUpperCase() == 'APPROVED';
  bool get isPending => verificationStatus.toUpperCase() == 'PENDING';
  bool get isRejected => verificationStatus.toUpperCase() == 'REJECTED';

  factory TeacherPrivateProfileModel.fromJson(Map<String, dynamic> json) {
    return TeacherPrivateProfileModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      email: json['email']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      username: json['username']?.toString(),
      phone: json['phone']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      verificationStatus: (json['verification_status']?.toString() ?? 'PENDING').toUpperCase(),
      professionalTitle: json['professional_title']?.toString(),
      bio: json['bio']?.toString(),
      institution: json['institution']?.toString(),
      department: json['department']?.toString(),
      teachingSubjects: (json['teaching_subjects'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
      qualifications: json['qualifications']?.toString(),
      languages: (json['languages'] as List<dynamic>? ?? ['English'])
          .map((e) => e.toString())
          .toList(),
      isPublicProfileEnabled: json['is_public_profile_enabled'] as bool? ?? true,
      publicCvDocumentId: (json['public_cv_document_id'] as num?)?.toInt(),
      latestVerification: json['latest_verification'] is Map
          ? TeacherVerificationModel.fromJson(
              Map<String, dynamic>.from(json['latest_verification'] as Map),
            )
          : null,
      documents: (json['documents'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherDocumentModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      assignedCourses: (json['assigned_courses'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherAssignedCourseModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class TeacherPublicProfileModel {
  final int userId;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String? professionalTitle;
  final String? bio;
  final String? institution;
  final String? department;
  final List<String> teachingSubjects;
  final int experienceYears;
  final String? qualifications;
  final List<String> languages;
  final bool isVerifiedTeacher;
  final String verificationStatus;
  final String? publicCvDownloadUrl;
  final List<TeacherAssignedCourseModel> assignedCourses;

  const TeacherPublicProfileModel({
    required this.userId,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.professionalTitle,
    this.bio,
    this.institution,
    this.department,
    this.teachingSubjects = const [],
    this.experienceYears = 0,
    this.qualifications,
    this.languages = const ['English'],
    this.isVerifiedTeacher = false,
    this.verificationStatus = 'PENDING',
    this.publicCvDownloadUrl,
    this.assignedCourses = const [],
  });

  factory TeacherPublicProfileModel.fromJson(Map<String, dynamic> json) {
    return TeacherPublicProfileModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: json['full_name']?.toString() ?? 'Teacher',
      username: json['username']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      professionalTitle: json['professional_title']?.toString(),
      bio: json['bio']?.toString(),
      institution: json['institution']?.toString(),
      department: json['department']?.toString(),
      teachingSubjects: (json['teaching_subjects'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
      qualifications: json['qualifications']?.toString(),
      languages: (json['languages'] as List<dynamic>? ?? ['English'])
          .map((e) => e.toString())
          .toList(),
      isVerifiedTeacher: json['is_verified_teacher'] as bool? ?? false,
      verificationStatus: (json['verification_status']?.toString() ?? 'PENDING').toUpperCase(),
      publicCvDownloadUrl: json['public_cv_download_url']?.toString(),
      assignedCourses: (json['assigned_courses'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherAssignedCourseModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class TeacherDashboardData {
  final String verificationStatus;
  final bool isApproved;
  final String? rejectionReason;
  final int submissionCount;
  final int documentsCount;
  final Map<String, dynamic> profile;
  final List<TeacherAssignedCourseModel> assignedCourses;
  final List<Map<String, dynamic>> enrolledStudents;
  final int uniqueStudentsCount;
  final List<Map<String, dynamic>> studyGroups;
  final List<Map<String, dynamic>> upcomingSessions;
  final List<Map<String, dynamic>> quizzes;
  final List<Map<String, dynamic>> gradingTasks;
  final int pendingReviewsCount;
  final int unreadMessagesCount;
  final int unreadNotificationsCount;
  final List<Map<String, dynamic>> assignmentRequests;
  final Map<String, dynamic> analytics;

  const TeacherDashboardData({
    required this.verificationStatus,
    required this.isApproved,
    this.rejectionReason,
    this.submissionCount = 0,
    this.documentsCount = 0,
    this.profile = const {},
    this.assignedCourses = const [],
    this.enrolledStudents = const [],
    this.uniqueStudentsCount = 0,
    this.studyGroups = const [],
    this.upcomingSessions = const [],
    this.quizzes = const [],
    this.gradingTasks = const [],
    this.pendingReviewsCount = 0,
    this.unreadMessagesCount = 0,
    this.unreadNotificationsCount = 0,
    this.assignmentRequests = const [],
    this.analytics = const {},
  });

  factory TeacherDashboardData.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> mapList(dynamic raw) {
      if (raw is! List) return const [];
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }

    return TeacherDashboardData(
      verificationStatus: (json['verification_status']?.toString() ?? 'PENDING').toUpperCase(),
      isApproved: json['is_approved'] as bool? ?? false,
      rejectionReason: json['rejection_reason']?.toString(),
      submissionCount: (json['submission_count'] as num?)?.toInt() ?? 0,
      documentsCount: (json['documents_count'] as num?)?.toInt() ?? 0,
      profile: json['profile'] is Map
          ? Map<String, dynamic>.from(json['profile'] as Map)
          : const {},
      assignedCourses: mapList(json['assigned_courses'])
          .map(TeacherAssignedCourseModel.fromJson)
          .toList(),
      enrolledStudents: mapList(json['enrolled_students']),
      uniqueStudentsCount: (json['unique_students_count'] as num?)?.toInt() ?? 0,
      studyGroups: mapList(json['study_groups']),
      upcomingSessions: mapList(json['upcoming_sessions']),
      quizzes: mapList(json['quizzes']),
      gradingTasks: mapList(json['grading_tasks']),
      pendingReviewsCount: (json['pending_reviews_count'] as num?)?.toInt() ?? 0,
      unreadMessagesCount: (json['unread_messages_count'] as num?)?.toInt() ?? 0,
      unreadNotificationsCount: (json['unread_notifications_count'] as num?)?.toInt() ?? 0,
      assignmentRequests: mapList(json['assignment_requests']),
      analytics: json['analytics'] is Map
          ? Map<String, dynamic>.from(json['analytics'] as Map)
          : const {},
    );
  }
}

class TeacherRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  TeacherRepository(this._apiClient, this._storage);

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

  Future<TeacherDashboardData> getDashboard() async {
    try {
      final res = await _apiClient.dio.get('/teachers/me/dashboard');
      return TeacherDashboardData.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load teacher dashboard.'));
    }
  }

  Future<TeacherPrivateProfileModel> getMyProfile() async {
    try {
      final res = await _apiClient.dio.get('/teachers/me/profile');
      return TeacherPrivateProfileModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load teacher profile.'));
    }
  }

  Future<TeacherPrivateProfileModel> updateMyProfile({
    String? fullName,
    String? username,
    String? phone,
    String? professionalTitle,
    String? bio,
    String? institution,
    String? department,
    List<String>? teachingSubjects,
    int? experienceYears,
    String? qualifications,
    List<String>? languages,
    bool? isPublicProfileEnabled,
  }) async {
    try {
      final res = await _apiClient.dio.put('/teachers/me/profile', data: {
        if (fullName != null) 'full_name': fullName.trim(),
        if (username != null) 'username': username.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (professionalTitle != null) 'professional_title': professionalTitle.trim(),
        if (bio != null) 'bio': bio.trim(),
        if (institution != null) 'institution': institution.trim(),
        if (department != null) 'department': department.trim(),
        if (teachingSubjects != null) 'teaching_subjects': teachingSubjects,
        if (experienceYears != null) 'experience_years': experienceYears,
        if (qualifications != null) 'qualifications': qualifications.trim(),
        if (languages != null) 'languages': languages,
        if (isPublicProfileEnabled != null) 'is_public_profile_enabled': isPublicProfileEnabled,
      });
      return TeacherPrivateProfileModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update teacher profile.'));
    }
  }

  Future<TeacherDocumentModel> uploadDocument({
    required String filePath,
    required String filename,
    String docType = 'cv',
  }) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: filename),
        'doc_type': docType,
      });
      final res = await _apiClient.dio.post(
        '/teachers/me/documents',
        data: form,
        options: Options(contentType: 'multipart/form-data'),
      );
      return TeacherDocumentModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to upload verification document.'));
    }
  }

  Future<void> deleteDocument(int docId) async {
    try {
      await _apiClient.dio.delete('/teachers/me/documents/$docId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not delete document.'));
    }
  }

  Future<TeacherPrivateProfileModel> resubmitVerification({String? note}) async {
    try {
      final res = await _apiClient.dio.post('/teachers/me/resubmit', data: {
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });
      return TeacherPrivateProfileModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not resubmit verification request.'));
    }
  }

  Future<TeacherPublicProfileModel> getPublicProfile(int teacherId) async {
    try {
      final res = await _apiClient.dio.get('/teachers/$teacherId/public-profile');
      return TeacherPublicProfileModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Teacher profile unavailable.'));
    }
  }

  Future<List<Map<String, dynamic>>> listCoursesCatalog() async {
    try {
      final res = await _apiClient.dio.get('/courses/');
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load course catalog.'));
    }
  }

  Future<List<Map<String, dynamic>>> getMyAssignedCourses() async {
    try {
      final res = await _apiClient.dio.get('/courses/assigned/mine');
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load assigned courses.'));
    }
  }

  Future<List<Map<String, dynamic>>> getCourseStudents(int courseId) async {
    try {
      final res = await _apiClient.dio.get('/courses/$courseId/students');
      final list = res.data as List<dynamic>;
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load enrolled students.'));
    }
  }

  Future<void> requestCourseAssignment(int courseId, {required String reason}) async {
    try {
      await _apiClient.dio.post(
        '/courses/$courseId/request-assignment',
        data: {'reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not submit course assignment request.'));
    }
  }

  Future<void> reportContentIssue({
    String reportType = 'course_issue',
    int? courseId,
    int? videoId,
    required String reason,
    String? details,
  }) async {
    try {
      await _apiClient.dio.post('/courses/report-issue', data: {
        'report_type': reportType,
        if (courseId != null) 'course_id': courseId,
        if (videoId != null) 'video_id': videoId,
        'reason': reason.trim(),
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not submit issue report.'));
    }
  }

  Future<Map<String, String>> getAuthHeaders() async {
    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return const {};
    return {'Authorization': 'Bearer $token'};
  }

  Future<String> downloadProtectedDocument(String downloadUrl, String filename) async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final targetDir = Directory('${docsDir.path}/smartlearn_teacher_docs');
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final destPath = '${targetDir.path}/${DateTime.now().millisecondsSinceEpoch}_$safeName';
      final resolved = ApiClient.resolveMediaUrl(downloadUrl) ?? downloadUrl;
      await _apiClient.dio.download(resolved, destPath);
      return destPath;
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to download protected document.'));
    }
  }
}
