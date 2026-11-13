import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';

final coursesListProvider = FutureProvider.family<List<CourseModel>, String?>((ref, searchQuery) async {
  final repository = ref.watch(courseRepositoryProvider);
  return repository.getCourses(search: searchQuery);
});

final courseDetailProvider = FutureProvider.family<CourseModel, int>((ref, courseId) async {
  final repository = ref.watch(courseRepositoryProvider);
  return repository.getCourseDetail(courseId);
});
