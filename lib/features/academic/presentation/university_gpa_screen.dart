import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

/// University / College GPA screen.
/// Institution → Faculty → Department → Academic Year → Semester → Courses.
/// Computes credit-weighted Semester GPA + CGPA + GPA Target Planner.
/// Never labels results as official grades.
class UniversityGpaScreen extends ConsumerStatefulWidget {
  const UniversityGpaScreen({super.key});

  @override
  ConsumerState<UniversityGpaScreen> createState() => _UniversityGpaScreenState();
}

class _UniversityGpaScreenState extends ConsumerState<UniversityGpaScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = false;
  String? _error;

  // Hierarchy
  List<InstitutionModel> _institutions = [];
  List<FacultyModel> _faculties = [];
  List<DepartmentModel> _departments = [];
  List<AcademicYearModel> _academicYears = [];
  List<SemesterHierarchyModel> _semesters = [];
  List<GradingScaleModel> _scales = [];

  InstitutionModel? _selInstitution;
  FacultyModel? _selFaculty;
  DepartmentModel? _selDepartment;
  AcademicYearModel? _selYear;
  SemesterHierarchyModel? _selSemester;
  GradingScaleModel? _selScale;

  // Semester GPA form
  final List<Map<String, dynamic>> _courses = [];
  SemesterGpaResult? _semResult;
  final _semNameCtrl = TextEditingController(text: 'Semester I');
  final _yearCtrl = TextEditingController(text: '2025/2026');

  // GPA Target form
  final _completedCrCtrl = TextEditingController(text: '60.0');
  final _gradePointsCtrl = TextEditingController(text: '240.0');
  final _futureCrCtrl = TextEditingController(text: '60.0');
  final _targetCgpaCtrl = TextEditingController(text: '3.75');
  WhatIfResultModel? _targetResult;

  static const _gradeLetters = ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F', 'W', 'I', 'P', 'NP'];
  static const _gradeStatuses = ['completed', 'withdrawn', 'incomplete', 'pass_fail_pass', 'pass_fail_fail'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _loadInstitutions();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _semNameCtrl.dispose();
    _yearCtrl.dispose();
    _completedCrCtrl.dispose();
    _gradePointsCtrl.dispose();
    _futureCrCtrl.dispose();
    _targetCgpaCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInstitutions() async {
    setState(() { _loading = true; });
    try {
      final repo = ref.read(academicRepositoryProvider);
      _institutions = await repo.getInstitutions();
      _scales = await repo.getGradingScales(scope: 'university');
      if (_scales.isNotEmpty) _selScale = _scales.first;
    } catch (_) {}
    if (mounted) setState(() { _loading = false; });
  }

  Future<void> _onInstitutionSelected(InstitutionModel? inst) async {
    setState(() { _selInstitution = inst; _selFaculty = null; _selDepartment = null; _selYear = null; _selSemester = null; _faculties = []; _departments = []; _academicYears = []; _semesters = []; });
    if (inst == null) return;
    setState(() { _loading = true; });
    _faculties = await ref.read(academicRepositoryProvider).getFaculties(inst.id);
    final instScales = await ref.read(academicRepositoryProvider).getGradingScales(institutionId: inst.id, scope: 'university');
    if (instScales.isNotEmpty) _selScale = instScales.first;
    if (mounted) setState(() { _loading = false; });
  }

  Future<void> _onFacultySelected(FacultyModel? f) async {
    setState(() { _selFaculty = f; _selDepartment = null; _selYear = null; _selSemester = null; _departments = []; _academicYears = []; _semesters = []; });
    if (f == null) return;
    _departments = await ref.read(academicRepositoryProvider).getDepartments(f.id);
    if (mounted) setState(() {});
  }

  Future<void> _onDepartmentSelected(DepartmentModel? d) async {
    setState(() { _selDepartment = d; _selYear = null; _selSemester = null; _academicYears = []; _semesters = []; });
    if (d == null) return;
    _academicYears = await ref.read(academicRepositoryProvider).getAcademicYears(d.id);
    if (mounted) setState(() {});
  }

  Future<void> _onYearSelected(AcademicYearModel? y) async {
    setState(() { _selYear = y; _selSemester = null; _semesters = []; });
    if (y == null) return;
    _semesters = await ref.read(academicRepositoryProvider).getSemesters(y.id);
    if (mounted) setState(() {});
  }

  Future<void> _onSemesterSelected(SemesterHierarchyModel? s) async {
    setState(() { _selSemester = s; });
    if (s == null) return;
    final catalogCourses = await ref.read(academicRepositoryProvider).getLibraryCourses(s.id);
    if (catalogCourses.isNotEmpty && _courses.isEmpty && mounted) {
      setState(() {
        for (final c in catalogCourses) {
          _courses.add({
            'code': c.code,
            'title': c.title,
            'credit_hours': c.creditHours,
            'letter_grade': 'A',
            'grade_status': 'completed',
            'is_planned': false,
          });
        }
      });
    }
  }

  void _addCourse() {
    showDialog(
      context: context,
      builder: (ctx) {
        final codeCtrl = TextEditingController();
        final titleCtrl = TextEditingController();
        final crCtrl = TextEditingController(text: '3.0');
        String grade = 'A';
        String status = 'completed';
        bool isPlanned = false;
        return StatefulBuilder(builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Course'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Course Code *')),
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Course Title *')),
            TextField(controller: crCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credit Hours')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(value: grade, decoration: const InputDecoration(labelText: 'Letter Grade'),
              items: _gradeLetters.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (v) => setS(() { grade = v!; })),
            DropdownButtonFormField<String>(value: status, decoration: const InputDecoration(labelText: 'Grade Status'),
              items: _gradeStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s.replaceAll('_', ' ')))).toList(),
              onChanged: (v) => setS(() { status = v!; })),
            SwitchListTile(title: const Text('Planned (future)'), value: isPlanned, onChanged: (v) => setS(() { isPlanned = v; }), contentPadding: EdgeInsets.zero),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () {
              final code = codeCtrl.text.trim();
              final title = titleCtrl.text.trim();
              if (code.isEmpty || title.isEmpty) return;
              setState(() {
                _courses.add({'code': code, 'title': title, 'credit_hours': double.tryParse(crCtrl.text) ?? 3.0, 'letter_grade': grade, 'grade_status': status, 'is_planned': isPlanned});
              });
              Navigator.pop(ctx);
            }, child: const Text('Add')),
          ],
        ));
      },
    );
  }

  Future<void> _calculateGpa({bool saveRecord = false}) async {
    if (_courses.isEmpty) {
      setState(() { _error = 'Please add at least one course before calculating GPA.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      _semResult = await ref.read(academicRepositoryProvider).calculateSemesterGpa(
        semesterName: _selSemester?.name ?? _semNameCtrl.text.trim(),
        academicYear: _selYear?.name ?? _yearCtrl.text.trim(),
        courses: _courses,
        gradingScaleId: _selScale?.id,
        institutionId: _selInstitution?.id,
        facultyId: _selFaculty?.id,
        departmentId: _selDepartment?.id,
        academicYearId: _selYear?.id,
        semesterId: _selSemester?.id,
        saveRecord: saveRecord,
      );
      if (saveRecord && _semResult?.savedRecordId != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semester GPA saved to Academic Records.')),
        );
      }
    } catch (e) {
      _error = e.toString().replaceFirst('DioException [bad response]: ', '');
    }
    if (mounted) setState(() { _loading = false; });
  }

  Future<void> _calculateTarget() async {
    final completedCr = double.tryParse(_completedCrCtrl.text) ?? 0;
    final gradePoints = double.tryParse(_gradePointsCtrl.text) ?? 0;
    final futureCr = double.tryParse(_futureCrCtrl.text) ?? 0;
    final target = double.tryParse(_targetCgpaCtrl.text) ?? 0;
    if (futureCr <= 0) { setState(() { _error = 'Future credits must be > 0.'; }); return; }
    setState(() { _loading = true; _error = null; });
    try {
      _targetResult = await ref.read(academicRepositoryProvider).calculateGpaTarget(
        completedCredits: completedCr,
        currentGradePoints: gradePoints,
        futureCredits: futureCr,
        targetCgpa: target,
        maxGradePoint: _selScale?.maxGradePoint ?? 4.0,
        gradingScaleId: _selScale?.id,
      );
    } catch (e) {
      _error = e.toString().replaceFirst('DioException [bad response]: ', '');
    }
    if (mounted) setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.bgDark : AppColors.bgLight;
    final card = dark ? AppColors.cardDark : Colors.white;
    final textPrimary = dark ? Colors.white : const Color(0xFF0F172A);
    final textSec = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final divider = dark ? AppColors.borderDark : AppColors.borderLight;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: dark ? const Color(0xFF0F172A) : Colors.white,
        elevation: 0,
        title: const Text('University / College GPA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
        bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Semester GPA'), Tab(text: 'GPA Target')]),
      ),
      body: TabBarView(controller: _tabs, children: [
        // ── Tab 1: Semester GPA ──
        _buildGpaTab(dark, bg, card, textPrimary, textSec, divider),
        // ── Tab 2: GPA Target Planner ──
        _buildTargetTab(dark, bg, card, textPrimary, textSec, divider),
      ]),
    );
  }

  Widget _buildGpaTab(bool dark, Color bg, Color card, Color textPrimary, Color textSec, Color divider) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      // Disclaimer
      _disclaimer(),
      const SizedBox(height: 14),

      // Institution hierarchy
      _card(card, dark, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Institution Hierarchy (optional)', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 8),
        _dropdown('Institution', _institutions, _selInstitution, (v) => _onInstitutionSelected(v), (m) => m.name, textSec, divider, dark),
        if (_faculties.isNotEmpty) ...[const SizedBox(height: 6), _dropdown('Faculty', _faculties, _selFaculty, (v) => _onFacultySelected(v), (m) => m.name, textSec, divider, dark)],
        if (_departments.isNotEmpty) ...[const SizedBox(height: 6), _dropdown('Department', _departments, _selDepartment, (v) => _onDepartmentSelected(v), (m) => m.name, textSec, divider, dark)],
        if (_academicYears.isNotEmpty) ...[const SizedBox(height: 6), _dropdown('Academic Year', _academicYears, _selYear, (v) => _onYearSelected(v), (m) => m.name, textSec, divider, dark)],
        if (_semesters.isNotEmpty) ...[const SizedBox(height: 6), _dropdown('Semester', _semesters, _selSemester, (v) => _onSemesterSelected(v), (m) => m.name, textSec, divider, dark)],
        if (_scales.isNotEmpty) ...[const SizedBox(height: 6), _dropdown('Grading Scale', _scales, _selScale, (v) => setState(() => _selScale = v), (m) => m.name, textSec, divider, dark)],
      ])),
      const SizedBox(height: 10),

      // Manual name/year
      if (_selSemester == null)
        _card(card, dark, Row(children: [
          Expanded(child: _textField(_semNameCtrl, 'Semester Name', dark, divider, textSec)),
          const SizedBox(width: 8),
          Expanded(child: _textField(_yearCtrl, 'Academic Year', dark, divider, textSec)),
        ])),
      const SizedBox(height: 10),

      // Courses
      _card(card, dark, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Courses', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
          const Spacer(),
          TextButton.icon(onPressed: _addCourse, icon: const Icon(Icons.add, size: 16), label: const Text('Add Course')),
        ]),
        if (_courses.isEmpty)
          Text('No courses added yet.', style: TextStyle(color: textSec, fontSize: 13))
        else
          ..._courses.asMap().entries.map((e) {
            final i = e.key; final c = e.value;
            final planned = c['is_planned'] == true;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${c['code']} – ${c['title']}', style: TextStyle(color: textPrimary, fontSize: 13), overflow: TextOverflow.ellipsis),
              subtitle: Text('${c['credit_hours']} cr  |  ${(c['grade_status'] as String).replaceAll('_', ' ')}${planned ? '  (planned)' : ''}', style: TextStyle(color: textSec, fontSize: 11)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<String>(
                    value: _gradeLetters.contains(c['letter_grade']) ? c['letter_grade'] as String : 'A',
                    underline: const SizedBox(),
                    isDense: true,
                    items: _gradeLetters.map((g) => DropdownMenuItem(value: g, child: Text(g, style: TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.bold)))).toList(),
                    onChanged: (g) {
                      if (g == null) return;
                      setState(() {
                        c['letter_grade'] = g;
                        if (g == 'W') c['grade_status'] = 'withdrawn';
                        else if (g == 'I') c['grade_status'] = 'incomplete';
                        else if (g == 'P') c['grade_status'] = 'pass_fail_pass';
                        else if (g == 'NP') c['grade_status'] = 'pass_fail_fail';
                        else c['grade_status'] = 'completed';
                      });
                    },
                  ),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error), onPressed: () => setState(() => _courses.removeAt(i))),
                ],
              ),
            );
          }),
      ])),
      const SizedBox(height: 14),

      Row(
        children: [
          Expanded(
            child: SizedBox(height: 50, child: FilledButton.icon(
              onPressed: _loading ? null : () => _calculateGpa(saveRecord: false),
              icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.calculate_rounded),
              label: Text(_loading ? 'Calculating…' : 'Calculate GPA'),
              style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            )),
          ),
          const SizedBox(width: 10),
          SizedBox(height: 50, child: OutlinedButton.icon(
            onPressed: _loading ? null : () => _calculateGpa(saveRecord: true),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save'),
            style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          )),
        ],
      ),

      if (_error != null) ...[const SizedBox(height: 10), _errorBox(_error!)],
      if (_semResult != null) ...[const SizedBox(height: 14), _SemResultCard(result: _semResult!, dark: dark, card: card, textPrimary: textPrimary, textSec: textSec)],
      const SizedBox(height: 20),
    ]);
  }

  Widget _buildTargetTab(bool dark, Color bg, Color card, Color textPrimary, Color textSec, Color divider) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      _disclaimer(),
      const SizedBox(height: 14),
      _card(card, dark, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('GPA Target Planner', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 4),
        Text('Calculate the GPA you need over remaining credits to achieve your target CGPA.', style: TextStyle(color: textSec, fontSize: 12)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _textField(_completedCrCtrl, 'Completed GPA Credits', dark, divider, textSec, number: true)),
          const SizedBox(width: 8),
          Expanded(child: _textField(_gradePointsCtrl, 'Current Grade Points', dark, divider, textSec, number: true)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _textField(_futureCrCtrl, 'Future Credits', dark, divider, textSec, number: true)),
          const SizedBox(width: 8),
          Expanded(child: _textField(_targetCgpaCtrl, 'Target CGPA', dark, divider, textSec, number: true)),
        ]),
        const SizedBox(height: 8),
        if (_scales.isNotEmpty)
          _dropdown('Grading Scale (optional)', _scales, _selScale, (v) => setState(() => _selScale = v), (m) => m.name, textSec, divider, dark),
        const SizedBox(height: 14),
        SizedBox(height: 48, width: double.infinity, child: FilledButton.icon(
          onPressed: _loading ? null : _calculateTarget,
          icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.track_changes_rounded),
          label: Text(_loading ? 'Calculating…' : 'Calculate Required GPA'),
          style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        )),
      ])),

      if (_error != null) ...[const SizedBox(height: 10), _errorBox(_error!)],
      if (_targetResult != null) ...[const SizedBox(height: 14), _TargetResultCard(result: _targetResult!, dark: dark, card: card, textPrimary: textPrimary, textSec: textSec)],
      const SizedBox(height: 20),
    ]);
  }

  Widget _disclaimer() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: AppColors.accent.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.accent.withOpacity(0.3))),
    child: const Text('Personal academic calculation — not an official transcript.', style: TextStyle(color: AppColors.accent, fontSize: 11, fontStyle: FontStyle.italic)),
  );

  Widget _card(Color card, bool dark, Widget child) => Container(
    width: double.infinity, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(12), border: Border.all(color: dark ? AppColors.borderDark : AppColors.borderLight)),
    child: child,
  );

  Widget _textField(TextEditingController ctrl, String label, bool dark, Color divider, Color textSec, {bool number = false}) => TextField(
    controller: ctrl,
    keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
    decoration: InputDecoration(labelText: label, labelStyle: TextStyle(color: textSec, fontSize: 12), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)), filled: true, fillColor: dark ? AppColors.bgDark : AppColors.bgLight),
  );

  Widget _errorBox(String msg) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.error.withOpacity(0.4))),
    child: Text(msg, style: const TextStyle(color: AppColors.error, fontSize: 12)),
  );

  Widget _dropdown<T>(String label, List<T> items, T? selected, ValueChanged<T?> onChanged, String Function(T) getName, Color textSec, Color divider, bool dark) {
    if (items.isEmpty) return const SizedBox();
    return DropdownButtonFormField<T>(
      value: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, labelStyle: TextStyle(color: textSec, fontSize: 12), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: divider)), filled: true, fillColor: dark ? AppColors.bgDark : AppColors.bgLight),
      items: [DropdownMenuItem<T>(value: null, child: Text('— None —', style: TextStyle(color: textSec, fontSize: 12))), ...items.map((i) => DropdownMenuItem<T>(value: i, child: Text(getName(i), style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)))],
      onChanged: onChanged,
    );
  }
}

