import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';
import 'package:smartlearn_ai/features/ai_tutor/presentation/ai_provider.dart';

void main() {
  test('AiAttachmentModel formatting and JSON parsing', () {
    final json = {
      'id': 101,
      'original_filename': 'Grade_9_Biology_Unit_2.pdf',
      'mime_type': 'application/pdf',
      'file_size': 2048576, // ~1.95 MB
      'attachment_type': 'document',
      'extraction_status': 'success',
      'extracted_text': 'Unit 2: Cell Biology and Organization',
    };

    final model = AiAttachmentModel.fromJson(json);
    expect(model.id, 101);
    expect(model.originalFilename, 'Grade_9_Biology_Unit_2.pdf');
    expect(model.attachmentType, 'document');
    expect(model.extractionStatus, 'success');
    expect(model.formattedSize, contains('MB'));
  });

  test('StagedAttachment status and copyWith', () {
    final staged = StagedAttachment(
      id: 'staged-1',
      localPath: '/tmp/math_diagram.png',
      fileName: 'math_diagram.png',
      fileSize: 512000,
      isImage: true,
      status: AttachmentUploadStatus.uploading,
      progress: 0.45,
    );

    expect(staged.isImage, isTrue);
    expect(staged.status, AttachmentUploadStatus.uploading);
    expect(staged.formattedSize, contains('KB'));

    final updated = staged.copyWith(
      status: AttachmentUploadStatus.uploaded,
      progress: 1.0,
    );
    expect(updated.status, AttachmentUploadStatus.uploaded);
    expect(updated.progress, 1.0);
  });

  testWidgets('AiTutorScreen renders chat input with paperclip and image buttons', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AiTutorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify paperclip (Attach File) icon exists
    expect(find.byIcon(Icons.attach_file_rounded), findsOneWidget);

    // Verify image (Choose Image) icon exists
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);

    // Verify send button exists
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);

    // Verify input text field is present
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Tapping paperclip button opens Attach Study Material bottom sheet', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AiTutorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap paperclip button
    final paperclipFinder = find.byIcon(Icons.attach_file_rounded);
    await tester.tap(paperclipFinder);
    await tester.pumpAndSettle();

    // Verify bottom sheet title and options appear
    expect(find.text('Attach Study Material'), findsOneWidget);
    expect(find.text('Browse Files'), findsOneWidget);
    expect(find.text('Recent Files'), findsOneWidget);
  });

  testWidgets('Tapping image button opens Upload Study Image bottom sheet', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AiTutorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap image button
    final imageFinder = find.byIcon(Icons.image_outlined);
    await tester.tap(imageFinder);
    await tester.pumpAndSettle();

    // Verify bottom sheet title and options appear
    expect(find.text('Upload Study Image'), findsOneWidget);
    expect(find.text('Choose from Gallery'), findsOneWidget);
    expect(find.text('Take a Photo'), findsOneWidget);
  });
}
