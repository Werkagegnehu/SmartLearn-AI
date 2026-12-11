import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';

typedef DirectMediaVerifier = Future<DirectMediaCheckResult> Function(String url);
typedef VideoProgressReportCallback = void Function(
  int positionSeconds,
  int durationSeconds,
  bool completed,
);

class DirectMediaCheckResult {
  final bool isPlayable;
  final String? errorMessage;

  const DirectMediaCheckResult({
    required this.isPlayable,
    this.errorMessage,
  });
}

/// Unified adaptive media player supporting:
/// - Embedded YouTube videos & playlists on Android/iOS (WebView with verified app origin/Referer)
///   and Flutter Web (`youtube_player_iframe_web` postMessage bridge)
/// - Graceful desktop card + Watch externally fallback when native WebView/video plugin is absent
/// - Direct MP4/HLS streams, backend-hosted HTTP 206 streams, and app-private offline files via `video_player`
/// - Resume from saved position, playback speed selector, fullscreen, retry, and error reporting
class AdaptiveLessonPlayer extends StatefulWidget {
  final String title;
  final String? url;
  final String? videoId;
  final String? playlistId;
  final String? explicitSourceType;
  final String? thumbnailUrl;
  final Map<String, String>? httpHeaders;
  final int initialPositionSeconds;
  final bool autoPlay;
  final VoidCallback? onCompleted;
  final VideoProgressReportCallback? onProgressChanged;
  final DirectMediaVerifier? directMediaVerifier;
  final bool? forceDisablePlatformPlayerForTest;
  final bool? forceUnsupportedDesktopForTest;
  final Widget Function(BuildContext context, Widget playerWidget, bool isFullScreen) builder;

  const AdaptiveLessonPlayer({
    super.key,
    required this.title,
    this.url,
    this.videoId,
    this.playlistId,
    this.explicitSourceType,
    this.thumbnailUrl,
    this.httpHeaders,
    this.initialPositionSeconds = 0,
    this.autoPlay = true,
    this.onCompleted,
    this.onProgressChanged,
    this.directMediaVerifier,
    this.forceDisablePlatformPlayerForTest,
    this.forceUnsupportedDesktopForTest,
    required this.builder,
  });

  @override
  State<AdaptiveLessonPlayer> createState() => _AdaptiveLessonPlayerState();
}

