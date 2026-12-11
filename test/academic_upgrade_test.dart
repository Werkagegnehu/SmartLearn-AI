/// test/academic_upgrade_test.dart
///
/// Unit tests for the academic calculator upgrade.
/// Tests model serialization and business logic (no network calls).

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  // ─── SubjectAssessmentResult serialization ─────────────────────────────────

  group('SubjectAssessmentResult.fromJson', () {
    test('maps weighted_percentage and subject_name correctly', () {
      final json = {
        'subject_name': 'Mathematics',
        'grade_level': '9',
        'stream': null,
        'weighted_percentage': 82.5,
        'completed_weight': 100.0,
        'remaining_weight': 0.0,
        'total_obtained_marks': 165.0,
        'total_max_marks': 200.0,
        'is_final': true,
        'is_passing': true,
        'passing_percentage': 50.0,
        'assessment_detail': [],
      };
      final model = SubjectAssessmentResult.fromJson(json);
      expect(model.subjectName, equals('Mathematics'));
      expect(model.weightedPercentage, closeTo(82.5, 0.001));
      expect(model.isFinal, isTrue);
      expect(model.isPassing, isTrue);
    });

    test('handles null stream gracefully', () {
      final json = {
        'subject_name': 'History',
        'grade_level': '10',
        'stream': null,
        'weighted_percentage': 74.0,
        'completed_weight': 100.0,
        'remaining_weight': 0.0,
        'total_obtained_marks': 74.0,
        'total_max_marks': 100.0,
        'is_final': false,
        'is_passing': true,
        'passing_percentage': 50.0,
        'assessment_detail': [],
      };
      final model = SubjectAssessmentResult.fromJson(json);
      expect(model.stream, isNull);
      expect(model.isFinal, isFalse);
    });

    test('preparatory stream parsed correctly', () {
      final json = {
        'subject_name': 'Physics',
        'grade_level': '12',
        'stream': 'natural_science',
        'weighted_percentage': 78.0,
        'completed_weight': 100.0,
        'remaining_weight': 0.0,
        'total_obtained_marks': 78.0,
        'total_max_marks': 100.0,
        'is_final': true,
        'is_passing': true,
        'passing_percentage': 50.0,
        'assessment_detail': [],
      };
      final model = SubjectAssessmentResult.fromJson(json);
      expect(model.stream, equals('natural_science'));
      expect(model.gradeLevel, equals('12'));
    });
  });

  // ─── SemesterGpaResult serialization ──────────────────────────────────────

  group('SemesterGpaResult.fromJson', () {
    test('maps semester_gpa and gpa_credits correctly', () {
      final json = {
        'semester_name': 'Fall 2025',
        'academic_year': '2025/2026',
        'attempted_credits': 9.0,
        'gpa_credits': 7.0,
        'earned_credits': 7.0,
        'total_grade_points': 24.99,
        'semester_gpa': 3.57,
        'course_details': [],
      };
      final model = SemesterGpaResult.fromJson(json);
      expect(model.semesterGpa, closeTo(3.57, 0.01));
      expect(model.gpaCredits, closeTo(7.0, 0.01));
      // Withdrawn course not counted → attempted != gpa_credits
      expect(model.attemptedCredits, closeTo(9.0, 0.01));
    });
  });

  // ─── AcademicRecordSummary serialization ──────────────────────────────────

  group('AcademicRecordSummary.fromJson', () {
    test('maps id, title, status correctly', () {
      final json = {
        'id': 42,
        'title': 'Grade 11 NS — Sem 1',
        'level_type': 'preparatory',
        'academic_year_label': '2025/2026',
        'term_or_semester_label': 'Semester 1',
        'status': 'finalized',
        'is_official': false,
        'subject_count': 5,
        'semester_count': 0,
      };
      final model = AcademicRecordSummary.fromJson(json);
      expect(model.id, equals(42));
      expect(model.title, equals('Grade 11 NS — Sem 1'));
      expect(model.status, equals('finalized'));
      expect(model.levelType, equals('preparatory'));
    });

    test('defaults missing status to draft', () {
      final json = {
        'id': 1,
        'level_type': 'high_school',
        'academic_year_label': '2024/2025',
        'term_or_semester_label': 'Term 1',
        'is_official': false,
        'subject_count': 3,
        'semester_count': 0,
      };
      final model = AcademicRecordSummary.fromJson(json);
      expect(model.status, equals('draft'));
      expect(model.title, equals(''));
    });
  });

  // ─── WhatIfResultModel serialization (GPA Target Planner) ─────────────────

  group('WhatIfResultModel.fromJson', () {
    test('achievable maps required_future_gpa and feasibility_status', () {
      final json = {
        'required_future_gpa': 4.0,
        'current_cgpa': 3.50,
        'max_possible_cgpa': 3.75,
        'feasibility_status': 'achievable',
        'status_message': 'Target is achievable.',
      };
      final model = WhatIfResultModel.fromJson(json);
      expect(model.requiredFutureGpa, closeTo(4.0, 0.001));
      expect(model.feasibilityStatus, equals('achievable'));
      expect(model.currentCgpa, closeTo(3.50, 0.001));
    });

    test('unachievable: required_future_gpa > 4.0', () {
      final json = {
        'required_future_gpa': 8.1,
        'current_cgpa': 2.50,
        'max_possible_cgpa': 2.90,
        'feasibility_status': 'unachievable',
        'status_message': 'Target not achievable with the remaining credits.',
      };
      final model = WhatIfResultModel.fromJson(json);
      expect(model.requiredFutureGpa!, greaterThan(4.0));
      expect(model.feasibilityStatus, equals('unachievable'));
    });

    test('null required_future_gpa when already achieved', () {
      final json = {
        'required_future_gpa': null,
        'current_cgpa': 3.90,
        'max_possible_cgpa': 4.0,
        'feasibility_status': 'achieved',
        'status_message': 'Already achieved!',
      };
      final model = WhatIfResultModel.fromJson(json);
      expect(model.requiredFutureGpa, isNull);
      expect(model.feasibilityStatus, equals('achieved'));
    });
  });

  // ─── AcademicSemesterModel backward-compat ────────────────────────────────

  group('AcademicSemesterModel.fromJson (legacy)', () {
    test('reads gpa field (not semester_gpa)', () {
      final json = {
        'id': 10,
        'semester_name': 'Spring 2025',
        'academic_year': '2024/2025',
        'gpa': 3.57,
        'total_credits': 7.0,
      };
      final model = AcademicSemesterModel.fromJson(json);
      expect(model.gpa, closeTo(3.57, 0.01));
      expect(model.totalCredits, closeTo(7.0, 0.01));
    });

    test('falls back to semester_gpa if gpa null', () {
      final json = {
        'id': 11,
        'semester_name': 'Fall 2024',
        'academic_year': '2024/2025',
        'semester_gpa': 3.20,
        'total_credits': 15.0,
      };
      final model = AcademicSemesterModel.fromJson(json);
      expect(model.gpa, closeTo(3.20, 0.01));
    });
  });

  // ─── Assessment weight calculation logic ──────────────────────────────────

  group('Assessment weighted percentage calculation logic', () {
    test('sum of (obtained/max * weight) for all assessments', () {
      // Midterm: 72/100 * 30 = 21.6
      // Final: 85/100 * 40 = 34.0
      // Assignment: 18/20 * 30 = 27.0  → Total = 82.6%
      final assessments = [
        {'obtained': 72.0, 'maximum': 100.0, 'weight': 30.0},
        {'obtained': 85.0, 'maximum': 100.0, 'weight': 40.0},
        {'obtained': 18.0, 'maximum': 20.0, 'weight': 30.0},
      ];

      double weighted = 0;
      double totalWeight = 0;
      for (final a in assessments) {
        final pct = (a['obtained']! / a['maximum']!) * 100;
        weighted += pct * (a['weight']! / 100);
        totalWeight += a['weight']!;
      }

      expect(totalWeight, closeTo(100.0, 0.001));
      expect(weighted, closeTo(82.6, 0.1));
    });

    test('target achievable when required <= 100%', () {
      // Completed: midterm 70/100 * 50% weight = 35% contribution.
      // Required = (80 - 35) / 0.50 = 90%
      const completedContribution = 35.0;
      const desiredPercentage = 80.0;
      const remainingWeight = 50.0;

      final required = (desiredPercentage - completedContribution) / (remainingWeight / 100);
      expect(required, closeTo(90.0, 0.1));
      expect(required, lessThanOrEqualTo(100.0));
    });

    test('target unachievable when required > 100%', () {
      // 7% done out of 70% weight. Desired: 95%. Remaining: 30%.
      // Required = (95 - 7) / 0.30 = 293%
      const completedContribution = 7.0;
      const desiredPercentage = 95.0;
      const remainingWeight = 30.0;

      final required = (desiredPercentage - completedContribution) / (remainingWeight / 100);
      expect(required, greaterThan(100.0));
    });
  });

  // ─── GPA Target Planner formula ───────────────────────────────────────────

  group('GPA Target Planner formula', () {
    test('achievable: required = exactly 4.0', () {
      // 3.50 CGPA × 60 credits = 210 grade-points
      // Target 3.75 × 120 = 450. Required = (450-210)/60 = 4.00
      const completedCredits = 60.0;
      const currentGradePoints = 210.0;
      const futureCredits = 60.0;
      const targetCgpa = 3.75;

      final totalCredits = completedCredits + futureCredits;
      final required = (targetCgpa * totalCredits - currentGradePoints) / futureCredits;
      expect(required, closeTo(4.0, 0.001));
      expect(required, lessThanOrEqualTo(4.0));
    });

    test('unachievable: required > 4.0', () {
      // 2.50 × 90 = 225. Target 3.90 × 120 = 468. Required = (468-225)/30 = 8.1
      const completedCredits = 90.0;
      const currentGradePoints = 225.0;
      const futureCredits = 30.0;
      const targetCgpa = 3.90;

      final totalCredits = completedCredits + futureCredits;
      final required = (targetCgpa * totalCredits - currentGradePoints) / futureCredits;
      expect(required, greaterThan(4.0));
    });
  });

  // ─── CourseGradeItem model ────────────────────────────────────────────────

  group('CourseGradeItem', () {
    test('holds required fields correctly', () {
      final item = CourseGradeItem(
        courseCode: 'CS301',
        courseName: 'Algorithms',
        creditHours: 4.0,
        letterGrade: 'A',
      );
      expect(item.courseCode, equals('CS301'));
      expect(item.creditHours, equals(4.0));
      expect(item.letterGrade, equals('A'));
    });
  });
}
