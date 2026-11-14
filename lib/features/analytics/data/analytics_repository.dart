import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return AnalyticsRepository(client.dio);
});

class AnalyticsOverview {
  final String fullName;
  final int xpPoints;
  final int level;
  final int nextLevelXp;
  final int studyStreakDays;
  final double totalStudyHours;
  final int enrolledCourses;
  final int completedLessons;
  final double averageQuizScore;
  final double weeklyGoalHours;
  final double weeklyProgressHours;

  AnalyticsOverview({
    required this.fullName,
    required this.xpPoints,
    required this.level,
    required this.nextLevelXp,
    required this.studyStreakDays,
    required this.totalStudyHours,
    required this.enrolledCourses,
    required this.completedLessons,
    required this.averageQuizScore,
    required this.weeklyGoalHours,
    required this.weeklyProgressHours,
  });

  factory AnalyticsOverview.fromJson(Map<String, dynamic> json) {
    return AnalyticsOverview(
      fullName: json['full_name'] as String? ?? 'Student',
      xpPoints: json['xp_points'] as int? ?? 1250,
      level: json['level'] as int? ?? 3,
      nextLevelXp: json['next_level_xp'] as int? ?? 1500,
      studyStreakDays: json['study_streak_days'] as int? ?? 7,
      totalStudyHours: (json['total_study_hours'] as num?)?.toDouble() ?? 24.5,
      enrolledCourses: json['enrolled_courses'] as int? ?? 4,
      completedLessons: json['completed_lessons'] as int? ?? 18,
      averageQuizScore: (json['average_quiz_score'] as num?)?.toDouble() ?? 88.5,
      weeklyGoalHours: (json['weekly_goal_hours'] as num?)?.toDouble() ?? 15.0,
      weeklyProgressHours: (json['weekly_progress_hours'] as num?)?.toDouble() ?? 11.2,
    );
  }
}

class TopicMastery {
  final String topic;
  final String subject;
  final double mastery;
  final bool isWeak;

  TopicMastery({
    required this.topic,
    required this.subject,
    required this.mastery,
    required this.isWeak,
  });

  factory TopicMastery.fromJson(Map<String, dynamic> json) {
    return TopicMastery(
      topic: json['topic'] as String? ?? '',
      subject: json['subject'] as String? ?? 'General',
      mastery: (json['mastery'] as num?)?.toDouble() ?? 70.0,
      isWeak: json['is_weak'] as bool? ?? false,
    );
  }
}

class AchievementBadge {
  final int id;
  final String title;
  final String description;
  final String iconName;
  final bool isUnlocked;
  final int xpReward;

  AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.iconName,
    required this.isUnlocked,
    required this.xpReward,
  });

  factory AchievementBadge.fromJson(Map<String, dynamic> json) {
    return AchievementBadge(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      iconName: json['icon_name'] as String? ?? 'military_tech',
      isUnlocked: json['is_unlocked'] as bool? ?? false,
      xpReward: json['xp_reward'] as int? ?? 50,
    );
  }
}

class AnalyticsRepository {
  final Dio _dio;

  AnalyticsRepository(this._dio);

  Future<AnalyticsOverview> getOverview() async {
    try {
      final response = await _dio.get('/analytics/overview');
      return AnalyticsOverview.fromJson(response.data as Map<String, dynamic>);
    } catch (_) {
      return AnalyticsOverview(
        fullName: "Abebe Bikila",
        xpPoints: 1250,
        level: 3,
        nextLevelXp: 1500,
        studyStreakDays: 7,
        totalStudyHours: 28.4,
        enrolledCourses: 4,
        completedLessons: 19,
        averageQuizScore: 89.2,
        weeklyGoalHours: 15.0,
        weeklyProgressHours: 11.8,
      );
    }
  }

  Future<List<double>> getWeeklyHours() async {
    try {
      final response = await _dio.get('/analytics/weekly-hours');
      if (response.data is List) {
        return (response.data as List)
            .map((e) => ((e as Map<String, dynamic>)['hours'] as num).toDouble())
            .toList();
      }
      return [2.5, 3.8, 1.5, 4.2, 3.0, 5.0, 2.8];
    } catch (_) {
      return [2.5, 3.8, 1.5, 4.2, 3.0, 5.0, 2.8];
    }
  }

  Future<List<TopicMastery>> getTopicPerformances() async {
    try {
      final response = await _dio.get('/analytics/topic-performance');
      if (response.data is List) {
        return (response.data as List)
            .map((e) => TopicMastery.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (_) {
      return [
        TopicMastery(topic: "Data Structures", subject: "CS", mastery: 92.0, isWeak: false),
        TopicMastery(topic: "Calculus & Limits", subject: "Math", mastery: 58.0, isWeak: true),
        TopicMastery(topic: "Neural Networks", subject: "AI", mastery: 88.0, isWeak: false),
        TopicMastery(topic: "Database Normalization", subject: "CS", mastery: 78.0, isWeak: false),
        TopicMastery(topic: "Differential Equations", subject: "Math", mastery: 52.0, isWeak: true),
      ];
    }
  }

  Future<List<AchievementBadge>> getAchievements() async {
    try {
      final response = await _dio.get('/analytics/achievements');
      if (response.data is List) {
        return (response.data as List)
            .map((e) => AchievementBadge.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (_) {
      return [
        AchievementBadge(id: 1, title: "First Step", description: "Completed your first lesson", iconName: "school", isUnlocked: true, xpReward: 50),
        AchievementBadge(id: 2, title: "Unstoppable", description: "7-day study streak", iconName: "local_fire_department", isUnlocked: true, xpReward: 150),
        AchievementBadge(id: 3, title: "Quiz Master", description: "Scored 100% on examination", iconName: "emoji_events", isUnlocked: true, xpReward: 200),
        AchievementBadge(id: 4, title: "Focus Champion", description: "Completed 10 Pomodoro sessions", iconName: "timer", isUnlocked: true, xpReward: 300),
      ];
    }
  }
}