class _AdaptiveLessonPlayerState extends State<AdaptiveLessonPlayer>
    with WidgetsBindingObserver {
  // App identity origin avoids Chromium stripping Referer against youtube.com baseUrl (Error 153)
  static const String _mobileAppOrigin = 'https://smartlearn.ai';
  static const Duration _youtubeLoadTimeout = Duration(seconds: 15);
  static const List<double> _speedOptions = [0.75, 1.0, 1.25, 1.5, 2.0];

  final GlobalKey _playerSurfaceKey = GlobalKey();
  final GlobalKey _webViewKey = GlobalKey();
  final GlobalKey _directVideoKey = GlobalKey();
  late ResolvedVideoSource _resolvedSource;

  bool _isLoading = true;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isMuted = false;
  bool _isFullScreen = false;
  bool _hasCompleted = false;
  bool _desktopWebViewUnavailable = false;
  bool _appliedInitialSeek = false;
  double _playbackSpeed = 1.0;
  String? _errorMessage;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _bufferedFraction = 0.0;
  DateTime _lastProgressEmitAt = DateTime.fromMillisecondsSinceEpoch(0);

  WebViewController? _webViewController;
  Timer? _loadTimeoutTimer;
  VideoPlayerController? _videoController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeSource();
  }

  @override
  void didUpdateWidget(covariant AdaptiveLessonPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.videoId != widget.videoId ||
        oldWidget.playlistId != widget.playlistId ||
        oldWidget.explicitSourceType != widget.explicitSourceType) {
      _initializeSource();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _emitProgressSnapshot(force: true);
      _pausePlayback();
    }
  }

  @override
  void dispose() {
    _emitProgressSnapshot(force: true);
    WidgetsBinding.instance.removeObserver(this);
    _loadTimeoutTimer?.cancel();
    _disposeVideoController();
    _restoreSystemUi();
    super.dispose();
  }

  Future<void> _restoreSystemUi() async {
    try {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
  }

  void _disposeVideoController() {
    final vc = _videoController;
    _videoController = null;
    if (vc != null) {
      vc.removeListener(_onDirectVideoTick);
      vc.dispose();
    }
  }

  void _emitProgressSnapshot({bool force = false, bool completed = false}) {
    final cb = widget.onProgressChanged;
    if (cb == null) return;
    final posSec = _position.inSeconds;
    final durSec = _duration.inSeconds;
    if (!force && !completed && posSec <= 0) return;
    final now = DateTime.now();
    if (!force && !completed && now.difference(_lastProgressEmitAt) < const Duration(seconds: 5)) {
      return;
    }
    _lastProgressEmitAt = now;
    cb(posSec, durSec, completed || _hasCompleted);
  }

  Future<void> _initializeSource() async {
    _loadTimeoutTimer?.cancel();
    _disposeVideoController();
    _webViewController = null;

    _resolvedSource = YouTubeUtils.resolveSource(
      url: widget.url,
      videoId: widget.videoId,
      playlistId: widget.playlistId,
      explicitSourceType: widget.explicitSourceType,
      httpHeaders: widget.httpHeaders,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _isPlaying = false;
      _isBuffering = false;
      _desktopWebViewUnavailable = false;
      _appliedInitialSeek = false;
      _errorMessage = null;
      _position = widget.initialPositionSeconds > 0
          ? Duration(seconds: widget.initialPositionSeconds)
          : Duration.zero;
      _duration = Duration.zero;
      _bufferedFraction = 0.0;
      _hasCompleted = false;
    });

    switch (_resolvedSource.type) {
      case VideoSourceType.youtube:
      case VideoSourceType.youtubePlaylist:
        await _setupYouTubePlayer(
          ytId: _resolvedSource.youtubeVideoId,
          playlistId: _resolvedSource.playlistId,
        );
        break;
      case VideoSourceType.directMedia:
      case VideoSourceType.backendHosted:
        await _setupDirectMediaPlayer(_resolvedSource.playbackUrl!);
        break;
      case VideoSourceType.externalWebpage:
      case VideoSourceType.invalid:
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage = _resolvedSource.errorReason ?? context.tr('video_cannot_play_in_app');
        });
        break;
    }
  }

  // ==============================================================
  // YOUTUBE EMBEDDED PLAYER (Mobile WebView + Web IFrame + Desktop Card)
  // ==============================================================

  Future<void> _setupYouTubePlayer({String? ytId, String? playlistId}) async {
    if (widget.forceUnsupportedDesktopForTest == true) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _desktopWebViewUnavailable = true;
        });
      }
      return;
    }

    if (widget.forceDisablePlatformPlayerForTest == true) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    if (!kIsWeb && WebViewPlatform.instance == null) {
      // e.g. Native Windows/Linux desktop where webview_flutter has no backend
      if (mounted) {
        setState(() {
          _isLoading = false;
          _desktopWebViewUnavailable = true;
        });
      }
      return;
    }

    _loadTimeoutTimer = Timer(_youtubeLoadTimeout, () {
      if (mounted && _isLoading && _errorMessage == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.tr('yt_timeout_msg');
        });
      }
    });

    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF040814))
        ..enableZoom(false)
        ..addJavaScriptChannel(
          'SmartLearnPlayerBridge',
          onMessageReceived: _handleYouTubeBridgeMessage,
        );

      if (!kIsWeb) {
        controller.setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) => _handleWebNavigation(request.url),
            onWebResourceError: (error) {
              final url = (error.url ?? '').toLowerCase();
              final isCriticalYouTubeResource = error.isForMainFrame == true ||
                  url.contains('youtube.com/embed') ||
                  url.contains('youtube.com/iframe_api') ||
                  url.contains('youtube-nocookie.com/embed');
              if (isCriticalYouTubeResource && mounted) {
                _loadTimeoutTimer?.cancel();
                setState(() {
                  _isLoading = false;
                  _errorMessage = context.tr(
                    'yt_network_error_msg',
                    {'description': error.description},
                  );
                });
              }
            },
            onHttpError: (httpError) {
              final status = httpError.response?.statusCode ?? 0;
              final errUrl = httpError.request?.uri.toString() ?? '';
              if (status >= 400 &&
                  (errUrl.contains('youtube.com/embed') || errUrl.contains('iframe_api'))) {
                if (mounted) {
                  _loadTimeoutTimer?.cancel();
                  setState(() {
                    _isLoading = false;
                    _errorMessage = context.tr('yt_http_error_msg', {'status': '$status'});
                  });
                }
              }
            },
          ),
        );

        final platformController = controller.platform;
        if (platformController is AndroidWebViewController) {
          await AndroidWebViewController.enableDebugging(kDebugMode);
          await platformController.setMediaPlaybackRequiresUserGesture(false);
        }
      }

      _webViewController = controller;
      final html = _buildYouTubeEmbedHtml(
        videoId: ytId,
        playlistId: playlistId,
        autoPlay: widget.autoPlay,
        startSeconds: widget.initialPositionSeconds > 0 ? widget.initialPositionSeconds : 0,
      );

      await controller.loadHtmlString(
        html,
        baseUrl: kIsWeb ? Uri.base.origin : _mobileAppOrigin,
      );

      if (mounted) setState(() {});
    } catch (e) {
      _loadTimeoutTimer?.cancel();
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.tr('init_webview_failed', {'error': '$e'});
        });
      }
    }
  }

  NavigationDecision _handleWebNavigation(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty ||
        trimmed == 'about:blank' ||
        trimmed.startsWith('about:') ||
        trimmed.startsWith('data:') ||
        trimmed.startsWith('blob:') ||
        trimmed == _mobileAppOrigin ||
        trimmed.startsWith('$_mobileAppOrigin/')) {
      return NavigationDecision.navigate;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return NavigationDecision.prevent;

    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    if ((host.contains('youtube.com') && path.startsWith('/watch')) || host == 'youtu.be') {
      _openExternalUrl(trimmed);
      return NavigationDecision.prevent;
    }

    const allowedHosts = [
      'youtube.com',
      'www.youtube.com',
      'm.youtube.com',
      'youtube-nocookie.com',
      'www.youtube-nocookie.com',
      'ytimg.com',
      'i.ytimg.com',
      's.ytimg.com',
      'googlevideo.com',
      'gstatic.com',
      'accounts.google.com',
      'google.com',
      'www.google.com',
    ];

    if (allowedHosts.any((h) => host == h || host.endsWith('.$h'))) {
      return NavigationDecision.navigate;
    }

    return NavigationDecision.prevent;
  }

  void _handleYouTubeBridgeMessage(JavaScriptMessage msg) {
    if (!mounted) return;
    try {
      final decoded = jsonDecode(msg.message);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type'] as String?;

      switch (type) {
        case 'Ready':
          _loadTimeoutTimer?.cancel();
          final durSec = (decoded['duration'] as num?)?.toDouble() ?? 0;
          setState(() {
            _isLoading = false;
            _errorMessage = null;
            if (durSec > 0) {
              _duration = Duration(milliseconds: (durSec * 1000).round());
            }
          });
          if (widget.initialPositionSeconds > 0 && !_appliedInitialSeek) {
            _appliedInitialSeek = true;
            _webViewController?.runJavaScript('slSeekTo(${widget.initialPositionSeconds});');
          }
          break;

        case 'StateChange':
          final stateCode = decoded['state'] as int? ?? -1;
          final durSec = (decoded['duration'] as num?)?.toDouble() ?? 0;
          setState(() {
            // YT.PlayerState: 1=PLAYING, 2=PAUSED, 3=BUFFERING, 0=ENDED
            _isPlaying = stateCode == 1 || stateCode == 3;
            _isBuffering = stateCode == 3;
            if (stateCode == 1 || stateCode == 2 || stateCode == 5 || stateCode == 0) {
              _isLoading = false;
              _loadTimeoutTimer?.cancel();
            }
            if (durSec > 0) {
              _duration = Duration(milliseconds: (durSec * 1000).round());
            }
          });
          if (stateCode == 2) {
            _emitProgressSnapshot(force: true);
          }
          if (stateCode == 0 && !_hasCompleted) {
            _hasCompleted = true;
            _emitProgressSnapshot(force: true, completed: true);
            widget.onCompleted?.call();
          }
          break;

        case 'Progress':
          final posSec = (decoded['currentTime'] as num?)?.toDouble() ?? 0;
          final durSec = (decoded['duration'] as num?)?.toDouble() ?? 0;
          final frac = (decoded['loadedFraction'] as num?)?.toDouble() ?? 0;
          setState(() {
            _position = Duration(milliseconds: (posSec * 1000).round());
            if (durSec > 0) {
              _duration = Duration(milliseconds: (durSec * 1000).round());
            }
            _bufferedFraction = frac.clamp(0.0, 1.0);
          });
          _emitProgressSnapshot();
          break;

        case 'MutedAutoplayFallback':
          setState(() {
            _isLoading = false;
            _isMuted = true;
          });
          break;

        case 'AutoplayBlocked':
          _loadTimeoutTimer?.cancel();
          setState(() {
            _isLoading = false;
            _isPlaying = false;
          });
          break;

        case 'Error':
          _loadTimeoutTimer?.cancel();
          final code = decoded['code'] as int? ?? -1;
          setState(() {
            _isLoading = false;
            _isPlaying = false;
            _errorMessage = _mapYouTubeErrorCode(code);
          });
          break;

        case 'ScriptLoadError':
          _loadTimeoutTimer?.cancel();
          setState(() {
            _isLoading = false;
            _errorMessage =
                'Could not load YouTube player script. Check your internet connection or tap "Open in YouTube".';
          });
          break;
      }
    } catch (_) {}
  }

  String _mapYouTubeErrorCode(int code) {
    switch (code) {
      case 2:
        return 'Invalid YouTube video ID or malformed playback request (Error 2).';
      case 5:
        return 'The embedded HTML5 player encountered a decoding error (Error 5).';
      case 100:
        return 'This video was removed, deleted, or marked private on YouTube (Error 100).';
      case 101:
      case 150:
        return 'Embedded playback is disabled by the video owner (Error $code). Tap "Watch on YouTube" below.';
      case 153:
        return 'YouTube restricted embedded playback in this WebView configuration (Error 153). Tap Retry or "Watch on YouTube".';
      default:
        return 'YouTube playback error ($code). Tap Retry or "Watch on YouTube" below.';
    }
  }

  String _buildYouTubeEmbedHtml({
    String? videoId,
    String? playlistId,
    required bool autoPlay,
    required int startSeconds,
  }) {
    final safeVideoId = jsonEncode(videoId ?? '');
    final safePlaylistId = jsonEncode(playlistId ?? '');
    final safeMobileOrigin = jsonEncode(_mobileAppOrigin);
    const isWebFlag = kIsWeb ? 'true' : 'false';
    final autoPlayInt = autoPlay ? 1 : 0;

    return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <meta name="referrer" content="origin-when-cross-origin" />
  <style>
    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      background-color: #040814;
      overflow: hidden;
    }
    #yt-container, #yt-player-root, iframe {
      position: absolute;
      top: 0;
      left: 0;
      width: 100% !important;
      height: 100% !important;
      border: 0;
    }
  </style>
