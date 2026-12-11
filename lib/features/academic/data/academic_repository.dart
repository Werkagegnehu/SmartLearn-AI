import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

// Legacy alias kept for test/widget compatibility
class CourseGradeItem {
  String courseCode;
  String courseName;
  double creditHours;
  String letterGrade;
  CourseGradeItem({required this.courseCode, required this.courseName, required this.creditHours, required this.letterGrade});
}

// ─── Models ──────────────────────────────────────────────────────────────────

class EducationLevelModel {
  final int id;
  final String slug, name, shortName, subtitle;
  final String? description;
  final int displayOrder;
  const EducationLevelModel({required this.id, required this.slug, required this.name, required this.shortName, required this.subtitle, this.description, required this.displayOrder});
  factory EducationLevelModel.fromJson(Map<String, dynamic> j) => EducationLevelModel(id: j['id'], slug: j['slug'] ?? '', name: j['name'] ?? '', shortName: j['short_name'] ?? j['name'] ?? '', subtitle: j['subtitle'] ?? '', description: j['description'], displayOrder: j['display_order'] ?? 0);
}

class GradeModel {
  final int id;
  final String name;
  final int levelNumber;
  final int? educationLevelId;
  const GradeModel({required this.id, required this.name, required this.levelNumber, this.educationLevelId});
  factory GradeModel.fromJson(Map<String, dynamic> j) => GradeModel(id: j['id'], name: j['name'] ?? '', levelNumber: j['level_number'] ?? 0, educationLevelId: j['education_level_id']);
}

class StreamModel {
  final int id;
  final String slug, name;
  final int? educationLevelId;
  const StreamModel({required this.id, required this.slug, required this.name, this.educationLevelId});
  factory StreamModel.fromJson(Map<String, dynamic> j) => StreamModel(id: j['id'], slug: j['slug'] ?? '', name: j['name'] ?? '', educationLevelId: j['education_level_id']);
}

class SubjectModel {
  final int id;
  final String name, code, gradeLevel, stream, colorHex;
  final String? description, icon;
  final bool isCommon;
  final int? curriculumSubjectId;
  const SubjectModel({required this.id, required this.name, required this.code, required this.gradeLevel, required this.stream, required this.colorHex, this.description, this.icon, required this.isCommon, this.curriculumSubjectId});
  factory SubjectModel.fromJson(Map<String, dynamic> j) => SubjectModel(id: j['id'], name: j['name'] ?? '', code: j['code'] ?? '', gradeLevel: j['grade_level'] ?? '', stream: j['stream'] ?? '', colorHex: j['color_hex'] ?? '#4338CA', description: j['description'], icon: j['icon'], isCommon: j['is_common'] ?? false, curriculumSubjectId: j['curriculum_subject_id']);
}

class InstitutionModel {
  final int id;
  final String name, code, institutionType;
  const InstitutionModel({required this.id, required this.name, required this.code, required this.institutionType});
  factory InstitutionModel.fromJson(Map<String, dynamic> j) => InstitutionModel(id: j['id'], name: j['name'] ?? '', code: j['code'] ?? '', institutionType: j['institution_type'] ?? '');
}

class FacultyModel {
  final int id;
  final String name;
  final int institutionId;
  const FacultyModel({required this.id, required this.name, required this.institutionId});
  factory FacultyModel.fromJson(Map<String, dynamic> j) => FacultyModel(id: j['id'], name: j['name'] ?? '', institutionId: j['institution_id']);
}

class DepartmentModel {
  final int id;
  final String name;
  final int facultyId;
  const DepartmentModel({required this.id, required this.name, required this.facultyId});
  factory DepartmentModel.fromJson(Map<String, dynamic> j) => DepartmentModel(id: j['id'], name: j['name'] ?? '', facultyId: j['faculty_id']);
}

