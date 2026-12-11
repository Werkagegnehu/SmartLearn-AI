import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/videos/data/video_download_service.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_provider.dart';
import 'package:smartlearn_ai/features/videos/presentation/widgets/adaptive_lesson_player.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  final VideoModel video;
  final DirectMediaVerifier? directMediaVerifier;
  final bool? forceDisablePlatformPlayerForTest;
  final bool? forceUnsupportedDesktopForTest;
  final bool isServerVideoRecord;
  final String? initialOfflineFilePath;

  const VideoPlayerScreen({
    super.key,
    required this.video,
    this.directMediaVerifier,
    this.forceDisablePlatformPlayerForTest,
    this.forceUnsupportedDesktopForTest,
    this.isServerVideoRecord = true,
    this.initialOfflineFilePath,
  });

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  late VideoModel _video;
  VideoPlaybackModel? _playbackInfo;
  String? _playbackLoadError;
  bool _loadingPlayback = false;
  List<VideoModel> _relatedVideos = const [];

  bool _isFavorite = false;
  bool _isCompleted = false;
  bool _isBookmarked = false;
  List<VideoBookmarkModel> _bookmarks = [];
  int _initialPositionSeconds = 0;
  int _lastPositionSeconds = 0;
  int? _lastKnownDurationSeconds;
  int _playerReloadSeed = 0;
  DateTime _lastProgressSyncAt = DateTime.fromMillisecondsSinceEpoch(0);

  // Per-student private offline download state
  OfflineDownloadedVideo? _offlineCopy;
  bool _playingOfflineCopy = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  int _studentOfflineUsageBytes = 0;
  CancelToken? _downloadCancelToken;

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _aiQuestionCtrl = TextEditingController();

  VideoAiAnswerModel? _aiAnswer;
  bool _aiBusy = false;
  String? _aiError;
  late ResolvedVideoSource _resolvedSource;

  @override
  void initState() {
    super.initState();
    _video = widget.video;
    _isFavorite = _video.isFavorite;
    _isCompleted = _video.isCompleted;
    _bookmarks = List.of(_video.bookmarks);
    _isBookmarked = _bookmarks.isNotEmpty;
    _initialPositionSeconds = _video.currentPositionSeconds;
    _lastPositionSeconds = _video.currentPositionSeconds;
    _lastKnownDurationSeconds = _video.durationSeconds;

    if (widget.initialOfflineFilePath != null && widget.initialOfflineFilePath!.trim().isNotEmpty) {
      _playingOfflineCopy = true;
      _resolvedSource = YouTubeUtils.resolveSource(
        url: widget.initialOfflineFilePath,
        explicitSourceType: 'direct_media',
      );
    } else {
      _resolvedSource = YouTubeUtils.resolveSource(
        url: _video.sourceUrl,
        videoId: _video.youtubeVideoId,
        playlistId: _video.playlistId,
        explicitSourceType: _video.sourceType,
      );
    }

    _loadSavedNotes();
    _loadOfflineStatus();
    if (widget.isServerVideoRecord) {
      _loadVideoStateFromServer();
    }
  }

  Future<void> _loadOfflineStatus() async {
    if (kIsWeb || _video.id <= 0) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final dlService = ref.read(videoDownloadServiceProvider);
    final existing = await dlService.getDownloadedVideo(user.id, _video.id);
    final usage = await dlService.getStorageUsageBytes(user.id);
    if (!mounted) return;
    setState(() {
      _offlineCopy = existing;
      _studentOfflineUsageBytes = usage;
    });
  }

  Future<void> _loadVideoStateFromServer() async {
    if (!widget.isServerVideoRecord || _video.id <= 0) return;
    setState(() {
      _loadingPlayback = true;
      _playbackLoadError = null;
    });
    final repo = ref.read(videoRepositoryProvider);
    try {
      final results = await Future.wait<dynamic>([
        repo.getVideoDetail(_video.id),
        repo.getVideoPlaybackInfo(_video.id),
        repo.getRelatedVideos(_video, limit: 6),
      ]);
      if (!mounted) return;
      final fresh = results[0] as VideoModel;
      final playback = results[1] as VideoPlaybackModel;
      final related = results[2] as List<VideoModel>;

      setState(() {
        _video = fresh;
        _playbackInfo = playback;
        _relatedVideos = related;
        _loadingPlayback = false;
        _isFavorite = fresh.isFavorite;
        _isCompleted = fresh.isCompleted || playback.isCompleted;
        _bookmarks = List.of(fresh.bookmarks);
        _isBookmarked = _bookmarks.isNotEmpty;
        if (playback.resumePositionSeconds > 0 && _lastPositionSeconds == 0) {
          _initialPositionSeconds = playback.resumePositionSeconds;
          _lastPositionSeconds = playback.resumePositionSeconds;
          _playerReloadSeed++;
        } else if (fresh.currentPositionSeconds > 0 && _lastPositionSeconds == 0) {
          _initialPositionSeconds = fresh.currentPositionSeconds;
          _lastPositionSeconds = fresh.currentPositionSeconds;
          _playerReloadSeed++;
        }
        _lastKnownDurationSeconds =
            playback.durationSeconds ?? fresh.durationSeconds ?? _lastKnownDurationSeconds;
        if (!_playingOfflineCopy) {
          _resolvedSource = YouTubeUtils.resolveSource(
            url: playback.streamUrl ?? playback.playbackUrl ?? fresh.sourceUrl,
            videoId: playback.youtubeVideoId ?? fresh.youtubeVideoId,
            playlistId: playback.playlistId ?? fresh.playlistId,
            explicitSourceType: playback.sourceType,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPlayback = false;
        _playbackLoadError = ApiClient.friendlyConnectionError(e);
      });
    }
  }

  Future<void> _loadSavedNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final savedNotes = prefs.getString('smartlearn_video_notes_${_video.id}');
    if (savedNotes != null && mounted) {
      _notesController.text = savedNotes;
    }
  }

  Future<void> _saveNotes(String text) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('smartlearn_video_notes_${_video.id}', text);
  }

  Future<void> _openExternalVideo() async {
    final target = _playbackInfo?.fallbackExternalUrl ??
        _resolvedSource.fallbackExternalUrl ??
        _resolvedSource.playbackUrl ??
        _video.youtubeUrl;
    final url = Uri.tryParse(target);
    if (url == null || !(url.isScheme('http') || url.isScheme('https'))) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('no_valid_video_link'))),
        );
      }
      return;
    }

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
  void dispose() {
    _downloadCancelToken?.cancel();
    _syncProgressNow(force: true);
    _notesController.dispose();
    _aiQuestionCtrl.dispose();
    super.dispose();
  }

  void _handleProgressChanged(int posSeconds, int durSeconds, bool completed) {
    _lastPositionSeconds = posSeconds;
    if (durSeconds > 0) {
      _lastKnownDurationSeconds = durSeconds;
    }
    if (completed && !_isCompleted) {
      _isCompleted = true;
      _syncProgressNow(force: true, completedOverride: true);
    } else {
      _syncProgressNow();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _syncProgressNow({bool force = false, bool? completedOverride}) async {
    if (!widget.isServerVideoRecord || _video.id <= 0) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastProgressSyncAt).inSeconds < 10) {
      return;
    }
    _lastProgressSyncAt = now;
    try {
      await ref.read(videoRepositoryProvider).updateProgress(
            _video.id,
            _lastPositionSeconds,
            completedOverride ?? _isCompleted,
            totalSeconds: _lastKnownDurationSeconds,
          );
    } catch (_) {}
  }

  Future<void> _startOfflineDownload() async {
    final user = ref.read(authStateProvider).user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to download authorized course videos.')),
      );
      return;
    }
    if (VideoDownloadService.isYouTubeRestricted(_video, playback: _playbackInfo)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('YouTube videos cannot be downloaded offline. Use Watch on YouTube instead.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final playback = _playbackInfo;
    if (playback == null || !VideoDownloadService.canDownloadVideo(_video, playback: playback)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Offline download is not permitted for this video.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final cancelToken = CancelToken();
    _downloadCancelToken = cancelToken;
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });

    try {
      final token = await ref.read(secureStorageProvider).getAccessToken();
      final dlService = ref.read(videoDownloadServiceProvider);
      final downloaded = await dlService.downloadVideo(
        studentId: user.id,
        video: _video,
        playback: playback,
        authToken: token,
        cancelToken: cancelToken,
        onProgress: (received, total, pct) {
          if (mounted) {
            setState(() => _downloadProgress = pct);
          }
        },
      );
      final usage = await dlService.getStorageUsageBytes(user.id);
      if (!mounted) return;
      setState(() {
        _offlineCopy = downloaded;
        _studentOfflineUsageBytes = usage;
        _isDownloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Downloaded privately (${VideoDownloadService.formatStorageSize(downloaded.fileSizeBytes)}).',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Download failed: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _deleteOfflineCopy() async {
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final dlService = ref.read(videoDownloadServiceProvider);
    await dlService.deleteDownloadedVideo(user.id, _video.id);
    final usage = await dlService.getStorageUsageBytes(user.id);
    if (!mounted) return;
    setState(() {
      _offlineCopy = null;
      _studentOfflineUsageBytes = usage;
      if (_playingOfflineCopy) {
        _playingOfflineCopy = false;
        _resolvedSource = YouTubeUtils.resolveSource(
          url: _playbackInfo?.streamUrl ?? _playbackInfo?.playbackUrl ?? _video.sourceUrl,
          videoId: _playbackInfo?.youtubeVideoId ?? _video.youtubeVideoId,
          playlistId: _playbackInfo?.playlistId ?? _video.playlistId,
          explicitSourceType: _playbackInfo?.sourceType ?? _video.sourceType,
        );
        _playerReloadSeed++;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Removed offline video file.')),
    );
  }

  void _toggleOfflinePlaybackMode() {
    if (_offlineCopy == null) return;
    setState(() {
      _playingOfflineCopy = !_playingOfflineCopy;
      if (_playingOfflineCopy) {
        _resolvedSource = YouTubeUtils.resolveSource(
          url: _offlineCopy!.filePath,
          explicitSourceType: 'direct_media',
        );
      } else {
        _resolvedSource = YouTubeUtils.resolveSource(
          url: _playbackInfo?.streamUrl ?? _playbackInfo?.playbackUrl ?? _video.sourceUrl,
          videoId: _playbackInfo?.youtubeVideoId ?? _video.youtubeVideoId,
          playlistId: _playbackInfo?.playlistId ?? _video.playlistId,
          explicitSourceType: _playbackInfo?.sourceType ?? _video.sourceType,
        );
      }
      _initialPositionSeconds = _lastPositionSeconds;
      _playerReloadSeed++;
    });
  }

  Future<void> _toggleFavorite() async {
    final nextVal = !_isFavorite;
    setState(() => _isFavorite = nextVal);
    try {
      final confirmed = await ref.read(videoRepositoryProvider).toggleFavorite(_video.id, nextVal);
      if (!mounted) return;
      setState(() => _isFavorite = confirmed);
      ref.invalidate(favoriteVideosProvider);
    } catch (_) {}
  }

  Future<void> _toggleBookmark() async {
    final repo = ref.read(videoRepositoryProvider);
    if (_bookmarks.isEmpty) {
      setState(() => _isBookmarked = true);
      try {
        final bm = await repo.addBookmark(
          videoId: _video.id,
          timestampSeconds: _lastPositionSeconds,
          title: _video.title,
        );
        if (mounted) setState(() => _bookmarks.add(bm));
      } catch (_) {}
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('saved_video_bookmarks')), duration: const Duration(seconds: 1)),
        );
      }
    } else {
      final firstId = _bookmarks.first.id;
      setState(() {
        _isBookmarked = false;
        _bookmarks.clear();
      });
      if (firstId > 0) {
        try {
          await repo.deleteBookmark(_video.id, firstId);
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('removed_bookmarks')), duration: const Duration(seconds: 1)),
        );
      }
    }
  }

  void _markCompleted() {
    if (_isCompleted) return;
    setState(() => _isCompleted = true);
    final posToSend = _lastPositionSeconds > 0
        ? _lastPositionSeconds
        : (_lastKnownDurationSeconds ?? _video.durationSeconds ?? 1);
    ref.read(videoRepositoryProvider).updateProgress(
          _video.id,
          posToSend,
          true,
          totalSeconds: _lastKnownDurationSeconds ?? _video.durationSeconds,
        );
    ref.invalidate(continueWatchingVideosProvider);
    ref.invalidate(recentlyWatchedVideosProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('lesson_completed_xp')),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _askLessonAi({required String mode, String? question}) async {
    setState(() {
      _aiBusy = true;
      _aiError = null;
    });
    try {
      final res = await ref.read(videoRepositoryProvider).askAiAboutVideo(
            videoId: _video.id,
            mode: mode,
            question: question,
          );
      if (!mounted) return;
      setState(() {
        _aiAnswer = res;
        _aiBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiError = e.toString().replaceFirst('Exception: ', '');
        _aiBusy = false;
      });
    }
  }

  String _buildAiTutorHandoffPrompt() {
    final buf = StringBuffer()
      ..writeln('Video Lesson: ${_video.title}')
      ..writeln('Grade / Level: ${_video.gradeLevel}')
      ..writeln('Subject / Field: ${_video.subject}');
    if (_video.unitTitle.isNotEmpty) buf.writeln('Unit / Chapter: ${_video.unitTitle}');
    if ((_video.courseCode ?? '').isNotEmpty) {
      buf.writeln('Course: ${_video.courseCode} — ${_video.courseTitle ?? ''}');
    }
    if (_video.channelTitle.isNotEmpty) buf.writeln('Channel / Source: ${_video.channelTitle}');
    if (!_video.hasTranscript) {
      buf.writeln(
        'Note: No verified transcript is available for this video. Do not fabricate quotes or claim to have watched the video; guide me strictly from curriculum concepts matching this lesson metadata.',
      );
    }
    if (_aiQuestionCtrl.text.trim().isNotEmpty) {
      buf.writeln('Question: ${_aiQuestionCtrl.text.trim()}');
    }
    return buf.toString();
  }

  String _formatClock(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final durText = _video.formattedDuration;
    final effectiveUrl = _playingOfflineCopy && _offlineCopy != null
        ? _offlineCopy!.filePath
        : (_playbackInfo?.streamUrl ?? _playbackInfo?.playbackUrl ?? _video.sourceUrl);
    final effectiveVideoId = _playingOfflineCopy
        ? null
        : (_playbackInfo?.youtubeVideoId ?? _video.youtubeVideoId);
    final effectivePlaylistId = _playingOfflineCopy
        ? null
        : (_playbackInfo?.playlistId ?? _video.playlistId);
    final effectiveSourceType = _playingOfflineCopy
        ? 'direct_media'
        : (_playbackInfo?.sourceType ?? _video.sourceType);
    final embedDisabled = !_playingOfflineCopy &&
        (!_video.isAvailable ||
            !_video.isEmbeddable ||
            (_playbackInfo != null && (!_playbackInfo!.isAvailable || !_playbackInfo!.isEmbeddable)));
    final isYouTube = VideoDownloadService.isYouTubeRestricted(_video, playback: _playbackInfo);
    final canDownload = VideoDownloadService.canDownloadVideo(_video, playback: _playbackInfo);

    return AdaptiveLessonPlayer(
      key: ValueKey('adaptive_player_${_video.id}_$_playerReloadSeed'),
      title: _video.title,
      url: effectiveUrl,
      videoId: effectiveVideoId,
      playlistId: effectivePlaylistId,
      explicitSourceType: effectiveSourceType,
      thumbnailUrl: _video.thumbnailUrl,
      initialPositionSeconds: _initialPositionSeconds,
      autoPlay: false, // Never autoplay videos unexpectedly
      directMediaVerifier: widget.directMediaVerifier,
      forceDisablePlatformPlayerForTest: widget.forceDisablePlatformPlayerForTest,
      forceUnsupportedDesktopForTest: widget.forceUnsupportedDesktopForTest,
      onProgressChanged: _handleProgressChanged,
      onCompleted: _markCompleted,
      builder: (context, playerWidget, isFullScreen) {
        if (isFullScreen) {
          return playerWidget;
        }

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF040814) : null,
          appBar: AppBar(
            backgroundColor: isDark ? const Color(0xFF060E22) : null,
            title: Text(_video.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: context.tr('open_in_youtube_app'),
                onPressed: _openExternalVideo,
              ),
              IconButton(
                key: const Key('video_player_favorite_btn'),
                icon: Icon(
                  _isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: _isFavorite ? Colors.redAccent : null,
                ),
                onPressed: _toggleFavorite,
              ),
              IconButton(
                key: const Key('video_player_bookmark_btn'),
                icon: Icon(
                  _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                  color: _isBookmarked ? AppColors.accent : null,
                ),
                onPressed: _toggleBookmark,
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (embedDisabled)
                  Container(
                    key: const Key('video_embed_disabled_banner'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    color: const Color(0xFF1E293B),
                    child: Column(
                      children: [
                        const Icon(Icons.play_disabled_rounded, color: Colors.amber, size: 38),
                        const SizedBox(height: 8),
                        Text(
                          _playbackInfo?.statusMessage ?? context.tr('embed_disabled_notice'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              icon: const Icon(Icons.open_in_new, size: 16),
                              label: Text(
                                isYouTube ? 'Watch on YouTube' : context.tr('open_externally'),
                              ),
                              onPressed: _openExternalVideo,
                            ),
                            OutlinedButton.icon(
                              onPressed: _loadingPlayback ? null : _loadVideoStateFromServer,
                              icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                              label: const Text('Retry', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    color: const Color(0xFF040814),
                    child: playerWidget,
                  ),

                // Connection / playback error banner with retry & offline option
                if (_playbackLoadError != null)
                  Container(
                    key: const Key('video_playback_error_banner'),
                    width: double.infinity,
                    color: AppColors.error.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off, color: AppColors.error, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _playbackLoadError!,
                            style: const TextStyle(fontSize: 12, color: AppColors.error),
                          ),
                        ),
                        if (_offlineCopy != null && !_playingOfflineCopy)
                          TextButton(
                            key: const Key('video_play_offline_btn'),
                            onPressed: _toggleOfflinePlaybackMode,
                            child: const Text('Play Offline'),
                          ),
                        TextButton(
                          key: const Key('video_playback_retry_btn'),
                          onPressed: _loadingPlayback ? null : _loadVideoStateFromServer,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),

                // Resume position indicator
                if (_lastPositionSeconds > 5 && !_isCompleted)
                  Container(
                    width: double.infinity,
                    color: AppColors.primary.withValues(alpha: 0.08),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.history, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Last position: ${_formatClock(_lastPositionSeconds)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _initialPositionSeconds = 0;
                              _lastPositionSeconds = 0;
                              _playerReloadSeed++;
                            });
                          },
                          child: const Text('Start Over', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Subject badge + source type + duration + channel/teacher
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              context.trLabel(_video.subject),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          if (_video.gradeLevel.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.teal.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _video.gradeLevel,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.teal,
                                ),
                              ),
                            ),
                          if (_playingOfflineCopy)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Offline Copy',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                          if (_video.isInternationalReference)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                context.tr('intl_reference_badge'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.amber,
                                ),
                              ),
                            ),
                          if (durText != null) ...[
                            Icon(Icons.timer_outlined, size: 15, color: Colors.grey.shade500),
                            Text(
                              durText,
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                            ),
                          ],
                          Text(
                            _video.sourceName?.isNotEmpty == true
                                ? '${_video.sourceName} • ${_video.channelTitle}'
                                : _video.channelTitle,
                            style: TextStyle(
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _video.title,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.3),
                      ),
                      if ((_video.courseCode ?? '').isNotEmpty || _video.unitTitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            if ((_video.courseCode ?? '').isNotEmpty)
                              '${_video.courseCode} • ${_video.courseTitle ?? ''}',
                            if (_video.unitTitle.isNotEmpty) _video.unitTitle,
                          ].join(' — '),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0891B2),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      if (_video.description.isNotEmpty)
                        Text(
                          _video.description,
                          style: TextStyle(
                            color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Complete / Continue Actions
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              key: const Key('video_mark_complete_btn'),
                              onPressed: _isCompleted ? null : _markCompleted,
                              icon: Icon(_isCompleted ? Icons.check_circle : Icons.check_circle_outline, size: 18),
                              label: Text(
                                _isCompleted ? 'Completed' : context.tr('complete_50_xp'),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _isCompleted ? AppColors.success : AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openExternalVideo,
                              icon: const Icon(Icons.open_in_new, size: 17),
                              label: Text(
                                isYouTube ? 'Watch on YouTube' : context.tr('open_externally'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Offline Access Section (strictly for direct/hosted permitted files, NEVER YouTube)
                      if (!isYouTube && (canDownload || _offlineCopy != null)) ...[
                        const SizedBox(height: 16),
                        GradientCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.download_for_offline_outlined, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Private Offline Access',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  Text(
                                    'Used: ${VideoDownloadService.formatStorageSize(_studentOfflineUsageBytes)}',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_isDownloading) ...[
                                LinearProgressIndicator(value: _downloadProgress > 0 ? _downloadProgress : null),
                                const SizedBox(height: 6),
                                Text(
                                  'Downloading ${(100 * _downloadProgress).toStringAsFixed(0)}%...',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ] else if (_offlineCopy != null) ...[
                                Text(
                                  'Saved offline (${VideoDownloadService.formatStorageSize(_offlineCopy!.fileSizeBytes)})',
                                  style: const TextStyle(fontSize: 12, color: Colors.green),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        key: const Key('video_offline_toggle_btn'),
                                        onPressed: _toggleOfflinePlaybackMode,
                                        icon: Icon(
                                          _playingOfflineCopy ? Icons.cloud_queue : Icons.offline_pin,
                                          size: 16,
                                        ),
                                        label: Text(
                                          _playingOfflineCopy ? 'Switch to Stream' : 'Play Offline',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      key: const Key('video_offline_delete_btn'),
                                      onPressed: _deleteOfflineCopy,
                                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                                      label: const Text('Remove', style: TextStyle(fontSize: 12, color: Colors.redAccent)),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    key: const Key('video_offline_download_btn'),
                                    onPressed: _startOfflineDownload,
                                    icon: const Icon(Icons.download_rounded, size: 18),
                                    label: Text(
                                      _playbackInfo?.fileSizeBytes != null
                                          ? 'Download Offline (${VideoDownloadService.formatStorageSize(_playbackInfo!.fileSizeBytes!)})'
                                          : 'Download for Offline Viewing',
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),

                      // AI Tutor Integration Card (Transcript-Honest)
                      GradientCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.psychology, color: AppColors.secondary, size: 20),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    context.tr('ask_ai_about_lesson'),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                              ],
                            ),
                            if (!_video.hasTranscript) ...[
                              const SizedBox(height: 10),
                              Container(
                                key: const Key('video_no_transcript_banner'),
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  context.tr('no_transcript_notice'),
                                  style: const TextStyle(fontSize: 11.8, height: 1.4),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ActionChip(
                                  key: const Key('video_ai_explain_chip'),
                                  label: Text(context.tr('explain_concept')),
                                  onPressed: _aiBusy ? null : () => _askLessonAi(mode: 'explain'),
                                ),
                                ActionChip(
                                  key: const Key('video_ai_revision_chip'),
                                  label: Text(context.tr('generate_revision_qs')),
                                  onPressed: _aiBusy ? null : () => _askLessonAi(mode: 'revision_questions'),
                                ),
                                ActionChip(
                                  key: const Key('video_ai_quiz_chip'),
                                  label: Text(context.tr('create_practice_quiz')),
                                  onPressed: _aiBusy ? null : () => _askLessonAi(mode: 'quiz'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _aiQuestionCtrl,
                                    decoration: InputDecoration(
                                      hintText: context.tr('ask_any_question_resource'),
                                      isDense: true,
                                      border: const OutlineInputBorder(),
                                    ),
                                    onSubmitted: _aiBusy
                                        ? null
                                        : (q) => _askLessonAi(mode: 'custom', question: q),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: _aiBusy
                                      ? null
                                      : () => _askLessonAi(mode: 'custom', question: _aiQuestionCtrl.text),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(context.tr('ask_btn')),
                                ),
                              ],
                            ),
                            if (_aiBusy) ...[
                              const SizedBox(height: 12),
                              const Center(child: CircularProgressIndicator()),
                            ],
                            if (_aiError != null) ...[
                              const SizedBox(height: 10),
                              Text(_aiError!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
                            ],
                            if (_aiAnswer != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: SelectableText(
                                  _aiAnswer!.answer,
                                  style: const TextStyle(fontSize: 13.5, height: 1.45),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const Key('video_open_in_ai_tutor_btn'),
                                icon: const Icon(Icons.smart_toy_outlined, size: 18),
                                label: Text(context.tr('open_in_ai_tutor_lesson')),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AiTutorScreen(initialPrompt: _buildAiTutorHandoffPrompt()),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Related Lessons from same subject / grade
                      if (_relatedVideos.isNotEmpty) ...[
                        Text(
                          'Related Lessons (${_video.subject})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        ..._relatedVideos.map((rel) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.play_circle_outline, color: AppColors.primary),
                              title: Text(rel.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                '${rel.gradeLevel} • ${rel.channelTitle}'
                                '${rel.formattedDuration != null ? ' • ${rel.formattedDuration}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => VideoPlayerScreen(video: rel),
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 10),
                      ],

                      // Personal Study Notes for this Video
                      GradientCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.edit_note, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.tr('personal_study_notes'),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    _saveNotes(_notesController.text);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(context.tr('save_study_note')), duration: const Duration(seconds: 1)),
                                    );
                                  },
                                  child: Text(context.tr('save_study_note')),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _notesController,
                              maxLines: 4,
                              onChanged: _saveNotes,
                              decoration: InputDecoration(
                                hintText: context.tr('write_formulas_hint'),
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
}
