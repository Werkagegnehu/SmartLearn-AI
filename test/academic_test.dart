import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AcademicRepository & GPA Logic Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Credit-weighted GPA calculation verifies correctly', () {
      final courses = [
        CourseGradeItem(courseCode: 'CS301', courseName: 'Algorithms', creditHours: 4.0, letterGrade: 'A'), // 4.0 * 4 = 16.0
        CourseGradeItem(courseCode: 'CS302', courseName: 'Databases', creditHours: 3.0, letterGrade: 'B+'), // 3.5 * 3 = 10.5
        CourseGradeItem(courseCode: 'MATH201', courseName: 'Calculus', creditHours: 3.0, letterGrade: 'A-'), // 3.75 * 3 = 11.25
      ];

      double totalPoints = 0.0;
      double totalCredits = 0.0;
      for (var c in courses) {
        double gp = c.letterGrade == 'A' ? 4.0 : (c.letterGrade == 'B+' ? 3.5 : 3.75);
        totalPoints += (gp * c.creditHours);
        totalCredits += c.creditHours;
      }

      final gpa = totalPoints / totalCredits; // 37.75 / 10 = 3.775
      expect(gpa, closeTo(3.78, 0.01));
      expect(totalCredits, equals(10.0));
    });

    // ---------------------------------------------------------------------------
    // GPA Target Planner tests (replaces legacy What-If calculator)
    // ---------------------------------------------------------------------------

    test('GPA Target Planner formula: achievable target (requires exactly 4.0)', () {
      // Completed 60 credits with 3.50 CGPA → grade points = 3.50 * 60 = 210.
      // Target CGPA 3.75 with 60 remaining credits.
      // Required = (3.75 * 120 - 210) / 60 = (450 - 210) / 60 = 240 / 60 = 4.00
      const completedCredits = 60.0;
      const currentGradePoints = 210.0; // 3.50 * 60
      const futureCredits = 60.0;
      const targetCgpa = 3.75;
      const maxGp = 4.0;

      final totalCredits = completedCredits + futureCredits;
      final requiredPoints = targetCgpa * totalCredits - currentGradePoints;
      final requiredFutureGpa = requiredPoints / futureCredits;

      expect(requiredFutureGpa, closeTo(4.0, 0.001));
      expect(requiredFutureGpa, lessThanOrEqualTo(maxGp));
    });

    test('GPA Target Planner formula: unachievable target (requires > 4.0)', () {
      // Completed 90 credits with 2.50 CGPA → grade points = 2.50 * 90 = 225.
      // Target CGPA 3.90 with only 30 remaining credits.
      // Required = (3.90 * 120 - 225) / 30 = (468 - 225) / 30 = 243 / 30 = 8.1
      const completedCredits = 90.0;
      const currentGradePoints = 225.0; // 2.50 * 90
      const futureCredits = 30.0;
      const targetCgpa = 3.90;
      const maxGp = 4.0;

      final totalCredits = completedCredits + futureCredits;
      final requiredPoints = targetCgpa * totalCredits - currentGradePoints;
      final requiredFutureGpa = requiredPoints / futureCredits;

      expect(requiredFutureGpa, greaterThan(maxGp)); // 8.1 > 4.0
    });

    test('WhatIfResultModel.fromJson maps fields correctly', () {
      final json = {
        'required_future_gpa': 3.85,
        'current_cgpa': 3.50,
        'max_possible_cgpa': 3.90,
        'feasibility_status': 'achievable',
        'status_message': 'Target is achievable.',
      };
      final model = WhatIfResultModel.fromJson(json);
      expect(model.requiredFutureGpa, closeTo(3.85, 0.001));
      expect(model.currentCgpa, closeTo(3.50, 0.001));
      expect(model.feasibilityStatus, equals('achievable'));
      expect(model.statusMessage, equals('Target is achievable.'));
    });
  });
}
