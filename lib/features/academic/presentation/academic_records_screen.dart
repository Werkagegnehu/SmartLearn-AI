import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/academic/presentation/academic_provider.dart';

/// Academic Records screen — view, archive, delete, and download PDF.
class AcademicRecordsScreen extends ConsumerStatefulWidget {
  const AcademicRecordsScreen({super.key});

  @override
  ConsumerState<AcademicRecordsScreen> createState() => _AcademicRecordsScreenState();
}

class _AcademicRecordsScreenState extends ConsumerState<AcademicRecordsScreen> {
  bool _downloading = false;
  String? _error;

  Future<void> _downloadPdf(AcademicRecordSummary record) async {
    setState(() { _downloading = true; _error = null; });
    try {
      final bytes = await ref.read(academicRepositoryProvider).exportRecordPdf(record.id);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/academic_record_${record.id}.pdf');
      await file.writeAsBytes(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Report saved: ${file.path}'),
          duration: const Duration(seconds: 4),
        ));
      }
    } catch (e) {
      _error = 'PDF download failed: $e';
    }
    if (mounted) setState(() { _downloading = false; });
  }

  Future<void> _archive(AcademicRecordSummary record) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Record'),
        content: Text('Archive "${record.title}"? You can still view it later but it will be marked as archived.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Archive')),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(academicRepositoryProvider).archiveRecord(record.id);
      ref.invalidate(academicRecordsProvider);
    }
  }

  Future<void> _delete(AcademicRecordSummary record) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Record'),
        content: Text('Permanently delete "${record.title}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await ref.read(academicRepositoryProvider).deleteRecord(record.id);
        ref.invalidate(academicRecordsProvider);
      } catch (e) {
        if (mounted) setState(() { _error = e.toString(); });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.bgDark : AppColors.bgLight;
    final textPrimary = dark ? Colors.white : const Color(0xFF0F172A);
    final textSec = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final recordsAsync = ref.watch(academicRecordsProvider);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: dark ? const Color(0xFF0F172A) : Colors.white,
        elevation: 0,
        title: const Text('Academic Records', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(academicRecordsProvider)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Disclaimer banner
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppColors.accent.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.accent.withOpacity(0.3))),
              child: const Text('Personal academic calculation — not an official transcript.', style: TextStyle(color: AppColors.accent, fontSize: 11, fontStyle: FontStyle.italic), textAlign: TextAlign.center),
            ),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                ),
              ),

            Expanded(
              child: recordsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Could not load records.\n$e', style: TextStyle(color: textSec), textAlign: TextAlign.center)),
                data: (records) {
                  if (records.isEmpty) {
                    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.history_edu_rounded, size: 56, color: textSec),
                      const SizedBox(height: 10),
                      Text('No academic records yet.', style: TextStyle(color: textSec, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text('Use the calculator to generate and save your first record.', style: TextStyle(color: textSec, fontSize: 13), textAlign: TextAlign.center),
                    ]));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: records.length,
                    itemBuilder: (ctx, i) {
                      final rec = records[i];
                      final statusColor = rec.status == 'finalized' ? AppColors.success : (rec.status == 'archived' ? textSec : AppColors.accent);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        color: dark ? AppColors.cardDark : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(rec.title, style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 14), overflow: TextOverflow.ellipsis)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                                child: Text(rec.status, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ]),
                            const SizedBox(height: 4),
                            Text('${rec.levelType.replaceAll('_', ' ')}  •  ${rec.academicYearLabel}  •  ${rec.termLabel}', style: TextStyle(color: textSec, fontSize: 12)),
                            if (rec.subjectCount > 0 || rec.semesterCount > 0)
                              Text('${rec.subjectCount} subjects  •  ${rec.semesterCount} semesters', style: TextStyle(color: textSec, fontSize: 11)),
                            const SizedBox(height: 10),
                            Row(children: [
                              // PDF download
                              Expanded(child: OutlinedButton.icon(
                                onPressed: _downloading ? null : () => _downloadPdf(rec),
                                icon: _downloading ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5)) : const Icon(Icons.picture_as_pdf, size: 15),
                                label: const Text('Export PDF', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                              )),
                              const SizedBox(width: 6),
                              // Archive
                              if (rec.status != 'archived')
                                OutlinedButton(
                                  onPressed: () => _archive(rec),
                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                  child: const Text('Archive', style: TextStyle(fontSize: 12)),
                                ),
                              const SizedBox(width: 6),
                              // Delete (only non-official)
                              if (!rec.isOfficial)
                                OutlinedButton(
                                  onPressed: () => _delete(rec),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error), padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                  child: const Text('Delete', style: TextStyle(fontSize: 12)),
                                ),
                            ]),
                          ]),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
