import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';

final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return VideoRepository(client.dio);
});

class VideoBookmarkModel {
  final int id;
  final int timestampSeconds;
  final String title;
  final String? note;
  final bool isFavorite;

  const VideoBookmarkModel({
    required this.id,
    required this.timestampSeconds,
    required this.title,
    this.note,
    this.isFavorite = false,
  });

  factory VideoBookmarkModel.fromJson(Map<String, dynamic> json) {
    return VideoBookmarkModel(
      id: json['id'] as int? ?? 0,
      timestampSeconds: json['timestamp_seconds'] as int? ?? 0,
      title: json['title']?.toString() ?? 'Bookmark',
      note: json['note']?.toString(),
      isFavorite: json['is_favorite'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp_seconds': timestampSeconds,
        'title': title,
        'note': note,
        'is_favorite': isFavorite,
      };
}

class VideoModel {
  final int id;
  final String title;
  final String description;
  final String youtubeUrl;
  final String sourceUrl;
  final String provider;
  final String youtubeVideoId;
  final String? playlistId;
  final String? sourceType;
  final String thumbnailUrl;
  final int? durationSeconds; // Nullable — never fabricate fake duration
  final String channelTitle;
  final String category;
  final String gradeLevel;
  final String subject;
  final String unitTitle;
  final String? departmentName;
  final String language;

  final int? sourceId;
  final String? sourceName;
  final int? gradeId;
  final String? gradeName;
  final int? streamId;
  final String? streamName;
  final int? subjectId;
  final int? institutionId;
  final String? institutionName;
  final int? facultyId;
  final String? facultyName;
  final int? departmentId;
  final int? academicYearId;
  final String? academicYearName;
  final int? semesterId;
  final String? semesterName;
  final int? libraryCourseId;
  final String? courseCode;
  final String? courseTitle;
  final int? courseId;

  final bool isVerified;
  final bool published;
  final bool isEmbeddable;
  final bool isAvailable;
  final bool isInternationalReference;
  final bool hasTranscript;
  final String downloadPermission;
  final bool downloadAllowed;
  final String? mediaMimeType;
  final int? mediaFileSize;
  final String embedCheckStatus;
  final int? embedCheckHttpStatus;
  final int viewCount;

  final int currentPositionSeconds;
  final double progressPercentage;
  final bool isCompleted;
  final bool isFavorite;
  final List<VideoBookmarkModel> bookmarks;

  VideoModel({
    required this.id,
    required this.title,
    required this.description,
    required this.youtubeUrl,
    String? sourceUrl,
    this.provider = 'youtube',
    required this.youtubeVideoId,
    this.playlistId,
    this.sourceType,
    required this.thumbnailUrl,
    this.durationSeconds,
    required this.channelTitle,
    required this.category,
    this.gradeLevel = 'Grade 9',
    this.subject = 'General',
    this.unitTitle = '',
    this.departmentName,
    this.language = 'English',
    this.sourceId,
    this.sourceName,
    this.gradeId,
    this.gradeName,
    this.streamId,
    this.streamName,
    this.subjectId,
    this.institutionId,
    this.institutionName,
    this.facultyId,
    this.facultyName,
    this.departmentId,
    this.academicYearId,
    this.academicYearName,
    this.semesterId,
    this.semesterName,
    this.libraryCourseId,
    this.courseCode,
    this.courseTitle,
    this.courseId,
    this.isVerified = true,
    this.published = true,
    this.isEmbeddable = true,
    this.isAvailable = true,
    this.isInternationalReference = false,
    this.hasTranscript = false,
    this.downloadPermission = 'none',
    this.downloadAllowed = false,
    this.mediaMimeType,
    this.mediaFileSize,
    this.embedCheckStatus = 'url_format_only',
    this.embedCheckHttpStatus,
    this.viewCount = 0,
    this.currentPositionSeconds = 0,
    this.progressPercentage = 0.0,
    this.isCompleted = false,
    this.isFavorite = false,
    this.bookmarks = const [],
  }) : sourceUrl = sourceUrl ?? youtubeUrl;

  String? get formattedDuration {
    final sec = durationSeconds;
    if (sec == null || sec <= 0) return null;
    final mins = sec ~/ 60;
    final rem = sec % 60;
    if (mins >= 60) {
      final hrs = mins ~/ 60;
      final m = mins % 60;
      return '${hrs}h ${m}m';
    }
    if (mins > 0) return '${mins}m ${rem > 0 ? '${rem}s' : ''}'.trim();
    return '${sec}s';
  }

  VideoModel copyWith({
    int? currentPositionSeconds,
    double? progressPercentage,
    bool? isCompleted,
    bool? isFavorite,
    bool? published,
    bool? isAvailable,
    bool? isEmbeddable,
    String? downloadPermission,
    bool? downloadAllowed,
    String? embedCheckStatus,
    List<VideoBookmarkModel>? bookmarks,
  }) {
    return VideoModel(
      id: id,
      title: title,
      description: description,
      youtubeUrl: youtubeUrl,
      sourceUrl: sourceUrl,
      provider: provider,
      youtubeVideoId: youtubeVideoId,
      playlistId: playlistId,
      sourceType: sourceType,
      thumbnailUrl: thumbnailUrl,
      durationSeconds: durationSeconds,
      channelTitle: channelTitle,
      category: category,
      gradeLevel: gradeLevel,
      subject: subject,
      unitTitle: unitTitle,
      departmentName: departmentName,
      language: language,
      sourceId: sourceId,
      sourceName: sourceName,
      gradeId: gradeId,
      gradeName: gradeName,
      streamId: streamId,
      streamName: streamName,
      subjectId: subjectId,
      institutionId: institutionId,
      institutionName: institutionName,
      facultyId: facultyId,
      facultyName: facultyName,
      departmentId: departmentId,
      academicYearId: academicYearId,
      academicYearName: academicYearName,
      semesterId: semesterId,
      semesterName: semesterName,
      libraryCourseId: libraryCourseId,
      courseCode: courseCode,
      courseTitle: courseTitle,
      courseId: courseId,
      isVerified: isVerified,
      published: published ?? this.published,
      isEmbeddable: isEmbeddable ?? this.isEmbeddable,
      isAvailable: isAvailable ?? this.isAvailable,
      isInternationalReference: isInternationalReference,
      hasTranscript: hasTranscript,
      downloadPermission: downloadPermission ?? this.downloadPermission,
      downloadAllowed: downloadAllowed ?? this.downloadAllowed,
      mediaMimeType: mediaMimeType,
      mediaFileSize: mediaFileSize,
      embedCheckStatus: embedCheckStatus ?? this.embedCheckStatus,
      embedCheckHttpStatus: embedCheckHttpStatus,
      viewCount: viewCount,
      currentPositionSeconds: currentPositionSeconds ?? this.currentPositionSeconds,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      isCompleted: isCompleted ?? this.isCompleted,
      isFavorite: isFavorite ?? this.isFavorite,
      bookmarks: bookmarks ?? this.bookmarks,
    );
  }

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    final rawUrl = (json['source_url'] as String?)?.trim() ??
        (json['youtube_url'] as String?)?.trim() ??
        '';
    final rawId = (json['external_video_id'] as String?)?.trim() ??
        (json['youtube_video_id'] as String?)?.trim() ??
        '';
    final extractedId =
        YouTubeUtils.extractVideoId(rawId) ?? YouTubeUtils.extractVideoId(rawUrl) ?? '';
    final resolvedUrl = rawUrl.isNotEmpty
        ? rawUrl
        : (extractedId.isNotEmpty ? YouTubeUtils.getWatchUrl(extractedId) : '');
    final rawPlaylist = (json['playlist_id'] as String?)?.trim();
    final extractedPlaylist = (rawPlaylist != null && rawPlaylist.isNotEmpty)
        ? rawPlaylist
        : YouTubeUtils.extractPlaylistId(resolvedUrl);
    final thumb = (json['thumbnail_url'] as String?)?.trim();
    final rawDur = json['duration_seconds'] as int?;
    final rawBookmarks = json['bookmarks'] as List<dynamic>? ?? const [];

    return VideoModel(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Educational Video',
      description: json['description'] as String? ?? '',
      youtubeUrl: resolvedUrl,
      sourceUrl: resolvedUrl,
      provider: json['provider'] as String? ??
          (extractedId.isNotEmpty || extractedPlaylist != null ? 'youtube' : 'external'),
      youtubeVideoId: extractedId,
      playlistId: extractedPlaylist,
      sourceType: json['source_type'] as String?,
      thumbnailUrl: thumb != null && thumb.isNotEmpty
          ? (ApiClient.resolveMediaUrl(thumb) ?? thumb)
          : (extractedId.isNotEmpty ? 'https://img.youtube.com/vi/$extractedId/hqdefault.jpg' : ''),
      durationSeconds: (rawDur != null && rawDur > 0) ? rawDur : null,
      channelTitle: json['channel_title'] as String? ?? 'SmartLearn Verified Source',
      category: json['category'] as String? ?? json['subject'] as String? ?? 'General',
      gradeLevel: json['grade_level'] as String? ?? '',
      subject: json['subject'] as String? ?? json['category'] as String? ?? 'General',
      unitTitle: json['unit_title'] as String? ?? '',
      departmentName: json['department_name'] as String?,
      language: json['language'] as String? ?? 'English',
      sourceId: json['source_id'] as int?,
      sourceName: json['source_name'] as String?,
      gradeId: json['grade_id'] as int?,
      gradeName: json['grade_name'] as String?,
      streamId: json['stream_id'] as int?,
      streamName: json['stream_name'] as String?,
      subjectId: json['subject_id'] as int?,
      institutionId: json['institution_id'] as int?,
      institutionName: json['institution_name'] as String?,
      facultyId: json['faculty_id'] as int?,
      facultyName: json['faculty_name'] as String?,
      departmentId: json['department_id'] as int?,
      academicYearId: json['academic_year_id'] as int?,
      academicYearName: json['academic_year_name'] as String?,
      semesterId: json['semester_id'] as int?,
      semesterName: json['semester_name'] as String?,
      libraryCourseId: json['library_course_id'] as int?,
      courseCode: json['course_code'] as String?,
      courseTitle: json['course_title'] as String?,
      courseId: json['course_id'] as int?,
      isVerified: json['is_verified'] as bool? ?? json['published'] as bool? ?? true,
      published: json['published'] as bool? ?? json['is_verified'] as bool? ?? true,
      isEmbeddable: json['is_embeddable'] as bool? ?? true,
      isAvailable: json['is_available'] as bool? ?? true,
      isInternationalReference: json['is_international_reference'] as bool? ?? false,
      hasTranscript: json['has_transcript'] as bool? ?? false,
      downloadPermission: json['download_permission'] as String? ?? 'none',
      downloadAllowed: json['download_allowed'] as bool? ?? false,
      mediaMimeType: json['media_mime_type'] as String?,
      mediaFileSize: json['media_file_size'] as int?,
      embedCheckStatus: json['embed_check_status'] as String? ?? 'url_format_only',
      embedCheckHttpStatus: json['embed_check_http_status'] as int?,
      viewCount: json['view_count'] as int? ?? 0,
      currentPositionSeconds: json['current_position_seconds'] as int? ?? 0,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isCompleted: json['is_completed'] as bool? ?? false,
      isFavorite: json['is_favorite'] as bool? ?? false,
      bookmarks: rawBookmarks
          .map((e) => VideoBookmarkModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'youtube_url': youtubeUrl,
        'source_url': sourceUrl,
        'provider': provider,
        'youtube_video_id': youtubeVideoId,
        'external_video_id': youtubeVideoId,
        if (playlistId != null) 'playlist_id': playlistId,
        'source_type': sourceType,
        'thumbnail_url': thumbnailUrl,
        if (durationSeconds != null) 'duration_seconds': durationSeconds,
        'channel_title': channelTitle,
        'category': category,
        'grade_level': gradeLevel,
        'subject': subject,
        'unit_title': unitTitle,
        'department_name': departmentName,
        'language': language,
        'source_id': sourceId,
        'source_name': sourceName,
        'grade_id': gradeId,
        'grade_name': gradeName,
        'stream_id': streamId,
        'stream_name': streamName,
        'subject_id': subjectId,
        'institution_id': institutionId,
        'institution_name': institutionName,
        'faculty_id': facultyId,
        'faculty_name': facultyName,
        'department_id': departmentId,
        'academic_year_id': academicYearId,
        'academic_year_name': academicYearName,
        'semester_id': semesterId,
        'semester_name': semesterName,
        'library_course_id': libraryCourseId,
        'course_code': courseCode,
        'course_title': courseTitle,
        'course_id': courseId,
        'is_verified': isVerified,
        'published': published,
        'is_embeddable': isEmbeddable,
        'is_available': isAvailable,
        'is_international_reference': isInternationalReference,
        'has_transcript': hasTranscript,
        'download_permission': downloadPermission,
        'download_allowed': downloadAllowed,
        if (mediaMimeType != null) 'media_mime_type': mediaMimeType,
        if (mediaFileSize != null) 'media_file_size': mediaFileSize,
        'embed_check_status': embedCheckStatus,
        if (embedCheckHttpStatus != null) 'embed_check_http_status': embedCheckHttpStatus,
        'current_position_seconds': currentPositionSeconds,
        'progress_percentage': progressPercentage,
        'is_completed': isCompleted,
        'is_favorite': isFavorite,
      };
}

class VideoSourceModel {
  final int id;
  final String slug;
  final String name;
  final String sourceType; // channel, playlist, platform, collection, video
  final String sourceUrl;
  final String provider;
  final String? externalId;
  final String? ownerName;
  final String? gradeScope;
  final String? streamScope;
  final String? subjectScope;
  final String? departmentScope;
  final String language;
  final String? description;
  final String? accessConditions;
  final String verificationStatus;
  final int? httpStatusCode;
  final bool isOfficial;
  final bool isActive;
  final bool isInternationalReference;
  final int lessonsCount;

  const VideoSourceModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.sourceType,
    required this.sourceUrl,
    required this.provider,
    this.externalId,
    this.ownerName,
    this.gradeScope,
    this.streamScope,
    this.subjectScope,
    this.departmentScope,
    this.language = 'English',
    this.description,
    this.accessConditions,
    this.verificationStatus = 'Verified Source',
    this.httpStatusCode,
    this.isOfficial = true,
    this.isActive = true,
    this.isInternationalReference = false,
    this.lessonsCount = 0,
  });

  factory VideoSourceModel.fromJson(Map<String, dynamic> json) {
    return VideoSourceModel(
      id: json['id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sourceType: json['source_type']?.toString() ?? 'playlist',
      sourceUrl: json['source_url']?.toString() ?? '',
      provider: json['provider']?.toString() ?? 'youtube',
      externalId: json['external_id']?.toString(),
      ownerName: json['owner_name']?.toString(),
      gradeScope: json['grade_scope']?.toString(),
      streamScope: json['stream_scope']?.toString(),
      subjectScope: json['subject_scope']?.toString(),
      departmentScope: json['department_scope']?.toString(),
      language: json['language']?.toString() ?? 'English',
      description: json['description']?.toString(),
      accessConditions: json['access_conditions']?.toString(),
      verificationStatus: json['verification_status']?.toString() ?? 'Verified Source',
      httpStatusCode: json['http_status_code'] as int?,
      isOfficial: json['is_official'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
      isInternationalReference: json['is_international_reference'] as bool? ?? false,
      lessonsCount: json['lessons_count'] as int? ?? 0,
    );
  }
}

class VideoDepartmentTrackModel {
  final String name;
  final String topics;
  final int videosCount;

  const VideoDepartmentTrackModel({
    required this.name,
    required this.topics,
    required this.videosCount,
  });

  factory VideoDepartmentTrackModel.fromJson(Map<String, dynamic> json) {
    return VideoDepartmentTrackModel(
      name: json['name']?.toString() ?? '',
      topics: json['topics']?.toString() ?? '',
      videosCount: json['videos_count'] as int? ?? 0,
    );
  }
}

class VideoAiAnswerModel {
  final int videoId;
  final String videoTitle;
  final String mode;
  final String answer;
  final bool hasTranscript;
  final bool usedTranscript;
  final String transcriptNotice;

  const VideoAiAnswerModel({
    required this.videoId,
    required this.videoTitle,
    required this.mode,
    required this.answer,
    required this.hasTranscript,
    required this.usedTranscript,
    required this.transcriptNotice,
  });

  factory VideoAiAnswerModel.fromJson(Map<String, dynamic> json) {
    return VideoAiAnswerModel(
      videoId: json['video_id'] as int? ?? 0,
      videoTitle: json['video_title']?.toString() ?? '',
      mode: json['mode']?.toString() ?? 'explain',
      answer: json['answer']?.toString() ?? '',
      hasTranscript: json['has_transcript'] as bool? ?? false,
      usedTranscript: json['used_transcript'] as bool? ?? false,
      transcriptNotice: json['transcript_notice']?.toString() ?? '',
    );
  }
}

class VideoPlaybackModel {
  final int videoId;
  final String title;
  final String sourceType;
  final String provider;
  final String? playbackUrl;
  final String? streamUrl;
  final String? fallbackExternalUrl;
  final String? youtubeVideoId;
  final String? playlistId;
  final String? mimeType;
  final int? fileSizeBytes;
  final int? durationSeconds;
  final bool supportsByteRange;
  final bool isEmbeddable;
  final String embedCheckStatus;
  final bool isAvailable;
  final String downloadPermission;
  final bool downloadAllowed;
  final String? downloadUrl;
  final int resumePositionSeconds;
  final double progressPercentage;
  final bool isCompleted;
  final String? statusMessage;

  const VideoPlaybackModel({
    required this.videoId,
    required this.title,
    required this.sourceType,
    required this.provider,
    this.playbackUrl,
    this.streamUrl,
    this.fallbackExternalUrl,
    this.youtubeVideoId,
    this.playlistId,
    this.mimeType,
    this.fileSizeBytes,
    this.durationSeconds,
    this.supportsByteRange = false,
    this.isEmbeddable = true,
    this.embedCheckStatus = 'url_format_only',
    this.isAvailable = true,
    this.downloadPermission = 'none',
    this.downloadAllowed = false,
    this.downloadUrl,
    this.resumePositionSeconds = 0,
    this.progressPercentage = 0.0,
    this.isCompleted = false,
    this.statusMessage,
  });

  factory VideoPlaybackModel.fromJson(Map<String, dynamic> json) {
    final rawPlayback = json['playback_url']?.toString();
    final rawStream = json['stream_url']?.toString();
    final rawDownload = json['download_url']?.toString();
    return VideoPlaybackModel(
      videoId: json['video_id'] as int? ?? 0,
      title: json['title']?.toString() ?? '',
      sourceType: json['source_type']?.toString() ?? 'youtube',
      provider: json['provider']?.toString() ?? 'youtube',
      playbackUrl: rawPlayback != null ? (ApiClient.resolveMediaUrl(rawPlayback) ?? rawPlayback) : null,
      streamUrl: rawStream != null ? (ApiClient.resolveMediaUrl(rawStream) ?? rawStream) : null,
      fallbackExternalUrl: json['fallback_external_url']?.toString(),
      youtubeVideoId: json['youtube_video_id']?.toString(),
      playlistId: json['playlist_id']?.toString(),
      mimeType: json['mime_type']?.toString(),
      fileSizeBytes: json['file_size_bytes'] as int?,
      durationSeconds: json['duration_seconds'] as int?,
      supportsByteRange: json['supports_byte_range'] as bool? ?? false,
      isEmbeddable: json['is_embeddable'] as bool? ?? true,
      embedCheckStatus: json['embed_check_status']?.toString() ?? 'url_format_only',
      isAvailable: json['is_available'] as bool? ?? true,
      downloadPermission: json['download_permission']?.toString() ?? 'none',
      downloadAllowed: json['download_allowed'] as bool? ?? false,
      downloadUrl: rawDownload != null ? (ApiClient.resolveMediaUrl(rawDownload) ?? rawDownload) : null,
      resumePositionSeconds: json['resume_position_seconds'] as int? ?? 0,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isCompleted: json['is_completed'] as bool? ?? false,
      statusMessage: json['status_message']?.toString(),
    );
  }
}

class VideoProgressModel {
  final int studentId;
  final int videoId;
  final int currentPositionSeconds;
  final int? totalSeconds;
  final double progressPercentage;
  final bool isCompleted;
  final bool isFavorite;

  const VideoProgressModel({
    required this.studentId,
    required this.videoId,
    this.currentPositionSeconds = 0,
    this.totalSeconds,
    this.progressPercentage = 0.0,
    this.isCompleted = false,
    this.isFavorite = false,
  });

  factory VideoProgressModel.fromJson(Map<String, dynamic> json) {
    return VideoProgressModel(
      studentId: json['student_id'] as int? ?? 0,
      videoId: json['video_id'] as int? ?? 0,
      currentPositionSeconds: json['current_position_seconds'] as int? ?? 0,
      totalSeconds: json['total_seconds'] as int?,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isCompleted: json['is_completed'] as bool? ?? false,
      isFavorite: json['is_favorite'] as bool? ?? false,
    );
  }
}

class VideoUrlValidationModel {
  final String url;
  final bool isSafePublicUrl;
  final String sourceType;
  final String provider;
  final String? externalVideoId;
  final String? playlistId;
  final bool? isReachable;
  final int? httpStatusCode;
  final String? detectedTitle;
  final String? detectedAuthor;
  final String? detectedThumbnailUrl;
  final bool isEmbeddable;
  final String embedCheckStatus;
  final String message;

  const VideoUrlValidationModel({
    required this.url,
    required this.isSafePublicUrl,
    required this.sourceType,
    required this.provider,
    this.externalVideoId,
    this.playlistId,
    this.isReachable,
    this.httpStatusCode,
    this.detectedTitle,
    this.detectedAuthor,
    this.detectedThumbnailUrl,
    this.isEmbeddable = true,
    this.embedCheckStatus = 'url_format_only',
    this.message = '',
  });

  factory VideoUrlValidationModel.fromJson(Map<String, dynamic> json) {
    return VideoUrlValidationModel(
      url: json['url']?.toString() ?? '',
      isSafePublicUrl: json['is_safe_public_url'] as bool? ?? true,
      sourceType: json['source_type']?.toString() ?? 'youtube',
      provider: json['provider']?.toString() ?? 'youtube',
      externalVideoId: json['external_video_id']?.toString(),
      playlistId: json['playlist_id']?.toString(),
      isReachable: json['is_reachable'] as bool?,
      httpStatusCode: json['http_status_code'] as int?,
      detectedTitle: json['detected_title']?.toString(),
      detectedAuthor: json['detected_author']?.toString(),
      detectedThumbnailUrl: json['detected_thumbnail_url']?.toString(),
      isEmbeddable: json['is_embeddable'] as bool? ?? true,
      embedCheckStatus: json['embed_check_status']?.toString() ?? 'url_format_only',
      message: json['message']?.toString() ?? '',
    );
  }
}

class VideoBrowseUnit {
  final String unitTitle;
  final int videoCount;
  final String? sampleThumbnail;

  VideoBrowseUnit({
    required this.unitTitle,
    required this.videoCount,
    this.sampleThumbnail,
  });

  factory VideoBrowseUnit.fromJson(Map<String, dynamic> json) {
    return VideoBrowseUnit(
      unitTitle: json['unit_title'] as String? ?? 'General Lessons',
      videoCount: json['video_count'] as int? ?? 0,
      sampleThumbnail: json['sample_thumbnail'] as String?,
    );
  }
}

class VideoBrowseSubject {
  final String subject;
  final int totalVideos;
  final List<VideoBrowseUnit> units;

  VideoBrowseSubject({
    required this.subject,
    required this.totalVideos,
    required this.units,
  });

  factory VideoBrowseSubject.fromJson(Map<String, dynamic> json) {
    final rawUnits = json['units'] as List? ?? [];
    return VideoBrowseSubject(
      subject: json['subject'] as String? ?? 'General',
      totalVideos: json['total_videos'] as int? ?? 0,
      units: rawUnits
          .map((u) => VideoBrowseUnit.fromJson(u as Map<String, dynamic>))
          .toList(),
    );
  }
}

class VideoBrowseTree {
  final String gradeLevel;
  final int totalSubjects;
  final int totalVideos;
  final List<VideoBrowseSubject> subjects;

  VideoBrowseTree({
    required this.gradeLevel,
    required this.totalSubjects,
    required this.totalVideos,
    required this.subjects,
  });

  factory VideoBrowseTree.fromJson(Map<String, dynamic> json) {
    final rawSubjects = json['subjects'] as List? ?? [];
    return VideoBrowseTree(
      gradeLevel: json['grade_level'] as String? ?? 'Grade 9',
      totalSubjects: json['total_subjects'] as int? ?? 0,
      totalVideos: json['total_videos'] as int? ?? 0,
      subjects: rawSubjects
          .map((s) => VideoBrowseSubject.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

class VideoRepository {
  final Dio _dio;
  static const String _offlineCacheKey = 'smartlearn_cached_videos_v2';

  VideoRepository(this._dio);

  Future<List<VideoModel>> getVideos({
    String? gradeLevel,
    int? gradeId,
    int? streamId,
    int? subjectId,
    String? subject,
    String? unit,
    String? category,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    String? departmentName,
    int? academicYearId,
    int? semesterId,
    int? libraryCourseId,
    int? sourceId,
    String? language,
    bool? isVerified = true,
    bool? published,
    bool includeUnavailable = false,
    bool favoritesOnly = false,
    String? search,
    int skip = 0,
    int limit = 100,
  }) async {
    try {
      final response = await _dio.get(
        '/videos/',
        queryParameters: {
          if (gradeLevel != null && gradeLevel != 'All' && gradeLevel.isNotEmpty)
            'grade_level': gradeLevel,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
          if (subject != null && subject != 'All' && subject.isNotEmpty) 'subject': subject,
          if (unit != null && unit != 'All' && unit.isNotEmpty) 'unit': unit,
          if (category != null && category != 'All' && category.isNotEmpty) 'category': category,
          if (institutionId != null) 'institution_id': institutionId,
          if (facultyId != null) 'faculty_id': facultyId,
          if (departmentId != null) 'department_id': departmentId,
          if (departmentName != null && departmentName != 'All' && departmentName.isNotEmpty)
            'department_name': departmentName,
          if (academicYearId != null) 'academic_year_id': academicYearId,
          if (semesterId != null) 'semester_id': semesterId,
          if (libraryCourseId != null) 'library_course_id': libraryCourseId,
          if (sourceId != null) 'source_id': sourceId,
          if (language != null && language != 'All' && language.isNotEmpty) 'language': language,
          if (isVerified != null) 'is_verified': isVerified,
          if (published != null) 'published': published,
          if (includeUnavailable) 'include_unavailable': true,
          if (favoritesOnly) 'favorites_only': true,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'skip': skip,
          'limit': limit,
        },
      );
      List<VideoModel> list = [];
      if (response.data is List) {
        list = (response.data as List)
            .map((item) => VideoModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      } else if (response.data is Map && response.data['items'] is List) {
        list = (response.data['items'] as List)
            .map((item) => VideoModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }
      if (skip == 0 && search == null && subjectId == null && list.isNotEmpty) {
        _cacheVideosLocally(list);
      }
      return list;
    } on DioException {
      // Surface backend connectivity/server errors explicitly so users never mistake
      // stale cached metadata for live playback readiness.
      rethrow;
    }
  }

  Future<List<VideoModel>> getCachedVideosLocally() => _loadCachedVideosLocally();

  Future<void> _cacheVideosLocally(List<VideoModel> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await _loadCachedVideosLocally();
      final merged = <int, VideoModel>{for (final v in existing) v.id: v};
      for (final v in list) {
        merged[v.id] = v;
      }
      final payload = jsonEncode(merged.values.take(250).map((v) => v.toJson()).toList());
      await prefs.setString(_offlineCacheKey, payload);
    } catch (_) {}
  }

  Future<List<VideoModel>> _loadCachedVideosLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_offlineCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => VideoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<VideoSourceModel>> getSources({String? sourceType}) async {
    final res = await _dio.get(
      '/videos/sources',
      queryParameters: {
        if (sourceType != null && sourceType != 'all') 'source_type': sourceType,
      },
    );
    final list = res.data as List<dynamic>;
    return list.map((e) => VideoSourceModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<VideoDepartmentTrackModel>> getDepartmentTracks() async {
    final res = await _dio.get('/videos/hierarchy');
    final map = Map<String, dynamic>.from(res.data as Map);
    final uni = map['university'] as Map? ?? const {};
    final tracks = uni['department_tracks'] as List<dynamic>? ?? const [];
    return tracks
        .map((e) => VideoDepartmentTrackModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<VideoModel>> getContinueWatching({int limit = 12}) async {
    try {
      final res = await _dio.get('/videos/continue-watching', queryParameters: {'limit': limit});
      final list = res.data as List<dynamic>;
      return list.map((e) => VideoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<VideoModel>> getRecentlyWatched({int limit = 12}) async {
    try {
      final res = await _dio.get('/videos/recently-watched', queryParameters: {'limit': limit});
      final list = res.data as List<dynamic>;
      return list.map((e) => VideoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<VideoModel>> getFavoriteVideos({int limit = 40}) async {
    try {
      final res = await _dio.get('/videos/favorites', queryParameters: {'limit': limit});
      final list = res.data as List<dynamic>;
      return list.map((e) => VideoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<VideoModel> getVideoDetail(int videoId) async {
    final res = await _dio.get('/videos/$videoId');
    return VideoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<bool> updateProgress(
    int videoId,
    int positionSeconds,
    bool isCompleted, {
    int? totalSeconds,
  }) async {
    try {
      await _dio.post(
        '/videos/$videoId/progress',
        data: {
          'current_position_seconds': positionSeconds,
          if (totalSeconds != null && totalSeconds > 0) 'total_seconds': totalSeconds,
          'is_completed': isCompleted,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleFavorite(int videoId, bool isFavorite) async {
    final res = await _dio.post(
      '/videos/$videoId/favorite',
      data: {'is_favorite': isFavorite},
    );
    final map = res.data as Map?;
    return map?['is_favorite'] as bool? ?? isFavorite;
  }

  Future<VideoBookmarkModel> addBookmark({
    required int videoId,
    required int timestampSeconds,
    required String title,
    String? note,
  }) async {
    final res = await _dio.post(
      '/videos/$videoId/bookmarks',
      data: {
        'timestamp_seconds': timestampSeconds,
        'title': title,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return VideoBookmarkModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> deleteBookmark(int videoId, int bookmarkId) async {
    await _dio.delete('/videos/$videoId/bookmarks/$bookmarkId');
  }

  Future<VideoAiAnswerModel> askAiAboutVideo({
    required int videoId,
    String mode = 'explain',
    String? question,
  }) async {
    final res = await _dio.post(
      '/videos/$videoId/ask-ai',
      data: {
        'mode': mode,
        if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
      },
    );
    return VideoAiAnswerModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<VideoBrowseTree> getVideoBrowseTree({
    String gradeLevel = 'Grade 9',
    int? streamId,
    int? subjectId,
  }) async {
    final response = await _dio.get(
      '/videos/browse/tree',
      queryParameters: {
        'grade_level': gradeLevel,
        if (streamId != null) 'stream_id': streamId,
        if (subjectId != null) 'subject_id': subjectId,
      },
    );
    if (response.data is Map<String, dynamic>) {
      return VideoBrowseTree.fromJson(response.data as Map<String, dynamic>);
    }
    throw Exception('Invalid browse tree format');
  }

  Future<VideoPlaybackModel> getVideoPlaybackInfo(int videoId) async {
    final res = await _dio.get('/videos/$videoId/playback');
    return VideoPlaybackModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<VideoProgressModel> getVideoProgress(int videoId) async {
    final res = await _dio.get('/videos/$videoId/progress');
    return VideoProgressModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<VideoModel>> getRelatedVideos(VideoModel video, {int limit = 8}) async {
    try {
      final list = await getVideos(
        gradeLevel: video.gradeLevel.isNotEmpty ? video.gradeLevel : null,
        subjectId: video.subjectId,
        subject: video.subjectId == null && video.subject.isNotEmpty ? video.subject : null,
        limit: limit + 4,
      );
      return list.where((v) => v.id != video.id).take(limit).toList();
    } catch (_) {
      return const [];
    }
  }

  // ============================================================
  // ADMIN VIDEO MANAGEMENT
  // ============================================================

  Future<VideoUrlValidationModel> adminValidateVideoUrl(String url) async {
    final res = await _dio.post('/videos/admin/validate-url', data: {'url': url.trim()});
    return VideoUrlValidationModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Map<String, dynamic>> adminUploadVideoMedia({
    required String filename,
    List<int>? bytes,
    String? filePath,
    int? videoId,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final MultipartFile part;
    if (bytes != null) {
      part = MultipartFile.fromBytes(bytes, filename: filename);
    } else if (filePath != null && filePath.isNotEmpty) {
      part = await MultipartFile.fromFile(filePath, filename: filename);
    } else {
      throw ArgumentError('Either bytes or filePath must be provided for media upload.');
    }

    final formData = FormData.fromMap({
      'file': part,
      if (videoId != null) 'video_id': videoId,
    });
    final res = await _dio.post(
      '/videos/admin/media',
      data: formData,
      onSendProgress: onSendProgress,
      options: Options(receiveTimeout: const Duration(minutes: 10)),
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<VideoModel> adminCreateVideoLesson(Map<String, dynamic> payload) async {
    final res = await _dio.post('/videos/admin/lessons', data: payload);
    return VideoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Map<String, dynamic>> adminBulkImportVideos({
    required List<Map<String, dynamic>> lessons,
    bool skipDuplicates = true,
  }) async {
    final res = await _dio.post(
      '/videos/admin/lessons/bulk',
      data: {
        'lessons': lessons,
        'skip_duplicates': skipDuplicates,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<VideoModel> adminUpdateVideoLesson(int videoId, Map<String, dynamic> payload) async {
    final res = await _dio.patch('/videos/admin/lessons/$videoId', data: payload);
    return VideoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Map<String, dynamic>> adminCheckAvailability(int videoId) async {
    final res = await _dio.post('/videos/admin/lessons/$videoId/check-availability');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> adminDeleteVideoLesson(int videoId) async {
    await _dio.delete('/videos/admin/lessons/$videoId');
  }
}
