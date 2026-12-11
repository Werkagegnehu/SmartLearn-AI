import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/app_localizations_delegates.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/analytics/data/student_dashboard_repository.dart';
import 'package:smartlearn_ai/features/dashboard/dashboard_screen.dart';
import 'package:smartlearn_ai/features/main_scaffold.dart';

class _FakeStudentDashRepo extends StudentDashboardRepository {
  _FakeStudentDashRepo()
      : super(_DummyApi());

  @override
  Future<StudentDashboardModel> getStudentDashboard() async {
    return const StudentDashboardModel(
      overview: StudentOverviewStats(
        gpa: 3.85,
        xpPoints: 1250,
        level: 3,
        studyStreakDays: 7,
        totalStudyHours: 28.4,
        enrolledCoursesCount: 2,
      ),
      enrolledCourses: [
        {
          'id': 1,
          'title': 'Grade 12 Calculus',
          'level': 'Grade 12',
          'grade_level': 'Grade 12',
          'teacher_name': 'Dr. Abebe',
          'progress_percentage': 65.0,
          'is_completed': false,
        },
      ],
      recommendations: [
        {
          'type': 'quiz',
          'title': 'Complete pending quiz: Limits',
          'reason': 'Upcoming deadline',
          'target_id': 1,
        },
      ],
    );
  }
}

class _DummyApi extends ApiClient {
  _DummyApi() : super(SecureStorageService());
  @override
  Dio get dio => Dio();
}

void main() {
  testWidgets('DashboardScreen renders real student sections and 6 Quick Actions', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentDashboardRepositoryProvider.overrideWithValue(_FakeStudentDashRepo()),
        ],
        child: const MaterialApp(home: MainScaffold()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Continue Learning'), findsOneWidget);
    expect(find.text('Join Class'), findsOneWidget);
    expect(find.text('Open Messages'), findsOneWidget);
    expect(find.text('Take Quiz'), findsOneWidget);
    expect(find.text('Open Library'), findsOneWidget);
    expect(find.text('View Progress'), findsOneWidget);

    expect(find.text('3.85'), findsOneWidget);
    expect(find.text('28.4h'), findsOneWidget);
    expect(find.text('1250'), findsOneWidget);
    expect(find.text('Grade 12 Calculus'), findsOneWidget);

    final bottomNav = find.byKey(const Key('student_bottom_nav'));
    expect(bottomNav, findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Home')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('AI Tutor')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Courses')), findsNothing);
    expect(find.descendant(of: bottomNav, matching: find.text('Messages')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Quizzes')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Profile')), findsOneWidget);
  });

  testWidgets('Bottom navigation tabs switch screens properly including AI Tutor', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentDashboardRepositoryProvider.overrideWithValue(_FakeStudentDashRepo()),
        ],
        child: const MaterialApp(home: MainScaffold()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final bottomNav = find.byKey(const Key('student_bottom_nav'));
    await tester.tap(find.descendant(of: bottomNav, matching: find.text('AI Tutor')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 1);
    expect(find.byType(AiTutorScreen), findsOneWidget);

    await tester.tap(find.descendant(of: bottomNav, matching: find.text('Quizzes')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 3);

    await tester.tap(find.descendant(of: bottomNav, matching: find.text('Home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 0);

    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('Student bottom navigation displays localized AI Tutor without overflow across locales',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final cases = <Locale, String>{
      const Locale('en'): 'AI Tutor',
      const Locale('am'): 'የAI አስተማሪ',
      const Locale('om'): 'Barsiisaa AI',
      const Locale('ti'): 'ናይ AI መምህር',
    };

    for (final entry in cases.entries) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentDashboardRepositoryProvider.overrideWithValue(_FakeStudentDashRepo()),
          ],
          child: MaterialApp(
            locale: entry.key,
            supportedLocales: const [Locale('en'), Locale('am'), Locale('om'), Locale('ti')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              FallbackMaterialLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              FallbackWidgetsLocalizationsDelegate(),
            ],
            home: const MainScaffold(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      final bottomNav = find.byKey(const Key('student_bottom_nav'));
      expect(find.descendant(of: bottomNav, matching: find.text(entry.value)), findsOneWidget);
      expect(find.descendant(of: bottomNav, matching: find.text('Courses')), findsNothing);
    }
  });
}
