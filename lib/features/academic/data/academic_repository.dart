import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final academicRepositoryProvider = Provider<AcademicRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AcademicRepository(apiClient);
});

class CourseGradeItem {
  final String courseCode;
  final String courseName;
  final double creditHours;
  final String letterGrade;

  CourseGradeItem({
    required this.courseCode,
    required this.courseName,
    required this.creditHours,
    required this.letterGrade,
  });
}

class SemesterModel {
  final int id;
  final String semesterName;
  final String academicYear;
  final double gpa;
  final double totalCredits;

  SemesterModel({
    required this.id,
    required this.semesterName,
    required this.academicYear,
    required this.gpa,
    required this.totalCredits,
  });

  factory SemesterModel.fromJson(Map<String, dynamic> json) {
    return SemesterModel(
      id: json['id'],
      semesterName: json['semester_name'],
      academicYear: json['academic_year'] ?? '2025/2026',
      gpa: (json['gpa'] as num?)?.toDouble() ?? 0.0,
      totalCredits: (json['total_credits'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class WhatIfResultModel {
  final double targetCgpa;
  final double requiredGpa;
  final bool isAchievable;
  final String explanation;

  WhatIfResultModel({
    required this.targetCgpa,
    required this.requiredGpa,
    required this.isAchievable,
    required this.explanation,
  });

  factory WhatIfResultModel.fromJson(Map<String, dynamic> json) {
    return WhatIfResultModel(
      targetCgpa: (json['target_cgpa'] as num?)?.toDouble() ?? 0.0,
      requiredGpa: (json['required_gpa'] as num?)?.toDouble() ?? 0.0,
      isAchievable: json['is_achievable'] ?? true,
      explanation: json['explanation'] ?? '',
    );
  }
}

class AcademicRepository {
  final ApiClient _apiClient;

  AcademicRepository(this._apiClient);

  Future<List<SemesterModel>> getSemesters() async {
    try {
      final response = await _apiClient.dio.get('/academic/semesters');
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((s) => SemesterModel.fromJson(s as Map<String, dynamic>)).toList();
      }
      return _getMockSemesters();
    } catch (_) {
      return _getMockSemesters();
    }
  }

  List<SemesterModel> _getMockSemesters() {
    return [
      SemesterModel(id: 1, semesterName: 'Fall 2024', academicYear: '2024/2025', gpa: 3.80, totalCredits: 18.0),
      SemesterModel(id: 2, semesterName: 'Spring 2025', academicYear: '2024/2025', gpa: 3.90, totalCredits: 16.0),
    ];
  }

  Future<SemesterModel> saveSemester({
    required String semesterName,
    required String academicYear,
    required List<CourseGradeItem> courses,
  }) async {
    try {
      final payload = {
        'semester_name': semesterName,
        'academic_year': academicYear,
        'courses': courses.map((c) => {
          'course_code': c.courseCode,
          'course_name': c.courseName,
          'credit_hours': c.creditHours,
          'letter_grade': c.letterGrade,
        }).toList(),
      };
      final response = await _apiClient.dio.post('/academic/semesters', data: payload);
      return SemesterModel.fromJson(response.data);
    } on DioException catch (_) {
      double totalPoints = 0.0;
      double totalCredits = 0.0;
      for (var c in courses) {
        double gp = _getGradePoint(c.letterGrade);
        totalPoints += (gp * c.creditHours);
        totalCredits += c.creditHours;
      }
      double gpa = totalCredits > 0 ? totalPoints / totalCredits : 0.0;
      return SemesterModel(
        id: DateTime.now().millisecondsSinceEpoch,
        semesterName: semesterName,
        academicYear: academicYear,
        gpa: double.parse(gpa.toStringAsFixed(2)),
        totalCredits: totalCredits,
      );
    }
  }

  Future<WhatIfResultModel> calculateWhatIf({
    required double currentCgpa,
    required double completedCredits,
    required double targetCgpa,
    required double remainingCredits,
  }) async {
    try {
      final response = await _apiClient.dio.post('/academic/what-if', data: {
        'current_cgpa': currentCgpa,
        'completed_credits': completedCredits,
        'target_cgpa': targetCgpa,
        'remaining_credits': remainingCredits,
      });
      return WhatIfResultModel.fromJson(response.data);
    } on DioException catch (_) {
      double totalCredits = completedCredits + remainingCredits;
      double targetTotalPoints = targetCgpa * totalCredits;
      double currentPoints = currentCgpa * completedCredits;
      double requiredPoints = targetTotalPoints - currentPoints;
      double requiredGpa = remainingCredits > 0 ? requiredPoints / remainingCredits : 0.0;
      bool isAchievable = requiredGpa >= 0 && requiredGpa <= 4.0;

      return WhatIfResultModel(
        targetCgpa: targetCgpa,
        requiredGpa: double.parse(requiredGpa.toStringAsFixed(2)),
        isAchievable: isAchievable,
        explanation: isAchievable
            ? 'To reach target CGPA $targetCgpa, you need a $requiredGpa average over remaining $remainingCredits credits.'
            : 'Target CGPA $targetCgpa requires $requiredGpa (> 4.0).',
      );
    }
  }

  double _getGradePoint(String letter) {
    switch (letter.toUpperCase()) {
      case 'A+':
      case 'A': return 4.0;
      case 'A-': return 3.75;
      case 'B+': return 3.5;
      case 'B': return 3.0;
      case 'B-': return 2.75;
      case 'C+': return 2.5;
      case 'C': return 2.0;
      case 'D': return 1.0;
      default: return 0.0;
    }
  }
}