class _SemResultCard extends StatelessWidget {
  final SemesterGpaResult result;
  final bool dark;
  final Color card, textPrimary, textSec;
  const _SemResultCard({required this.result, required this.dark, required this.card, required this.textPrimary, required this.textSec});

  @override
  Widget build(BuildContext context) {
    final gpa = result.semesterGpa;
    final color = gpa >= 3.5 ? AppColors.success : (gpa >= 2.5 ? AppColors.accent : AppColors.error);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Semester GPA', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
          const Spacer(),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(20)), child: Text(gpa.toStringAsFixed(4), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 20))),
        ]),
        const SizedBox(height: 10),
        _r('Semester', '${result.semesterName} (${result.academicYear})'),
        _r('GPA Credits', result.gpaCredits.toStringAsFixed(2)),
        _r('Earned Credits', result.earnedCredits.toStringAsFixed(2)),
        _r('Total Grade Points', result.totalGradePoints.toStringAsFixed(4)),
        const SizedBox(height: 10),
        Text('Course Breakdown', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 6),
        ...result.courseDetails.map((c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text('${c['code']} – ${c['title']}', style: TextStyle(color: textPrimary, fontSize: 12), overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 6),
            Text('${c['letter_grade']}  ${(c['credit_hours'] as num).toStringAsFixed(1)}cr  ${c['counts_in_gpa'] == true ? '✓' : '—'}', style: TextStyle(color: textSec, fontSize: 11)),
          ]),
        )),
      ]),
    );
  }

  Widget _r(String l, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(l, style: TextStyle(color: textSec, fontSize: 12)),
      Text(v, style: TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  );
}

