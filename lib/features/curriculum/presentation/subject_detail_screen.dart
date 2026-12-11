import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/chapter_learning_screen.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/library/presentation/pdf_reader_screen.dart';
import 'package:smartlearn_ai/features/library/presentation/web_resource_screen.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_taking_screen.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_player_screen.dart';

final subjectUnitVideosProvider =
    FutureProvider.family<List<VideoModel>, ({String gradeLevel, String subjectName})>(
  (ref, query) async {
    final normalizedSubject = query.subjectName
        .replaceAll(RegExp(r'\s*\(Grade\s*\d+\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*for\s+(Natural|Social)\s+Science', caseSensitive: false), '')
        .trim();
    return ref.watch(videoRepositoryProvider).getVideos(
          gradeLevel: query.gradeLevel,
          subject: normalizedSubject,
          limit: 100,
        );
  },
);

class SubjectDetailScreen extends ConsumerStatefulWidget {
  final CurriculumSubjectModel subject;

  const SubjectDetailScreen({super.key, required this.subject});

  @override
  ConsumerState<SubjectDetailScreen> createState() => _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends ConsumerState<SubjectDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isEnrolling = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openResource(CurriculumResourceModel res) async {
    if (res.isVideo) {
      final source = YouTubeUtils.resolveSource(url: res.resourceUrl, explicitSourceType: 'youtube');
      final video = VideoModel(
        id: res.id,
        title: res.title,
        description: '${res.author} • ${widget.subject.gradeLevel} ${widget.subject.name}',
        youtubeUrl: res.resourceUrl,
        sourceUrl: res.resourceUrl,
        provider: source.type == VideoSourceType.youtube ? 'youtube' : 'direct',
        youtubeVideoId: source.youtubeVideoId ?? '',
        playlistId: source.playlistId,
        sourceType: source.type == VideoSourceType.youtube ? 'youtube' : 'external_url',
        thumbnailUrl: source.youtubeVideoId != null ? YouTubeUtils.getThumbnailUrl(source.youtubeVideoId) : '',
        durationSeconds: null,
        channelTitle: res.author,
        category: widget.subject.name,
        gradeLevel: widget.subject.gradeLevel,
        subject: widget.subject.name,
        unitTitle: '',
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: video, isServerVideoRecord: false)),
      );
      return;
    }

    if (res.isPdfDocument) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(resource: res.toLibraryResource(subject: widget.subject)),
        ),
      );
      return;
    }

    if (!mounted) return;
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

  Future<void> _openVideoModel(VideoModel v) async {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: v, isServerVideoRecord: v.id > 0)),
    );
  }

  Future<void> _openSummaryVideo(CurriculumVideoSummaryModel v) async {
    final source = YouTubeUtils.resolveSource(url: v.youtubeUrl, explicitSourceType: v.sourceType);
    final video = VideoModel(
      id: v.id,
      title: v.title,
      description: v.description ?? '${v.channelTitle} • ${widget.subject.name}',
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
      category: v.subject ?? widget.subject.name,
      gradeLevel: v.gradeLevel ?? widget.subject.gradeLevel,
      subject: v.subject ?? widget.subject.name,
      unitTitle: v.unitTitle ?? '',
      isVerified: v.isVerified,
    );
    await _openVideoModel(video);
  }

  Future<void> _openQuiz(CurriculumQuizSummaryModel q) async {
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

  List<VideoModel> _matchVideosForUnit(List<VideoModel> subjectVideos, CurriculumUnitModel unit) {
    final unitLower = unit.title.toLowerCase();
    final unitPrefix = 'unit ${unit.unitNumber}';
    final keywords = unitLower
        .replaceAll(RegExp(r'unit\s*\d+:?'), '')
        .split(RegExp(r'[\s,:\-]+'))
        .where((w) => w.length >= 4 && !const {'the', 'and', 'for', 'with', 'from', 'into'}.contains(w))
        .toList();

    return subjectVideos.where((v) {
      final vu = v.unitTitle.toLowerCase();
      final vt = v.title.toLowerCase();
      if (vu.contains(unitPrefix) || vt.contains(unitPrefix)) return true;
      return keywords.any((kw) => vu.contains(kw) || vt.contains(kw));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(subjectDetailProvider(widget.subject.id));
    final enrollmentAsync = ref.watch(subjectEnrollmentProvider(widget.subject.id));
    final subjectVideosAsync = ref.watch(
      subjectUnitVideosProvider((gradeLevel: widget.subject.gradeLevel, subjectName: widget.subject.name)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.trLabel(widget.subject.name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(icon: const Icon(Icons.list_alt_rounded, size: 18), text: context.tr('units_syllabus_tab')),
            Tab(icon: const Icon(Icons.menu_book_rounded, size: 18), text: context.tr('learning_resources_tab')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'curriculum_ai_tutor_fab',
        icon: const Icon(Icons.auto_awesome_rounded),
        label: Text(context.tr('ask_ai_tutor'), style: const TextStyle(fontWeight: FontWeight.bold)),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AiTutorScreen(
                initialPrompt:
                    'Help me study ${widget.subject.name} (${widget.subject.gradeLevel}, ${widget.subject.stream}). Explain core units and ask me diagnostic practice questions.',
              ),
            ),
          );
        },
      ),
      body: SafeArea(
        child: detailAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                  const SizedBox(height: 12),
                  Text(
                    '${context.tr('error_generic')}\n${err.toString().replaceFirst('Exception: ', '')}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => ref.invalidate(subjectDetailProvider(widget.subject.id)),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (detailData) {
            final detailSubject = CurriculumSubjectModel.fromJson(detailData);
            final units = (detailData['units'] as List? ?? [])
                .map((u) => CurriculumUnitModel.fromJson(Map<String, dynamic>.from(u as Map)))
                .toList();
            final rawResources = (detailData['resources'] as List? ?? [])
                .map((r) => CurriculumResourceModel.fromJson(Map<String, dynamic>.from(r as Map)))
                .toList();
            final explicitTextbooks = (detailData['textbooks'] as List? ?? [])
                .map((r) => CurriculumResourceModel.fromJson(Map<String, dynamic>.from(r as Map)))
                .toList();
            final explicitWebs = (detailData['web_resources'] as List? ?? [])
                .map((r) => CurriculumResourceModel.fromJson(Map<String, dynamic>.from(r as Map)))
                .toList();
            final subjectQuizzes = (detailData['quizzes'] as List? ?? [])
                .map((q) => CurriculumQuizSummaryModel.fromJson(Map<String, dynamic>.from(q as Map)))
                .toList();
            final detailVideos = (detailData['videos'] as List? ?? [])
                .map((v) => CurriculumVideoSummaryModel.fromJson(Map<String, dynamic>.from(v as Map)))
                .toList();
            final continueLessonJson = detailData['continue_lesson'];
            final continueLesson = continueLessonJson is Map
                ? CurriculumLessonModel.fromJson(Map<String, dynamic>.from(continueLessonJson))
                : null;

            final textbooks = explicitTextbooks.isNotEmpty
                ? explicitTextbooks
                : rawResources.where((r) => r.isPdfDocument).toList();
            final webResources = explicitWebs.isNotEmpty
                ? explicitWebs
                : rawResources.where((r) => !r.isPdfDocument && !r.isVideo).toList();
            final fallbackVideoRes = rawResources.where((r) => r.isVideo).toList();
            final fetchedVideos = subjectVideosAsync.valueOrNull ?? <VideoModel>[];

            final hasAnyLearningMaterials = units.isNotEmpty ||
                textbooks.isNotEmpty ||
                webResources.isNotEmpty ||
                detailVideos.isNotEmpty ||
                fetchedVideos.isNotEmpty ||
                fallbackVideoRes.isNotEmpty ||
                subjectQuizzes.isNotEmpty;

            return TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: Overview, Progress, Units & Lessons, Linked Quizzes
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                  children: [
                    _buildSubjectHeader(
                      context: context,
                      subject: detailSubject.name.isNotEmpty ? detailSubject : widget.subject,
                      enrollmentAsync: enrollmentAsync,
                      unitsCount: units.length,
                      lessonsCount: units.fold<int>(0, (sum, u) => sum + u.lessons.length),
                      textbooksCount: textbooks.length,
                      videosCount: detailVideos.isNotEmpty ? detailVideos.length : fetchedVideos.length,
                      quizzesCount: subjectQuizzes.length,
                      continueLesson: continueLesson,
                      units: units,
                      textbooks: textbooks,
                      subjectVideos: fetchedVideos,
                    ),
                    const SizedBox(height: 16),

                    if (!hasAnyLearningMaterials)
                      _EmptyMaterialsCard(subjectName: widget.subject.name)
                    else ...[
                      if (units.isEmpty)
                        Card(
                          margin: const EdgeInsets.only(bottom: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          child: const Padding(
                            padding: EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(Icons.layers_clear_outlined, color: Colors.amber),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Learning materials are not available yet for individual units. Check the Learning Resources tab for textbooks or videos.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...List.generate(units.length, (uIdx) {
                          final unit = units[uIdx];
                          final matchedUnitVideos = unit.videos.isNotEmpty
                              ? <VideoModel>[]
                              : _matchVideosForUnit(fetchedVideos, unit);
                          return _buildUnitCard(
                            context: context,
                            unit: unit,
                            isFirst: uIdx == 0 || unit.unitNumber == 1,
                            matchedVideos: matchedUnitVideos,
                            textbooks: textbooks,
                          );
                        }),

                      if (subjectQuizzes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Subject Quizzes & Self-Checks',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ...subjectQuizzes.map((q) => _QuizTileCard(quiz: q, onTap: () => _openQuiz(q))),
                      ],
                    ],
                  ],
                ),

                // TAB 2: Learning Resources (Verified Textbooks PDF, Official Webpages, Video Lessons)
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                  children: [
                    if (textbooks.isEmpty && webResources.isEmpty && detailVideos.isEmpty && fallbackVideoRes.isEmpty && fetchedVideos.isEmpty)
                      _EmptyMaterialsCard(subjectName: widget.subject.name)
                    else ...[
                      if (textbooks.isNotEmpty) ...[
                        const Text(
                          'Textbooks & PDF Reading Materials',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ...textbooks.map(
                          (res) => _ResourceTileCard(
                            resource: res,
                            actionLabel: 'Read PDF',
                            icon: Icons.picture_as_pdf_rounded,
                            accent: Colors.redAccent,
                            onTap: () => _openResource(res),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (webResources.isNotEmpty) ...[
                        const Text(
                          'Official Portals & Textbook Webpages',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ...webResources.map(
                          (res) => _ResourceTileCard(
                            resource: res,
                            actionLabel: 'Open Webpage',
                            icon: Icons.public_rounded,
                            accent: Colors.blueAccent,
                            onTap: () => _openResource(res),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (fallbackVideoRes.isNotEmpty || detailVideos.isNotEmpty || fetchedVideos.isNotEmpty) ...[
                        const Text(
                          'Video Lessons',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ...fallbackVideoRes.map(
                          (res) => _ResourceTileCard(
                            resource: res,
                            actionLabel: context.tr('watch_btn'),
                            icon: Icons.play_circle_fill_rounded,
                            accent: Colors.deepPurple,
                            onTap: () => _openResource(res),
                          ),
                        ),
                        ...detailVideos.map(
                          (v) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: const Icon(Icons.play_circle_fill_rounded, color: AppColors.primary, size: 32),
                              title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${v.channelTitle} • ${v.language}'),
                              trailing: ElevatedButton(
                                onPressed: () => _openSummaryVideo(v),
                                child: Text(context.tr('watch_btn')),
                              ),
                            ),
                          ),
                        ),
                        if (detailVideos.isEmpty && fallbackVideoRes.isEmpty)
                          ...fetchedVideos.map(
                            (v) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: const Icon(Icons.play_circle_fill_rounded, color: AppColors.primary, size: 32),
                                title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('${v.channelTitle} • ${v.unitTitle}'),
                                trailing: ElevatedButton(
                                  onPressed: () => _openVideoModel(v),
                                  child: Text(context.tr('watch_btn')),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSubjectHeader({
    required BuildContext context,
    required CurriculumSubjectModel subject,
    required AsyncValue<SubjectEnrollmentStatusModel> enrollmentAsync,
    required int unitsCount,
    required int lessonsCount,
    required int textbooksCount,
    required int videosCount,
    required int quizzesCount,
    required CurriculumLessonModel? continueLesson,
    required List<CurriculumUnitModel> units,
    required List<CurriculumResourceModel> textbooks,
    required List<VideoModel> subjectVideos,
  }) {
    final theme = Theme.of(context);
    final showStream = subject.gradeLevel == 'Grade 11' || subject.gradeLevel == 'Grade 12';
    final versionLabel = subject.curriculumVersionTitle ?? subject.curriculumVersionCode ?? 'Ethiopian National Curriculum';

    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                  label: Text(context.trLabel(subject.gradeLevel)),
                  visualDensity: VisualDensity.compact,
                ),
                if (showStream && subject.stream.isNotEmpty)
                  Chip(
                    label: Text(context.trLabel(subject.stream)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.verified_outlined, size: 15, color: AppColors.primary),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      versionLabel,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subject.description ?? context.tr('official_curriculum_desc'),
              style: TextStyle(fontSize: 13.5, color: theme.textTheme.bodyMedium?.color, height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _HeaderCountBadge(label: '$unitsCount Units', icon: Icons.layers_outlined),
                _HeaderCountBadge(label: '$lessonsCount Lessons', icon: Icons.article_outlined),
                _HeaderCountBadge(label: '$textbooksCount Textbooks', icon: Icons.picture_as_pdf_outlined),
                _HeaderCountBadge(label: '$videosCount Videos', icon: Icons.play_circle_outline),
                _HeaderCountBadge(label: '$quizzesCount Quizzes', icon: Icons.quiz_outlined),
              ],
            ),
            const SizedBox(height: 14),
            enrollmentAsync.when(
              data: (status) {
                if (status.isEnrolled) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr('enrolled_in_progress'),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            context.tr('percent_complete_label', {'percent': '${status.progressPercentage.round()}'}),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (status.progressPercentage / 100).clamp(0.0, 1.0),
                          minHeight: 7,
                        ),
                      ),
                      if (continueLesson != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const Key('continue_subject_lesson_btn'),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text('Continue: ${continueLesson.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            onPressed: () {
                              final parentUnit = units.firstWhere(
                                (u) => u.id == continueLesson.unitId,
                                orElse: () => units.isNotEmpty
                                    ? units.first
                                    : CurriculumUnitModel(id: 0, unitNumber: 1, title: 'Unit 1'),
                              );
                              final idx = parentUnit.lessons.indexWhere((l) => l.id == continueLesson.id);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChapterLearningScreen(
                                    subject: subject,
                                    unit: parentUnit,
                                    lesson: continueLesson,
                                    allLessonsInUnit: parentUnit.lessons,
                                    currentLessonIndex: idx >= 0 ? idx : 0,
                                    subjectTextbooks: textbooks,
                                    unitVideos: _matchVideosForUnit(subjectVideos, parentUnit),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  );
                }
                return SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('enroll_subject_btn'),
                    onPressed: _isEnrolling
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final enrolledMsg = context.tr('subject_enrolled_snack');
                            setState(() => _isEnrolling = true);
                            final ok = await ref.read(curriculumRepositoryProvider).enrollInSubject(widget.subject.id);
                            if (!mounted) return;
                            setState(() => _isEnrolling = false);
                            if (ok) {
                              ref.invalidate(subjectEnrollmentProvider(widget.subject.id));
                              ref.invalidate(curriculumContinueLearningProvider);
                              messenger.showSnackBar(
                                SnackBar(content: Text(enrolledMsg)),
                              );
                            }
                          },
                    icon: _isEnrolling
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.school_rounded),
                    label: Text(context.tr('enroll_in_subject')),
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitCard({
    required BuildContext context,
    required CurriculumUnitModel unit,
    required bool isFirst,
    required List<VideoModel> matchedVideos,
    required List<CurriculumResourceModel> textbooks,
  }) {
    final totalUnitVideos = unit.videos.isNotEmpty ? unit.videos.length : matchedVideos.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ExpansionTile(
        initiallyExpanded: isFirst,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.14),
          child: Text('${unit.unitNumber}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
        ),
        title: Text(unit.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${context.tr('periods_lessons_meta', {'periods': '${unit.estimatedPeriods}', 'lessons': '${unit.lessons.length}'})}'
          '${totalUnitVideos > 0 ? context.tr('videos_suffix', {'videos': '$totalUnitVideos'}) : ''}',
          style: const TextStyle(fontSize: 12),
        ),
        children: [
          if ((unit.learningObjectives ?? unit.competencies ?? '').isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                context.tr('competencies_prefix', {'text': (unit.learningObjectives ?? unit.competencies)!}),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
          if ((unit.textbookChapter ?? '').isNotEmpty || (unit.textbookPageRange ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Textbook: ${unit.textbookChapter ?? ''} ${unit.textbookPageRange ?? ''}'.trim(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                ),
              ),
            ),
          if (unit.lessons.isEmpty && unit.resources.isEmpty && totalUnitVideos == 0 && unit.quizzes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Lessons for this unit have not been added yet.', style: TextStyle(fontSize: 13)),
            ),
          ...List.generate(unit.lessons.length, (lIdx) {
            final lesson = unit.lessons[lIdx];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: Icon(
                lesson.isCompleted ? Icons.check_circle_rounded : Icons.play_lesson_outlined,
                color: lesson.isCompleted ? AppColors.success : AppColors.primary,
              ),
              title: Text(
                '${lesson.lessonNumber}. ${lesson.title}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: lesson.contentSummary != null && lesson.contentSummary!.isNotEmpty
                  ? Text(lesson.contentSummary!, maxLines: 2, overflow: TextOverflow.ellipsis)
                  : (lesson.textbookPages != null ? Text('Pages ${lesson.textbookPages}') : null),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChapterLearningScreen(
                      subject: widget.subject,
                      unit: unit,
                      lesson: lesson,
                      allLessonsInUnit: unit.lessons,
                      currentLessonIndex: lIdx,
                      subjectTextbooks: textbooks,
                      unitVideos: matchedVideos,
                    ),
                  ),
                );
              },
            );
          }),
          if (totalUnitVideos > 0) ...[
            const Divider(),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  context.tr('unit_video_lessons_count', {'count': '$totalUnitVideos'}),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
            if (unit.videos.isNotEmpty)
              ...unit.videos.map(
                (v) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ondemand_video_rounded, color: AppColors.primary),
                  title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Text(v.channelTitle),
                  onTap: () => _openSummaryVideo(v),
                ),
              )
            else
              ...matchedVideos.map(
                (v) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ondemand_video_rounded, color: AppColors.primary),
                  title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Text(
                    v.durationSeconds != null
                        ? context.tr('min_video_meta', {'min': '${(v.durationSeconds! / 60).round()}', 'channel': v.channelTitle})
                        : v.channelTitle,
                  ),
                  onTap: () => _openVideoModel(v),
                ),
              ),
          ],
          if (unit.quizzes.isNotEmpty) ...[
            const Divider(),
            ...unit.quizzes.map((q) => _QuizTileCard(quiz: q, onTap: () => _openQuiz(q))),
          ],
        ],
      ),
    );
  }
}

class _HeaderCountBadge extends StatelessWidget {
  final String label;
  final IconData icon;

  const _HeaderCountBadge({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _EmptyMaterialsCard extends StatelessWidget {
  final String subjectName;
  const _EmptyMaterialsCard({required this.subjectName});

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('empty_curriculum_materials_card'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.hourglass_empty_rounded, size: 46, color: Colors.amber),
            const SizedBox(height: 12),
            const Text(
              'Learning materials are not available yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Units, textbooks, videos, and quizzes for $subjectName will appear here once published by Admin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodySmall?.color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceTileCard extends StatelessWidget {
  final CurriculumResourceModel resource;
  final String actionLabel;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _ResourceTileCard({
    required this.resource,
    required this.actionLabel,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(resource.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text(
                    '${resource.author}${resource.fileSizeMb > 0 ? ' • ${resource.fileSizeMb.toStringAsFixed(1)} MB' : ''}',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (resource.isVerified)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Verified',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.success),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            resource.verificationStatus,
                            style: TextStyle(fontSize: 10.5, color: Colors.amber.shade800),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: onTap,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizTileCard extends StatelessWidget {
  final CurriculumQuizSummaryModel quiz;
  final VoidCallback onTap;

  const _QuizTileCard({required this.quiz, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.quiz_rounded, color: AppColors.primary),
        title: Text(quiz.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text('${quiz.questionsCount} Questions • ${quiz.timeLimitMinutes} min • Pass ${quiz.passPercentage.round()}%'),
        trailing: ElevatedButton(onPressed: onTap, child: const Text('Start Quiz')),
      ),
    );
  }
}
