import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';

final videoDownloadServiceProvider = Provider<VideoDownloadService>((ref) {
  return VideoDownloadService();
});

class OfflineDownloadedVideo {
  final int studentId;
  final int videoId;
  final String title;
  final String subject;
  final String gradeLevel;
  final String filePath;
  final String mimeType;
  final int fileSizeBytes;
  final int? durationSeconds;
  final DateTime downloadedAt;

  const OfflineDownloadedVideo({
    required this.studentId,
    required this.videoId,
    required this.title,
    required this.subject,
    required this.gradeLevel,
    required this.filePath,
    required this.mimeType,
    required this.fileSizeBytes,
    this.durationSeconds,
    required this.downloadedAt,
  });

  factory OfflineDownloadedVideo.fromJson(Map<String, dynamic> json) {
    return OfflineDownloadedVideo(
      studentId: json['student_id'] as int? ?? 0,
      videoId: json['video_id'] as int? ?? 0,
      title: json['title']?.toString() ?? 'Downloaded Lesson',
      subject: json['subject']?.toString() ?? 'General',
      gradeLevel: json['grade_level']?.toString() ?? '',
      filePath: json['file_path']?.toString() ?? '',
      mimeType: json['mime_type']?.toString() ?? 'video/mp4',
      fileSizeBytes: json['file_size_bytes'] as int? ?? 0,
      durationSeconds: json['duration_seconds'] as int?,
      downloadedAt: DateTime.tryParse(json['downloaded_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'student_id': studentId,
        'video_id': videoId,
        'title': title,
        'subject': subject,
        'grade_level': gradeLevel,
        'file_path': filePath,
        'mime_type': mimeType,
        'file_size_bytes': fileSizeBytes,
        if (durationSeconds != null) 'duration_seconds': durationSeconds,
        'downloaded_at': downloadedAt.toIso8601String(),
      };
}

class VideoDownloadService {
  final Future<Directory> Function()? _baseDirProvider;
  final Dio? _dioOverride;

  static const String _rootFolder = 'smartlearn_offline_videos';

  VideoDownloadService({
    Future<Directory> Function()? baseDirectoryProvider,
    Dio? dio,
  })  : _baseDirProvider = baseDirectoryProvider,
        _dioOverride = dio;

  Future<Directory> _studentDir(int studentId) async {
    final base = _baseDirProvider != null
        ? await _baseDirProvider!()
        : await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}$_rootFolder${Platform.pathSeparator}user_$studentId',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static bool isYouTubeRestricted(VideoModel video, {VideoPlaybackModel? playback}) {
    final effectiveType = (playback?.sourceType ?? video.sourceType ?? '').trim().toLowerCase();
    if (effectiveType == 'youtube' || effectiveType == 'youtube_playlist') {
      return true;
    }
    final resolved = YouTubeUtils.resolveSource(
      url: playback?.playbackUrl ?? video.sourceUrl,
      videoId: playback?.youtubeVideoId ?? video.youtubeVideoId,
      playlistId: playback?.playlistId ?? video.playlistId,
      explicitSourceType: playback?.sourceType ?? video.sourceType,
    );
    return resolved.isYouTubeFamily;
  }

  static bool canDownloadVideo(VideoModel video, {VideoPlaybackModel? playback}) {
    if (kIsWeb) return false;
    if (isYouTubeRestricted(video, playback: playback)) {
      return false;
    }
    if (playback != null) {
      return playback.downloadAllowed &&
          playback.downloadPermission != 'none' &&
          (playback.downloadUrl?.trim().isNotEmpty ?? false);
    }
    return video.downloadAllowed && video.downloadPermission != 'none';
  }

  static String formatStorageSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = bytes.toDouble();
    var idx = 0;
    while (size >= 1024 && idx < units.length - 1) {
      size /= 1024;
      idx++;
    }
    return idx == 0 ? '$bytes B' : '${size.toStringAsFixed(1)} ${units[idx]}';
  }

  String _pickExtension(String url, String? mimeType) {
    final m = (mimeType ?? '').toLowerCase();
    if (m.contains('webm')) return '.webm';
    if (m.contains('quicktime')) return '.mov';
    if (m.contains('x-m4v')) return '.m4v';
    final uri = Uri.tryParse(url);
    final path = (uri?.path ?? url).toLowerCase();
    for (final ext in const ['.mp4', '.webm', '.mov', '.m4v']) {
      if (path.endsWith(ext)) return ext;
    }
    return '.mp4';
  }

  Future<OfflineDownloadedVideo> downloadVideo({
    required int studentId,
    required VideoModel video,
    required VideoPlaybackModel playback,
    String? authToken,
    Dio? httpClient,
    CancelToken? cancelToken,
    void Function(int received, int total, double progress)? onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Offline downloads are available on the mobile and desktop apps.');
    }
    if (studentId <= 0) {
      throw ArgumentError('Valid student authentication is required for offline downloads.');
    }
    if (isYouTubeRestricted(video, playback: playback)) {
      throw StateError(
        'YouTube videos cannot be downloaded offline. Use "Watch on YouTube" to open on YouTube.',
      );
    }
    final rawDownloadUrl = (playback.downloadUrl ?? '').trim();
    if (!playback.downloadAllowed || playback.downloadPermission == 'none' || rawDownloadUrl.isEmpty) {
      throw StateError('Offline download is not permitted for this video.');
    }

    final resolvedUrl = ApiClient.resolveMediaUrl(rawDownloadUrl) ?? rawDownloadUrl;
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      throw StateError('Invalid downloadable media URL.');
    }

    final dir = await _studentDir(studentId);
    final ext = _pickExtension(resolvedUrl, playback.mimeType ?? video.mediaMimeType);
    final finalPath = '${dir.path}${Platform.pathSeparator}video_${video.id}$ext';
    final partPath = '$finalPath.part';
    final metaPath = '${dir.path}${Platform.pathSeparator}video_${video.id}.meta.json';

    final partFile = File(partPath);
    if (await partFile.exists()) {
      await partFile.delete();
    }

    final client = httpClient ??
        _dioOverride ??
        Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(minutes: 10),
        ));

    try {
      await client.download(
        resolvedUrl,
        partPath,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            if (authToken != null && authToken.trim().isNotEmpty)
              'Authorization': 'Bearer ${authToken.trim()}',
          },
          responseType: ResponseType.bytes,
        ),
        onReceiveProgress: (received, total) {
          final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          onProgress?.call(received, total, progress);
        },
      );

      final finalFile = File(finalPath);
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalPath);

      final size = await finalFile.length();
      if (size <= 0) {
        await finalFile.delete();
        throw StateError('Downloaded file was empty.');
      }

      final record = OfflineDownloadedVideo(
        studentId: studentId,
        videoId: video.id,
        title: video.title,
        subject: video.subject,
        gradeLevel: video.gradeLevel,
        filePath: finalPath,
        mimeType: playback.mimeType ?? video.mediaMimeType ?? 'video/mp4',
        fileSizeBytes: size,
        durationSeconds: playback.durationSeconds ?? video.durationSeconds,
        downloadedAt: DateTime.now().toUtc(),
      );
      await File(metaPath).writeAsString(jsonEncode(record.toJson()));
      return record;
    } catch (e) {
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<OfflineDownloadedVideo?> getDownloadedVideo(int studentId, int videoId) async {
    if (kIsWeb || studentId <= 0 || videoId <= 0) return null;
    try {
      final dir = await _studentDir(studentId);
      final metaFile = File('${dir.path}${Platform.pathSeparator}video_$videoId.meta.json');
      if (!await metaFile.exists()) return null;

      final map = Map<String, dynamic>.from(jsonDecode(await metaFile.readAsString()) as Map);
      final item = OfflineDownloadedVideo.fromJson(map);
      if (item.studentId != studentId || item.videoId != videoId) {
        return null;
      }

      // Enforce per-student private directory containment
      final normalizedDir = dir.absolute.path;
      final mediaFile = File(item.filePath);
      if (!mediaFile.absolute.path.startsWith(normalizedDir) || !await mediaFile.exists()) {
        return null;
      }
      final actualLen = await mediaFile.length();
      if (actualLen <= 0) return null;
      return OfflineDownloadedVideo(
        studentId: item.studentId,
        videoId: item.videoId,
        title: item.title,
        subject: item.subject,
        gradeLevel: item.gradeLevel,
        filePath: mediaFile.path,
        mimeType: item.mimeType,
        fileSizeBytes: actualLen,
        durationSeconds: item.durationSeconds,
        downloadedAt: item.downloadedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<OfflineDownloadedVideo>> listDownloadsForStudent(int studentId) async {
    if (kIsWeb || studentId <= 0) return const [];
    try {
      final dir = await _studentDir(studentId);
      final normalizedDir = dir.absolute.path;
      final items = <OfflineDownloadedVideo>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.endsWith('.meta.json')) {
          try {
            final map = Map<String, dynamic>.from(jsonDecode(await entity.readAsString()) as Map);
            final item = OfflineDownloadedVideo.fromJson(map);
            if (item.studentId != studentId) continue;
            final mediaFile = File(item.filePath);
            if (!mediaFile.absolute.path.startsWith(normalizedDir) || !await mediaFile.exists()) {
              continue;
            }
            final actualSize = await mediaFile.length();
            if (actualSize <= 0) continue;
            items.add(
              OfflineDownloadedVideo(
                studentId: item.studentId,
                videoId: item.videoId,
                title: item.title,
                subject: item.subject,
                gradeLevel: item.gradeLevel,
                filePath: mediaFile.path,
                mimeType: item.mimeType,
                fileSizeBytes: actualSize,
                durationSeconds: item.durationSeconds,
                downloadedAt: item.downloadedAt,
              ),
            );
          } catch (_) {}
        }
      }
      items.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<int> getStorageUsageBytes(int studentId) async {
    final items = await listDownloadsForStudent(studentId);
    var total = 0;
    for (final item in items) {
      total += item.fileSizeBytes;
    }
    return total;
  }

  Future<bool> deleteDownloadedVideo(int studentId, int videoId) async {
    if (kIsWeb || studentId <= 0 || videoId <= 0) return false;
    try {
      final dir = await _studentDir(studentId);
      final metaFile = File('${dir.path}${Platform.pathSeparator}video_$videoId.meta.json');
      var deletedAny = false;
      if (await metaFile.exists()) {
        try {
          final map = Map<String, dynamic>.from(jsonDecode(await metaFile.readAsString()) as Map);
          final filePath = map['file_path']?.toString() ?? '';
          if (filePath.isNotEmpty) {
            final mediaFile = File(filePath);
            if (mediaFile.absolute.path.startsWith(dir.absolute.path) &&
                await mediaFile.exists()) {
              await mediaFile.delete();
              deletedAny = true;
            }
          }
        } catch (_) {}
        await metaFile.delete();
        deletedAny = true;
      }
      // Also clean up any stray video_<id>.* files inside student dir
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          final name = entity.uri.pathSegments.isNotEmpty ? entity.uri.pathSegments.last : '';
          if (name.startsWith('video_$videoId.')) {
            await entity.delete();
            deletedAny = true;
          }
        }
      }
      return deletedAny;
    } catch (_) {
      return false;
    }
  }
}
