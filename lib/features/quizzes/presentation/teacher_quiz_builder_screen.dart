import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class TeacherQuizBuilderScreen extends ConsumerStatefulWidget {
  final TeacherQuizModel? existingQuiz;

  const TeacherQuizBuilderScreen({super.key, this.existingQuiz});

  @override
  ConsumerState<TeacherQuizBuilderScreen> createState() =>
      _TeacherQuizBuilderScreenState();
}

class _TeacherQuizBuilderScreenState extends ConsumerState<TeacherQuizBuilderScreen> {
  final _titleCtrl = TextEditingController();
  final _topicCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _sourceTextCtrl = TextEditingController();
  final _timeLimitCtrl = TextEditingController(text: '15');

  List<Map<String, dynamic>> _assignedCourses = [];
  int? _selectedCourseId;
  String _difficulty = 'medium';
  String _language = 'en';
  int _questionCount = 5;
  double _passPercentage = 70.0;
  int _maxAttempts = 1;
  bool _includeShortAnswer = true;
  bool _includeTrueFalse = true;

  TeacherQuizModel? _draft;
  List<TeacherQuizQuestionDraft> _questions = [];
  bool _loadingCourses = true;
  bool _busy = false;
  String? _aiWarning;

  @override
  void initState() {
    super.initState();
    if (widget.existingQuiz != null) {
      _draft = widget.existingQuiz;
      _titleCtrl.text = widget.existingQuiz!.title;
      _topicCtrl.text = widget.existingQuiz!.topic ?? '';
      _instructionsCtrl.text = widget.existingQuiz!.instructions ?? '';
      _timeLimitCtrl.text = '${widget.existingQuiz!.timeLimitMinutes}';
      _selectedCourseId = widget.existingQuiz!.courseId;
      _difficulty = widget.existingQuiz!.difficulty;
      _language = widget.existingQuiz!.language;
      _passPercentage = widget.existingQuiz!.passPercentage;
      _maxAttempts = widget.existingQuiz!.maxAttempts;
      _questions = widget.existingQuiz!.questions.map((q) {
        return TeacherQuizQuestionDraft(
          id: q.id,
          questionText: q.questionText,
          questionType: q.questionType,
          marks: q.marks,
          order: q.order,
          explanation: q.explanation,
          correctAnswerText: q.correctAnswerText,
          sourceReference: q.sourceReference,
          isAiGenerated: q.isAiGenerated,
          options: q.options
              .map((o) => TeacherQuizOptionDraft(
                    id: o.id,
                    optionText: o.optionText,
                    isCorrect: o.isCorrect,
                  ))
              .toList(),
        );
      }).toList();
    }
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    try {
      final isAdmin = ref.read(authStateProvider).user?.role == 'admin';
      final teacherRepo = ref.read(teacherRepositoryProvider);
      final list = isAdmin
          ? await teacherRepo.listCoursesCatalog()
          : await teacherRepo.getMyAssignedCourses();
      if (!mounted) return;
      final ids = list.map((c) => (c['id'] as num?)?.toInt()).whereType<int>().toSet();
      setState(() {
        _assignedCourses = list;
        if (_selectedCourseId != null && !ids.contains(_selectedCourseId)) {
          _selectedCourseId = ids.isNotEmpty ? ids.first : null;
        } else {
          _selectedCourseId ??= ids.isNotEmpty ? ids.first : null;
        }
        _loadingCourses = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCourses = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _topicCtrl.dispose();
    _instructionsCtrl.dispose();
    _sourceTextCtrl.dispose();
    _timeLimitCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.redAccent : Colors.green),
    );
  }

  Future<void> _generateAiDraft() async {
    if (_selectedCourseId == null) {
      _snack('Select an assigned course first.', error: true);
      return;
    }
    if (_topicCtrl.text.trim().length < 2) {
      _snack('Enter a topic to generate questions.', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _aiWarning = null;
    });
    try {
      final generated = await ref.read(quizRepositoryProvider).generateAiQuiz(
            courseId: _selectedCourseId!,
            topic: _topicCtrl.text,
            difficulty: _difficulty,
            questionCount: _questionCount,
            language: _language,
            sourceMaterial: _sourceTextCtrl.text,
            includeShortAnswer: _includeShortAnswer,
            includeTrueFalse: _includeTrueFalse,
          );
      if (!mounted) return;
      setState(() {
        _draft = generated;
        _titleCtrl.text = generated.title;
        _instructionsCtrl.text = generated.instructions ?? '';
        _timeLimitCtrl.text = '${generated.timeLimitMinutes}';
        _questions = generated.questions;
        _busy = false;
      });
      _snack('AI draft ready. Review & edit every question before approving!');
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _busy = false;
        _aiWarning = '$msg You can add questions manually below.';
      });
    }
  }

  Future<void> _addOrEditQuestionDialog({int? editIndex}) async {
    final existing = editIndex != null ? _questions[editIndex] : null;
    final built = await showDialog<TeacherQuizQuestionDraft>(
      context: context,
      builder: (_) => _QuestionEditorDialog(
        existing: existing,
        orderIndex: editIndex != null ? editIndex + 1 : _questions.length + 1,
      ),
    );
    if (!mounted || built == null) return;
    setState(() {
      if (editIndex != null) {
        _questions[editIndex] = built;
      } else {
        _questions.add(built);
      }
    });
  }

  Future<TeacherQuizModel?> _saveDraft() async {
    if (_titleCtrl.text.trim().length < 2) {
      _snack('Enter a quiz title.', error: true);
      return null;
    }
    if (_questions.isEmpty) {
      _snack('Add at least 1 question before saving.', error: true);
      return null;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(quizRepositoryProvider);
      final tl = (int.tryParse(_timeLimitCtrl.text.trim()) ?? 15).clamp(1, 240);
      final saved = _draft == null
          ? await repo.createManualQuiz(
              courseId: _selectedCourseId,
              title: _titleCtrl.text,
              instructions: _instructionsCtrl.text,
              topic: _topicCtrl.text,
              difficulty: _difficulty,
              language: _language,
              timeLimitMinutes: tl,
              passPercentage: _passPercentage,
              maxAttempts: _maxAttempts,
              questions: _questions,
            )
          : await repo.updateTeacherQuiz(
              _draft!.id,
              courseId: _selectedCourseId,
              title: _titleCtrl.text,
              instructions: _instructionsCtrl.text,
              topic: _topicCtrl.text,
              difficulty: _difficulty,
              language: _language,
              timeLimitMinutes: tl,
              passPercentage: _passPercentage,
              maxAttempts: _maxAttempts,
              questions: _questions,
              changeSummary: 'Teacher reviewed & edited quiz',
            );
      if (!mounted) return saved;
      setState(() {
        _draft = saved;
        _questions = saved.questions;
        _busy = false;
      });
      _snack('Saved draft v${saved.versionNumber}.');
      return saved;
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
      return null;
    }
  }

  Future<void> _approveAndPublish() async {
    final saved = await _saveDraft();
    if (saved == null) return;
    setState(() => _busy = true);
    try {
      final published = await ref.read(quizRepositoryProvider).approveQuiz(saved.id);
      if (!mounted) return;
      setState(() {
        _draft = published;
        _busy = false;
      });
      _snack('Quiz approved & published! You can now assign it from the Quizzes Hub.');
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Scaffold(
      backgroundColor: p.bgTop,
      appBar: AppBar(
        title: Text(_draft == null ? 'AI & Manual Quiz Builder' : 'Review & Edit Quiz'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // AI Generator Panel
          Material(
            color: p.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: p.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: p.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Teacher-Controlled AI Quiz Generator',
                        style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'AI creates a private draft first. Students never see questions until you review, edit, and approve.',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (_loadingCourses)
                  const LinearProgressIndicator()
                else if (_assignedCourses.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: _selectedCourseId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Assigned Course',
                      border: OutlineInputBorder(),
                    ),
                    items: _assignedCourses
                        .map((c) => DropdownMenuItem<int>(
                              value: (c['id'] as num).toInt(),
                              child: Text(c['title']?.toString() ?? 'Course'),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedCourseId = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: _topicCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Topic / Chapter',
                    hintText: 'e.g., Newton Laws or Derivatives',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final diffField = DropdownButtonFormField<String>(
                      initialValue: _difficulty,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Difficulty',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'easy', child: Text('Easy')),
                        DropdownMenuItem(value: 'medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'hard', child: Text('Hard')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _difficulty = v);
                      },
                    );
                    final countField = DropdownButtonFormField<int>(
                      initialValue: _questionCount,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Questions',
                        border: OutlineInputBorder(),
                      ),
                      items: const [3, 5, 10, 15]
                          .map((n) => DropdownMenuItem(value: n, child: Text('$n')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _questionCount = v);
                      },
                    );
                    final langField = DropdownButtonFormField<String>(
                      initialValue: _language,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Lang',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('EN')),
                        DropdownMenuItem(value: 'am', child: Text('AM')),
                        DropdownMenuItem(value: 'om', child: Text('OM')),
                        DropdownMenuItem(value: 'ti', child: Text('TI')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _language = v);
                      },
                    );
                    if (constraints.maxWidth >= 420) {
                      return Row(
                        children: [
                          Expanded(flex: 3, child: diffField),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: countField),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: langField),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        diffField,
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: countField),
                            const SizedBox(width: 10),
                            Expanded(child: langField),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _sourceTextCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Authorized Source Material (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include True/False questions'),
                  value: _includeTrueFalse,
                  onChanged: (v) => setState(() => _includeTrueFalse = v ?? true),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Short Answer questions'),
                  value: _includeShortAnswer,
                  onChanged: (v) => setState(() => _includeShortAnswer = v ?? true),
                ),
                if (_aiWarning != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_aiWarning!, style: const TextStyle(color: Colors.orange)),
                  ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onPressed: _busy ? null : _generateAiDraft,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(_busy ? 'Working...' : 'Generate AI Quiz Draft'),
                ),
              ],
            ),
          ),
          ),

          const SizedBox(height: 16),

          // Manual Settings + Question List
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Quiz Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _instructionsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Student Instructions',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final timeField = TextField(
                      controller: _timeLimitCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Time (min)',
                        border: OutlineInputBorder(),
                      ),
                    );
                    final passField = DropdownButtonFormField<double>(
                      initialValue: const [50.0, 60.0, 70.0, 75.0, 80.0].contains(_passPercentage)
                          ? _passPercentage
                          : 70.0,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pass %',
                        border: OutlineInputBorder(),
                      ),
                      items: const [50.0, 60.0, 70.0, 75.0, 80.0]
                          .map((v) => DropdownMenuItem(value: v, child: Text('${v.toInt()}%')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _passPercentage = v);
                      },
                    );
                    final attemptsField = DropdownButtonFormField<int>(
                      initialValue: const [1, 2, 3, 5].contains(_maxAttempts) ? _maxAttempts : 1,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Attempts',
                        border: OutlineInputBorder(),
                      ),
                      items: const [1, 2, 3, 5]
                          .map((n) => DropdownMenuItem(value: n, child: Text('${n}x')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _maxAttempts = v);
                      },
                    );
                    if (constraints.maxWidth >= 420) {
                      return Row(
                        children: [
                          Expanded(child: timeField),
                          const SizedBox(width: 8),
                          Expanded(child: passField),
                          const SizedBox(width: 8),
                          Expanded(child: attemptsField),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: timeField),
                            const SizedBox(width: 8),
                            Expanded(child: passField),
                          ],
                        ),
                        const SizedBox(height: 10),
                        attemptsField,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Questions (${_questions.length})',
                        style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      onPressed: () => _addOrEditQuestionDialog(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Question'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...List.generate(_questions.length, (i) {
                  final q = _questions[i];
                  return Card(
                    child: ListTile(
                      title: Text('${i + 1}. ${q.questionText}'),
                      subtitle: Text(
                        '${q.questionType} • ${q.marks} pts${q.sourceReference != null ? ' • ${q.sourceReference}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _addOrEditQuestionDialog(editIndex: i),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            onPressed: () => setState(() => _questions.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        onPressed: _busy ? null : _saveDraft,
                        child: const Text('Save Draft', textAlign: TextAlign.center),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        onPressed: _busy ? null : _approveAndPublish,
                        child: Text(
                          _draft?.isPublished == true ? 'Save & Keep Published' : 'Approve & Publish',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionEditorDialog extends StatefulWidget {
  final TeacherQuizQuestionDraft? existing;
  final int orderIndex;

  const _QuestionEditorDialog({
    required this.existing,
    required this.orderIndex,
  });

  @override
  State<_QuestionEditorDialog> createState() => _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends State<_QuestionEditorDialog> {
  late final TextEditingController _qTextCtrl;
  late final TextEditingController _marksCtrl;
  late final TextEditingController _explCtrl;
  late final TextEditingController _ansTextCtrl;
  late final List<TextEditingController> _optCtrls;
  late String _qType;
  int _correctIdx = 0;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _qTextCtrl = TextEditingController(text: existing?.questionText ?? '');
    _marksCtrl = TextEditingController(text: '${existing?.marks ?? 2.0}');
    _explCtrl = TextEditingController(text: existing?.explanation ?? '');
    _ansTextCtrl = TextEditingController(text: existing?.correctAnswerText ?? '');
    _qType = existing?.questionType ?? 'single_choice';
    if (!['single_choice', 'true_false', 'short_answer'].contains(_qType)) {
      _qType = 'single_choice';
    }
    _optCtrls = <TextEditingController>[
      for (int i = 0; i < 4; i++)
        TextEditingController(
          text: existing != null && i < existing.options.length ? existing.options[i].optionText : '',
        ),
    ];
    if (existing != null) {
      final found = existing.options.indexWhere((o) => o.isCorrect);
      if (found >= 0) _correctIdx = found;
    }
  }

  @override
  void dispose() {
    _qTextCtrl.dispose();
    _marksCtrl.dispose();
    _explCtrl.dispose();
    _ansTextCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_qTextCtrl.text.trim().length < 2) {
      setState(() => _dialogError = 'Enter a question prompt first.');
      return;
    }
    final parsedMarks = double.tryParse(_marksCtrl.text.trim());
    if (parsedMarks == null || parsedMarks <= 0) {
      setState(() => _dialogError = 'Marks must be greater than 0.');
      return;
    }
    final opts = <TeacherQuizOptionDraft>[];
    if (_qType != 'short_answer') {
      final limit = _qType == 'true_false' ? 2 : 4;
      for (int i = 0; i < limit; i++) {
        if (_optCtrls[i].text.trim().isNotEmpty) {
          opts.add(
            TeacherQuizOptionDraft(
              optionText: _optCtrls[i].text.trim(),
              isCorrect: i == _correctIdx,
            ),
          );
        }
      }
      if (opts.length < 2) {
        setState(() => _dialogError = 'Enter at least 2 answer options.');
        return;
      }
      if (!opts.any((o) => o.isCorrect)) {
        setState(() => _dialogError = 'Mark one filled option as the correct answer.');
        return;
      }
    }
    final built = TeacherQuizQuestionDraft(
      id: widget.existing?.id,
      questionText: _qTextCtrl.text.trim(),
      questionType: _qType,
      marks: parsedMarks,
      order: widget.orderIndex,
      explanation: _explCtrl.text.trim().isEmpty ? null : _explCtrl.text.trim(),
      correctAnswerText: _ansTextCtrl.text.trim().isEmpty ? null : _ansTextCtrl.text.trim(),
      options: opts,
    );
    Navigator.pop(context, built);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(widget.existing == null ? 'Add Question' : 'Edit Question'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_dialogError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _dialogError!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _qType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Question Type'),
                    items: const [
                      DropdownMenuItem(value: 'single_choice', child: Text('Multiple Choice')),
                      DropdownMenuItem(value: 'true_false', child: Text('True / False')),
                      DropdownMenuItem(value: 'short_answer', child: Text('Short Answer')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _qType = v;
                          _dialogError = null;
                          if (v == 'true_false') {
                            _optCtrls[0].text = 'True';
                            _optCtrls[1].text = 'False';
                            if (_correctIdx > 1) _correctIdx = 0;
                          }
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _marksCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Marks'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _qTextCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Question Text'),
            ),
            const SizedBox(height: 8),
            if (_qType == 'short_answer')
              TextField(
                controller: _ansTextCtrl,
                decoration: const InputDecoration(labelText: 'Reference Correct Answer'),
              )
            else ...[
              for (int i = 0; i < (_qType == 'true_false' ? 2 : 4); i++)
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _correctIdx == i
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: _correctIdx == i ? Colors.green : null,
                      ),
                      onPressed: () => setState(() => _correctIdx = i),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _optCtrls[i],
                        decoration: InputDecoration(labelText: 'Option ${i + 1}'),
                      ),
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _explCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Explanation (shown after submit)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: _save,
          child: const Text('Save Question'),
        ),
      ],
    );
  }
}
