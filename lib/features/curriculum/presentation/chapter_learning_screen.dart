import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/web_resource_screen.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_taking_screen.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_player_screen.dart';

class ChapterLearningScreen extends ConsumerStatefulWidget {
  final CurriculumSubjectModel subject;
  final CurriculumUnitModel unit;
  final CurriculumLessonModel lesson;
  final List<CurriculumLessonModel> allLessonsInUnit;
  final int currentLessonIndex;
  final List<CurriculumResourceModel> subjectTextbooks;
  final List<VideoModel> unitVideos;

  const ChapterLearningScreen({
    super.key,
    required this.subject,
    required this.unit,
    required this.lesson,
    this.allLessonsInUnit = const [],
    this.currentLessonIndex = 0,
    this.subjectTextbooks = const [],
    this.unitVideos = const [],
  });

  @override
  ConsumerState<ChapterLearningScreen> createState() => _ChapterLearningScreenState();
}

class _ChapterLearningScreenState extends ConsumerState<ChapterLearningScreen> {
  bool _isCompleted = false;
  bool _isSavingProgress = false;
  final Map<int, int> _selectedPracticeOption = {};
  final Map<int, bool> _revealedPracticeAnswer = {};

  CurriculumLessonModel get _baseLesson => widget.lesson;

  @override
  void initState() {
    super.initState();
    _isCompleted = widget.lesson.isCompleted;
  }

