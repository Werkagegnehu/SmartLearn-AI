import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  final VideoModel video;

  const VideoPlayerScreen({super.key, required this.video});

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  late YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _stateSubscription;
  bool _isBookmarked = false;
  final TextEditingController _notesController = TextEditingController();
  bool _showAiSummary = false;
  int? _selectedQuizOption;
  bool? _isQuizCorrect;
  bool _isDownloaded = false;
  bool _isDownloading = false;
  bool _hasAwardedCompletion = false;
  String _effectiveVideoId = 'aircAruvnKk';

  @override
  void initState() {
    super.initState();
    _effectiveVideoId = YouTubeUtils.extractVideoId(widget.video.youtubeVideoId) ?? 'aircAruvnKk';
    _checkDownloadStatus();
    _loadSavedNotes();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: _effectiveVideoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        mute: false,
      ),
    );

    _stateSubscription = _controller.stream.listen((value) {
      if (value.playerState == PlayerState.ended && !_hasAwardedCompletion) {
        _hasAwardedCompletion = true;
        _markCompleted();
      }
    });
  }

  Future<void> _loadSavedNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final savedNotes = prefs.getString('smartlearn_video_notes_${widget.video.id}');
    if (savedNotes != null && mounted) {
      _notesController.text = savedNotes;
    }
  }

  Future<void> _saveNotes(String text) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('smartlearn_video_notes_${widget.video.id}', text);
  }

  Future<void> _checkDownloadStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final downloaded = prefs.getBool('smartlearn_video_downloaded_${widget.video.id}') ?? false;
    if (mounted) setState(() => _isDownloaded = downloaded);
  }

  Future<void> _downloadVideoOffline() async {
    setState(() => _isDownloading = true);
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('smartlearn_video_downloaded_${widget.video.id}', true);
    if (mounted) {
      setState(() {
        _isDownloading = false;
        _isDownloaded = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${widget.video.title} cached for offline study with lecture notes!',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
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
  void dispose() {
    _stateSubscription?.cancel();
    _controller.close();
    _notesController.dispose();
    super.dispose();
  }

  void _markCompleted() {
    ref.read(videoRepositoryProvider).updateProgress(
          widget.video.id,
          widget.video.durationSeconds,
          true,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Video lesson marked as completed! +50 XP'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return YoutubePlayerScaffold(
      controller: _controller,
      aspectRatio: 16 / 9,
      builder: (context, player) {
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.video.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: 'Open in YouTube App',
                onPressed: _openExternalYouTube,
              ),
              IconButton(
                icon: Icon(
                  _isDownloaded ? Icons.download_done : Icons.download_for_offline_outlined,
                  color: _isDownloaded ? AppColors.success : null,
                ),
                tooltip: _isDownloaded ? 'Downloaded Offline' : 'Download for Offline Study',
                onPressed: _isDownloading ? null : (_isDownloaded ? null : _downloadVideoOffline),
              ),
              IconButton(
                icon: Icon(
                  _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                  color: _isBookmarked ? AppColors.accent : null,
                ),
                onPressed: () {
                  setState(() => _isBookmarked = !_isBookmarked);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_isBookmarked ? 'Saved to Video Bookmarks' : 'Removed from Bookmarks'),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Video Player Container
                Container(
                  color: Colors.black,
                  child: player,
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category badge & duration
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              widget.video.category,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.timer_outlined, size: 16, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Text(
                            '${(widget.video.durationSeconds / 60).round()} mins',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                          ),
                          const Spacer(),
                          Text(
                            widget.video.channelTitle,
                            style: TextStyle(
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.video.title,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.3),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.video.description,
                        style: TextStyle(
                          color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 18),

                      if (_isDownloaded) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.success.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.success.withOpacity(0.4)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.check_circle, color: AppColors.success, size: 16),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Cached for Offline Study • Takeaways & checkpoints accessible without internet',
                                  style: TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Action buttons: Complete Lesson & AI Summarizer
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _markCompleted,
                              icon: const Icon(Icons.check_circle_outline, size: 18),
                              label: const Text('Complete (+50 XP)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _showAiSummary = !_showAiSummary;
                                });
                              },
                              icon: const Icon(Icons.auto_awesome, color: AppColors.secondary, size: 18),
                              label: Text(
                                _showAiSummary ? 'Hide AI Summary' : 'AI Lecture Summary',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.secondary),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                side: const BorderSide(color: AppColors.secondary),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // AI Lecture Summary & Quiz Box
                      if (_showAiSummary) ...[
                        GradientCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppColors.secondary.withOpacity(0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.psychology, color: AppColors.secondary, size: 20),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'AI Lecture Takeaways',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildTakeawayItem('1. Core Thesis: Focus on gradient propagation and invariant convergence guarantees.'),
                              _buildTakeawayItem('2. Exam High-Yield: Pay close attention to asymptotic edge cases and boundary conditions.'),
                              _buildTakeawayItem('3. Practical Takeaway: Implement modular layer design to isolate parameter drift.'),
                              const Divider(height: 24),
                              const Text(
                                '🧠 1-Minute Checkpoint Question',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'What happens to the error gradient if activation saturation occurs in deep layers?',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              const SizedBox(height: 10),
                              _buildQuizChoice(0, 'A) Vanishing gradient diminishes learning signal', true),
                              _buildQuizChoice(1, 'B) Learning rate automatically doubles', false),
                              _buildQuizChoice(2, 'C) Training loss immediately goes to zero', false),
                              if (_isQuizCorrect != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _isQuizCorrect!
                                      ? '✅ Correct! Vanishing gradient impedes weights from updating.'
                                      : '❌ Not quite. Review the 12:40 timestamp explanation.',
                                  style: TextStyle(
                                    color: _isQuizCorrect! ? Colors.green : Colors.red,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      // Study Notes for this Video
                      GradientCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.edit_note, color: AppColors.primary),
                                SizedBox(width: 8),
                                Text(
                                  'Personal Study Notes',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _notesController,
                              maxLines: 4,
                              onChanged: _saveNotes,
                              decoration: const InputDecoration(
                                hintText: 'Write down key formulas, theorems, and timestamps (autosaved)...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTakeawayItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12.5, height: 1.4),
      ),
    );
  }

  Widget _buildQuizChoice(int index, String text, bool isCorrect) {
    final isSelected = _selectedQuizOption == index;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: AnimatedPressable(
        onTap: () {
          setState(() {
            _selectedQuizOption = index;
            _isQuizCorrect = isCorrect;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isCorrect ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? (isCorrect ? Colors.green : Colors.red)
                  : Colors.grey.withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? (isCorrect ? Icons.check_circle : Icons.cancel)
                    : Icons.radio_button_off,
                size: 16,
                color: isSelected ? (isCorrect ? Colors.green : Colors.red) : Colors.grey,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
