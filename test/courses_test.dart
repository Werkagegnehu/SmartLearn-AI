import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/courses/courses_screen.dart';

void main() {
  testWidgets('CoursesScreen renders all sections matching the reference image', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: CoursesScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 1. Header Bar
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    expect(find.text('Learn • Practice • Excel'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);

    // 2. Search Bar
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(find.text('Search courses, subjects, or departments...'), findsOneWidget);

    // 3. Category Selector Pills
    expect(find.text('Grade 9'), findsOneWidget);
    expect(find.text('Grade 10'), findsOneWidget);
    expect(find.text('Grade 11'), findsOneWidget);
    expect(find.text('Grade 12'), findsOneWidget);
    expect(find.text('University'), findsOneWidget);

    // 4. Grade 9 – 10 Subjects Section
    expect(find.text('Grade 9 – 10 Subjects'), findsOneWidget);
    expect(find.text('Mathematics'), findsWidgets);
    expect(find.text('English'), findsWidgets);
    expect(find.text('Amharic'), findsOneWidget);
    expect(find.text('Physics'), findsWidgets);
    expect(find.text('Chemistry'), findsWidgets);
    expect(find.text('Biology'), findsWidgets);
    expect(find.text('Geography'), findsWidgets);

    // 5. Featured Math Unit 1 Card
    expect(find.text('Unit 1: Sets and Functions'), findsOneWidget);
    expect(find.text('Mathematics • Grade 9'), findsOneWidget);
    expect(find.text('60% Complete'), findsOneWidget);
    expect(find.text('12 Lessons'), findsOneWidget);
    expect(find.text('8h 30m'), findsOneWidget);
    expect(find.text('4.8 (1.2k)'), findsOneWidget);
    expect(find.text('Enroll Now →'), findsOneWidget);

    // 6. Grade 11 – 12 Streams Section
    expect(find.text('Grade 11 – 12 Streams'), findsOneWidget);
    expect(find.text('Natural Sciences'), findsOneWidget);
    expect(find.text('Social Sciences'), findsWidgets);
    expect(find.text('Common Courses'), findsOneWidget);
    expect(find.text('Technical Drawing'), findsOneWidget);
    expect(find.text('General Business'), findsOneWidget);
    expect(find.text('Civics'), findsOneWidget);
    expect(find.text('ICT'), findsOneWidget);

    // Scroll to reveal University & College section
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await tester.pumpAndSettle();

    // 7. University & College Section
    expect(find.text('University & College'), findsOneWidget);
    expect(find.text('Explore departments and fields of study'), findsOneWidget);
    expect(find.text('Computer Science'), findsWidgets);
    expect(find.text('Engineering'), findsOneWidget);
    expect(find.text('Medicine'), findsOneWidget);
    expect(find.text('Agriculture'), findsOneWidget);

    // 8. Featured University Card
    expect(find.text('Chapter 1: Introduction to Programming'), findsOneWidget);
    expect(find.text('Progress: 40%'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Category pill selection and Search interactions work properly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: CoursesScreen(),
        ),
      ),
    );
    await tester.pump();

    // Tap Grade 11 category pill
    await tester.tap(find.text('Grade 11'));
    await tester.pump();

    // Type in search bar
    await tester.enterText(find.byType(TextField), 'Math');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Clear search
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();

    expect(find.text('Grade 9 – 10 Subjects'), findsOneWidget);
  });
}