  Future<void> _toggleComplete(CurriculumLessonModel lesson) async {
    if (_isSavingProgress) return;
    final nextVal = !_isCompleted;
    setState(() => _isSavingProgress = true);
    final ok = await ref
        .read(curriculumRepositoryProvider)
        .recordCurriculumLessonProgress(lesson.id, isCompleted: nextVal, watchedSeconds: 180);
    if (!mounted) return;
    setState(() {
      _isSavingProgress = false;
      if (ok) _isCompleted = nextVal;
    });
    if (ok) {
      ref.invalidate(subjectDetailProvider(widget.subject.id));
      ref.invalidate(subjectEnrollmentProvider(widget.subject.id));
      ref.invalidate(curriculumContinueLearningProvider);
      ref.invalidate(curriculumSubjectsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextVal
                ? context.tr('lesson_marked_done_snack', {'title': lesson.title})
                : 'Lesson completion status updated.',
          ),
        ),
      );
    }
  }

  void _askAiTutor(CurriculumLessonModel lesson) {
    final prompt =
        'Explain "${lesson.title}" from ${widget.subject.name} (${widget.subject.gradeLevel}), Unit ${widget.unit.unitNumber}: ${widget.unit.title}.'
        '${(lesson.keyConcepts ?? '').isNotEmpty ? ' Focus on: ${lesson.keyConcepts}.' : ''} Provide clear explanations aligned to Ethiopian syllabus and a step-by-step practice problem.';
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AiTutorScreen(initialPrompt: prompt)),
    );
  }

  void _openResource(CurriculumResourceModel res) {
    if (res.isPdfDocument) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(resource: res.toLibraryResource(subject: widget.subject)),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WebResourceScreen(
          title: res.title,
          url: res.resourceUrl,
          sourceName: res.author,
          categoryLabel: res.resourceType,
          isVerified: res.isVerified,
        ),
      ),
    );
  }

  void _openSummaryVideo(CurriculumVideoSummaryModel v) {
    final source = YouTubeUtils.resolveSource(url: v.youtubeUrl, explicitSourceType: v.sourceType);
    final video = VideoModel(
      id: v.id,
      title: v.title,
      description: v.description ?? widget.unit.title,
      youtubeUrl: v.youtubeUrl,
      sourceUrl: v.youtubeUrl,
      provider: source.type == VideoSourceType.youtube ? 'youtube' : v.sourceType,
      youtubeVideoId: v.youtubeVideoId.isNotEmpty ? v.youtubeVideoId : (source.youtubeVideoId ?? ''),
      playlistId: source.playlistId,
      sourceType: v.sourceType,
      thumbnailUrl: v.thumbnailUrl ??
          (source.youtubeVideoId != null ? YouTubeUtils.getThumbnailUrl(source.youtubeVideoId) : ''),
      durationSeconds: v.durationSeconds,
      channelTitle: v.channelTitle,
      category: widget.subject.name,
      gradeLevel: widget.subject.gradeLevel,
      subject: widget.subject.name,
      unitTitle: widget.unit.title,
      isVerified: v.isVerified,
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: video, isServerVideoRecord: v.id > 0)),
    );
  }

  Future<void> _openLinkedQuiz(CurriculumQuizSummaryModel q) async {
    try {
      final fullQuiz = await ref.read(quizRepositoryProvider).getQuizDetail(q.id);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuizTakingScreen(quiz: fullQuiz)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open quiz: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  void _navigateToSiblingLesson(int index) {
    if (index < 0 || index >= widget.allLessonsInUnit.length) return;
    final target = widget.allLessonsInUnit[index];
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterLearningScreen(
          subject: widget.subject,
          unit: widget.unit,
          lesson: target,
          allLessonsInUnit: widget.allLessonsInUnit,
          currentLessonIndex: index,
          subjectTextbooks: widget.subjectTextbooks,
          unitVideos: widget.unitVideos,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lessonAsync = _baseLesson.id > 0
        ? ref.watch(curriculumLessonDetailProvider(_baseLesson.id))
        : AsyncValue.data(_baseLesson);
    final lesson = lessonAsync.valueOrNull ?? _baseLesson;
    final theme = Theme.of(context);

    final notesText = (lesson.contentBody ?? lesson.contentSummary ?? '').trim();
    final outcomesText = (lesson.learningOutcomes ?? widget.unit.learningObjectives ?? widget.unit.competencies ?? '').trim();
    final keyConceptsText = (lesson.keyConcepts ?? '').trim();
    final readingResource = lesson.linkedResource ?? (widget.subjectTextbooks.isNotEmpty ? widget.subjectTextbooks.first : null);
    final hasAnyStudyMaterial = notesText.isNotEmpty ||
        outcomesText.isNotEmpty ||
        keyConceptsText.isNotEmpty ||
        readingResource != null ||
        lesson.linkedVideo != null ||
        widget.unitVideos.isNotEmpty ||
        lesson.linkedQuiz != null ||
        lesson.practiceQuestions.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(lesson.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: context.tr('ask_ai_tutor'),
            icon: const Icon(Icons.auto_awesome_rounded),
            onPressed: () => _askAiTutor(lesson),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header Metadata Card
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Chip(
                                label: Text(context.tr('chapter_num', {'num': '${lesson.lessonNumber}'})),
                                visualDensity: VisualDensity.compact,
                              ),
                              if ((lesson.textbookPages ?? '').isNotEmpty)
                                Chip(
                                  avatar: const Icon(Icons.menu_book_outlined, size: 16),
                                  label: Text('Pages ${lesson.textbookPages}'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              Chip(
                                avatar: const Icon(Icons.schedule_outlined, size: 16),
                                label: Text('${lesson.estimatedMinutes} min'),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Unit ${widget.unit.unitNumber}: ${widget.unit.title}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            lesson.title,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.subject.name} • ${widget.subject.gradeLevel}',
                            style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  if (!hasAnyStudyMaterial)
                    Card(
                      key: const Key('lesson_no_materials_card'),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 40, color: Colors.amber),
                            const SizedBox(height: 10),
                            const Text(
                              'Learning materials are not available yet for this lesson.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Ask AI Tutor to walk you through "${lesson.title}" based on the Ethiopian ${widget.subject.gradeLevel} syllabus.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => _askAiTutor(lesson),
                              icon: const Icon(Icons.auto_awesome_rounded),
                              label: Text(context.tr('ask_ai_tutor')),
                            ),
                          ],
                        ),
                      ),
                    ),

                  if (outcomesText.isNotEmpty) ...[
                    _LessonSectionCard(
                      icon: Icons.flag_outlined,
                      title: context.tr('learning_objectives'),
                      child: SelectableText(outcomesText, style: const TextStyle(height: 1.5, fontSize: 14)),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (notesText.isNotEmpty) ...[
                    _LessonSectionCard(
                      icon: Icons.notes_rounded,
                      title: context.tr('textbook_explanations_notes'),
                      child: SelectableText(notesText, style: const TextStyle(height: 1.6, fontSize: 14.5)),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (keyConceptsText.isNotEmpty) ...[
                    _LessonSectionCard(
                      icon: Icons.lightbulb_outline_rounded,
                      title: 'Key Concepts & Terminology',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: keyConceptsText
                            .split(RegExp(r'[;,\n]+'))
                            .map((s) => s.trim())
                            .where((s) => s.isNotEmpty)
                            .map((term) => Chip(label: Text(term)))
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (readingResource != null) ...[
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: Icon(
                          readingResource.isPdfDocument ? Icons.picture_as_pdf_rounded : Icons.public_rounded,
                          color: readingResource.isPdfDocument ? Colors.redAccent : AppColors.primary,
                        ),
                        title: Text(readingResource.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          (lesson.textbookPages ?? '').isNotEmpty
                              ? 'Read Textbook • Pages ${lesson.textbookPages}'
                              : readingResource.author,
                        ),
                        trailing: ElevatedButton(
                          onPressed: () => _openResource(readingResource),
                          child: Text(readingResource.isPdfDocument ? 'Read PDF' : 'Open'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (lesson.linkedVideo != null) ...[
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: const Icon(Icons.play_circle_fill_rounded, color: AppColors.primary, size: 32),
                        title: Text(lesson.linkedVideo!.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(lesson.linkedVideo!.channelTitle),
                        trailing: ElevatedButton(
                          onPressed: () => _openSummaryVideo(lesson.linkedVideo!),
                          child: Text(context.tr('watch_btn')),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (lesson.linkedQuiz != null) ...[
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: const Icon(Icons.quiz_rounded, color: AppColors.secondary),
                        title: Text(lesson.linkedQuiz!.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${lesson.linkedQuiz!.questionsCount} questions • ${lesson.linkedQuiz!.timeLimitMinutes} min'),
                        trailing: ElevatedButton(
                          onPressed: () => _openLinkedQuiz(lesson.linkedQuiz!),
                          child: const Text('Take Quiz'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Real practice questions from backend database only (never hardcoded defaults)
                  if (lesson.practiceQuestions.isNotEmpty) ...[
                    _LessonSectionCard(
                      icon: Icons.quiz_outlined,
                      title: context.tr('quick_self_check_quiz'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(lesson.practiceQuestions.length, (qIdx) {
                          final pq = lesson.practiceQuestions[qIdx];
                          final picked = _selectedPracticeOption[qIdx];
                          final revealed = _revealedPracticeAnswer[qIdx] == true;
                          return Padding(
                            padding: EdgeInsets.only(bottom: qIdx == lesson.practiceQuestions.length - 1 ? 0 : 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${qIdx + 1}. ${pq.question}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                ...List.generate(pq.options.length, (oIdx) {
                                  final isRight = oIdx == pq.correctIndex;
                                  final isPicked = picked == oIdx;
                                  Color? tileColor;
                                  if (revealed) {
                                    if (isRight) {
                                      tileColor = AppColors.success.withValues(alpha: 0.16);
                                    } else if (isPicked) {
                                      tileColor = AppColors.error.withValues(alpha: 0.16);
                                    }
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: ListTile(
                                      dense: true,
                                      tileColor: tileColor,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        side: BorderSide(
                                          color: isPicked ? AppColors.primary : theme.dividerColor.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      title: Text(pq.options[oIdx]),
                                      onTap: () {
                                        setState(() {
                                          _selectedPracticeOption[qIdx] = oIdx;
                                          _revealedPracticeAnswer[qIdx] = true;
                                        });
                                      },
                                    ),
                                  );
                                }),
                                if (revealed && (pq.explanation ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      pq.explanation!,
                                      style: const TextStyle(fontSize: 12.5, color: AppColors.primary),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Bottom Action Bar: Save Progress + Prev / Next Lesson
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: theme.cardColor,
                border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.4))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const Key('lesson_complete_btn'),
                      onPressed: _isSavingProgress ? null : () => _toggleComplete(lesson),
                      icon: Icon(_isCompleted ? Icons.check_circle_rounded : Icons.task_alt_rounded),
                      label: Text(_isCompleted ? context.tr('completed_check') : context.tr('mark_lesson_completed')),
                    ),
                  ),
                  if (widget.allLessonsInUnit.length > 1) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: widget.currentLessonIndex > 0
                              ? () => _navigateToSiblingLesson(widget.currentLessonIndex - 1)
                              : null,
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: Text(context.tr('previous_chapter')),
                        ),
                        ElevatedButton.icon(
                          onPressed: widget.currentLessonIndex < widget.allLessonsInUnit.length - 1
                              ? () => _navigateToSiblingLesson(widget.currentLessonIndex + 1)
                              : null,
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: Text(context.tr('next_chapter'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _LessonSectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