class AcademicYearModel {
  final int id;
  final String name;
  final int yearNumber, departmentId;
  const AcademicYearModel({required this.id, required this.name, required this.yearNumber, required this.departmentId});
  factory AcademicYearModel.fromJson(Map<String, dynamic> j) => AcademicYearModel(id: j['id'], name: j['name'] ?? '', yearNumber: j['year_number'] ?? 1, departmentId: j['department_id']);
}

class SemesterHierarchyModel {
  final int id;
  final String name;
  final int semesterNumber, academicYearId;
  const SemesterHierarchyModel({required this.id, required this.name, required this.semesterNumber, required this.academicYearId});
  factory SemesterHierarchyModel.fromJson(Map<String, dynamic> j) => SemesterHierarchyModel(id: j['id'], name: j['name'] ?? '', semesterNumber: j['semester_number'] ?? 1, academicYearId: j['academic_year_id']);
}

class LibraryCourseModel {
  final int id;
  final String code, title;
  final double creditHours;
  final int semesterId;
  const LibraryCourseModel({required this.id, required this.code, required this.title, required this.creditHours, required this.semesterId});
  factory LibraryCourseModel.fromJson(Map<String, dynamic> j) => LibraryCourseModel(id: j['id'], code: j['code'] ?? '', title: j['title'] ?? '', creditHours: (j['credit_hours'] ?? 3.0).toDouble(), semesterId: j['semester_id']);
}

class GradingScaleModel {
  final int id;
  final String code, name, educationLevelScope, rounding_mode, repeatPolicy;
  final double maxGradePoint, passingPercentage;
  final int roundingDecimals;
  final bool excludeWithdrawn, excludePassFail, excludeIncomplete, isDefault;
  final List<Map<String, dynamic>> boundaries;
  const GradingScaleModel({required this.id, required this.code, required this.name, required this.educationLevelScope, required this.maxGradePoint, required this.passingPercentage, required this.roundingDecimals, required this.rounding_mode, required this.repeatPolicy, required this.excludeWithdrawn, required this.excludePassFail, required this.excludeIncomplete, required this.isDefault, required this.boundaries});
  factory GradingScaleModel.fromJson(Map<String, dynamic> j) => GradingScaleModel(id: j['id'], code: j['code'] ?? '', name: j['name'] ?? '', educationLevelScope: j['education_level_scope'] ?? 'university', maxGradePoint: (j['max_grade_point'] ?? 4.0).toDouble(), passingPercentage: (j['passing_percentage'] ?? 50.0).toDouble(), roundingDecimals: j['rounding_decimals'] ?? 2, rounding_mode: j['rounding_mode'] ?? 'HALF_UP', repeatPolicy: j['repeat_policy'] ?? 'latest_counts', excludeWithdrawn: j['exclude_withdrawn'] ?? true, excludePassFail: j['exclude_pass_fail_from_gpa'] ?? true, excludeIncomplete: j['exclude_incomplete'] ?? true, isDefault: j['is_default'] ?? false, boundaries: List<Map<String, dynamic>>.from(j['boundaries'] ?? []));
}

class AssessmentItemModel {
  String name;
  String assessmentType;
  double maxMarks;
  double? obtainedMarks;
  double weight;
  bool isCompleted;
  String notes;
  AssessmentItemModel({required this.name, this.assessmentType = 'test', required this.maxMarks, this.obtainedMarks, required this.weight, this.isCompleted = true, this.notes = ''});
  Map<String, dynamic> toJson() => {'name': name, 'assessment_type': assessmentType, 'max_marks': maxMarks, 'obtained_marks': isCompleted ? obtainedMarks : null, 'weight': weight, 'is_completed': isCompleted, 'notes': notes};
}

