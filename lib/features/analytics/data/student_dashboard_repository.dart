import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final studentDashboardRepositoryProvider = Provider<StudentDashboardRepository>((ref) {
  return StudentDashboardRepository(ref.watch(apiClientProvider));
});

final studentDashboardProvider = FutureProvider<StudentDashboardModel>((ref) async {
  return ref.watch(studentDashboardRepositoryProvider).getStudentDashboard();
});

class StudentOverviewStats {
  final double gpa;
  final int xpPoints;
  final int level;
  final int nextLevelXp;
  final int studyStreakDays;
  final double totalStudyHours;
  final int enrolledCoursesCount;
  final int completedLessonsCount;
  final double averageQuizScore;
  final double weeklyGoalHours;
  final double weeklyProgressHours;

  const StudentOverviewStats({
    this.gpa = 0.0,
    this.xpPoints = 0,
    this.level = 1,
    this.nextLevelXp = 500,
    this.studyStreakDays = 0,
    this.totalStudyHours = 0.0,
    this.enrolledCoursesCount = 0,
    this.completedLessonsCount = 0,
    this.averageQuizScore = 0.0,
    this.weeklyGoalHours = 15.0,
    this.weeklyProgressHours = 0.0,
  });

  factory StudentOverviewStats.fromJson(Map<String, dynamic> json) {
    return StudentOverviewStats(
      gpa: (json['gpa'] as num?)?.toDouble() ?? 0.0,
      xpPoints: (json['xp_points'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      nextLevelXp: (json['next_level_xp'] as num?)?.toInt() ?? 500,
      studyStreakDays: (json['study_streak_days'] as num?)?.toInt() ?? 0,
      totalStudyHours: (json['total_study_hours'] as num?)?.toDouble() ?? 0.0,
      enrolledCoursesCount: (json['enrolled_courses'] as num?)?.toInt() ?? 0,
      completedLessonsCount: (json['completed_lessons'] as num?)?.toInt() ?? 0,
      averageQuizScore: (json['average_quiz_score'] as num?)?.toDouble() ?? 0.0,
      weeklyGoalHours: (json['weekly_goal_hours'] as num?)?.toDouble() ?? 15.0,
      weeklyProgressHours: (json['weekly_progress_hours'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class StudentDashboardModel {
  final StudentOverviewStats overview;
  final int unreadNotificationsCount;
  final int unreadMessagesCount;
  final List<Map<String, dynamic>> enrolledCourses;
  final List<Map<String, dynamic>> studyGroups;
  final List<Map<String, dynamic>> upcomingClasses;
  final List<Map<String, dynamic>> pendingQuizzes;
  final List<Map<String, dynamic>> recentMessages;
  final List<Map<String, dynamic>> recommendations;

  const StudentDashboardModel({
    this.overview = const StudentOverviewStats(),
    this.unreadNotificationsCount = 0,
    this.unreadMessagesCount = 0,
    this.enrolledCourses = const [],
    this.studyGroups = const [],
    this.upcomingClasses = const [],
    this.pendingQuizzes = const [],
    this.recentMessages = const [],
    this.recommendations = const [],
  });

  factory StudentDashboardModel.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> mapList(dynamic raw) {
      if (raw is! List) return const [];
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }

    return StudentDashboardModel(
      overview: json['overview'] is Map
          ? StudentOverviewStats.fromJson(Map<String, dynamic>.from(json['overview'] as Map))
          : const StudentOverviewStats(),
      unreadNotificationsCount: (json['unread_notifications_count'] as num?)?.toInt() ?? 0,
      unreadMessagesCount: (json['unread_messages_count'] as num?)?.toInt() ?? 0,
      enrolledCourses: mapList(json['enrolled_courses']),
      studyGroups: mapList(json['study_groups']),
      upcomingClasses: mapList(json['upcoming_classes']),
      pendingQuizzes: mapList(json['pending_quizzes']),
      recentMessages: mapList(json['recent_messages']),
      recommendations: mapList(json['recommendations']),
    );
  }
}

class StudentDashboardRepository {
  final ApiClient _apiClient;

  StudentDashboardRepository(this._apiClient);

  Future<StudentDashboardModel> getStudentDashboard() async {
    try {
      final res = await _apiClient.dio.get('/analytics/student-dashboard');
      return StudentDashboardModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      final detail = e.response?.data is Map ? (e.response!.data as Map)['detail'] : null;
      throw Exception(detail?.toString() ?? 'Could not load student dashboard.');
    }
  }
}
