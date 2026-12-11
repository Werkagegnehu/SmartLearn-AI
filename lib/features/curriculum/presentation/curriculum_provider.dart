import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';

final selectedGradeFilterProvider = StateProvider<String>((ref) => 'Grade 12');
final selectedStreamFilterProvider = StateProvider<String>((ref) => 'Natural Science');
final subjectSearchFilterProvider = StateProvider<String>((ref) => '');
final subjectHasContentOnlyProvider = StateProvider<bool>((ref) => false);

final curriculumGradesProvider = FutureProvider<List<CurriculumGradeSummary>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getGrades();
});

final curriculumStreamsProvider = FutureProvider<List<CurriculumStreamSummary>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getStreams();
});

final curriculumVersionsProvider = FutureProvider<List<CurriculumVersionModel>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getVersions();
});

final curriculumSubjectsProvider = FutureProvider<List<CurriculumSubjectModel>>((ref) async {
  final repo = ref.watch(curriculumRepositoryProvider);
  final grade = ref.watch(selectedGradeFilterProvider);
  final stream = ref.watch(selectedStreamFilterProvider);
  final search = ref.watch(subjectSearchFilterProvider);
  final hasContentOnly = ref.watch(subjectHasContentOnlyProvider);

  if (grade == 'University') {
    return repo.getSubjects(gradeLevel: 'University', search: search, hasContentOnly: hasContentOnly);
  }
  final effectiveStream = (grade == 'Grade 11' || grade == 'Grade 12') ? stream : null;
  return repo.getSubjects(
    gradeLevel: grade,
    stream: effectiveStream,
    search: search,
    hasContentOnly: hasContentOnly,
  );
});

final curriculumContinueLearningProvider = FutureProvider<List<CurriculumContinueItem>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getContinueLearning();
});

final universityCoursesProvider = FutureProvider<List<UniversityCourseModel>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getUniversityCourses();
});

final subjectDetailProvider = FutureProvider.family<Map<String, dynamic>, int>((ref, subjectId) async {
  return ref.watch(curriculumRepositoryProvider).getSubjectDetail(subjectId);
});

final curriculumLessonDetailProvider = FutureProvider.family<CurriculumLessonModel, int>((ref, lessonId) async {
  return ref.watch(curriculumRepositoryProvider).getLessonDetail(lessonId);
});

final tvetSectorsProvider = FutureProvider<List<TvetSectorModel>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getTvetSectors();
});

final curriculumSearchQueryProvider = StateProvider<String>((ref) => '');

final unifiedSearchResultsProvider = FutureProvider<List<UnifiedSearchResultModel>>((ref) async {
  final query = ref.watch(curriculumSearchQueryProvider);
  if (query.trim().isEmpty) return [];
  return ref.watch(curriculumRepositoryProvider).searchCurriculum(query);
});

final subjectEnrollmentProvider = FutureProvider.family<SubjectEnrollmentStatusModel, int>((ref, subjectId) async {
  return ref.watch(curriculumRepositoryProvider).getSubjectEnrollmentStatus(subjectId);
});

final myCurriculumEnrollmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).getMyEnrollments();
});

final adminCurriculumCoverageProvider = FutureProvider<CurriculumCoverageReport>((ref) async {
  return ref.watch(curriculumRepositoryProvider).adminGetCoverageReport();
});

final adminCurriculumSubjectsProvider = FutureProvider<List<CurriculumSubjectModel>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).adminListSubjects();
});

final adminCurriculumAuditLogsProvider = FutureProvider<List<CurriculumAuditLogItem>>((ref) async {
  return ref.watch(curriculumRepositoryProvider).adminGetAuditLogs();
});
