import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

export 'package:smartlearn_ai/features/academic/data/academic_repository.dart'
    show
        AcademicRepository,
        academicRepositoryProvider,
        EducationLevelModel,
        GradeModel,
        StreamModel,
        SubjectModel,
        InstitutionModel,
        FacultyModel,
        DepartmentModel,
        AcademicYearModel,
        SemesterHierarchyModel,
        LibraryCourseModel,
        GradingScaleModel,
        AssessmentItemModel,
        SubjectAssessmentResult,
        SemesterGpaResult,
        AcademicRecordSummary,
        AcademicSemesterModel,
        WhatIfResultModel;

final educationLevelsProvider = FutureProvider<List<EducationLevelModel>>((ref) async {
  return ref.watch(academicRepositoryProvider).getEducationLevels();
});

final gradingScalesProvider = FutureProvider.family<List<GradingScaleModel>, String>((ref, scope) async {
  return ref.watch(academicRepositoryProvider).getGradingScales(scope: scope);
});

final academicRecordsProvider = FutureProvider<List<AcademicRecordSummary>>((ref) async {
  return ref.watch(academicRepositoryProvider).getRecords();
});