class _TargetResultCard extends StatelessWidget {
  final WhatIfResultModel result;
  final bool dark;
  final Color card, textPrimary, textSec;
  const _TargetResultCard({required this.result, required this.dark, required this.card, required this.textPrimary, required this.textSec});

  @override
  Widget build(BuildContext context) {
    final status = result.feasibilityStatus;
    final color = status == 'achievable' ? AppColors.success : (status == 'already_achieved' ? AppColors.primary : AppColors.error);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(status == 'achievable' ? Icons.check_circle_rounded : (status == 'already_achieved' ? Icons.verified_rounded : Icons.cancel_rounded), color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('GPA Target Result', style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, fontSize: 15))),
        ]),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(result.statusMessage, style: TextStyle(color: textPrimary, fontSize: 13))),
        const SizedBox(height: 10),
        _r('Current CGPA', result.currentCgpa.toStringAsFixed(4)),
        if (result.requiredFutureGpa != null) _r('Required Future GPA', result.requiredFutureGpa!.toStringAsFixed(4)),
        _r('Max Possible CGPA', result.maxPossibleCgpa.toStringAsFixed(4)),
        const SizedBox(height: 8),
        const Text('Personal academic calculation — not an official transcript.', style: TextStyle(color: AppColors.accent, fontSize: 10, fontStyle: FontStyle.italic)),
      ]),
    );
  }

  Widget _r(String l, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(l, style: TextStyle(color: textSec, fontSize: 12)),
      Text(v, style: TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  );
}