</head>
<body>
  <div id="yt-container">
    <div id="yt-player-root"></div>
  </div>
  <script>
    var player = null;
    var progressTimer = null;
    var isFlutterWeb = $isWebFlag;
    var targetVideoId = $safeVideoId;
    var targetPlaylistId = $safePlaylistId;

    function postBridge(payload) {
      var encoded = JSON.stringify(payload);
      try {
        if (window.SmartLearnPlayerBridge && window.SmartLearnPlayerBridge.postMessage) {
          window.SmartLearnPlayerBridge.postMessage(encoded);
          return;
        }
      } catch (e) {}
      try {
        if (window.parent && window.parent !== window && window.parent.postMessage) {
          window.parent.postMessage(encoded, '*');
        }
      } catch (e) {}
    }

    function resolvedOrigin() {
      if (isFlutterWeb) {
        try {
          if (window.location && window.location.origin && window.location.origin !== 'null') {
            return window.location.origin;
          }
        } catch (e) {}
        return null;
      }
      return $safeMobileOrigin;
    }

    function onYouTubeIframeAPIReady() {
      try {
        var vars = {
          autoplay: $autoPlayInt,
          controls: 1,
          rel: 0,
          fs: 0,
          playsinline: 1,
          enablejsapi: 1,
          modestbranding: 1,
          cc_load_policy: 1
        };
        if (${startSeconds > 0 ? 'true' : 'false'}) {
          vars.start = $startSeconds;
        }
        var orig = resolvedOrigin();
        if (orig) {
          vars.origin = orig;
          vars.widget_referrer = orig;
        }
        if (targetPlaylistId && !targetVideoId) {
          vars.listType = 'playlist';
          vars.list = targetPlaylistId;
        } else if (targetPlaylistId) {
          vars.list = targetPlaylistId;
        }

        var cfg = {
          host: 'https://www.youtube.com',
          playerVars: vars,
          events: {
            onReady: function(event) {
              var dur = 0;
              try { dur = event.target.getDuration() || 0; } catch (_) {}
              postBridge({ type: 'Ready', duration: dur });
            },
            onStateChange: function(event) {
              var dur = 0;
              try { dur = player.getDuration() || 0; } catch (_) {}
              postBridge({ type: 'StateChange', state: event.data, duration: dur });

              if (progressTimer) {
                clearInterval(progressTimer);
                progressTimer = null;
              }
              if (event.data === 1) {
                progressTimer = setInterval(function() {
                  try {
                    postBridge({
                      type: 'Progress',
                      currentTime: player.getCurrentTime() || 0,
                      duration: player.getDuration() || 0,
                      loadedFraction: player.getVideoLoadedFraction() || 0
                    });
                  } catch (_) {}
                }, 400);
              }
            },
            onError: function(event) {
              postBridge({ type: 'Error', code: event.data });
            },
            onAutoplayBlocked: function(event) {
              postBridge({ type: 'AutoplayBlocked' });
            }
          }
        };
        if (targetVideoId) {
          cfg.videoId = targetVideoId;
        }
        player = new YT.Player('yt-player-root', cfg);
      } catch (e) {
        postBridge({ type: 'Error', code: -1 });
      }
    }

    function slPlay() {
      try {
        if (!player || !player.playVideo) return;
        player.playVideo();
        setTimeout(function() {
          try {
            var st = player.getPlayerState ? player.getPlayerState() : -1;
            if (st !== 1 && st !== 3) {
              player.mute();
              player.playVideo();
              postBridge({ type: 'MutedAutoplayFallback' });
            }
          } catch (_) {}
        }, 550);
      } catch (_) {}
    }
    function slPause() { try { if (player && player.pauseVideo) player.pauseVideo(); } catch (_) {} }
    function slSeekTo(sec) { try { if (player && player.seekTo) player.seekTo(sec, true); } catch (_) {} }
    function slMute(muted) {
      try {
        if (!player) return;
        if (muted && player.mute) player.mute();
        if (!muted && player.unMute) player.unMute();
      } catch (_) {}
    }
    function slSetPlaybackRate(rate) {
      try { if (player && player.setPlaybackRate) player.setPlaybackRate(rate); } catch (_) {}
    }

    // Receive RPC commands from youtube_player_iframe_web on Flutter Web
    window.addEventListener('message', function(event) {
      try {
        if (typeof event.data !== 'string') return;
        var payload = JSON.parse(event.data);
        if (payload && payload.function) {
          var code = payload.function.replaceAll('<<quote>>', '"');
          eval(code);
        }
      } catch (e) {}
    });

    var s = document.createElement('script');
    s.src = 'https://www.youtube.com/iframe_api';
    s.onerror = function() {
      postBridge({ type: 'ScriptLoadError' });
    };
    document.head.appendChild(s);
  </script>
