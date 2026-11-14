class YouTubeUtils {
  /// Extracts the 11-character YouTube video ID from any valid YouTube URL or raw ID.
  /// Supports:
  /// - https://www.youtube.com/watch?v=dQw4w9WgXcQ
  /// - https://youtu.be/dQw4w9WgXcQ
  /// - https://www.youtube.com/embed/dQw4w9WgXcQ
  /// - https://www.youtube.com/v/dQw4w9WgXcQ
  /// - https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=120
  /// - Raw 11-character ID: dQw4w9WgXcQ
  static String? extractVideoId(String? urlOrId) {
    if (urlOrId == null || urlOrId.trim().isEmpty) return null;
    final trimmed = urlOrId.trim();

    // If it's already a clean 11-character YouTube ID (contains only [a-zA-Z0-9_-])
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trimmed)) {
      return trimmed;
    }

    // Regular expressions matching various YouTube URL patterns
    final patterns = [
      RegExp(r'(?:https?:\/\/)?(?:www\.|m\.)?youtube\.com\/watch\?(?:.*&)?v=([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'(?:https?:\/\/)?(?:www\.)?youtu\.be\/([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'(?:https?:\/\/)?(?:www\.)?youtube\.com\/embed\/([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'(?:https?:\/\/)?(?:www\.)?youtube\.com\/v\/([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'(?:https?:\/\/)?(?:www\.)?youtube\.com\/shorts\/([a-zA-Z0-9_-]{11})', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(trimmed);
      if (match != null && match.groupCount >= 1) {
        final id = match.group(1);
        if (id != null && id.length == 11) {
          return id;
        }
      }
    }

    // Fallback: search anywhere for a valid 11-character sequence after v= or /
    final queryMatch = RegExp(r'[?&]v=([a-zA-Z0-9_-]{11})').firstMatch(trimmed);
    if (queryMatch != null && queryMatch.groupCount >= 1) {
      return queryMatch.group(1);
    }

    return null;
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