class SubjectAssessmentResult {
  final String subjectName, gradeLevel;
  final String? stream;
  final double weightedPercentage, completedWeight, remainingWeight;
  final double totalObtained, totalMax;
  final bool isFinal;
  final double? finalPercentage;
  final bool? isPassing;
  final double passingPercentage;
  final Map<String, dynamic>? targetResult;
  final List<Map<String, dynamic>> assessmentDetail;
  final int? savedRecordId;
  const SubjectAssessmentResult({required this.subjectName, required this.gradeLevel, this.stream, required this.weightedPercentage, required this.completedWeight, required this.remainingWeight, required this.totalObtained, required this.totalMax, required this.isFinal, this.finalPercentage, this.isPassing, required this.passingPercentage, this.targetResult, required this.assessmentDetail, this.savedRecordId});
  factory SubjectAssessmentResult.fromJson(Map<String, dynamic> j) => SubjectAssessmentResult(subjectName: j['subject_name'] ?? '', gradeLevel: j['grade_level'] ?? '', stream: j['stream'], weightedPercentage: (j['weighted_percentage'] ?? 0.0).toDouble(), completedWeight: (j['completed_weight'] ?? 0.0).toDouble(), remainingWeight: (j['remaining_weight'] ?? 0.0).toDouble(), totalObtained: (j['total_obtained_marks'] ?? 0.0).toDouble(), totalMax: (j['total_max_marks'] ?? 0.0).toDouble(), isFinal: j['is_final'] ?? false, finalPercentage: j['final_percentage']?.toDouble(), isPassing: j['is_passing'], passingPercentage: (j['passing_percentage'] ?? 50.0).toDouble(), targetResult: j['target_result'], assessmentDetail: List<Map<String, dynamic>>.from(j['assessment_detail'] ?? []), savedRecordId: j['saved_record_id']);
}

class SemesterGpaResult {
  final String semesterName, academicYear;
  final double attemptedCredits, gpaCredits, earnedCredits, totalGradePoints, semesterGpa;
  final List<Map<String, dynamic>> courseDetails;
  final int? savedRecordId;
  const SemesterGpaResult({required this.semesterName, required this.academicYear, required this.attemptedCredits, required this.gpaCredits, required this.earnedCredits, required this.totalGradePoints, required this.semesterGpa, required this.courseDetails, this.savedRecordId});
  factory SemesterGpaResult.fromJson(Map<String, dynamic> j) => SemesterGpaResult(semesterName: j['semester_name'] ?? '', academicYear: j['academic_year'] ?? '', attemptedCredits: (j['attempted_credits'] ?? 0.0).toDouble(), gpaCredits: (j['gpa_credits'] ?? 0.0).toDouble(), earnedCredits: (j['earned_credits'] ?? 0.0).toDouble(), totalGradePoints: (j['total_grade_points'] ?? 0.0).toDouble(), semesterGpa: (j['semester_gpa'] ?? 0.0).toDouble(), courseDetails: List<Map<String, dynamic>>.from(j['course_details'] ?? []), savedRecordId: j['saved_record_id']);
}

class AcademicRecordSummary {
  final int id;
  final String levelType, title, academicYearLabel, termLabel, status;
  final bool isOfficial;
  final int subjectCount, semesterCount;
  const AcademicRecordSummary({required this.id, required this.levelType, required this.title, required this.academicYearLabel, required this.termLabel, required this.status, required this.isOfficial, required this.subjectCount, required this.semesterCount});
  factory AcademicRecordSummary.fromJson(Map<String, dynamic> j) => AcademicRecordSummary(id: j['id'], levelType: j['level_type'] ?? '', title: j['title'] ?? '', academicYearLabel: j['academic_year_label'] ?? '', termLabel: j['term_or_semester_label'] ?? '', status: j['status'] ?? 'draft', isOfficial: j['is_official'] ?? false, subjectCount: j['subject_count'] ?? 0, semesterCount: j['semester_count'] ?? 0);
}

// Legacy semester model (kept for profile/analytics that still use it)
class AcademicSemesterModel {
  final int id;
  final String semesterName, academicYear;
  final double? gpa;
  final double totalCredits;
  const AcademicSemesterModel({required this.id, required this.semesterName, required this.academicYear, this.gpa, required this.totalCredits});
  factory AcademicSemesterModel.fromJson(Map<String, dynamic> j) => AcademicSemesterModel(id: j['id'], semesterName: j['semester_name'] ?? '', academicYear: j['academic_year'] ?? '', gpa: (j['gpa'] ?? j['semester_gpa'])?.toDouble(), totalCredits: (j['total_credits'] ?? 0.0).toDouble());
}

