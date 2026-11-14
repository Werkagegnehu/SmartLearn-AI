import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/analytics/data/analytics_repository.dart';

final analyticsOverviewProvider = FutureProvider<AnalyticsOverview>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getOverview();
});

final weeklyStudyHoursProvider = FutureProvider<List<double>>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getWeeklyHours();
});

final topicPerformancesProvider = FutureProvider<List<TopicMastery>>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getTopicPerformances();
});

final achievementsProvider = FutureProvider<List<AchievementBadge>>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getAchievements();
});
