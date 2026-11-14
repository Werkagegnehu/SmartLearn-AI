import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/subject_detail_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';

void main() {
  testWidgets('CurriculumScreen renders Ethiopian academic levels and stream filters', (WidgetTester tester) async {
    final mockSubjects = [
      CurriculumSubjectModel(
        id: 1,
        name: 'Mathematics for Natural Science',
        code: 'MATH-G12-NAT',
        gradeLevel: 'Grade 12',
        stream: 'Natural Science',
        description: 'Advanced calculus and EUEE exam prep.',
      ),
      CurriculumSubjectModel(
        id: 2,
        name: 'Physics for Natural Science',
        code: 'PHYS-G12-NAT',
        gradeLevel: 'Grade 12',
        stream: 'Natural Science',
        description: 'Electromagnetism and quantum physics.',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          curriculumSubjectsProvider.overrideWith((ref) => Future.value(mockSubjects)),
        ],
        child: const MaterialApp(
          home: CurriculumScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify Title
    expect(find.text('Ethiopian Curriculum'), findsOneWidget);

    // Verify Academic Level Chips
    expect(find.text('Grade 12'), findsOneWidget);
    expect(find.text('Grade 11'), findsOneWidget);
    expect(find.text('Grade 10'), findsOneWidget);
    expect(find.text('Grade 9'), findsOneWidget);
    expect(find.text('University / College'), findsOneWidget);

    // Verify Natural Science & Social Science stream choices for Grade 12
    expect(find.text('Natural Science'), findsOneWidget);
    expect(find.text('Social Science'), findsOneWidget);

    // Verify Search Bar is present
    expect(find.byType(TextField), findsOneWidget);

    // Verify Subject card rendered
    expect(find.text('Mathematics for Natural Science'), findsOneWidget);
  });

  testWidgets('SubjectDetailScreen renders Units and Learning Resources tabs', (WidgetTester tester) async {
    final mockSubject = CurriculumSubjectModel(
      id: 1,
      name: 'Mathematics for Natural Science',
      code: 'MATH-G12-NAT',
      gradeLevel: 'Grade 12',
      stream: 'Natural Science',
      description: 'Calculus, limits, and EUEE exam prep.',
      unitsCount: 4,
      resourcesCount: 2,
    );

    final mockDetail = {
      'id': 1,
      'name': 'Mathematics for Natural Science',
      'grade_level': 'Grade 12',
      'stream': 'Natural Science',
      'units': [
        {
          'id': 1,
          'unit_number': 1,
          'title': 'Unit 1: Limits and Continuity',
          'competencies': 'Compute limits and evaluate continuity',
          'estimated_periods': 14,
          'lessons': [],
        }
      ],
      'resources': [
        {
          'id': 1,
          'title': 'Grade 12 Mathematics Textbook',
          'author': 'MoE',
          'resource_type': 'Textbook',
          'resource_url': 'https://moe.gov.et/math.pdf',
          'verification_status': 'Verified Official',
          'quality_rating': 4.9,
          'publication_year': 2024,
        }
      ]
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subjectDetailProvider(1).overrideWith((ref) => Future.value(mockDetail)),
        ],
        child: MaterialApp(
          home: SubjectDetailScreen(subject: mockSubject),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Mathematics for Natural Science'), findsAtLeastNWidgets(1));
    expect(find.text('Units & Syllabus'), findsOneWidget);
    expect(find.text('Learning Resources'), findsOneWidget);
    expect(find.text('Ask AI Tutor'), findsOneWidget);
  });
}
