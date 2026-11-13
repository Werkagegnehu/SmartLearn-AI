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
