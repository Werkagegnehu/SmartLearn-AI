import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

/// School grading screen — Grade 9/10 (high_school) or Grade 11/12 (preparatory).
/// Shows stream selector only for preparatory level.
/// Never labels school marks as GPA/CGPA.
class SchoolGradingScreen extends ConsumerStatefulWidget {
  final String levelType; // 'high_school' or 'preparatory'
  const SchoolGradingScreen({super.key, required this.levelType});

  @override
  ConsumerState<SchoolGradingScreen> createState() => _SchoolGradingScreenState();
}

class _SchoolGradingScreenState extends ConsumerState<SchoolGradingScreen> {
  bool _loading = false;
  String? _error;

  // Hierarchy selection
  List<GradeModel> _grades = [];
  List<StreamModel> _streams = [];
  List<SubjectModel> _subjects = [];
  GradeModel? _selectedGrade;
  StreamModel? _selectedStream;
  SubjectModel? _selectedSubject;

  // Assessment form
  final List<AssessmentItemModel> _assessments = [];
  SubjectAssessmentResult? _result;
  double? _targetPct;
  final _academicYearCtrl = TextEditingController(text: '2025/2026');
  final _termCtrl = TextEditingController(text: 'Semester I');

  bool get _isPreparatory => widget.levelType == 'preparatory';

  @override
  void initState() {
    super.initState();
    _loadGrades();
  }

  @override
  void dispose() {
    _academicYearCtrl.dispose();
    _termCtrl.dispose();
    super.dispose();
  }

  /// Hardcoded fallback grades for when backend is offline or empty
  static const _fallbackHighSchoolGrades = [
    (id: -9, name: 'Grade 9', num: 9),
    (id: -10, name: 'Grade 10', num: 10),
  ];
  static const _fallbackPrepGrades = [
    (id: -11, name: 'Grade 11', num: 11),
    (id: -12, name: 'Grade 12', num: 12),
  ];
  static const _fallbackStreams = [
    (id: -1, slug: 'natural_science', name: 'Natural Science'),
    (id: -2, slug: 'social_science', name: 'Social Science'),
  ];

  Future<void> _loadGrades() async {
    setState(() { _loading = true; _error = null; });
    try {
      final repo = ref.read(academicRepositoryProvider);
      final levels = await repo.getEducationLevels();
      final lvl = levels.where((l) => l.slug == widget.levelType).firstOrNull;
      final fetched = await repo.getGrades(educationLevelId: lvl?.id);
      List<StreamModel> fetchedStreams = [];
      if (_isPreparatory) {
        fetchedStreams = await repo.getStreams(educationLevelId: lvl?.id);
      }

      // Use fetched data if non-empty; otherwise fall back to hardcoded grades
      if (fetched.isNotEmpty) {
        _grades = fetched;
        _streams = fetchedStreams;
      } else {
        // Backend returned nothing — use static fallback so UI is not empty
        final fallback = _isPreparatory ? _fallbackPrepGrades : _fallbackHighSchoolGrades;
        _grades = fallback.map((g) => GradeModel(id: g.id, name: g.name, levelNumber: g.num)).toList();
        if (_isPreparatory) {
          _streams = _fallbackStreams
              .map((s) => StreamModel(id: s.id, slug: s.slug, name: s.name))
              .toList();
        }
      }
    } catch (e) {
      // On error still show fallback grades so the user can at least navigate
      final fallback = _isPreparatory ? _fallbackPrepGrades : _fallbackHighSchoolGrades;
      _grades = fallback.map((g) => GradeModel(id: g.id, name: g.name, levelNumber: g.num)).toList();
      if (_isPreparatory) {
        _streams = _fallbackStreams
            .map((s) => StreamModel(id: s.id, slug: s.slug, name: s.name))
            .toList();
      }
      _error = 'Could not reach server — showing offline grades. Some features may be limited.';
    }
    if (mounted) setState(() { _loading = false; });
  }

  Future<void> _loadSubjects() async {
    if (_selectedGrade == null) return;
    setState(() { _loading = true; _subjects = []; _selectedSubject = null; _result = null; });
    // Negative IDs = offline fallback grades — subjects can't be fetched from server
    if (_selectedGrade!.id < 0) {
      if (mounted) setState(() { _loading = false; });
      return;
    }
    try {
      _subjects = await ref.read(academicRepositoryProvider).getSubjects(
        gradeId: _selectedGrade!.id,
        streamId: _selectedStream?.id != null && _selectedStream!.id > 0 ? _selectedStream!.id : null,
      );
    } catch (_) {}
    if (mounted) setState(() { _loading = false; });
  }

