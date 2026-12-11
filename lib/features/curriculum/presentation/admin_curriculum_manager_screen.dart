import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/web_resource_screen.dart';

class AdminCurriculumManagerScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  const AdminCurriculumManagerScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<AdminCurriculumManagerScreen> createState() => _AdminCurriculumManagerScreenState();
}

class _AdminCurriculumManagerScreenState extends ConsumerState<AdminCurriculumManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int? _selectedSubjectId;
  bool _checkingBrokenLinks = false;
  bool _importing = false;
  String _importFormat = 'csv';
  String _importReport = '';
  final TextEditingController _importCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _importCtrl.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(adminCurriculumCoverageProvider);
    ref.invalidate(adminCurriculumSubjectsProvider);
    ref.invalidate(curriculumVersionsProvider);
    ref.invalidate(adminCurriculumAuditLogsProvider);
    ref.invalidate(curriculumSubjectsProvider);
    if (_selectedSubjectId != null) {
      ref.invalidate(subjectDetailProvider(_selectedSubjectId!));
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error ? AppColors.error : AppColors.success,
        content: Text(msg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    if (user != null && user.role.toLowerCase() != 'admin') {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Curriculum Manager')),
        body: const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Admin privileges are required to edit the official Ethiopian curriculum.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ethiopian Curriculum Manager'),
        actions: [
          IconButton(
            key: const Key('admin_curr_refresh_btn'),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.analytics_outlined, size: 18), text: 'Coverage'),
            Tab(icon: Icon(Icons.subject_rounded, size: 18), text: 'Subjects'),
            Tab(icon: Icon(Icons.layers_outlined, size: 18), text: 'Units & Lessons'),
            Tab(icon: Icon(Icons.picture_as_pdf_outlined, size: 18), text: 'Textbooks & Links'),
            Tab(icon: Icon(Icons.upload_file_rounded, size: 18), text: 'Bulk Import'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildCoverageTab(),
            _buildSubjectsTab(),
            _buildUnitsLessonsTab(),
            _buildTextbooksTab(),
            _buildBulkImportTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverageTab() {
    final covAsync = ref.watch(adminCurriculumCoverageProvider);
    return covAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(err.toString().replaceFirst('Exception: ', ''), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _refreshAll, child: const Text('Retry')),
          ],
        ),
      ),
      data: (cov) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _KpiTile(label: 'Subjects', value: '${cov.totalSubjects}', color: AppColors.primary),
              _KpiTile(label: 'With Units', value: '${cov.subjectsWithUnits}', color: Colors.indigo),
              _KpiTile(label: 'With Lessons', value: '${cov.subjectsWithLessons}', color: Colors.teal),
              _KpiTile(label: 'Verified PDF', value: '${cov.subjectsWithVerifiedTextbooks}', color: AppColors.success),
              _KpiTile(label: 'With Videos', value: '${cov.subjectsWithVideos}', color: Colors.deepPurple),
              _KpiTile(label: 'Broken Links', value: '${cov.brokenLinksTotal}', color: AppColors.error),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              key: const Key('admin_check_broken_links_btn'),
              onPressed: _checkingBrokenLinks
                  ? null
                  : () async {
                      setState(() => _checkingBrokenLinks = true);
                      try {
                        final res = await ref.read(curriculumRepositoryProvider).adminCheckBrokenLinks();
                        _snack('Checked ${res['checked']} links • Broken: ${res['broken_count']}');
                        _refreshAll();
                      } catch (e) {
                        _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                      } finally {
                        if (mounted) setState(() => _checkingBrokenLinks = false);
                      }
                    },
              icon: _checkingBrokenLinks
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.link_off_rounded),
              label: const Text('Check Broken Links'),
            ),
          ),
          const SizedBox(height: 14),
          ...cov.groups.entries.map((entry) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: ExpansionTile(
                initiallyExpanded: entry.key.contains('Grade 12'),
                title: Text('${entry.key} (${entry.value.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                children: entry.value.map((item) {
                  return ListTile(
                    dense: true,
                    title: Text('${item.name} (${item.code})', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      'U:${item.unitsCount}  L:${item.lessonsCount}  PDF:${item.verifiedTextbooksCount}  '
                      'Web:${item.webResourcesCount}  Vid:${item.videosCount}  Quiz:${item.quizzesCount}'
                      '${item.missingItems.isNotEmpty ? '\nMissing: ${item.missingItems.join(', ')}' : ''}',
                    ),
                    isThreeLine: item.missingItems.isNotEmpty,
                    trailing: TextButton(
                      onPressed: () {
                        setState(() => _selectedSubjectId = item.subjectId);
                        _tabController.animateTo(2);
                      },
                      child: const Text('Manage'),
                    ),
                  );
                }).toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSubjectsTab() {
    final versionsAsync = ref.watch(curriculumVersionsProvider);
    final subjectsAsync = ref.watch(adminCurriculumSubjectsProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Curriculum Versions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            OutlinedButton.icon(
              key: const Key('admin_add_version_btn'),
              onPressed: _openCreateVersionDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Version'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        versionsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(e.toString()),
          data: (versions) => Column(
            children: versions.map((v) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${v.title} (${v.versionCode})', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${v.effectiveYear} • ${v.status} • ${v.subjectsCount} subjects'),
                  trailing: v.isDefault
                      ? const Chip(label: Text('Default'))
                      : TextButton(
                          onPressed: () async {
                            try {
                              await ref.read(curriculumRepositoryProvider).adminSetDefaultVersion(v.id);
                              _snack('Set ${v.versionCode} as default version.');
                              _refreshAll();
                            } catch (e) {
                              _snack(e.toString(), error: true);
                            }
                          },
                          child: const Text('Set Default'),
                        ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Grade 9–12 Subject Catalog', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ElevatedButton.icon(
              key: const Key('admin_add_subject_btn'),
              onPressed: _openCreateSubjectDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Subject'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        subjectsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text(e.toString()),
          data: (subjects) => Column(
            children: subjects.map((s) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${s.name} (${s.code})', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${s.gradeLevel} • ${s.stream}${s.isCommon ? ' • Common' : ''} • ${s.unitsCount}U/${s.lessonsCount}L'),
                  trailing: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Switch(
                        value: s.isPublished && !s.isArchived,
                        onChanged: (val) async {
                          try {
                            await ref.read(curriculumRepositoryProvider).adminUpdateSubject(s.id, {
                              'is_published': val,
                              'is_archived': !val,
                            });
                            _refreshAll();
                          } catch (e) {
                            _snack(e.toString(), error: true);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Open Units & Textbooks',
                        icon: const Icon(Icons.edit_note_rounded),
                        onPressed: () {
                          setState(() => _selectedSubjectId = s.id);
                          _tabController.animateTo(2);
                        },
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildUnitsLessonsTab() {
    final subjectsAsync = ref.watch(adminCurriculumSubjectsProvider);
    return subjectsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(e.toString())),
      data: (subjects) {
        if (subjects.isEmpty) {
          return const Center(child: Text('No subjects available. Add a subject first.'));
        }
        final activeId = _selectedSubjectId != null && subjects.any((s) => s.id == _selectedSubjectId)
            ? _selectedSubjectId!
            : subjects.first.id;
        final detailAsync = ref.watch(subjectDetailProvider(activeId));

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<int>(
              key: const Key('admin_units_subject_dropdown'),
              initialValue: activeId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Subject',
                border: OutlineInputBorder(),
              ),
              items: subjects
                  .map((s) => DropdownMenuItem<int>(
                        value: s.id,
                        child: Text('${s.gradeLevel} • ${s.name} (${s.code})', overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedSubjectId = v),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              key: const Key('admin_add_unit_btn'),
              onPressed: () => _openCreateUnitDialog(activeId),
              icon: const Icon(Icons.add),
              label: const Text('Add Curriculum Unit'),
            ),
            const SizedBox(height: 12),
            detailAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text(e.toString()),
              data: (detail) {
                final units = (detail['units'] as List? ?? [])
                    .map((u) => CurriculumUnitModel.fromJson(Map<String, dynamic>.from(u as Map)))
                    .toList();
                if (units.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No units added to this subject yet.'),
                  );
                }
                return Column(
                  children: units.map((u) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ExpansionTile(
                        title: Text('Unit ${u.unitNumber}: ${u.title}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${u.lessons.length} lessons • ${u.textbookChapter ?? ''} ${u.textbookPageRange ?? ''}'),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: () => _openCreateLessonDialog(u.id, u.lessons.length + 1),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Add Lesson to Unit'),
                              ),
                            ),
                          ),
                          ...u.lessons.map((l) => ListTile(
                                dense: true,
                                leading: Text('${l.lessonNumber}.', style: const TextStyle(fontWeight: FontWeight.bold)),
                                title: Text(l.title),
                                subtitle: Text(
                                  l.contentBody ?? l.contentSummary ?? 'No lesson text yet',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Switch(
                                  value: l.isPublished && !l.isArchived,
                                  onChanged: (pub) async {
                                    await ref.read(curriculumRepositoryProvider).adminUpdateLesson(l.id, {
                                      'is_published': pub,
                                      'is_archived': !pub,
                                    });
                                    _refreshAll();
                                  },
                                ),
                              )),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildTextbooksTab() {
    final subjectsAsync = ref.watch(adminCurriculumSubjectsProvider);
    final logsAsync = ref.watch(adminCurriculumAuditLogsProvider);

    return subjectsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(e.toString())),
      data: (subjects) {
        if (subjects.isEmpty) return const Center(child: Text('No subjects available.'));
        final activeId = _selectedSubjectId != null && subjects.any((s) => s.id == _selectedSubjectId)
            ? _selectedSubjectId!
            : subjects.first.id;
        final activeSubj = subjects.firstWhere((s) => s.id == activeId);
        final detailAsync = ref.watch(subjectDetailProvider(activeId));

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<int>(
              key: const Key('admin_res_subject_dropdown'),
              initialValue: activeId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Target Subject',
                border: OutlineInputBorder(),
              ),
              items: subjects
                  .map((s) => DropdownMenuItem<int>(
                        value: s.id,
                        child: Text('${s.gradeLevel} • ${s.name}', overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedSubjectId = v),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  key: const Key('admin_upload_pdf_btn'),
                  onPressed: () => _pickAndUploadPdf(activeId),
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Upload Authorized PDF'),
                ),
                OutlinedButton.icon(
                  key: const Key('admin_add_direct_pdf_btn'),
                  onPressed: () => _openAddDirectPdfDialog(activeId),
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: const Text('Add Verified Direct PDF URL'),
                ),
                OutlinedButton.icon(
                  key: const Key('admin_add_webpage_btn'),
                  onPressed: () => _openAddWebpageDialog(activeId),
                  icon: const Icon(Icons.public_rounded, size: 18),
                  label: const Text('Add Textbook Webpage'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            detailAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(e.toString()),
              data: (detail) {
                final resources = (detail['resources'] as List? ?? [])
                    .map((r) => CurriculumResourceModel.fromJson(Map<String, dynamic>.from(r as Map)))
                    .toList();
                if (resources.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No textbooks or links attached to this subject yet.'),
                  );
                }
                return Column(
                  children: resources.map((r) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          r.isPdfDocument ? Icons.picture_as_pdf_rounded : Icons.public_rounded,
                          color: r.isVerified ? AppColors.success : Colors.amber.shade700,
                        ),
                        title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${r.resourceCategory} • ${r.verificationStatus}${r.httpStatusCode != null ? ' (HTTP ${r.httpStatusCode})' : ''}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            final repo = ref.read(curriculumRepositoryProvider);
                            try {
                              if (action == 'open') {
                                if (r.isPdfDocument) {
                                  if (!mounted) return;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PdfReaderScreen(resource: r.toLibraryResource(subject: activeSubj)),
                                    ),
                                  );
                                } else {
                                  if (!mounted) return;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => WebResourceScreen(
                                        title: r.title,
                                        url: r.resourceUrl,
                                        sourceName: r.author,
                                        isVerified: r.isVerified,
                                      ),
                                    ),
                                  );
                                }
                              } else if (action == 'verify') {
                                final updated = await repo.adminReverifyResource(r.id);
                                _snack('Status: ${updated.verificationStatus}', error: !updated.isVerified);
                                _refreshAll();
                              } else if (action == 'replace') {
                                _openReplaceResourceDialog(r);
                              }
                            } catch (e) {
                              _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Preview')),
                            PopupMenuItem(value: 'verify', child: Text('Re-verify Link')),
                            PopupMenuItem(value: 'replace', child: Text('Replace Outdated Version')),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            const Text('Recent Admin Audit History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            logsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (logs) => Column(
                children: logs.take(15).map((log) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded, size: 18),
                    title: Text(log.action, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    subtitle: Text('${log.targetType}${log.targetId != null ? ' #${log.targetId}' : ''} • ${log.actorEmail ?? 'Admin'}'),
                  );
                }).toList(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBulkImportTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Bulk Curriculum Import (CSV / JSON)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Import official units, learning objectives, textbook chapter/page ranges, and lesson outlines with schema validation.',
          style: TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('CSV'),
              selected: _importFormat == 'csv',
              onSelected: (_) => setState(() => _importFormat = 'csv'),
            ),
            ChoiceChip(
              label: const Text('JSON'),
              selected: _importFormat == 'json',
              onSelected: (_) => setState(() => _importFormat = 'json'),
            ),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  if (_importFormat == 'csv') {
                    _importCtrl.text =
                        'grade_level,stream,subject_code,subject_name,unit_number,unit_title,unit_objectives,textbook_chapter,textbook_page_range,lesson_number,lesson_title,learning_outcomes,content_body,key_concepts,textbook_pages\n'
                        'Grade 12,Social Science,ECON-G12-SS,Economics (Grade 12),1,National Income Accounting,Measure GDP and GNP,Chapter 1,pp. 1-24,1,Gross Domestic Product,Define GDP,GDP measures final goods produced domestically.,GDP;GNP,pp. 2-9';
                  } else {
                    _importCtrl.text = jsonEncode([
                      {
                        'grade_level': 'Grade 12',
                        'stream': 'Social Science',
                        'subject_code': 'ECON-G12-SS',
                        'subject_name': 'Economics (Grade 12)',
                        'unit_number': 1,
                        'unit_title': 'National Income Accounting',
                        'lesson_number': 1,
                        'lesson_title': 'Gross Domestic Product',
                        'content_body': 'GDP measures final goods and services produced within a country.',
                      }
                    ]);
                  }
                });
              },
              icon: const Icon(Icons.text_snippet_outlined, size: 18),
              label: const Text('Load Template'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_bulk_import_input'),
          controller: _importCtrl,
          maxLines: 8,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Paste validated CSV or JSON array here...',
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          key: const Key('admin_run_import_btn'),
          onPressed: _importing
              ? null
              : () async {
                  final raw = _importCtrl.text.trim();
                  if (raw.isEmpty) {
                    _snack('Paste CSV or JSON rows first.', error: true);
                    return;
                  }
                  setState(() {
                    _importing = true;
                    _importReport = '';
                  });
                  try {
                    final repo = ref.read(curriculumRepositoryProvider);
                    final res = _importFormat == 'csv'
                        ? await repo.adminBulkImport(format: 'csv', csvText: raw)
                        : await repo.adminBulkImport(
                            format: 'json',
                            rows: List<Map<String, dynamic>>.from(jsonDecode(raw) as List),
                          );
                    setState(() {
                      _importReport =
                          'Processed ${res['total_rows']} rows • Subjects: ${res['subjects_created_or_matched']} • Units: ${res['units_created_or_updated']} • Lessons: ${res['lessons_created_or_updated']}'
                          '${(res['errors'] as List? ?? []).isNotEmpty ? '\nErrors: ${(res['errors'] as List).join(' | ')}' : ''}';
                    });
                    _refreshAll();
                    _snack('Bulk import finished.');
                  } catch (e) {
                    _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                  } finally {
                    if (mounted) setState(() => _importing = false);
                  }
                },
          icon: const Icon(Icons.cloud_upload_rounded),
          label: const Text('Validate & Import'),
        ),
        if (_importReport.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_importReport),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickAndUploadPdf(int subjectId) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (res == null || res.files.isEmpty || res.files.first.path == null) return;
    final file = res.files.first;
    final titleCtrl = TextEditingController(text: file.name.replaceAll('.pdf', ''));
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upload Authorized PDF'),
        content: TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(labelText: 'Resource Title', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Upload')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(curriculumRepositoryProvider).adminUploadPdfFile(
            subjectId: subjectId,
            title: titleCtrl.text.trim(),
            filePath: file.path!,
            filename: file.name,
          );
      _snack('Authorized PDF uploaded and verified.');
      _refreshAll();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _openAddDirectPdfDialog(int subjectId) async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    VerifyUrlResultModel? checkResult;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Verified Direct PDF URL'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Textbook / Guide Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(labelText: 'Direct .pdf HTTPS URL', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      try {
                        final res = await ref
                            .read(curriculumRepositoryProvider)
                            .adminVerifyResourceUrl(urlCtrl.text, expectedCategory: 'direct_pdf');
                        setDlg(() => checkResult = res);
                      } catch (e) {
                        _snack(e.toString(), error: true);
                      }
                    },
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('Pre-verify PDF URL'),
                  ),
                ),
                if (checkResult != null)
                  Text(
                    checkResult!.isValid && checkResult!.isPdf
                        ? 'Valid PDF • ${checkResult!.pagesCount ?? '?'} pages (HTTP ${checkResult!.httpStatusCode})'
                        : 'Rejected: ${checkResult!.error ?? 'Not a valid PDF document'}',
                    style: TextStyle(
                      color: (checkResult!.isValid && checkResult!.isPdf) ? AppColors.success : AppColors.error,
                      fontSize: 12.5,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref.read(curriculumRepositoryProvider).adminAddDirectPdf(
                        subjectId: subjectId,
                        title: titleCtrl.text,
                        resourceUrl: urlCtrl.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('Verified Direct PDF attached.');
                  _refreshAll();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Verify & Attach'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddWebpageDialog(int subjectId) async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Textbook Webpage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Webpage URL', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(curriculumRepositoryProvider).adminAddWebResource(
                      subjectId: subjectId,
                      title: titleCtrl.text,
                      resourceUrl: urlCtrl.text,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Webpage link added.');
                _refreshAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Save Link'),
          ),
        ],
      ),
    );
  }

  Future<void> _openReplaceResourceDialog(CurriculumResourceModel r) async {
    final titleCtrl = TextEditingController(text: r.title);
    final urlCtrl = TextEditingController(text: r.resourceUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace Outdated Version'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'New Title', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'New Verified URL', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(curriculumRepositoryProvider).adminReplaceResource(
                      r.id,
                      newTitle: titleCtrl.text,
                      newUrl: urlCtrl.text,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Resource replaced and old version archived.');
                _refreshAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Replace'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateVersionDialog() async {
    final codeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Curriculum Version'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Version Code (e.g. MOE-2025)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Version Title', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(curriculumRepositoryProvider).adminCreateVersion(
                      versionCode: codeCtrl.text.trim(),
                      title: titleCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Curriculum version created.');
                _refreshAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateSubjectDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    String grade = 'Grade 12';
    String stream = 'Social Science';
    bool isCommon = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Curriculum Subject'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Subject Name', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Subject Code', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: grade,
                  decoration: const InputDecoration(labelText: 'Grade', border: OutlineInputBorder()),
                  items: const ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12']
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) => setDlg(() => grade = v ?? 'Grade 12'),
                ),
                if (grade == 'Grade 11' || grade == 'Grade 12') ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: stream,
                    decoration: const InputDecoration(labelText: 'Stream', border: OutlineInputBorder()),
                    items: const ['Natural Science', 'Social Science', 'General']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setDlg(() => stream = v ?? 'Social Science'),
                  ),
                  SwitchListTile(
                    title: const Text('Common Subject (all streams)'),
                    value: isCommon,
                    onChanged: (v) => setDlg(() => isCommon = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref.read(curriculumRepositoryProvider).adminCreateSubject(
                        name: nameCtrl.text.trim(),
                        code: codeCtrl.text.trim(),
                        gradeLevel: grade,
                        stream: (grade == 'Grade 9' || grade == 'Grade 10') ? 'General' : stream,
                        isCommon: isCommon,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('Subject added.');
                  _refreshAll();
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateUnitDialog(int subjectId) async {
    final numCtrl = TextEditingController(text: '1');
    final titleCtrl = TextEditingController();
    final objCtrl = TextEditingController();
    final chCtrl = TextEditingController();
    final pageCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Curriculum Unit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: numCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Number', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Unit Title', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: objCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Learning Objectives', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: chCtrl, decoration: const InputDecoration(labelText: 'Textbook Chapter', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: pageCtrl, decoration: const InputDecoration(labelText: 'Page Range (e.g. pp. 1-24)', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(curriculumRepositoryProvider).adminCreateUnit(
                      subjectId: subjectId,
                      unitNumber: int.tryParse(numCtrl.text.trim()) ?? 1,
                      title: titleCtrl.text.trim(),
                      learningObjectives: objCtrl.text.trim(),
                      textbookChapter: chCtrl.text.trim(),
                      textbookPageRange: pageCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Unit added.');
                _refreshAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Save Unit'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateLessonDialog(int unitId, int nextNum) async {
    final numCtrl = TextEditingController(text: '$nextNum');
    final titleCtrl = TextEditingController();
    final outCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final pagesCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Curriculum Lesson'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: numCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lesson Number', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Lesson Title', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: outCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Learning Outcomes', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: bodyCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Lesson Notes / Body', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: pagesCtrl, decoration: const InputDecoration(labelText: 'Textbook Pages', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(curriculumRepositoryProvider).adminCreateLesson(
                      unitId: unitId,
                      lessonNumber: int.tryParse(numCtrl.text.trim()) ?? nextNum,
                      title: titleCtrl.text.trim(),
                      learningOutcomes: outCtrl.text.trim(),
                      contentBody: bodyCtrl.text.trim(),
                      textbookPages: pagesCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Lesson added.');
                _refreshAll();
              } catch (e) {
                _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
              }
            },
            child: const Text('Save Lesson'),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
