// gpa_calculator_screen.dart
// This file is kept as a re-export shim so existing imports compile without change.
// All logic lives in academic_calculator_screen.dart.
export 'package:smartlearn_ai/features/academic/presentation/academic_calculator_screen.dart'
    show AcademicCalculatorScreen, GpaCalculatorScreen;

// Re-export legacy model for test compatibility
export 'package:smartlearn_ai/features/academic/data/academic_repository.dart'
    show
        AcademicSemesterModel,
        WhatIfResultModel,
        AcademicRepository,
        academicRepositoryProvider,
        CourseGradeItem;
