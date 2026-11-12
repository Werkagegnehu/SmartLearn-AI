import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/main.dart';

void main() {
  testWidgets('SmartLearnApp smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SmartLearnApp());

    // Verify that app title or home elements exist
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