</body>
</html>
''';
  }

  // ==============================================================
  // DIRECT MP4 / HLS / BACKEND STREAM / LOCAL FILE PLAYER
  // ==============================================================

  Future<DirectMediaCheckResult> _defaultVerifyDirectMediaUrl(String url) async {
    if (YouTubeUtils.isLocalFilePath(url)) {
      final path = url.startsWith('file://') ? Uri.parse(url).toFilePath() : url;
      final exists = File(path).existsSync();
      return DirectMediaCheckResult(
        isPlayable: exists,
        errorMessage: exists ? null : 'Offline video file not found in private storage.',
      );
    }

    if (kIsWeb) {
      // Let browser HTML5 <video> attempt stream directly without artificial XHR CORS preflight errors
      return const DirectMediaCheckResult(isPlayable: true);
    }

    try {
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
        followRedirects: true,
        validateStatus: (code) => code != null && code < 500,
      ));
      Response<void> response;
      try {
        response = await dio.head<void>(
          url,
          options: Options(headers: widget.httpHeaders),
        );
      } catch (_) {
        response = await dio.get<void>(
          url,
          options: Options(
            headers: {...?widget.httpHeaders, 'Range': 'bytes=0-1'},
          ),
        );
      }
      final status = response.statusCode ?? 0;
      if (status == 401 || status == 403) {
        return DirectMediaCheckResult(
          isPlayable: false,
          errorMessage: mounted
              ? context.tr('access_denied_stream', {'status': '$status'})
              : 'Access denied ($status). Authentication is required to stream this video.',
        );
      }
      if (status >= 400) {
        return DirectMediaCheckResult(
          isPlayable: false,
          errorMessage: mounted
              ? context.tr('media_http_error', {'status': '$status'})
              : 'Media server returned HTTP $status for this lesson URL.',
        );
      }
      final contentType = response.headers.value('content-type')?.toLowerCase() ?? '';
      if (contentType.contains('text/html')) {
        return DirectMediaCheckResult(
          isPlayable: false,
          errorMessage: mounted
              ? context.tr('url_returned_webpage')
              : 'This URL returned a web page instead of a direct MP4/HLS video file.',
        );
      }
      return const DirectMediaCheckResult(isPlayable: true);
    } catch (_) {
      return const DirectMediaCheckResult(isPlayable: true);
    }
  }

  Future<void> _setupDirectMediaPlayer(String mediaUrl) async {
    final verifier = widget.directMediaVerifier ?? _defaultVerifyDirectMediaUrl;
    final check = await verifier(mediaUrl);

    if (!mounted) return;
    if (!check.isPlayable) {
      setState(() {
        _isLoading = false;
        _errorMessage = check.errorMessage ?? context.tr('unable_to_stream_direct');
      });
      return;
    }

    if (widget.forceDisablePlatformPlayerForTest == true) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      VideoPlayerController vc;
      if (YouTubeUtils.isLocalFilePath(mediaUrl)) {
        final localPath = mediaUrl.startsWith('file://') ? Uri.parse(mediaUrl).toFilePath() : mediaUrl;
        vc = VideoPlayerController.file(File(localPath));
      } else {
        final uri = Uri.parse(mediaUrl);
        vc = VideoPlayerController.networkUrl(
          uri,
          httpHeaders: widget.httpHeaders ?? const <String, String>{},
        );
      }

      _videoController = vc;
      vc.addListener(_onDirectVideoTick);
      await vc.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) return;

      final dur = vc.value.duration;
      if (widget.initialPositionSeconds > 0 && !_appliedInitialSeek) {
        _appliedInitialSeek = true;
        final seekTarget = Duration(seconds: widget.initialPositionSeconds);
        if (dur == Duration.zero || seekTarget < dur) {
          await vc.seekTo(seekTarget);
        }
      }

      if (_playbackSpeed != 1.0) {
        await vc.setPlaybackSpeed(_playbackSpeed);
      }

      if (widget.autoPlay) {
        await vc.play();
      }

      setState(() {
        _isLoading = false;
        _duration = vc.value.duration;
        _position = vc.value.position;
        _isPlaying = vc.value.isPlaying;
      });
    } on UnimplementedError catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Embedded direct video playback is unavailable on this desktop target. Tap Open Externally to watch in your system media player or browser.';
        });
      }
    } on MissingPluginException catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Native video codec/plugin is unavailable on this desktop target. Tap Open Externally to play the media.';
        });
      }
    } on TimeoutException catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Video stream timed out while buffering. Check your connection and tap Retry.';
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.tr('direct_playback_failed', {'error': e.message ?? e.code});
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.tr('direct_playback_error', {'error': '$e'});
        });
      }
    }
  }

  void _onDirectVideoTick() {
    final vc = _videoController;
    if (vc == null || !mounted) return;
    final val = vc.value;

    if (val.hasError) {
      setState(() {
        _isLoading = false;
        _isPlaying = false;
        _isBuffering = false;
        _errorMessage = val.errorDescription ?? context.tr('playback_error_stream');
      });
      return;
    }

    final ended = val.duration > Duration.zero && val.position >= val.duration;
    if (ended && !_hasCompleted) {
      _hasCompleted = true;
      _emitProgressSnapshot(force: true, completed: true);
      widget.onCompleted?.call();
    } else if (val.isPlaying) {
      _emitProgressSnapshot();
    }

    double buffered = 0.0;
    if (val.duration.inMilliseconds > 0 && val.buffered.isNotEmpty) {
      buffered = (val.buffered.last.end.inMilliseconds / val.duration.inMilliseconds)
          .clamp(0.0, 1.0);
    }

    setState(() {
      _position = val.position;
      _duration = val.duration;
      _isPlaying = val.isPlaying;
      _isBuffering = val.isBuffering;
      _bufferedFraction = buffered;
    });
  }

  // ==============================================================
  // TRANSPORT CONTROLS, SPEED, FULLSCREEN & EXTERNAL OPEN
  // ==============================================================

  Future<void> _togglePlayPause() async {
    if (_resolvedSource.isYouTubeFamily) {
      if (_isPlaying) {
        await _pausePlayback();
      } else {
        await _webViewController?.runJavaScript('slPlay();');
        if (mounted) setState(() => _isPlaying = true);
      }
    } else if (_videoController != null) {
      if (_videoController!.value.isPlaying) {
        await _videoController!.pause();
        _emitProgressSnapshot(force: true);
      } else {
        await _videoController!.play();
      }
    }
  }

  Future<void> _pausePlayback() async {
    if (_resolvedSource.isYouTubeFamily) {
      await _webViewController?.runJavaScript('slPause();');
      if (mounted) setState(() => _isPlaying = false);
    } else if (_videoController != null && _videoController!.value.isPlaying) {
      await _videoController!.pause();
    }
  }

  Future<void> _seekTo(Duration target) async {
    final clampedMs = target.inMilliseconds.clamp(
      0,
      _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 86400000,
    );
    final clamped = Duration(milliseconds: clampedMs);

    if (_resolvedSource.isYouTubeFamily) {
      await _webViewController?.runJavaScript('slSeekTo(${clamped.inMilliseconds / 1000.0});');
      if (mounted) setState(() => _position = clamped);
      _emitProgressSnapshot(force: true);
    } else if (_videoController != null) {
      await _videoController!.seekTo(clamped);
      _emitProgressSnapshot(force: true);
    }
  }

  Future<void> _setPlaybackSpeed(double rate) async {
    setState(() => _playbackSpeed = rate);
    if (_resolvedSource.isYouTubeFamily) {
      await _webViewController?.runJavaScript('slSetPlaybackRate($rate);');
    } else if (_videoController != null && _videoController!.value.isInitialized) {
      await _videoController!.setPlaybackSpeed(rate);
    }
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    if (_resolvedSource.isYouTubeFamily) {
      await _webViewController?.runJavaScript('slMute($nextMuted);');
    } else if (_videoController != null) {
      await _videoController!.setVolume(nextMuted ? 0.0 : 1.0);
    }
    if (mounted) setState(() => _isMuted = nextMuted);
  }

  Future<void> _toggleFullScreen() async {
    final nextFullScreen = !_isFullScreen;
    setState(() => _isFullScreen = nextFullScreen);
    try {
      if (nextFullScreen) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } catch (_) {}
  }

  Future<void> _openExternalUrl([String? overrideUrl]) async {
    final target = overrideUrl ??
        _resolvedSource.fallbackExternalUrl ??
        _resolvedSource.playbackUrl ??
        (widget.videoId != null ? YouTubeUtils.getWatchUrl(widget.videoId) : null);

    if (target == null || target.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('no_valid_video_link'))),
        );
      }
      return;
    }

    final uri = Uri.tryParse(target);
    if (uri == null) return;

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('could_not_open_external', {'target': target}))),
        );
      }
    }
  }

  Future<void> _copyVideoLink() async {
    final target = _resolvedSource.fallbackExternalUrl ?? _resolvedSource.playbackUrl ?? widget.url ?? '';
    if (target.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: target));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video link copied to clipboard.')),
      );
    }
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds;
    final hrs = totalSec ~/ 3600;
    final mins = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return hrs > 0 ? '$hrs:$mins:$secs' : '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final effectiveFullScreen = _isFullScreen || isLandscape;

    final playerSurface = KeyedSubtree(
      key: _playerSurfaceKey,
      child: _buildPlayerWithControls(effectiveFullScreen),
    );

    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullScreen) {
          _toggleFullScreen();
        }
      },
      child: widget.builder(context, playerSurface, effectiveFullScreen),
    );
  }

  Widget _buildDesktopFallbackOverlay(String externalButtonLabel) {
    final hasThumb = (widget.thumbnailUrl ?? '').isNotEmpty;
    return Container(
      key: const Key('adaptive_player_desktop_fallback'),
      color: const Color(0xFF070E24),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasThumb)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    widget.thumbnailUrl!,
                    height: 82,
                    width: 146,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.ondemand_video_rounded, color: Color(0xFF00E5FF), size: 42),
                  ),
                )
              else
                const Icon(Icons.desktop_windows_rounded, color: Color(0xFF00E5FF), size: 40),
              const SizedBox(height: 10),
              const Text(
                'Embedded YouTube WebView is unavailable on this desktop target',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              const SizedBox(height: 4),
              Text(
                'Launch the lesson directly in your browser or copy the link.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade300, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    key: const Key('desktop_open_externally_btn'),
                    onPressed: () => _openExternalUrl(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF3366),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(externalButtonLabel),
                  ),
                  OutlinedButton.icon(
                    onPressed: _copyVideoLink,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy Link'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerWithControls(bool effectiveFullScreen) {
    final fallbackLower = (_resolvedSource.fallbackExternalUrl ?? '').toLowerCase();
    final isYouTubeFallback = _resolvedSource.isYouTubeFamily ||
        fallbackLower.contains('youtube.com') ||
        fallbackLower.contains('youtu.be');
    final externalButtonLabel =
        isYouTubeFallback ? context.tr('open_in_youtube') : context.tr('open_externally');

    final viewport = AspectRatio(
      aspectRatio: effectiveFullScreen ? MediaQuery.of(context).size.aspectRatio : 16 / 9,
      child: Container(
        color: const Color(0xFF040814),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_errorMessage == null && _desktopWebViewUnavailable)
              _buildDesktopFallbackOverlay(externalButtonLabel)
            else if (_errorMessage == null) ...[
              if (_resolvedSource.isYouTubeFamily && _webViewController != null)
                KeyedSubtree(
                  key: _webViewKey,
                  child: WebViewWidget(
                    controller: _webViewController!,
                    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                      Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                    },
                  ),
                )
              else if (_resolvedSource.isDirectOrHosted &&
                  _videoController != null &&
                  _videoController!.value.isInitialized)
                Center(
                  child: AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio > 0
                        ? _videoController!.value.aspectRatio
                        : 16 / 9,
                    child: KeyedSubtree(
                      key: _directVideoKey,
                      child: VideoPlayer(_videoController!),
                    ),
                  ),
                ),
            ],

            if ((_isLoading || _isBuffering) && _errorMessage == null && !_desktopWebViewUnavailable)
              IgnorePointer(
                child: Container(
                  color: const Color(0xFF040814).withValues(alpha: _isLoading ? 0.78 : 0.45),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Color(0xFF00E5FF)),
                        const SizedBox(height: 10),
                        Text(
                          _isLoading ? context.tr('loading_video_lesson') : 'Buffering...',
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (_errorMessage != null)
              Container(
                color: const Color(0xFF070E24),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFFFB800),
                          size: 36,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr('unable_to_play_in_app'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade300,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _initializeSource,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF00E5FF),
                                side: const BorderSide(color: Color(0xFF00E5FF)),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(context.tr('retry')),
                            ),
                            if (_resolvedSource.fallbackExternalUrl != null ||
                                (_resolvedSource.isDirectOrHosted && _resolvedSource.playbackUrl != null))
                              ElevatedButton.icon(
                                onPressed: () => _openExternalUrl(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF3366),
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                label: Text(externalButtonLabel),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (effectiveFullScreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(child: viewport),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 28),
                      tooltip: context.tr('exit_fullscreen'),
                      onPressed: _toggleFullScreen,
                    ),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                        ),
                      ),
                    ),
                    if (_resolvedSource.fallbackExternalUrl != null)
                      IconButton(
                        icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                        tooltip: externalButtonLabel,
                        onPressed: () => _openExternalUrl(),
                      ),
                  ],
                ),
              ),
              if (_errorMessage == null && !_desktopWebViewUnavailable)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildControlBar(effectiveFullScreen: true),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        viewport,
        if (_errorMessage == null && !_desktopWebViewUnavailable && _resolvedSource.isPlayableInApp)
          _buildControlBar(effectiveFullScreen: false),
      ],
    );
  }

  Widget _buildControlBar({required bool effectiveFullScreen}) {
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Container(
      color: const Color(0xFF070E24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_duration > Duration.zero)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                activeTrackColor: const Color(0xFF00E5FF),
                inactiveTrackColor: Colors.white24,
                thumbColor: const Color(0xFF00E5FF),
              ),
              child: Slider(
                value: posMs,
                min: 0.0,
                max: maxMs,
                secondaryTrackValue: (_bufferedFraction * maxMs).clamp(0.0, maxMs),
                onChanged: (val) => _seekTo(Duration(milliseconds: val.round())),
              ),
            ),
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                  color: const Color(0xFF00E5FF),
                  size: 28,
                ),
                tooltip: _isPlaying ? context.tr('pause') : context.tr('play'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(34, 34),
                ),
                onPressed: _togglePlayPause,
              ),
              IconButton(
                icon: const Icon(Icons.replay_10_rounded, color: Colors.white70, size: 20),
                tooltip: context.tr('rewind_10s'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(30, 30),
                ),
                onPressed: () => _seekTo(_position - const Duration(seconds: 10)),
              ),
              IconButton(
                icon: const Icon(Icons.forward_10_rounded, color: Colors.white70, size: 20),
                tooltip: context.tr('forward_10s'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(30, 30),
                ),
                onPressed: () => _seekTo(_position + const Duration(seconds: 10)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _duration > Duration.zero
                      ? '${_formatDuration(_position)} / ${_formatDuration(_duration)}'
                      : (_resolvedSource.isYouTubeFamily
                          ? 'YouTube HD'
                          : context.tr('media_stream')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ),
              PopupMenuButton<double>(
                key: const Key('player_speed_btn'),
                tooltip: 'Playback Speed',
                initialValue: _playbackSpeed,
                onSelected: _setPlaybackSpeed,
                itemBuilder: (_) => _speedOptions
                    .map((s) => PopupMenuItem<double>(value: s, child: Text('${s}x')))
                    .toList(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    '${_playbackSpeed}x',
                    style: const TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: Colors.white70,
                  size: 20,
                ),
                tooltip: _isMuted ? context.tr('unmute') : context.tr('mute'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(30, 30),
                ),
                onPressed: _toggleMute,
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 19),
                tooltip: context.tr('reload_video'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(30, 30),
                ),
                onPressed: _initializeSource,
              ),
              IconButton(
                icon: Icon(
                  effectiveFullScreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                tooltip: effectiveFullScreen ? context.tr('exit_fullscreen') : context.tr('fullscreen'),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.all(4),
                  minimumSize: const Size(32, 32),
                ),
                onPressed: _toggleFullScreen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
