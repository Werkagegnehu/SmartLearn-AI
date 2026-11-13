import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/planner/data/study_repository.dart';

final studyTasksProvider = FutureProvider<List<StudyTaskModel>>((ref) async {
  final repo = ref.watch(studyRepositoryProvider);
  return repo.getTasks();
});

final flashcardDecksProvider = FutureProvider<List<FlashcardDeckModel>>((ref) async {
  final repo = ref.watch(studyRepositoryProvider);
  return repo.getDecks();
});
