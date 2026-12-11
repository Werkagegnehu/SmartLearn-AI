import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final curriculumPickerServiceProvider = Provider<CurriculumPickerService>((ref) {
  return const CurriculumPickerService();
});

class CurriculumPathHint {
  final int? gradeNumber;
  final String? streamSlug; // Only set for Grade 11-12 if matched
  final String? subjectKeyword;
  final String suggestedTitle;

  const CurriculumPathHint({
    this.gradeNumber,
    this.streamSlug,
    this.subjectKeyword,
    required this.suggestedTitle,
  });
}

class PickedCurriculumFile {
  final File file;
  final String name;
  final String relativePath;
  final int sizeBytes;
  final CurriculumPathHint hint;

  const PickedCurriculumFile({
    required this.file,
    required this.name,
    required this.relativePath,
    required this.sizeBytes,
    required this.hint,
  });
}

class CurriculumPickerService {
  static const MethodChannel _safChannel = MethodChannel('com.smartlearn.ai/saf_picker');

  const CurriculumPickerService();

  Future<List<PickedCurriculumFile>> pickMultipleDocuments() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'pptx'],
      allowMultiple: true,
    );
    if (result == null) return const [];

    final picked = <PickedCurriculumFile>[];
    for (final pf in result.files) {
      final path = pf.path;
      if (path == null || path.isEmpty) continue;
      final file = File(path);
      final name = pf.name.isNotEmpty ? pf.name : path.split(Platform.pathSeparator).last;
      picked.add(
        PickedCurriculumFile(
          file: file,
          name: name,
          relativePath: name,
          sizeBytes: pf.size > 0 ? pf.size : (await file.exists() ? await file.length() : 0),
          hint: inferMetadataFromPath(name),
        ),
      );
    }
    return picked;
  }

  Future<List<PickedCurriculumFile>> pickFolderDocuments() async {
    if (Platform.isAndroid) {
      final raw = await _safChannel.invokeMethod<List<dynamic>>('pickFolderDocuments');
      if (raw == null) return const [];
      final out = <PickedCurriculumFile>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final path = item['path']?.toString() ?? '';
        final name = item['name']?.toString() ?? '';
        final rel = item['relativePath']?.toString() ?? name;
        final size = (item['sizeBytes'] as num?)?.toInt() ?? 0;
        if (path.isEmpty || name.isEmpty) continue;
        out.add(
          PickedCurriculumFile(
            file: File(path),
            name: name,
            relativePath: rel,
            sizeBytes: size,
            hint: inferMetadataFromPath(rel),
          ),
        );
      }
      return out;
    }

    // Desktop / non-Android fallback
    final dirPath = await FilePicker.platform.getDirectoryPath();
    if (dirPath == null || dirPath.isEmpty) return const [];
    final root = Directory(dirPath);
    if (!await root.exists()) return const [];

    final out = <PickedCurriculumFile>[];
    final sep = Platform.pathSeparator;
    final prefixLen = dirPath.endsWith(sep) ? dirPath.length : dirPath.length + 1;

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final lower = entity.path.toLowerCase();
      if (!lower.endsWith('.pdf') && !lower.endsWith('.docx') && !lower.endsWith('.pptx')) {
        continue;
      }
      final rel = entity.path.length > prefixLen
          ? entity.path.substring(prefixLen).replaceAll('\\', '/')
          : entity.path.split(sep).last;
      final name = entity.path.split(sep).last;
      final size = await entity.length();
      out.add(
        PickedCurriculumFile(
          file: entity,
          name: name,
          relativePath: rel,
          sizeBytes: size,
          hint: inferMetadataFromPath(rel),
        ),
      );
      if (out.length >= 150) break;
    }
    out.sort((a, b) => a.relativePath.compareTo(b.relativePath));
    return out;
  }

  static CurriculumPathHint inferMetadataFromPath(String relativePath) {
    final norm = relativePath.toLowerCase().replaceAll('\\', '/');
    final filename = relativePath.split('/').last;
    final title = filename
        .replaceAll(RegExp(r'\.(pdf|docx|pptx)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    int? gradeNum;
    if (RegExp(r'(grade[\s_-]*9\b|\bg[\s_-]*0?9\b)').hasMatch(norm)) {
      gradeNum = 9;
    } else if (RegExp(r'(grade[\s_-]*10\b|\bg[\s_-]*10\b)').hasMatch(norm)) {
      gradeNum = 10;
    } else if (RegExp(r'(grade[\s_-]*11\b|\bg[\s_-]*11\b)').hasMatch(norm)) {
      gradeNum = 11;
    } else if (RegExp(r'(grade[\s_-]*12\b|\bg[\s_-]*12\b)').hasMatch(norm)) {
      gradeNum = 12;
    }

    String? streamSlug;
    if (gradeNum == 11 || gradeNum == 12) {
      if (norm.contains('natural') || norm.contains('_ns') || norm.contains('/ns/')) {
        streamSlug = 'natural_science';
      } else if (norm.contains('social') || norm.contains('_ss') || norm.contains('/ss/')) {
        streamSlug = 'social_science';
      }
    }

    const subjectMatchers = <String, List<String>>{
      'Mathematics': ['mathematics', 'maths', 'math'],
      'Physics': ['physics', 'phys'],
      'Chemistry': ['chemistry', 'chem'],
      'Biology': ['biology', 'bio'],
      'Technical Drawing': ['technical drawing', 'technical_drawing', 'tech draw', 'td_'],
      'General Business': ['general business', 'general_business', 'business'],
      'English': ['english', 'eng'],
      'Geography': ['geography', 'geo'],
      'History': ['history', 'hist'],
      'Economics': ['economics', 'econ'],
      'ICT': ['ict', 'information technology', 'information_technology'],
      'Information Technology': ['information technology', 'information_technology', 'ict'],
      'Civics': ['civics', 'citizenship'],
      'Citizenship Education': ['citizenship', 'civics'],
      'Physical Education': ['physical education', 'health & physical', 'health and physical', 'hpe'],
      'Amharic': ['amharic', 'amh'],
      'Afaan Oromoo': ['afaan oromoo', 'oromo', 'oromoo'],
    };

    String? matchedSubject;
    for (final entry in subjectMatchers.entries) {
      for (final kw in entry.value) {
        if (norm.contains(kw)) {
          matchedSubject = entry.key;
          break;
        }
      }
      if (matchedSubject != null) break;
    }

    return CurriculumPathHint(
      gradeNumber: gradeNum,
      streamSlug: streamSlug,
      subjectKeyword: matchedSubject,
      suggestedTitle: title.isEmpty ? filename : title,
    );
  }
}
