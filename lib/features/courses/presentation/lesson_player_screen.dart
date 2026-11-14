import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';

class LessonPlayerScreen extends ConsumerStatefulWidget {
  final LessonModel lesson;
  final int courseId;

  const LessonPlayerScreen({super.key, required this.lesson, required this.courseId});

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  late bool _isCompleted;
  final TextEditingController _noteController = TextEditingController();
  late YoutubePlayerController _playerController;
  StreamSubscription<YoutubePlayerValue>? _stateSubscription;
  late String _effectiveVideoId;

  @override
  void initState() {
    super.initState();
    _isCompleted = widget.lesson.isCompleted;
    _effectiveVideoId = YouTubeUtils.extractVideoId(widget.lesson.youtubeVideoId) ?? 'aircAruvnKk';
    _loadSavedNotes();

    _playerController = YoutubePlayerController.fromVideoId(
      videoId: _effectiveVideoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
      ),
    );

    _stateSubscription = _playerController.stream.listen((value) {
      if (value.playerState == PlayerState.ended && !_isCompleted) {
        _markCompletedAutomatically();
      }
    });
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
    _stateSubscription?.cancel();
    _playerController.close();
    _noteController.dispose();
    super.dispose();
  }

  void _markCompletedAutomatically() async {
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
        const SnackBar(
          content: Text('🎉 Video completed! Lesson marked as done (+50 XP)'),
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
          content: Text(_isCompleted ? '🎉 Lesson marked as completed! (+50 XP)' : 'Lesson in progress'),
          backgroundColor: _isCompleted ? AppColors.success : null,
        ),
      );
    }
  }

  Future<void> _openExternalYouTube() async {
    final url = Uri.parse(YouTubeUtils.getWatchUrl(_effectiveVideoId));
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open YouTube app/browser')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return YoutubePlayerScaffold(
      controller: _playerController,
      aspectRatio: 16 / 9,
      builder: (context, player) {
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.lesson.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: 'Open in YouTube App',
                onPressed: _openExternalYouTube,
              ),
              IconButton(
                icon: Icon(
                  _isCompleted ? Icons.check_circle : Icons.check_circle_outline,
                  color: _isCompleted ? AppColors.success : null,
                ),
                onPressed: _toggleCompleted,
                tooltip: 'Mark as Completed',
              ),
            ],
          ),
          body: Column(
            children: [
              // Embedded Video Player Container
              Container(
                width: double.infinity,
                color: Colors.black,
                child: player,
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
                                '${widget.lesson.durationMinutes} min video lecture',
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          icon: Icon(_isCompleted ? Icons.check : Icons.done),
                          label: Text(_isCompleted ? 'Completed' : 'Mark Done'),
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
                    const Text('Lesson Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                      widget.lesson.content ??
                          'In this lesson, you will explore core theoretical foundations, derivations, and practice questions to master this syllabus topic.',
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
                          const Row(
                            children: [
                              Icon(Icons.psychology, color: AppColors.primary),
                              SizedBox(width: 8),
                              Text(
                                'SmartLearn AI Study Notes',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _noteController,
                            maxLines: 4,
                            onChanged: _saveNotes,
                            decoration: const InputDecoration(
                              hintText: 'Record key takeaways, formulas, or questions for your AI Tutor (autosaved)...',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.save),
                              label: const Text('Save Note'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Study note saved successfully!')),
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
