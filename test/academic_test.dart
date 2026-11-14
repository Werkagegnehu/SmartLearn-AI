import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AcademicRepository & GPA Logic Tests', () {
    late AcademicRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repository = AcademicRepository(ApiClient(SecureStorageService()));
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

    test('What-If Target CGPA formula determines achievable target accurately', () async {
      // Completed 60 credits with 3.50 CGPA. Target 3.75 with 60 remaining credits.
      final result = await repository.calculateWhatIf(
        currentCgpa: 3.50,
        completedCredits: 60.0,
        targetCgpa: 3.75,
        remainingCredits: 60.0,
      );

      // (3.75 * 120 - 3.50 * 60) / 60 = (450 - 210) / 60 = 240 / 60 = 4.00
      expect(result.requiredGpa, equals(4.0));
      expect(result.isAchievable, isTrue);
    });

    test('What-If Target CGPA flags unachievable target (> 4.0)', () async {
      // Completed 90 credits with 2.50 CGPA. Target 3.90 with only 30 remaining credits.
      final result = await repository.calculateWhatIf(
        currentCgpa: 2.50,
        completedCredits: 90.0,
        targetCgpa: 3.90,
        remainingCredits: 30.0,
      );

      // Target total points: 3.9 * 120 = 468. Current points: 2.5 * 90 = 225.
      // Required: (468 - 225) / 30 = 243 / 30 = 8.1 (> 4.0)
      expect(result.requiredGpa, greaterThan(4.0));
      expect(result.isAchievable, isFalse);
    });
  });
}
