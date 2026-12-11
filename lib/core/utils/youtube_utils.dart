import 'package:smartlearn_ai/core/network/api_client.dart';

enum VideoSourceType {
  youtube,
  youtubePlaylist,
  directMedia,
  backendHosted,
  externalWebpage,
  invalid,
}

class ResolvedVideoSource {
  final VideoSourceType type;
  final String? youtubeVideoId;
  final String? playlistId;
  final String? playbackUrl;
  final String? fallbackExternalUrl;
  final String? errorReason;
  final Map<String, String>? httpHeaders;

  const ResolvedVideoSource({
    required this.type,
    this.youtubeVideoId,
    this.playlistId,
    this.playbackUrl,
    this.fallbackExternalUrl,
    this.errorReason,
    this.httpHeaders,
  });

  bool get isPlayableInApp =>
      type == VideoSourceType.youtube ||
      type == VideoSourceType.youtubePlaylist ||
      type == VideoSourceType.directMedia ||
      type == VideoSourceType.backendHosted;

  bool get isYouTubeFamily =>
      type == VideoSourceType.youtube || type == VideoSourceType.youtubePlaylist;

  bool get isDirectOrHosted =>
      type == VideoSourceType.directMedia || type == VideoSourceType.backendHosted;
}

class YouTubeUtils {
  static final RegExp _rawIdRegex = RegExp(r'^[a-zA-Z0-9_-]{11}$');
  static final RegExp _playlistIdRegex = RegExp(r'^[a-zA-Z0-9_-]{10,120}$');

  static final List<RegExp> _urlPatterns = [
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.|music\.)?youtube(?:-nocookie)?\.com\/watch\?(?:.*&)?v=([a-zA-Z0-9_-]{11})(?:[^a-zA-Z0-9_-]|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.)?youtu\.be\/([a-zA-Z0-9_-]{11})(?:[?#\/]|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.)?youtube(?:-nocookie)?\.com\/embed\/([a-zA-Z0-9_-]{11})(?:[?#\/]|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.)?youtube(?:-nocookie)?\.com\/v\/([a-zA-Z0-9_-]{11})(?:[?#\/]|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.)?youtube(?:-nocookie)?\.com\/shorts\/([a-zA-Z0-9_-]{11})(?:[?#\/]|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.)?youtube(?:-nocookie)?\.com\/live\/([a-zA-Z0-9_-]{11})(?:[?#\/]|$)',
      caseSensitive: false,
    ),
  ];

  /// Extracts the exact 11-character YouTube video ID from watch, youtu.be,
  /// shorts, live, embed, v, or raw ID inputs.
  /// Rejects malformed IDs (like 12-character placeholders) instead of truncating them.
  static String? extractVideoId(String? urlOrId) {
    if (urlOrId == null || urlOrId.trim().isEmpty) return null;
    final trimmed = urlOrId.trim();

    if (_rawIdRegex.hasMatch(trimmed)) {
      return trimmed;
    }

    for (final pattern in _urlPatterns) {
      final match = pattern.firstMatch(trimmed);
      if (match != null && match.groupCount >= 1) {
        final id = match.group(1);
        if (id != null && _rawIdRegex.hasMatch(id)) {
          return id;
        }
      }
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.host.contains('youtube.com') || uri.host.contains('youtube-nocookie.com'))) {
      final vParam = uri.queryParameters['v'];
      if (vParam != null && _rawIdRegex.hasMatch(vParam)) {
        return vParam;
      }
    }

