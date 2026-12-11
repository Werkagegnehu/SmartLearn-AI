import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';

final quizzesListProvider = FutureProvider.family<List<QuizModel>, int?>((ref, courseId) async {
  final repository = ref.watch(quizRepositoryProvider);
  return repository.getQuizzes(courseId: courseId);
});

final quizDetailProvider = FutureProvider.family<QuizModel, int>((ref, quizId) async {
  final repository = ref.watch(quizRepositoryProvider);
  return repository.getQuizDetail(quizId);
});

final myQuizAttemptsProvider = FutureProvider<List<QuizResultModel>>((ref) async {
  return ref.watch(quizRepositoryProvider).getMyAttempts();
});

final teacherQuizzesProvider = FutureProvider.family<List<TeacherQuizModel>, int?>((ref, courseId) async {
  return ref.watch(quizRepositoryProvider).getTeacherQuizzes(courseId: courseId);
});

final teacherGradingQueueProvider = FutureProvider.family<List<QuizResultModel>, String>((ref, statusFilter) async {
  return ref.watch(quizRepositoryProvider).getTeacherGradingQueue(statusFilter: statusFilter);
});
