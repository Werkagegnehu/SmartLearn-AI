import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart' as pdfx;

/// Cross-platform local PDF page counter and image renderer.
/// Uses the native Android `PdfRenderer` MethodChannel first on Android,
/// and `pdfx` (PDFium) across Android, Windows, macOS, and iOS so desktop
/// and mobile learners can read cached/downloaded PDFs seamlessly.
class PdfRendererService {
  static const MethodChannel _channel = MethodChannel('com.smartlearn.ai/pdf_renderer');

  static bool get isNativeSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows || Platform.isMacOS || Platform.isIOS);

  static Future<int?> getPageCount(String filePath) async {
    if (!isNativeSupported || filePath.trim().isEmpty) return null;
    if (Platform.isAndroid) {
      try {
        final count = await _channel.invokeMethod<int>('getPageCount', {'filePath': filePath});
        if (count != null && count > 0) return count;
      } on MissingPluginException {
        // Fall through to pdfx
      } on PlatformException {
        // Fall through to pdfx
      }
    }

    pdfx.PdfDocument? doc;
    try {
      doc = await pdfx.PdfDocument.openFile(filePath);
      return doc.pagesCount;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    } finally {
      try {
        await doc?.close();
      } catch (_) {}
    }
  }

  static Future<Uint8List?> renderPage({
    required String filePath,
    required int pageIndex,
    int widthPx = 1120,
  }) async {
    if (!isNativeSupported || filePath.trim().isEmpty) return null;
    if (Platform.isAndroid) {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>('renderPage', {
          'filePath': filePath,
          'pageIndex': pageIndex,
          'widthPx': widthPx,
        });
        if (bytes != null && bytes.isNotEmpty) return bytes;
      } on MissingPluginException {
        // Fall through to pdfx
      } on PlatformException {
        // Fall through to pdfx
      }
    }

    pdfx.PdfDocument? doc;
    pdfx.PdfPage? page;
    try {
      doc = await pdfx.PdfDocument.openFile(filePath);
      final targetPageNumber = (pageIndex + 1).clamp(1, doc.pagesCount > 0 ? doc.pagesCount : 1);
      page = await doc.getPage(targetPageNumber);
      final srcW = page.width > 0 ? page.width : 612.0;
      final srcH = page.height > 0 ? page.height : 792.0;
      final targetW = widthPx.toDouble();
      final targetH = (srcH * (targetW / srcW)).clamp(100.0, 4096.0);
      final img = await page.render(
        width: targetW,
        height: targetH,
        format: pdfx.PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      return img?.bytes;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    } finally {
      try {
        await page?.close();
      } catch (_) {}
      try {
        await doc?.close();
      } catch (_) {}
    }
  }
}