class WhatIfResultModel {
  final double? requiredFutureGpa;
  final double currentCgpa, maxPossibleCgpa;
  final String feasibilityStatus, statusMessage;
  const WhatIfResultModel({this.requiredFutureGpa, required this.currentCgpa, required this.maxPossibleCgpa, required this.feasibilityStatus, required this.statusMessage});
  factory WhatIfResultModel.fromJson(Map<String, dynamic> j) => WhatIfResultModel(requiredFutureGpa: j['required_future_gpa']?.toDouble(), currentCgpa: (j['current_cgpa'] ?? 0.0).toDouble(), maxPossibleCgpa: (j['max_possible_cgpa'] ?? 0.0).toDouble(), feasibilityStatus: j['feasibility_status'] ?? 'unknown', statusMessage: j['status_message'] ?? '');
}

// ─── Repository ──────────────────────────────────────────────────────────────

final academicRepositoryProvider = Provider<AcademicRepository>((ref) {
  return AcademicRepository(ref.watch(apiClientProvider));
});

class AcademicRepository {
  final ApiClient _client;
  AcademicRepository(this._client);

  // Hierarchy
  Future<List<EducationLevelModel>> getEducationLevels() async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/levels');
      return (r.data as List).map((e) => EducationLevelModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<GradeModel>> getGrades({int? educationLevelId}) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/grades', queryParameters: educationLevelId != null ? {'education_level_id': educationLevelId} : null);
      return (r.data as List).map((e) => GradeModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<StreamModel>> getStreams({int? educationLevelId}) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/streams', queryParameters: educationLevelId != null ? {'education_level_id': educationLevelId} : null);
      return (r.data as List).map((e) => StreamModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<SubjectModel>> getSubjects({required int gradeId, int? streamId}) async {
    try {
      final params = <String, dynamic>{'grade_id': gradeId};
      if (streamId != null) params['stream_id'] = streamId;
      final r = await _client.dio.get('/academic/hierarchy/subjects', queryParameters: params);
      return (r.data as List).map((e) => SubjectModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<InstitutionModel>> getInstitutions() async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/institutions');
      return (r.data as List).map((e) => InstitutionModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<FacultyModel>> getFaculties(int institutionId) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/faculties', queryParameters: {'institution_id': institutionId});
      return (r.data as List).map((e) => FacultyModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<DepartmentModel>> getDepartments(int facultyId) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/departments', queryParameters: {'faculty_id': facultyId});
      return (r.data as List).map((e) => DepartmentModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<AcademicYearModel>> getAcademicYears(int departmentId) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/academic-years', queryParameters: {'department_id': departmentId});
      return (r.data as List).map((e) => AcademicYearModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<SemesterHierarchyModel>> getSemesters(int academicYearId) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/semesters', queryParameters: {'academic_year_id': academicYearId});
      return (r.data as List).map((e) => SemesterHierarchyModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<LibraryCourseModel>> getLibraryCourses(int semesterId) async {
    try {
      final r = await _client.dio.get('/academic/hierarchy/courses', queryParameters: {'semester_id': semesterId});
      return (r.data as List).map((e) => LibraryCourseModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<List<GradingScaleModel>> getGradingScales({int? institutionId, String? scope}) async {
    try {
      final params = <String, dynamic>{};
      if (institutionId != null) params['institution_id'] = institutionId;
      if (scope != null) params['scope'] = scope;
      final r = await _client.dio.get('/academic/grading-scales', queryParameters: params);
      return (r.data as List).map((e) => GradingScaleModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  // School subject calculator
  Future<SubjectAssessmentResult> calculateSubject({
    required String subjectName,
    required String gradeLevel,
    String? stream,
    required String academicYear,
    required String term,
    required List<AssessmentItemModel> assessments,
    double? targetPercentage,
    double passingPercentage = 50.0,
    int? gradeId,
    int? streamId,
    int? curriculumSubjectId,
    bool saveRecord = false,
  }) async {
    final r = await _client.dio.post('/academic/school/calculate', data: {
      'subject_name': subjectName,
      'grade_level': gradeLevel,
      'stream': stream,
      'academic_year': academicYear,
      'term': term,
      'assessments': assessments.map((a) => a.toJson()).toList(),
      'target_percentage': targetPercentage,
      'passing_percentage': passingPercentage,
      'grade_id': gradeId,
      'stream_id': streamId,
      'curriculum_subject_id': curriculumSubjectId,
      'save_record': saveRecord,
    });
    return SubjectAssessmentResult.fromJson(r.data);
  }

  // University GPA
  Future<SemesterGpaResult> calculateSemesterGpa({
    required String semesterName,
    required String academicYear,
    required List<Map<String, dynamic>> courses,
    int? gradingScaleId,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    bool saveRecord = false,
  }) async {
    final r = await _client.dio.post('/academic/university/semester-gpa', data: {
      'semester_name': semesterName,
      'academic_year': academicYear,
      'courses': courses,
      'grading_scale_id': gradingScaleId,
      'institution_id': institutionId,
      'faculty_id': facultyId,
      'department_id': departmentId,
      'academic_year_id': academicYearId,
      'semester_id': semesterId,
      'save_record': saveRecord,
    });
    return SemesterGpaResult.fromJson(r.data);
  }

  Future<Map<String, dynamic>> calculateCgpa(List<Map<String, dynamic>> semResults) async {
    final r = await _client.dio.post('/academic/university/cgpa', data: {'semester_results': semResults});
    return r.data;
  }

  Future<WhatIfResultModel> calculateGpaTarget({
    required double completedCredits,
    required double currentGradePoints,
    required double futureCredits,
    required double targetCgpa,
    double maxGradePoint = 4.0,
    int? gradingScaleId,
  }) async {
    final r = await _client.dio.post('/academic/university/gpa-target', data: {
      'current_earned_gpa_credits': completedCredits,
      'current_grade_points': currentGradePoints,
      'future_credits': futureCredits,
      'target_cgpa': targetCgpa,
      'max_grade_point': maxGradePoint,
      'grading_scale_id': gradingScaleId,
    });
    return WhatIfResultModel.fromJson(r.data);
  }

  // Records
  Future<List<AcademicRecordSummary>> getRecords({String? levelType}) async {
    try {
      final params = levelType != null ? {'level_type': levelType} : null;
      final r = await _client.dio.get('/academic/records', queryParameters: params);
      return (r.data as List).map((e) => AcademicRecordSummary.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<void> archiveRecord(int recordId) async {
    await _client.dio.post('/academic/records/$recordId/archive', data: {'confirm': true});
  }

  Future<void> deleteRecord(int recordId) async {
    await _client.dio.delete('/academic/records/$recordId');
  }

  Future<Uint8List> exportRecordPdf(int recordId) async {
    final r = await _client.dio.get('/academic/records/$recordId/export-pdf', options: dio_options_bytes());
    return r.data as Uint8List;
  }

  // Legacy semesters (backward compat)
  Future<List<AcademicSemesterModel>> getSemestersLegacy() async {
    try {
      final r = await _client.dio.get('/academic/semesters');
      return (r.data as List).map((e) => AcademicSemesterModel.fromJson(e)).toList();
    } catch (_) { return []; }
  }

  Future<AcademicSemesterModel> saveSemesterLegacy({required String name, required String year, required List<Map<String, dynamic>> courses}) async {
    final r = await _client.dio.post('/academic/semesters', data: {'semester_name': name, 'academic_year': year, 'courses': courses});
    return AcademicSemesterModel.fromJson(r.data);
  }
}

// dio_options_bytes helper
Options dio_options_bytes() => Options(responseType: ResponseType.bytes);
