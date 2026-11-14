import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';

void main() {
  group('YouTubeUtils Tests', () {
    test('extractVideoId accurately handles various YouTube URL formats', () {
      const expectedId = 'dQw4w9WgXcQ';

      // Raw ID
      expect(YouTubeUtils.extractVideoId('dQw4w9WgXcQ'), equals(expectedId));

      // Standard watch URL
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), equals(expectedId));

      // With extra query parameters
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ&feature=share&t=42'), equals(expectedId));

      // Shortened youtu.be URL
      expect(YouTubeUtils.extractVideoId('https://youtu.be/dQw4w9WgXcQ'), equals(expectedId));

      // Embed URL
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/embed/dQw4w9WgXcQ'), equals(expectedId));

      // Shorts URL
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/shorts/dQw4w9WgXcQ'), equals(expectedId));

      // Mobile watch URL
      expect(YouTubeUtils.extractVideoId('https://m.youtube.com/watch?v=dQw4w9WgXcQ'), equals(expectedId));

      // Null, empty, and invalid inputs
      expect(YouTubeUtils.extractVideoId(null), isNull);
      expect(YouTubeUtils.extractVideoId(''), isNull);
      expect(YouTubeUtils.extractVideoId('    '), isNull);
      expect(YouTubeUtils.extractVideoId('https://google.com'), isNull);
      expect(YouTubeUtils.extractVideoId('invalid_id_format'), isNull);
    });

    test('getThumbnailUrl produces correct high quality and maxres URLs', () {
      const videoId = 'dQw4w9WgXcQ';
      expect(
        YouTubeUtils.getThumbnailUrl(videoId),
        equals('https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg'),
      );
      expect(
        YouTubeUtils.getThumbnailUrl(videoId, maxRes: true),
        equals('https://img.youtube.com/vi/dQw4w9WgXcQ/maxresdefault.jpg'),
      );
      // Fallback on invalid/empty
      expect(
        YouTubeUtils.getThumbnailUrl(''),
        equals('https://img.youtube.com/vi/aircAruvnKk/hqdefault.jpg'),
      );
    });

    test('getWatchUrl produces valid direct link', () {
      const videoId = 'dQw4w9WgXcQ';
      expect(
        YouTubeUtils.getWatchUrl(videoId),
        equals('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      );
    });

    test('isValidYouTube validates correctly', () {
      expect(YouTubeUtils.isValidYouTube('https://youtu.be/dQw4w9WgXcQ'), isTrue);
      expect(YouTubeUtils.isValidYouTube('dQw4w9WgXcQ'), isTrue);
      expect(YouTubeUtils.isValidYouTube('not_valid_youtube_url'), isFalse);
      expect(YouTubeUtils.isValidYouTube(null), isFalse);
    });
  });
}
