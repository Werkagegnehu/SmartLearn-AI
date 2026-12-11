import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartlearn_ai/core/theme/app_palette.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/groups/data/study_group_repository.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_provider.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_result_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_taking_screen.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/teacher_quiz_builder_screen.dart';
import 'package:smartlearn_ai/features/teacher/data/teacher_repository.dart';

class QuizzesHubScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const QuizzesHubScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<QuizzesHubScreen> createState() => _QuizzesHubScreenState();
}

class _QuizzesHubScreenState extends ConsumerState<QuizzesHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _teacherFilter = 'all'; // all, published, draft
  String _studentFilter = 'all'; // all, todo, completed
  String _gradingFilter = 'needs_review'; // needs_review, all

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(quizzesListProvider(null));
    ref.invalidate(myQuizAttemptsProvider);
    ref.invalidate(teacherQuizzesProvider(null));
    ref.invalidate(teacherGradingQueueProvider('needs_review'));
    ref.invalidate(teacherGradingQueueProvider('all'));
  }

  ButtonStyle _compactButtonStyle({Color? bg, Color? fg}) {
    return ElevatedButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      tapTargetSize: MaterialTapTargetSize.padded,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  ButtonStyle _compactOutlinedStyle() {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      tapTargetSize: MaterialTapTargetSize.padded,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  Future<void> _showAssignQuizDialog(TeacherQuizModel quiz) async {
    final isAdmin = ref.read(authStateProvider).user?.role == 'admin';
    List<Map<String, dynamic>> courses = [];
    List<StudyGroupSummary> groups = [];
    try {
      final teacherRepo = ref.read(teacherRepositoryProvider);
      courses = isAdmin
          ? await teacherRepo.listCoursesCatalog()
          : await teacherRepo.getMyAssignedCourses();
      groups = await ref.read(studyGroupRepositoryProvider).listGroups();
    } catch (_) {}
    if (!mounted) return;

    final validCourseIds = courses
        .map((c) => (c['id'] as num?)?.toInt())
        .whereType<int>()
        .toSet();
    int? selectedCourseId = validCourseIds.contains(quiz.courseId)
        ? quiz.courseId
        : (validCourseIds.isNotEmpty ? validCourseIds.first : null);
    int? selectedGroupId;
    int maxAttempts = const [1, 2, 3, 5].contains(quiz.maxAttempts) ? quiz.maxAttempts : 1;
    DateTime? dueAt = quiz.dueAt;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Assign "${quiz.title}"'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (courses.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: selectedCourseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Course'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None (Group Only)')),
                      ...courses.map(
                        (c) => DropdownMenuItem<int?>(
                          value: (c['id'] as num).toInt(),
                          child: Text(c['title']?.toString() ?? 'Course'),
                        ),
                      ),
                    ],
                    onChanged: (v) => setS(() => selectedCourseId = v),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'No assigned courses loaded. You can still assign this quiz to a Study Group.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 10),
                if (groups.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: selectedGroupId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Study Group Target'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Entire Course')),
                      ...groups.map((g) => DropdownMenuItem<int?>(value: g.id, child: Text(g.name))),
                    ],
                    onChanged: (v) => setS(() => selectedGroupId = v),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: maxAttempts,
                  decoration: const InputDecoration(labelText: 'Allowed Attempts'),
                  items: [1, 2, 3, 5]
                      .map((n) => DropdownMenuItem(value: n, child: Text('$n attempt(s)')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => maxAttempts = v);
                  },
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    dueAt == null
                        ? 'No deadline set'
                        : 'Due: ${DateFormat('MMM d, y HH:mm').format(dueAt!.toLocal())}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dueAt != null)
                        IconButton(
                          tooltip: 'Clear deadline',
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setS(() => dueAt = null),
                        ),
                      const Icon(Icons.calendar_today_rounded, size: 18),
                    ],
                  ),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: dueAt ?? DateTime.now().add(const Duration(days: 3)),
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (d == null) return;
                    setS(() => dueAt = DateTime(d.year, d.month, d.day, 23, 59));
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: _compactButtonStyle(),
              onPressed: (selectedCourseId == null && selectedGroupId == null)
                  ? null
                  : () async {
                      try {
                        await ref.read(quizRepositoryProvider).assignQuiz(
                              quiz.id,
                              courseId: selectedCourseId,
                              groupId: selectedGroupId,
                              dueAt: dueAt,
                              maxAttempts: maxAttempts,
                            );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Quiz assigned and students notified.'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                        _refresh();
                      } catch (e) {
                        if (!ctx.mounted) return;
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().replaceFirst('Exception: ', '')),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTeacherAttemptsSheet(TeacherQuizModel quiz) async {
    List<QuizResultModel> attempts = [];
    try {
      attempts = await ref.read(quizRepositoryProvider).getQuizAttempts(quiz.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          builder: (_, ctrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Submissions: ${quiz.title}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: attempts.isEmpty
                    ? const Center(child: Text('No student submissions yet.'))
                    : ListView.builder(
                        controller: ctrl,
                        padding: const EdgeInsets.all(16),
                        itemCount: attempts.length,
                        itemBuilder: (_, idx) {
                          final att = attempts[idx];
                          final needsRev = att.status == 'needs_review';
                          return Card(
                            child: ListTile(
                              title: Text(att.studentName ?? 'Student #${att.studentId}'),
                              subtitle: Text(
                                'Score: ${att.score}/${att.maxScore} (${att.percentage.toStringAsFixed(1)}%) • ${needsRev ? 'Needs Review' : att.status}',
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  Navigator.pop(ctx);
                                  await _openGradeAttemptDialog(att);
                                },
                                child: Text(needsRev ? 'Grade' : 'Review'),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openGradeAttemptDialog(QuizResultModel attempt) async {
    QuizResultModel fullAttempt = attempt;
    try {
      fullAttempt = await ref.read(quizRepositoryProvider).getAttemptDetail(attempt.id);
    } catch (_) {}
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _GradeAttemptDialog(
        attempt: fullAttempt,
        onSave: (grades, feedback) async {
          await ref.read(quizRepositoryProvider).gradeAttempt(
                fullAttempt.id,
                grades: grades,
                overallFeedback: feedback,
              );
        },
        onSavedSuccess: () {
          _refresh();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Grades saved and student notified.'),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _confirmDeleteQuiz(TeacherQuizModel quiz) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Quiz?'),
        content: Text('Remove "${quiz.title}" from active quizzes?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: _compactButtonStyle(bg: Colors.redAccent, fg: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(quizRepositoryProvider).deleteQuiz(quiz.id);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quiz deleted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _startOrOpenStudentQuiz(QuizModel q) async {
    try {
      if (q.canAttempt) {
        final fullQuiz = await ref.read(quizRepositoryProvider).getQuizDetail(q.id);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => QuizTakingScreen(quiz: fullQuiz)),
        );
        _refresh();
      } else if (q.lastAttemptId != null) {
        await _openAttemptResultById(q.lastAttemptId!, q.id);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _openAttemptResultById(int attemptId, int quizId) async {
    try {
      final full = await ref.read(quizRepositoryProvider).getAttemptDetail(attemptId);
      final qz = await ref.read(quizRepositoryProvider).getQuizDetail(quizId);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => QuizResultScreen(
            quiz: qz,
            selectedAnswers: {
              for (final a in full.answers)
                if (a.selectedOptionId != null) a.questionId: a.selectedOptionId!,
            },
            textAnswers: {
              for (final a in full.answers)
                if (a.textAnswer != null) a.questionId: a.textAnswer!,
            },
            result: full,
          ),
        ),
      );
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final user = ref.watch(authStateProvider).user;
    final isTeacherOrAdmin = user != null &&
        (user.role == 'admin' || (user.role == 'teacher' && user.verificationStatus == 'APPROVED'));
    final tabCount = isTeacherOrAdmin ? 3 : 2;
    final safeInitial = widget.initialTabIndex.clamp(0, tabCount - 1);

    return DefaultTabController(
      length: tabCount,
      initialIndex: safeInitial,
      child: Scaffold(
        backgroundColor: p.bgTop,
        appBar: AppBar(
          title: const Text('Quizzes & Assessments'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
          ],
          bottom: TabBar(
            isScrollable: isTeacherOrAdmin,
            tabAlignment: isTeacherOrAdmin ? TabAlignment.start : TabAlignment.fill,
            tabs: isTeacherOrAdmin
                ? const [
                    Tab(text: 'Manage Quizzes'),
                    Tab(text: 'Grading Queue'),
                    Tab(text: 'Student View'),
                  ]
                : const [
                    Tab(text: 'Available'),
                    Tab(text: 'My Attempts'),
                  ],
          ),
        ),
        floatingActionButton: isTeacherOrAdmin
            ? FloatingActionButton.extended(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TeacherQuizBuilderScreen()),
                  ).then((_) => _refresh());
                },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('AI / Create Quiz'),
              )
            : null,
        body: TabBarView(
          children: isTeacherOrAdmin
              ? [
                  _buildTeacherQuizzesTab(p),
                  _buildTeacherGradingQueueTab(p),
                  _buildStudentQuizzesTab(p, isPreview: true),
                ]
              : [
                  _buildStudentQuizzesTab(p),
                  _buildMyAttemptsTab(p),
                ],
        ),
      ),
    );
  }

  Widget _buildFilterHeader(
    AppPalette p, {
    required String hint,
    required List<({String id, String label})> chips,
    required String activeChip,
    required ValueChanged<String> onChipChanged,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            style: TextStyle(color: p.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: p.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: p.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: p.border),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: chips.map((c) {
                  final selected = c.id == activeChip;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c.label),
                      selected: selected,
                      onSelected: (_) => onChipChanged(c.id),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherQuizzesTab(AppPalette p) {
    final asyncQuizzes = ref.watch(teacherQuizzesProvider(null));
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return asyncQuizzes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => _errorState(p, err.toString()),
      data: (rawList) {
        final list = rawList.where((q) {
          if (_teacherFilter == 'published' && !q.isPublished) return false;
          if (_teacherFilter == 'draft' && q.isPublished) return false;
          if (_searchQuery.isNotEmpty) {
            final hay = '${q.title} ${q.courseTitle ?? ''} ${q.topic ?? ''}'.toLowerCase();
            if (!hay.contains(_searchQuery)) return false;
          }
          return true;
        }).toList();

        return Column(
          children: [
            _buildFilterHeader(
              p,
              hint: 'Search your quizzes...',
              chips: const [
                (id: 'all', label: 'All'),
                (id: 'published', label: 'Published'),
                (id: 'draft', label: 'Drafts'),
              ],
              activeChip: _teacherFilter,
              onChipChanged: (v) => setState(() => _teacherFilter = v),
            ),
            Expanded(
              child: list.isEmpty
                  ? _emptyState(
                      p,
                      icon: Icons.quiz_outlined,
                      title: rawList.isEmpty ? 'No Teacher Quizzes Yet' : 'No Matching Quizzes',
                      subtitle: rawList.isEmpty
                          ? 'Tap "AI / Create Quiz" to build an AI-assisted or manual assessment for your course.'
                          : 'Try clearing the search or switching filters.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async => _refresh(),
                      child: ListView.separated(
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 96 + bottomInset),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final q = list[idx];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            q.title,
                                            style: TextStyle(
                                              color: p.textPrimary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          if (q.courseTitle != null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              q.courseTitle!,
                                              style: TextStyle(color: p.accent, fontSize: 12, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: q.isPublished
                                            ? Colors.green.withValues(alpha: 0.16)
                                            : Colors.orange.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        q.isPublished ? 'Published v${q.versionNumber}' : 'Draft v${q.versionNumber}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: q.isPublished ? Colors.green : Colors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${q.questions.length} Qs • ${q.difficulty} • ${q.timeLimitMinutes} min • Pass ${q.passPercentage.toInt()}% • ${q.maxAttempts}x max',
                                  style: TextStyle(color: p.textMuted, fontSize: 12),
                                ),
                                if (q.assignedTargetsSummary.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Assigned: ${q.assignedTargetsSummary.join(' | ')}',
                                    style: TextStyle(color: p.textSecondary, fontSize: 11.5),
                                  ),
                                ],
                                if (q.pendingReviewsCount > 0) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${q.pendingReviewsCount} submission(s) waiting for manual review',
                                      style: const TextStyle(color: Colors.amber, fontSize: 11.5, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton(
                                      style: _compactOutlinedStyle(),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => TeacherQuizBuilderScreen(existingQuiz: q),
                                          ),
                                        ).then((_) => _refresh());
                                      },
                                      child: const Text('Edit'),
                                    ),
                                    if (!q.isPublished)
                                      ElevatedButton(
                                        style: _compactButtonStyle(),
                                        onPressed: () async {
                                          try {
                                            await ref.read(quizRepositoryProvider).approveQuiz(q.id);
                                            _refresh();
                                          } catch (e) {
                                            if (!mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(e.toString().replaceFirst('Exception: ', '')),
                                                backgroundColor: Colors.redAccent,
                                              ),
                                            );
                                          }
                                        },
                                        child: const Text('Approve & Publish'),
                                      ),
                                    if (q.isPublished) ...[
                                      OutlinedButton(
                                        style: _compactOutlinedStyle(),
                                        onPressed: () => _showAssignQuizDialog(q),
                                        child: const Text('Assign'),
                                      ),
                                      OutlinedButton(
                                        style: _compactOutlinedStyle(),
                                        onPressed: () async {
                                          try {
                                            await ref.read(quizRepositoryProvider).unpublishQuiz(q.id);
                                            _refresh();
                                          } catch (e) {
                                            if (!mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(e.toString().replaceFirst('Exception: ', '')),
                                                backgroundColor: Colors.redAccent,
                                              ),
                                            );
                                          }
                                        },
                                        child: const Text('Unpublish'),
                                      ),
                                    ],
                                    TextButton(
                                      onPressed: () => _showTeacherAttemptsSheet(q),
                                      child: Text('Submissions (${q.submissionsCount})'),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete Quiz',
                                      onPressed: () => _confirmDeleteQuiz(q),
                                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTeacherGradingQueueTab(AppPalette p) {
    final asyncQueue = ref.watch(teacherGradingQueueProvider(_gradingFilter));
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Needs Review'),
                  selected: _gradingFilter == 'needs_review',
                  onSelected: (_) => setState(() => _gradingFilter = 'needs_review'),
                ),
                ChoiceChip(
                  label: const Text('All Submissions'),
                  selected: _gradingFilter == 'all',
                  onSelected: (_) => setState(() => _gradingFilter = 'all'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: asyncQueue.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _errorState(p, err.toString()),
            data: (items) {
              if (items.isEmpty) {
                return _emptyState(
                  p,
                  icon: Icons.grading_rounded,
                  title: _gradingFilter == 'needs_review'
                      ? 'All Submissions Graded'
                      : 'No Student Submissions Yet',
                  subtitle: _gradingFilter == 'needs_review'
                      ? 'Short-answer and pending submissions needing review will appear here.'
                      : 'Student attempts across your quizzes will appear here once submitted.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _refresh(),
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 96 + bottomInset),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final att = items[idx];
                    final needsRev = att.status == 'needs_review';
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: needsRev ? Colors.orange.withValues(alpha: 0.6) : p.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  att.studentName ?? 'Student #${att.studentId}',
                                  style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  att.quizTitle ?? 'Quiz #${att.quizId}',
                                  style: TextStyle(color: p.accent, fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${att.score}/${att.maxScore} (${att.percentage.toStringAsFixed(1)}%) • ${needsRev ? 'Needs Review' : 'Graded'}',
                                  style: TextStyle(color: p.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            style: _compactButtonStyle(
                              bg: needsRev ? Colors.orange : null,
                              fg: needsRev ? Colors.white : null,
                            ),
                            onPressed: () => _openGradeAttemptDialog(att),
                            child: Text(needsRev ? 'Grade' : 'Review'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStudentQuizzesTab(AppPalette p, {bool isPreview = false}) {
    final asyncQuizzes = ref.watch(quizzesListProvider(null));
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return asyncQuizzes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => _errorState(p, err.toString()),
      data: (rawList) {
        final list = rawList.where((q) {
          if (_studentFilter == 'todo' && !q.canAttempt) return false;
          if (_studentFilter == 'completed' && q.attemptsUsed == 0) return false;
          if (_searchQuery.isNotEmpty) {
            final hay = '${q.title} ${q.courseTitle ?? ''} ${q.topic ?? ''} ${q.teacherName ?? ''}'
                .toLowerCase();
            if (!hay.contains(_searchQuery)) return false;
          }
          return true;
        }).toList();

        return Column(
          children: [
            _buildFilterHeader(
              p,
              hint: 'Search quizzes or courses...',
              chips: const [
                (id: 'all', label: 'All'),
                (id: 'todo', label: 'To Do'),
                (id: 'completed', label: 'Completed'),
              ],
              activeChip: _studentFilter,
              onChipChanged: (v) => setState(() => _studentFilter = v),
            ),
            Expanded(
              child: list.isEmpty
                  ? _emptyState(
                      p,
                      icon: Icons.assignment_outlined,
                      title: rawList.isEmpty ? 'No Assigned Quizzes Right Now' : 'No Matching Quizzes',
                      subtitle: rawList.isEmpty
                          ? 'Published quizzes from your enrolled courses and study groups will appear here.'
                          : 'Try clearing your search or switching quiz filters.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async => _refresh(),
                      child: ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          4,
                          16,
                          (isPreview ? 96 : 28) + bottomInset,
                        ),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final q = list[idx];
                          final effDue = q.effectiveDueAt ?? q.dueAt;
                          final isClosed = effDue != null && DateTime.now().isAfter(effDue);
                          final exhausted = !isPreview && !q.canAttempt && q.lastAttemptId != null;

                          final String statusLabel;
                          final Color statusColor;
                          if (q.lastAttemptStatus == 'needs_review' && exhausted) {
                            statusLabel = 'Pending Review';
                            statusColor = Colors.orange;
                          } else if (q.lastAttemptPercentage != null && q.attemptsUsed > 0) {
                            statusLabel = 'Best: ${q.lastAttemptPercentage!.toStringAsFixed(0)}%';
                            statusColor = Colors.green;
                          } else if (isClosed) {
                            statusLabel = 'Closed';
                            statusColor = Colors.redAccent;
                          } else {
                            statusLabel = 'Ready';
                            statusColor = p.accent;
                          }

                          final String btnLabel;
                          final IconData btnIcon;
                          if (isPreview) {
                            btnLabel = 'Preview Quiz';
                            btnIcon = Icons.visibility_rounded;
                          } else if (q.canAttempt) {
                            btnLabel = q.attemptsUsed > 0
                                ? 'Retake (${q.attemptsUsed}/${q.effectiveMaxAttempts})'
                                : 'Start Quiz';
                            btnIcon = Icons.play_arrow_rounded;
                          } else if (q.lastAttemptId != null) {
                            btnLabel = 'View Result';
                            btnIcon = Icons.fact_check_rounded;
                          } else if (isClosed) {
                            btnLabel = 'Deadline Passed';
                            btnIcon = Icons.lock_clock_rounded;
                          } else {
                            btnLabel = 'Unavailable';
                            btnIcon = Icons.block_rounded;
                          }

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: p.accent.withValues(alpha: 0.16),
                                      child: Icon(Icons.quiz_rounded, color: p.accent, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            alignment: WrapAlignment.spaceBetween,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                q.title,
                                                style: TextStyle(
                                                  color: p.textPrimary,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: statusColor.withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  statusLabel,
                                                  style: TextStyle(
                                                    color: statusColor,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (q.courseTitle != null || q.teacherName != null) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              [
                                                if (q.courseTitle != null) q.courseTitle!,
                                                if (q.teacherName != null) 'by ${q.teacherName!}',
                                              ].join(' • '),
                                              style: TextStyle(color: p.textSecondary, fontSize: 12),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  children: [
                                    _metaBadge(p, Icons.help_outline_rounded, '${q.questions.length} Qs'),
                                    _metaBadge(p, Icons.timer_outlined, '${q.timeLimitMinutes} min'),
                                    _metaBadge(p, Icons.check_circle_outline_rounded, 'Pass ${q.passPercentage.toInt()}%'),
                                    if (!isPreview)
                                      _metaBadge(
                                        p,
                                        Icons.repeat_rounded,
                                        'Attempts ${q.attemptsUsed}/${q.effectiveMaxAttempts}',
                                      ),
                                    if (effDue != null)
                                      _metaBadge(
                                        p,
                                        Icons.event_rounded,
                                        'Due ${DateFormat('MMM d, HH:mm').format(effDue.toLocal())}',
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(double.infinity, 44),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: (isPreview || q.canAttempt || q.lastAttemptId != null)
                                        ? () => _startOrOpenStudentQuiz(q)
                                        : null,
                                    icon: Icon(btnIcon, size: 18),
                                    label: Text(
                                      btnLabel,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _metaBadge(AppPalette p, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: p.inputFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: p.textMuted),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: p.textSecondary, fontSize: 11.5)),
        ],
      ),
    );
  }

  Widget _buildMyAttemptsTab(AppPalette p) {
    final asyncAttempts = ref.watch(myQuizAttemptsProvider);
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return asyncAttempts.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => _errorState(p, err.toString()),
      data: (attempts) {
        if (attempts.isEmpty) {
          return _emptyState(
            p,
            icon: Icons.history_edu_rounded,
            title: 'No Quiz Attempts Yet',
            subtitle: 'Completed quiz attempts, scores, and teacher feedback will appear here.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 28 + bottomInset),
            itemCount: attempts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, idx) {
              final att = attempts[idx];
              final needsReview = att.status == 'needs_review';
              final statusColor = needsReview
                  ? Colors.orange
                  : (att.isPassed ? Colors.green : Colors.redAccent);
              final statusLabel = needsReview
                  ? 'Pending Review'
                  : (att.isPassed ? 'Passed' : 'Not Passed');

              return Card(
                color: p.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: p.border),
                ),
                child: ListTile(
                  leading: Icon(
                    needsReview
                        ? Icons.hourglass_top_rounded
                        : (att.isPassed ? Icons.verified_rounded : Icons.cancel_outlined),
                    color: statusColor,
                  ),
                  title: Text(
                    att.quizTitle ?? 'Quiz #${att.quizId}',
                    style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (att.courseTitle != null)
                        Text(att.courseTitle!, style: TextStyle(color: p.accent, fontSize: 11.5)),
                      Text(
                        '${att.score}/${att.maxScore} (${att.percentage.toStringAsFixed(1)}%) • $statusLabel',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      if (att.teacherFeedback != null && att.teacherFeedback!.isNotEmpty)
                        Text(
                          'Feedback: ${att.teacherFeedback}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.amber, fontSize: 11.5),
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openAttemptResultById(att.id, att.quizId),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _errorState(AppPalette p, String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 46, color: p.textMuted),
            const SizedBox(height: 10),
            Text(
              msg.replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textPrimary),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: _compactButtonStyle(),
              onPressed: _refresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(
    AppPalette p, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(icon, size: 60, color: p.textMuted),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textSecondary, height: 1.5),
        ),
      ],
    );
  }
}

class _GradeAttemptDialog extends StatefulWidget {
  final QuizResultModel attempt;
  final Future<void> Function(List<Map<String, dynamic>> grades, String feedback) onSave;
  final VoidCallback onSavedSuccess;

  const _GradeAttemptDialog({
    required this.attempt,
    required this.onSave,
    required this.onSavedSuccess,
  });

  @override
  State<_GradeAttemptDialog> createState() => _GradeAttemptDialogState();
}

class _GradeAttemptDialogState extends State<_GradeAttemptDialog> {
  late final TextEditingController _feedbackCtrl;
  final Map<int, TextEditingController> _marksCtrls = {};
  final Map<int, TextEditingController> _commentCtrls = {};
  String? _gradeErr;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _feedbackCtrl = TextEditingController(text: widget.attempt.teacherFeedback ?? '');
    for (final ans in widget.attempt.answers) {
      _marksCtrls[ans.id] = TextEditingController(text: '${ans.marksObtained}');
      _commentCtrls[ans.id] = TextEditingController(text: ans.teacherComment ?? '');
    }
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    for (final c in _marksCtrls.values) {
      c.dispose();
    }
    for (final c in _commentCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final grades = <Map<String, dynamic>>[];
    for (final a in widget.attempt.answers) {
      final raw = _marksCtrls[a.id]?.text.trim() ?? '';
      final parsed = double.tryParse(raw);
      if (parsed == null || parsed < 0 || parsed > a.maxMarks) {
        setState(() => _gradeErr = 'Enter valid marks between 0 and ${a.maxMarks} for every question.');
        return;
      }
      grades.add({
        'answer_id': a.id,
        'marks_obtained': parsed,
        'teacher_comment': _commentCtrls[a.id]?.text.trim() ?? '',
      });
    }
    setState(() {
      _saving = true;
      _gradeErr = null;
    });
    try {
      await widget.onSave(grades, _feedbackCtrl.text);
      if (!mounted) return;
      Navigator.pop(context);
      widget.onSavedSuccess();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _gradeErr = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Grade ${widget.attempt.studentName ?? 'Submission'}'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_gradeErr != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_gradeErr!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                ),
              ...widget.attempt.answers.map(
                (ans) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: ans.needsManualReview ? Colors.orange : Colors.grey.shade400,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ans.questionText ?? 'Question',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (ans.needsManualReview)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Review',
                                style: TextStyle(color: Colors.orange, fontSize: 10.5, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (ans.textAnswer != null && ans.textAnswer!.isNotEmpty)
                        Text('Student Answer: ${ans.textAnswer}', style: const TextStyle(color: Colors.blueAccent))
                      else if (ans.selectedOptionId != null)
                        Text(
                          ans.isCorrect == true ? 'Selected correct option' : 'Selected option #${ans.selectedOptionId}',
                          style: TextStyle(color: ans.isCorrect == true ? Colors.green : Colors.redAccent, fontSize: 12),
                        ),
                      if (ans.correctAnswerText != null && ans.correctAnswerText!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Reference: ${ans.correctAnswerText}',
                          style: const TextStyle(color: Colors.green, fontSize: 11.5),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _marksCtrls[ans.id],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Marks (max ${ans.maxMarks})',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _commentCtrls[ans.id],
                              decoration: const InputDecoration(
                                labelText: 'Comment',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              TextField(
                controller: _feedbackCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Overall Teacher Feedback',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          onPressed: _saving ? null : _submit,
          child: const Text('Save Grades'),
        ),
      ],
    );
  }
}
