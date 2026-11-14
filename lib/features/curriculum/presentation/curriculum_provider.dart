import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';

final selectedGradeFilterProvider = StateProvider<String>((ref) => 'Grade 12');
final selectedStreamFilterProvider = StateProvider<String>((ref) => 'Natural Science');

final curriculumSubjectsProvider = FutureProvider<List<CurriculumSubjectModel>>((ref) async {
  final repo = ref.watch(curriculumRepositoryProvider);
  final grade = ref.watch(selectedGradeFilterProvider);
  final stream = ref.watch(selectedStreamFilterProvider);

  if (grade == 'University') {
    return repo.getSubjects(gradeLevel: 'University');
  }
  return repo.getSubjects(gradeLevel: grade, stream: stream);
});

final universityCoursesProvider = FutureProvider<List<UniversityCourseModel>>((ref) async {
  final repo = ref.watch(curriculumRepositoryProvider);
  return repo.getUniversityCourses();
});

final subjectDetailProvider = FutureProvider.family<Map<String, dynamic>, int>((ref, subjectId) async {
  final repo = ref.watch(curriculumRepositoryProvider);
  return repo.getSubjectDetail(subjectId);
});
