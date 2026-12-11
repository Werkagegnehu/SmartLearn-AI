import 'package:flutter_test/flutter_test.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';

void main() {
  group('YouTubeUtils Tests', () {
    test('extractVideoId accurately handles various YouTube URL formats', () {
      const expectedId = 'dQw4w9WgXcQ';

      // Raw ID & hyphenated Ethiopian curriculum IDs
      expect(YouTubeUtils.extractVideoId('dQw4w9WgXcQ'), equals(expectedId));
      expect(YouTubeUtils.extractVideoId('T7-IqZFPQk4'), equals('T7-IqZFPQk4'));
      expect(YouTubeUtils.extractVideoId('-agLHK4lylU'), equals('-agLHK4lylU'));

      // Standard watch URL
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), equals(expectedId));

      // With extra query parameters
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ&feature=share&t=42'), equals(expectedId));

      // Query param before v=
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?list=PL123&v=T7-IqZFPQk4'), equals('T7-IqZFPQk4'));

      // Shortened youtu.be URL
      expect(YouTubeUtils.extractVideoId('https://youtu.be/dQw4w9WgXcQ'), equals(expectedId));

      // Embed URL
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/embed/dQw4w9WgXcQ'), equals(expectedId));

      // Shorts & Live URLs
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/shorts/dQw4w9WgXcQ'), equals(expectedId));
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/live/dQw4w9WgXcQ'), equals(expectedId));

      // Mobile watch URL
      expect(YouTubeUtils.extractVideoId('https://m.youtube.com/watch?v=dQw4w9WgXcQ'), equals(expectedId));

      // Rejects null, empty, non-YouTube URLs, and 12+ character malformed IDs like trig_grade11
      expect(YouTubeUtils.extractVideoId(null), isNull);
      expect(YouTubeUtils.extractVideoId(''), isNull);
      expect(YouTubeUtils.extractVideoId('    '), isNull);
      expect(YouTubeUtils.extractVideoId('https://google.com'), isNull);
      expect(YouTubeUtils.extractVideoId('invalid_id_format'), isNull);
      expect(YouTubeUtils.extractVideoId('https://www.youtube.com/watch?v=trig_grade11'), isNull);
    });

    test('resolveSource classifies YouTube, direct MP4/HLS, external webpage and invalid URLs', () {
      final yt = YouTubeUtils.resolveSource(
        url: 'https://www.youtube.com/watch?v=T7-IqZFPQk4',
        videoId: 'T7-IqZFPQk4',
      );
      expect(yt.type, VideoSourceType.youtube);
      expect(yt.youtubeVideoId, 'T7-IqZFPQk4');
      expect(yt.isPlayableInApp, isTrue);

      final shorts = YouTubeUtils.resolveSource(
        url: 'https://www.youtube.com/shorts/EGfzBWLxct0',
      );
      expect(shorts.type, VideoSourceType.youtube);
      expect(shorts.youtubeVideoId, 'EGfzBWLxct0');

      final mp4 = YouTubeUtils.resolveSource(
        url: 'https://cdn.smartlearn.et/lectures/math_unit1.mp4',
      );
      expect(mp4.type, VideoSourceType.directMedia);
      expect(mp4.playbackUrl, 'https://cdn.smartlearn.et/lectures/math_unit1.mp4');
      expect(mp4.isPlayableInApp, isTrue);

      final hls = YouTubeUtils.resolveSource(
        url: 'https://stream.smartlearn.et/live/lesson.m3u8?token=abc',
      );
      expect(hls.type, VideoSourceType.directMedia);
      expect(hls.isPlayableInApp, isTrue);

      final webpage = YouTubeUtils.resolveSource(
        url: 'https://moe.gov.et/curriculum/grade9/math',
      );
      expect(webpage.type, VideoSourceType.externalWebpage);
      expect(webpage.isPlayableInApp, isFalse);

      final badYt = YouTubeUtils.resolveSource(
        url: 'https://www.youtube.com/watch?v=trig_grade11',
      );
      expect(badYt.type, VideoSourceType.invalid);
      expect(badYt.youtubeVideoId, isNull);
      expect(badYt.isPlayableInApp, isFalse);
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
