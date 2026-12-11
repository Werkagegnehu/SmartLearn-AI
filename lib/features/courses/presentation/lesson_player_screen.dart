import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/widgets/adaptive_lesson_player.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';

class LessonPlayerScreen extends ConsumerStatefulWidget {
  final LessonModel lesson;
  final int courseId;
  final DirectMediaVerifier? directMediaVerifier;
  final bool? forceDisablePlatformPlayerForTest;

  const LessonPlayerScreen({
    super.key,
    required this.lesson,
    required this.courseId,
    this.directMediaVerifier,
    this.forceDisablePlatformPlayerForTest,
  });

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  late bool _isCompleted;
  final TextEditingController _noteController = TextEditingController();
  late final ResolvedVideoSource _resolvedSource;
  DateTime _lastProgressSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastPositionSeconds = 0;

  @override
  void initState() {
    super.initState();
    _isCompleted = widget.lesson.isCompleted;
    _resolvedSource = YouTubeUtils.resolveSource(
      url: widget.lesson.youtubeUrl,
      videoId: widget.lesson.youtubeVideoId,
    );
    _loadSavedNotes();
  }

  void _handleProgressChanged(int posSeconds, int durSeconds, bool completed) {
    _lastPositionSeconds = posSeconds;
    if (completed && !_isCompleted) {
      _markCompletedAutomatically();
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastProgressSyncAt).inSeconds >= 10 && posSeconds > 0) {
      _lastProgressSyncAt = now;
      ref.read(courseRepositoryProvider).updateLessonProgress(
            widget.lesson.id,
            _isCompleted,
            posSeconds,
          );
    }
  }

  Future<void> _loadSavedNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('smartlearn_lesson_notes_${widget.lesson.id}');
    if (saved != null && mounted) {
      _noteController.text = saved;
    }
  }

  Future<void> _saveNotes(String text) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('smartlearn_lesson_notes_${widget.lesson.id}', text);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _markCompletedAutomatically() async {
    if (_isCompleted) return;
    setState(() {
      _isCompleted = true;
    });
    await ref.read(courseRepositoryProvider).updateLessonProgress(
          widget.lesson.id,
          true,
          widget.lesson.durationMinutes * 60,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('lesson_completed_xp')),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  void _toggleCompleted() async {
    setState(() {
      _isCompleted = !_isCompleted;
    });
    await ref.read(courseRepositoryProvider).updateLessonProgress(
          widget.lesson.id,
          _isCompleted,
          widget.lesson.durationMinutes * 60,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isCompleted
                ? context.tr('lesson_marked_completed_xp')
                : context.tr('lesson_in_progress'),
          ),
          backgroundColor: _isCompleted ? AppColors.success : null,
        ),
      );
    }
  }

  Future<void> _openExternalVideo() async {
    final target = _resolvedSource.fallbackExternalUrl ??
        _resolvedSource.playbackUrl ??
        widget.lesson.youtubeUrl;
    if (target == null || target.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('no_valid_video_link'))),
        );
      }
      return;
    }
    final url = Uri.tryParse(target);
    if (url == null) return;

    try {
      final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(url, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('could_not_open_youtube'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AdaptiveLessonPlayer(
      title: widget.lesson.title,
      url: widget.lesson.youtubeUrl,
      videoId: widget.lesson.youtubeVideoId,
      playlistId: YouTubeUtils.extractPlaylistId(widget.lesson.youtubeUrl),
      thumbnailUrl: (widget.lesson.youtubeVideoId ?? '').isNotEmpty
          ? YouTubeUtils.getThumbnailUrl(widget.lesson.youtubeVideoId)
          : null,
      initialPositionSeconds: _lastPositionSeconds,
      autoPlay: false,
      directMediaVerifier: widget.directMediaVerifier,
      forceDisablePlatformPlayerForTest: widget.forceDisablePlatformPlayerForTest,
      onProgressChanged: _handleProgressChanged,
      onCompleted: _markCompletedAutomatically,
      builder: (context, playerWidget, isFullScreen) {
        if (isFullScreen) {
          return playerWidget;
        }

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF040814) : null,
          appBar: AppBar(
            backgroundColor: isDark ? const Color(0xFF060E22) : null,
            title: Text(widget.lesson.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: context.tr('open_in_youtube_app'),
                onPressed: _openExternalVideo,
              ),
              IconButton(
                icon: Icon(
                  _isCompleted ? Icons.check_circle : Icons.check_circle_outline,
                  color: _isCompleted ? AppColors.success : null,
                ),
                onPressed: _toggleCompleted,
                tooltip: context.tr('mark_as_completed'),
              ),
            ],
          ),
          body: Column(
            children: [
              // Embedded Video Player Container
              Container(
                width: double.infinity,
                color: const Color(0xFF040814),
                child: playerWidget,
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  children: [
                    // Lesson Title & Completion Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.lesson.title,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.tr('min_video_lecture', {'mins': '${widget.lesson.durationMinutes}'}),
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          icon: Icon(_isCompleted ? Icons.check : Icons.done),
                          label: Text(_isCompleted ? context.tr('completed_word') : context.tr('mark_done')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isCompleted ? AppColors.success : AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _toggleCompleted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Lesson Overview
                    Text(
                      context.tr('lesson_overview'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.lesson.content ?? context.tr('default_lesson_overview'),
                      style: TextStyle(
                        color: isDark ? Colors.grey.shade300 : Colors.grey.shade800,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // AI Lesson Summary & Study Notes
                    GradientCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.psychology, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  context.tr('smartlearn_study_notes'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _noteController,
                            maxLines: 4,
                            onChanged: _saveNotes,
                            decoration: InputDecoration(
                              hintText: context.tr('study_notes_hint'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.save),
                              label: Text(context.tr('save_note')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(context.tr('study_note_saved'))),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