  void _addDefaultAssessments() {
    setState(() {
      _assessments.clear();
      _assessments.addAll([
        AssessmentItemModel(name: 'Assignment', assessmentType: 'assignment', maxMarks: 10, weight: 10, isCompleted: false),
        AssessmentItemModel(name: 'Quiz', assessmentType: 'quiz', maxMarks: 10, weight: 10, isCompleted: false),
        AssessmentItemModel(name: 'Mid-Term', assessmentType: 'midterm', maxMarks: 30, weight: 30, isCompleted: false),
        AssessmentItemModel(name: 'Final Exam', assessmentType: 'final_exam', maxMarks: 50, weight: 50, isCompleted: false),
      ]);
    });
  }

  Future<void> _calculate({bool saveRecord = false}) async {
    if (_selectedSubject == null || _assessments.isEmpty) {
      setState(() { _error = 'Select a subject and keep at least one assessment.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _result = await ref.read(academicRepositoryProvider).calculateSubject(
        subjectName: _selectedSubject!.name,
        gradeLevel: _selectedGrade!.name,
        stream: _selectedStream?.name,
        academicYear: _academicYearCtrl.text.trim(),
        term: _termCtrl.text.trim(),
        assessments: _assessments,
        targetPercentage: _targetPct,
        gradeId: _selectedGrade?.id,
        streamId: _selectedStream?.id,
        curriculumSubjectId: _selectedSubject?.curriculumSubjectId,
        saveRecord: saveRecord,
      );
      if (saveRecord && _result?.savedRecordId != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved to Academic Records.')),
        );
      }
    } catch (e) {
      _error = e.toString().replaceFirst('DioException [bad response]: ', '').replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() { _loading = false; });
  }

