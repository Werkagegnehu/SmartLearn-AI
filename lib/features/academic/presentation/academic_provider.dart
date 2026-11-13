import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

final semestersListProvider = FutureProvider<List<SemesterModel>>((ref) async {
  final repository = ref.watch(academicRepositoryProvider);
  return repository.getSemesters();
});