    return null;
  }

  /// Extracts a YouTube playlist ID (`list=...`) from watch or playlist URLs.
  static String? extractPlaylistId(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (!host.contains('youtube.com') &&
        !host.contains('youtube-nocookie.com') &&
        !host.contains('youtu.be')) {
      return null;
    }
    final listParam = uri.queryParameters['list']?.trim();
    if (listParam != null && _playlistIdRegex.hasMatch(listParam)) {
      return listParam;
    }
    return null;
  }

  static bool isLocalFilePath(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final t = url.trim();
    return t.startsWith('file://') ||
        t.startsWith('/data/') ||
        t.startsWith('/storage/') ||
        t.startsWith('/var/') ||
        RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(t);
  }

  /// Checks if [url] directly points to a playable video stream or local file (MP4, M3U8/HLS, WebM, MOV, MKV, M4V).
  static bool isDirectMediaUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final trimmed = url.trim();
    if (isLocalFilePath(trimmed)) {
      final lower = trimmed.toLowerCase();
      return lower.endsWith('.mp4') ||
          lower.endsWith('.m4v') ||
          lower.endsWith('.webm') ||
          lower.endsWith('.mov') ||
          lower.endsWith('.mkv');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return false;
    }
    final path = uri.path.toLowerCase();
    return path.endsWith('.mp4') ||
        path.endsWith('.m4v') ||
        path.endsWith('.m3u8') ||
        path.endsWith('.webm') ||
        path.endsWith('.mkv') ||
        path.endsWith('.mov');
  }

  /// Resolves a lesson/video record into a concrete playable source type without
  /// silently substituting a mock/unrelated video ID.
  static ResolvedVideoSource resolveSource({
    String? url,
    String? videoId,
    String? playlistId,
    String? explicitSourceType,
    Map<String, String>? httpHeaders,
  }) {
    final trimmedUrl = url?.trim() ?? '';
    final trimmedId = videoId?.trim() ?? '';
    final trimmedPlaylist = (playlistId?.trim().isNotEmpty == true)
        ? playlistId!.trim()
        : extractPlaylistId(trimmedUrl);
    final explicitLower = (explicitSourceType ?? '').trim().toLowerCase();

    if (isLocalFilePath(trimmedUrl)) {
      return ResolvedVideoSource(
        type: VideoSourceType.directMedia,
        playbackUrl: trimmedUrl,
        fallbackExternalUrl: trimmedUrl,
        httpHeaders: httpHeaders,
      );
    }

    if (explicitLower == 'backend_hosted' ||
        trimmedUrl.contains('/videos/') && trimmedUrl.contains('/stream')) {
      final resolved = ApiClient.resolveMediaUrl(trimmedUrl) ?? trimmedUrl;
      if (resolved.isNotEmpty) {
        return ResolvedVideoSource(
          type: VideoSourceType.backendHosted,
          playbackUrl: resolved,
          fallbackExternalUrl: null,
          httpHeaders: httpHeaders,
        );
      }
      return const ResolvedVideoSource(
        type: VideoSourceType.invalid,
        errorReason: 'Hosted video stream URL is not configured.',
      );
    }

    final parsedFromId = extractVideoId(trimmedId);
    final parsedFromUrl = extractVideoId(trimmedUrl);

    final isExplicitYouTubeUrl =
        trimmedUrl.toLowerCase().contains('youtube.com') ||
        trimmedUrl.toLowerCase().contains('youtube-nocookie.com') ||
        trimmedUrl.toLowerCase().contains('youtu.be');

    if (isExplicitYouTubeUrl) {
      if (parsedFromUrl != null) {
        return ResolvedVideoSource(
          type: VideoSourceType.youtube,
          youtubeVideoId: parsedFromUrl,
          playlistId: trimmedPlaylist,
          playbackUrl: getWatchUrl(parsedFromUrl),
          fallbackExternalUrl: trimmedUrl,
        );
      }
      if (trimmedPlaylist != null) {
        return ResolvedVideoSource(
          type: VideoSourceType.youtubePlaylist,
          playlistId: trimmedPlaylist,
          playbackUrl: 'https://www.youtube.com/playlist?list=$trimmedPlaylist',
          fallbackExternalUrl: trimmedUrl,
        );
      }
      return ResolvedVideoSource(
        type: VideoSourceType.invalid,
        fallbackExternalUrl: Uri.tryParse(trimmedUrl)?.hasScheme == true ? trimmedUrl : null,
        errorReason: 'This lesson contains an invalid or incomplete YouTube video link.',
      );
    }

    if (parsedFromId != null) {
      return ResolvedVideoSource(
        type: VideoSourceType.youtube,
        youtubeVideoId: parsedFromId,
        playlistId: trimmedPlaylist,
        playbackUrl: getWatchUrl(parsedFromId),
        fallbackExternalUrl: getWatchUrl(parsedFromId),
      );
    }

    if (explicitLower == 'youtube_playlist' && trimmedPlaylist != null) {
      return ResolvedVideoSource(
        type: VideoSourceType.youtubePlaylist,
        playlistId: trimmedPlaylist,
        playbackUrl: 'https://www.youtube.com/playlist?list=$trimmedPlaylist',
        fallbackExternalUrl: trimmedUrl.isNotEmpty
            ? trimmedUrl
            : 'https://www.youtube.com/playlist?list=$trimmedPlaylist',
      );
    }

    if (explicitLower == 'direct_media' || isDirectMediaUrl(trimmedUrl)) {
      final resolved = ApiClient.resolveMediaUrl(trimmedUrl) ?? trimmedUrl;
      return ResolvedVideoSource(
        type: VideoSourceType.directMedia,
        playbackUrl: resolved,
        fallbackExternalUrl: resolved,
        httpHeaders: httpHeaders,
      );
    }

    final uri = Uri.tryParse(trimmedUrl);
    if (uri != null && (uri.isScheme('http') || uri.isScheme('https')) && uri.host.isNotEmpty) {
      return ResolvedVideoSource(
        type: VideoSourceType.externalWebpage,
        playbackUrl: trimmedUrl,
        fallbackExternalUrl: trimmedUrl,
        errorReason: 'This resource opens an external web page rather than an embedded video stream.',
      );
    }

    return const ResolvedVideoSource(
      type: VideoSourceType.invalid,
      errorReason: 'No valid video stream or YouTube URL is attached to this lesson.',
    );
  }

  /// Returns the High-Quality thumbnail URL for a YouTube video.
  static String getThumbnailUrl(String? videoId, {bool maxRes = false}) {
    final cleanId = extractVideoId(videoId) ?? 'aircAruvnKk';
    if (maxRes) {
      return 'https://img.youtube.com/vi/$cleanId/maxresdefault.jpg';
    }
    return 'https://img.youtube.com/vi/$cleanId/hqdefault.jpg';
  }

  /// Builds a direct YouTube watch URL.
  static String getWatchUrl(String? videoId) {
    final cleanId = extractVideoId(videoId) ?? 'aircAruvnKk';
    return 'https://www.youtube.com/watch?v=$cleanId';
  }

  /// Checks if a string can be resolved to a valid YouTube video ID.
  static bool isValidYouTube(String? urlOrId) {
    return extractVideoId(urlOrId) != null;
  }
}