  void _showAddAssessmentDialog() {
    final nameCtrl = TextEditingController();
    final maxCtrl = TextEditingController(text: '100');
    final obtCtrl = TextEditingController();
    final weightCtrl = TextEditingController(text: '20');
    String type = 'test';
    bool isCompleted = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Assessment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Assessment Name *')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'assignment', child: Text('Assignment')),
                    DropdownMenuItem(value: 'quiz', child: Text('Quiz')),
                    DropdownMenuItem(value: 'test', child: Text('Class Test')),
                    DropdownMenuItem(value: 'practical', child: Text('Practical / Lab')),
                    DropdownMenuItem(value: 'midterm', child: Text('Mid-Term')),
                    DropdownMenuItem(value: 'final_exam', child: Text('Final Exam')),
                    DropdownMenuItem(value: 'custom', child: Text('Custom')),
                  ],
                  onChanged: (v) => setS(() { type = v!; }),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: maxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max Marks'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: weightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (%)'))),
                ]),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('Completed?'),
                  value: isCompleted,
                  onChanged: (v) => setS(() { isCompleted = v; }),
                  contentPadding: EdgeInsets.zero,
                ),
                if (isCompleted)
                  TextField(controller: obtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Obtained Marks')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                setState(() {
                  _assessments.add(AssessmentItemModel(
                    name: name,
                    assessmentType: type,
                    maxMarks: double.tryParse(maxCtrl.text) ?? 100,
                    obtainedMarks: isCompleted ? double.tryParse(obtCtrl.text) : null,
                    weight: double.tryParse(weightCtrl.text) ?? 20,
                    isCompleted: isCompleted,
                  ));
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.bgDark : AppColors.bgLight;
    final card = dark ? AppColors.cardDark : Colors.white;
    final textPrimary = dark ? Colors.white : const Color(0xFF0F172A);
    final textSec = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final divider = dark ? AppColors.borderDark : AppColors.borderLight;

    final levelTitle = _isPreparatory ? 'Preparatory School (Grade 11–12)' : 'High School (Grade 9–10)';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: dark ? const Color(0xFF0F172A) : Colors.white,
        elevation: 0,
        title: Text(levelTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Disclaimer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppColors.accent.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.accent.withOpacity(0.3))),
              child: const Text('Personal academic calculation — not an official transcript.', style: TextStyle(color: AppColors.accent, fontSize: 11, fontStyle: FontStyle.italic)),
            ),
            // Offline warning (shows when backend is unreachable but offline grades are shown)
            if (_error != null && _grades.isNotEmpty && _grades.first.id < 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.12), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange.withOpacity(0.4))),
                  child: Row(children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.orange, size: 16),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Offline mode — subject list unavailable. Connect to the server and tap Retry.', style: TextStyle(color: Colors.orange, fontSize: 11))),
                    TextButton(onPressed: () { setState(() { _error = null; }); _loadGrades(); }, child: const Text('Retry', style: TextStyle(fontSize: 11))),
                  ]),
                ),
              ),
            const SizedBox(height: 16),

            // Grade selector
            _sectionCard(card: card, dark: dark, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Select Grade', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 8),
                if (_loading && _grades.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                else if (_grades.isEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'No grades configured yet.',
                          style: TextStyle(color: textSec, fontSize: 13),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _loadGrades,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Retry'),
                      ),
                    ],
                  )
                else
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: _grades.map((g) {
                      final sel = _selectedGrade?.id == g.id;
                      return ChoiceChip(
                        label: Text(g.name),
                        selected: sel,
                        onSelected: (_) {
                          setState(() { _selectedGrade = g; _selectedStream = null; _selectedSubject = null; _assessments.clear(); _result = null; });
                          _loadSubjects();
                        },
                      );
                    }).toList(),
                  ),
              ],
            )),
            const SizedBox(height: 10),

            // Stream selector (preparatory only)
            if (_isPreparatory && _selectedGrade != null)
              _sectionCard(card: card, dark: dark, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Select Stream', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: _streams.map((s) {
                      final sel = _selectedStream?.id == s.id;
                      return ChoiceChip(
                        label: Text(s.name),
                        selected: sel,
                        selectedColor: s.name.contains('Natural') ? const Color(0xFF0284C7) : const Color(0xFFD97706),
                        labelStyle: sel ? const TextStyle(color: Colors.white) : null,
                        onSelected: (_) {
                          setState(() { _selectedStream = s; _selectedSubject = null; _assessments.clear(); _result = null; });
                          _loadSubjects();
                        },
                      );
                    }).toList(),
                  ),
                ],
              )),

            if (_isPreparatory && _selectedGrade != null) const SizedBox(height: 10),

            // Subject selector
            if (_selectedGrade != null && (!_isPreparatory || _selectedStream != null))
              _sectionCard(card: card, dark: dark, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Select Subject', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 8),
                  if (_loading && _subjects.isEmpty)
                    const Center(child: CircularProgressIndicator())
                  else if (_subjects.isEmpty)
                    Text('No subjects found. Contact Admin to configure the curriculum.', style: TextStyle(color: textSec, fontSize: 13))
                  else
                    DropdownButtonFormField<SubjectModel>(
                      value: _selectedSubject,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: 'Choose a subject...',
                        hintStyle: TextStyle(color: textSec),
                        filled: true,
                        fillColor: dark ? AppColors.bgDark : AppColors.bgLight,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: _subjects.map((s) => DropdownMenuItem(value: s, child: Text(s.name + (s.isCommon ? ' (Common)' : ''), overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (s) {
                        setState(() { _selectedSubject = s; _assessments.clear(); _result = null; });
                        if (s != null) _addDefaultAssessments();
                      },
                    ),
                ],
              )),

            if (_selectedSubject != null) ...[
              const SizedBox(height: 10),
              // Academic year & term
              _sectionCard(card: card, dark: dark, child: Row(children: [
                Expanded(child: TextField(controller: _academicYearCtrl, decoration: InputDecoration(labelText: 'Academic Year', filled: true, fillColor: dark ? AppColors.bgDark : AppColors.bgLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _termCtrl, decoration: InputDecoration(labelText: 'Term / Semester', filled: true, fillColor: dark ? AppColors.bgDark : AppColors.bgLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)))),
              ])),
              const SizedBox(height: 10),

              // Assessments list
              _sectionCard(card: card, dark: dark, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text('Assessments', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _showAddAssessmentDialog,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add'),
                    ),
                  ]),
                  if (_assessments.isEmpty)
                    Text('No assessments yet. Add at least one.', style: TextStyle(color: textSec, fontSize: 13))
                  else
                    ..._assessments.asMap().entries.map((entry) {
                      final i = entry.key;
                      final a = entry.value;
                      return _AssessmentRow(
                        key: ObjectKey(a),
                        item: a,
                        dark: dark,
                        textSec: textSec,
                        onToggleCompleted: (val) => setState(() { a.isCompleted = val; if (!val) a.obtainedMarks = null; }),
                        onObtainedChanged: (val) { a.obtainedMarks = val; },
                        onDelete: () => setState(() { _assessments.removeAt(i); }),
                      );
                    }),
                  const SizedBox(height: 8),
                  // Target
                  Row(children: [
                    Expanded(child: TextField(
                      decoration: InputDecoration(labelText: 'Target % (optional)', hintText: 'e.g. 80', hintStyle: TextStyle(color: textSec), filled: true, fillColor: dark ? AppColors.bgDark : AppColors.bgLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      keyboardType: TextInputType.number,
                      onChanged: (v) => _targetPct = double.tryParse(v),
                    )),
                  ]),
                ],
              )),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : () => _calculate(saveRecord: false),
                        icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.bar_chart_rounded),
                        label: Text(_loading ? 'Calculating…' : 'Calculate Result'),
                        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _calculate(saveRecord: true),
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save'),
                      style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                ],
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.error.withOpacity(0.4))),
                  child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                ),
              ],

              if (_result != null) ...[
                const SizedBox(height: 14),
                _ResultCard(result: _result!, dark: dark, card: card, textPrimary: textPrimary, textSec: textSec),
              ],

              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({required Color card, required bool dark, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(12), border: Border.all(color: dark ? AppColors.borderDark : AppColors.borderLight)),
      child: child,
    );
  }
}

class _AssessmentRow extends StatefulWidget {
  final AssessmentItemModel item;
  final bool dark;
  final Color textSec;
  final ValueChanged<bool> onToggleCompleted;
  final ValueChanged<double?> onObtainedChanged;
  final VoidCallback onDelete;
  const _AssessmentRow({super.key, required this.item, required this.dark, required this.textSec, required this.onToggleCompleted, required this.onObtainedChanged, required this.onDelete});

  @override
  State<_AssessmentRow> createState() => _AssessmentRowState();
}

class _AssessmentRowState extends State<_AssessmentRow> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    final val = widget.item.obtainedMarks;
    _ctrl = TextEditingController(
      text: val == null ? '' : (val == val.roundToDouble() ? val.toInt().toString() : val.toString()),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Checkbox(
            value: item.isCompleted,
            onChanged: (v) {
              final next = v ?? false;
              if (!next) _ctrl.clear();
              widget.onToggleCompleted(next);
            },
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${item.name} (${item.assessmentType})', style: TextStyle(fontSize: 13, color: widget.dark ? Colors.white : const Color(0xFF0F172A), fontWeight: FontWeight.w500)),
              Text('Max: ${item.maxMarks}  Weight: ${item.weight}%', style: TextStyle(fontSize: 11, color: widget.textSec)),
            ]),
          ),
          if (item.isCompleted)
            SizedBox(width: 72, child: TextField(
              controller: _ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(hintText: 'Score', hintStyle: TextStyle(fontSize: 11, color: widget.textSec), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), border: OutlineInputBorder(borderRadius: BorderRadius.circular(6))),
              onChanged: (v) => widget.onObtainedChanged(double.tryParse(v.trim())),
            )),
          IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: widget.onDelete, color: AppColors.error),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final SubjectAssessmentResult result;
  final bool dark;
  final Color card, textPrimary, textSec;
  const _ResultCard({required this.result, required this.dark, required this.card, required this.textPrimary, required this.textSec});

  @override
  Widget build(BuildContext context) {
    final pct = result.weightedPercentage;
    final passing = result.passingPercentage;
    final isPassing = result.isPassing;
    final color = isPassing == null ? AppColors.accent : (isPassing ? AppColors.success : AppColors.error);
    final targetR = result.targetResult;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(result.isFinal ? (isPassing == true ? Icons.check_circle_rounded : Icons.cancel_rounded) : Icons.pending_rounded, color: color, size: 20),
          const SizedBox(width: 8),
          Text(result.subjectName, style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
          if (result.stream != null) ...[
            const SizedBox(width: 6),
            Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(6)), child: Text(result.stream!, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600))),
          ],
        ]),
        const SizedBox(height: 10),
        _statRow('Weighted %', '${pct.toStringAsFixed(2)}%', textPrimary, textSec),
        _statRow('Completed Weight', '${result.completedWeight.toStringAsFixed(1)}%', textPrimary, textSec),
        _statRow('Remaining Weight', '${result.remainingWeight.toStringAsFixed(1)}%', textPrimary, textSec),
        if (result.isFinal) _statRow('Final Score', '${result.finalPercentage?.toStringAsFixed(2) ?? '—'}%', textPrimary, textSec),
        _statRow('Status', result.isFinal ? (isPassing == true ? '✓ Pass (≥${passing.toStringAsFixed(0)}%)' : '✗ Fail (<${passing.toStringAsFixed(0)}%)') : 'In Progress', textPrimary, isPassing == null ? textSec : (isPassing == true ? AppColors.success : AppColors.error)),
        // Target planner result
        if (targetR != null) ...[
          const Divider(height: 20),
          Text('Target Planner', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (targetR['feasibility_status'] == 'achievable' ? AppColors.success : targetR['feasibility_status'] == 'achieved' ? AppColors.primary : AppColors.error).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(targetR['status_message'] ?? '', style: TextStyle(color: textPrimary, fontSize: 12)),
          ),
          if (targetR['required_average_remaining'] != null)
            _statRow('Required avg on remaining', '${(targetR['required_average_remaining'] as num).toStringAsFixed(2)}%', textPrimary, textSec),
          _statRow('Max possible final', '${(targetR['max_possible_final'] as num).toStringAsFixed(2)}%', textPrimary, textSec),
        ],
      ]),
    );
  }

  Widget _statRow(String label, String value, Color textPrimary, Color textSec) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: TextStyle(color: textSec, fontSize: 12)),
        Text(value, style: TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
