import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/core/utils/youtube_utils.dart';
import 'package:smartlearn_ai/features/ai_tutor/ai_tutor_screen.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';
import 'package:smartlearn_ai/features/courses/presentation/lesson_player_screen.dart';
import 'package:smartlearn_ai/features/curriculum/data/curriculum_repository.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/curriculum_provider.dart';
import 'package:smartlearn_ai/features/curriculum/presentation/subject_detail_screen.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';
import 'package:smartlearn_ai/features/videos/data/video_download_service.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';
import 'package:smartlearn_ai/features/videos/presentation/admin_video_manager_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_player_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/video_provider.dart';
import 'package:smartlearn_ai/features/videos/presentation/videos_screen.dart';
import 'package:smartlearn_ai/features/videos/presentation/widgets/adaptive_lesson_player.dart';

class _MemStorageV extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'test-token';
  @override
  Future<bool> getRememberMe() async => true;
}

class _StubAuthRepoV extends AuthRepository {
  _StubAuthRepoV() : super(ApiClient(_MemStorageV()), _MemStorageV());
}

class _StubAuthNotifierV extends AuthNotifier {
  _StubAuthNotifierV(UserAuthModel user) : super(_StubAuthRepoV()) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
  @override
  Future<void> checkAuthStatus() async {}
}

class _FakeLibRepoV extends LibraryRepository {
  _FakeLibRepoV() : super(ApiClient(_MemStorageV()), _MemStorageV());

  @override
  Future<List<LibraryEducationLevelModel>> getEducationLevels() async => const [
        LibraryEducationLevelModel(
          id: 2,
          slug: 'high_school',
          name: 'High School — Grade 9–10',
          shortName: 'High School',
          displayOrder: 1,
        ),
        LibraryEducationLevelModel(
          id: 1,
          slug: 'preparatory',
          name: 'Preparatory — Grade 11–12',
          shortName: 'Preparatory',
          displayOrder: 2,
        ),
        LibraryEducationLevelModel(
          id: 3,
          slug: 'university',
          name: 'University / College',
          shortName: 'University / College',
          displayOrder: 3,
        ),
      ];

  @override
  Future<List<LibraryGradeModel>> getGrades({required int educationLevelId, int? streamId}) async {
    if (educationLevelId == 2) {
      return const [
        LibraryGradeModel(id: 9, educationLevelId: 2, slug: 'grade_9', name: 'Grade 9', gradeNumber: 9),
        LibraryGradeModel(id: 10, educationLevelId: 2, slug: 'grade_10', name: 'Grade 10', gradeNumber: 10),
      ];
    }
    return const [
      LibraryGradeModel(id: 11, educationLevelId: 1, slug: 'grade_11', name: 'Grade 11', gradeNumber: 11),
      LibraryGradeModel(id: 12, educationLevelId: 1, slug: 'grade_12', name: 'Grade 12', gradeNumber: 12),
    ];
  }

  @override
  Future<List<LibraryStreamModel>> getStreams({required int educationLevelId}) async {
    if (educationLevelId != 1) return const [];
    return const [
      LibraryStreamModel(id: 10, educationLevelId: 1, slug: 'natural_science', name: 'Natural Science'),
      LibraryStreamModel(id: 11, educationLevelId: 1, slug: 'social_science', name: 'Social Science'),
    ];
  }

  @override
  Future<List<LibrarySubjectModel>> getSubjects({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    String? curriculumEdition,
    String? search,
  }) async =>
      const [
        LibrarySubjectModel(id: 101, educationLevelId: 2, gradeId: 10, code: 'MATH-G10', name: 'Mathematics'),
      ];

  @override
  Future<List<LibraryInstitutionModel>> getUniversityInstitutions() async => const [
        LibraryInstitutionModel(id: 1, name: 'Addis Ababa University', code: 'AAU'),
      ];

  @override
  Future<List<LibraryFacultyModel>> getFaculties({required int institutionId, String? programType}) async =>
      const [LibraryFacultyModel(id: 1, institutionId: 1, name: 'CNCS', code: 'CNCS')];

  @override
  Future<List<LibraryDepartmentModel>> getDepartments({
    int? institutionId,
    int? facultyId,
    String? programType,
  }) async =>
      const [
        LibraryDepartmentModel(id: 1, institutionId: 1, facultyId: 1, programType: 'Undergraduate', name: 'Computer Science'),
      ];

  @override
  Future<List<LibraryAcademicYearModel>> getAcademicYears({required int departmentId}) async =>
      const [LibraryAcademicYearModel(id: 1, departmentId: 1, yearNumber: 1, name: 'Freshman / Year 1')];

  @override
  Future<List<LibrarySemesterModel>> getSemesters({required int academicYearId}) async =>
      const [LibrarySemesterModel(id: 1, academicYearId: 1, semesterNumber: 1, name: 'Semester I')];

  @override
  Future<List<LibraryCourseModel>> getUniversityCourses({
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    String? search,
  }) async =>
      const [
        LibraryCourseModel(
          id: 2,
          departmentId: 1,
          academicYearId: 1,
          semesterId: 1,
          code: 'Math1011',
          title: 'Mathematics for Natural Sciences',
        ),
      ];
}

class _FakeVideoRepoV extends VideoRepository {
  _FakeVideoRepoV() : super(Dio());

  final List<VideoModel> _catalog = [
    VideoModel(
      id: 1,
      title: 'Grade 9 Mathematics Unit 1 Part 1: Further on Sets',
      description: 'Sets intro',
      youtubeUrl: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
      youtubeVideoId: 'EGfzBWLxct0',
      thumbnailUrl: '',
      durationSeconds: 1320,
      channelTitle: 'Z Education Academy',
      category: 'Mathematics',
      gradeLevel: 'Grade 9',
      subject: 'Mathematics',
      unitTitle: 'Unit 1: Further on Sets',
      language: 'Amharic/English',
    ),
    VideoModel(
      id: 101,
      title: '1. Grade 10 Maths Unit 1 Functions and Relations Part 1',
      description: 'Grade 10 Functions lesson',
      youtubeUrl: 'https://www.youtube.com/watch?v=WbgdZI1yQEI',
      youtubeVideoId: 'WbgdZI1yQEI',
      thumbnailUrl: '',
      durationSeconds: null,
      channelTitle: 'QUBEE ACADEMY',
      category: 'Mathematics',
      gradeLevel: 'Grade 10',
      subject: 'Mathematics',
      unitTitle: 'Unit 1: Relations and Functions',
      language: 'Afaan Oromoo',
    ),
    VideoModel(
      id: 111,
      title: '1. Grade 11 Physics Unit 1: Physics and Human Society (Part 1)',
      description: 'Physics introduction',
      youtubeUrl: 'https://youtu.be/Mos-9dfoIbo',
      youtubeVideoId: 'Mos-9dfoIbo',
      thumbnailUrl: '',
      durationSeconds: null,
      channelTitle: 'QUBEE ACADEMY',
      category: 'Physics',
      gradeLevel: 'Grade 11',
      streamId: 10,
      streamName: 'Natural Science',
      subject: 'Physics',
      unitTitle: 'Unit 1: Physics and Human Society',
      language: 'Afaan Oromoo',
    ),
    VideoModel(
      id: 201,
      title: 'Lec 1 | MIT 6.00 Introduction to Computer Science and Programming, Fall 2008',
      description: 'MIT OCW Reference',
      youtubeUrl: 'https://www.youtube.com/watch?v=k6U-i4gXkLM',
      youtubeVideoId: 'k6U-i4gXkLM',
      thumbnailUrl: '',
      durationSeconds: null,
      channelTitle: 'MIT OpenCourseWare',
      category: 'Computer Science',
      gradeLevel: 'University',
      subject: 'Computer Science',
      departmentName: 'Computer Science',
      unitTitle: 'MIT OCW Reference',
      language: 'English',
      isInternationalReference: true,
    ),
  ];

  bool askAiCalled = false;
  bool ssrfRejected = false;
  bool failPlaybackConnection = false;
  int lastSyncedPosition = 0;
  bool lastSyncedCompleted = false;
  int resumePositionOverride = 0;

  @override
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
    return _catalog.where((v) {
      if (gradeLevel != null && gradeLevel != 'All' && !v.gradeLevel.toLowerCase().contains(gradeLevel.toLowerCase())) {
        return false;
      }
      if (departmentName != null && departmentName != 'All' && v.departmentName != departmentName) return false;
      if (search != null && search.trim().isNotEmpty && !v.title.toLowerCase().contains(search.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<VideoBrowseTree> getVideoBrowseTree({String gradeLevel = 'Grade 9', int? streamId, int? subjectId}) async {
    return VideoBrowseTree(
      gradeLevel: gradeLevel,
      totalSubjects: 1,
      totalVideos: 1,
      subjects: [
        VideoBrowseSubject(
          subject: gradeLevel == 'Grade 11' ? 'Physics' : 'Mathematics',
          totalVideos: 1,
          units: [VideoBrowseUnit(unitTitle: 'Unit 1', videoCount: 1)],
        ),
      ],
    );
  }

  @override
  Future<List<VideoSourceModel>> getSources({String? sourceType}) async => const [
        VideoSourceModel(
          id: 1,
          slug: 'alpha_eth',
          name: 'Alpha Ethiopian Education',
          sourceType: 'channel',
          sourceUrl: 'https://www.youtube.com/@alphaethiopianeducation',
          provider: 'youtube',
          gradeScope: 'Grade 9–12',
          verificationStatus: 'Verified Channel',
        ),
        VideoSourceModel(
          id: 2,
          slug: 'cimc_eth',
          name: 'CIMC Education Ethiopia',
          sourceType: 'platform',
          sourceUrl: 'https://cimc.education/ethiopia/',
          provider: 'cimc',
          verificationStatus: 'Unavailable (HTTP 502)',
          httpStatusCode: 502,
          isActive: false,
        ),
      ];

  @override
  Future<List<VideoDepartmentTrackModel>> getDepartmentTracks() async => const [
        VideoDepartmentTrackModel(name: 'Computer Science', topics: 'Programming & AI', videosCount: 1),
        VideoDepartmentTrackModel(name: 'Engineering', topics: 'Mechanics & ECE', videosCount: 0),
        VideoDepartmentTrackModel(name: 'Natural Sciences', topics: 'Math & Physics', videosCount: 1),
        VideoDepartmentTrackModel(name: 'Business', topics: 'Economics & Finance', videosCount: 0),
        VideoDepartmentTrackModel(name: 'Social Sciences', topics: 'History & Civics', videosCount: 0),
        VideoDepartmentTrackModel(name: 'Health Sciences', topics: 'Anatomy & Public Health', videosCount: 0),
      ];

  @override
  Future<List<VideoModel>> getContinueWatching({int limit = 12}) async => const [];
  @override
  Future<List<VideoModel>> getRecentlyWatched({int limit = 12}) async => const [];
  @override
  Future<List<VideoModel>> getFavoriteVideos({int limit = 40}) async => const [];

  @override
  Future<VideoModel> getVideoDetail(int videoId) async {
    if (failPlaybackConnection) {
      throw DioException(
        requestOptions: RequestOptions(path: '/videos/$videoId'),
        type: DioExceptionType.connectionError,
      );
    }
    return _catalog.firstWhere((v) => v.id == videoId, orElse: () => _catalog.first);
  }

  @override
  Future<VideoPlaybackModel> getVideoPlaybackInfo(int videoId) async {
    if (failPlaybackConnection) {
      throw DioException(
        requestOptions: RequestOptions(path: '/videos/$videoId/playback'),
        type: DioExceptionType.connectionError,
      );
    }
    final v = _catalog.firstWhere((e) => e.id == videoId, orElse: () => _catalog.first);
    return VideoPlaybackModel(
      videoId: v.id,
      title: v.title,
      sourceType: v.sourceType ?? 'youtube',
      provider: v.provider,
      playbackUrl: v.sourceUrl,
      youtubeVideoId: v.youtubeVideoId.isEmpty ? null : v.youtubeVideoId,
      playlistId: v.playlistId,
      durationSeconds: v.durationSeconds,
      isEmbeddable: v.isEmbeddable,
      isAvailable: v.isAvailable,
      downloadPermission: v.downloadPermission,
      downloadAllowed: v.downloadAllowed,
      resumePositionSeconds: resumePositionOverride > 0 ? resumePositionOverride : v.currentPositionSeconds,
      isCompleted: v.isCompleted,
    );
  }

  @override
  Future<VideoProgressModel> getVideoProgress(int videoId) async {
    return VideoProgressModel(
      studentId: 1,
      videoId: videoId,
      currentPositionSeconds: resumePositionOverride,
      isCompleted: lastSyncedCompleted,
    );
  }

  @override
  Future<List<VideoModel>> getRelatedVideos(VideoModel video, {int limit = 8}) async =>
      _catalog.where((v) => v.id != video.id).take(limit).toList();

  @override
  Future<bool> updateProgress(int videoId, int positionSeconds, bool isCompleted, {int? totalSeconds}) async {
    lastSyncedPosition = positionSeconds;
    lastSyncedCompleted = isCompleted;
    return true;
  }

  @override
  Future<VideoAiAnswerModel> askAiAboutVideo({required int videoId, String mode = 'explain', String? question}) async {
    askAiCalled = true;
    return VideoAiAnswerModel(
      videoId: videoId,
      videoTitle: '1. Grade 10 Maths Unit 1 Functions and Relations Part 1',
      mode: mode,
      answer: 'Relations map inputs from a domain to elements of a codomain.',
      hasTranscript: false,
      usedTranscript: false,
      transcriptNotice: 'No verified transcript is stored for this video.',
    );
  }

  @override
  Future<VideoUrlValidationModel> adminValidateVideoUrl(String url) async {
    if (url.contains('127.0.0.1') || url.contains('localhost')) {
      ssrfRejected = true;
      throw Exception('Private or local network IP addresses are forbidden.');
    }
    return VideoUrlValidationModel(
      url: url,
      isSafePublicUrl: true,
      sourceType: 'youtube',
      provider: 'youtube',
      externalVideoId: 'Mos-9dfoIbo',
      isReachable: true,
      httpStatusCode: 200,
      detectedTitle: '1. Grade 11 Physics Unit 1',
      detectedAuthor: 'QUBEE ACADEMY',
      message: 'YouTube video verified via oEmbed.',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Grade 9 Video Integration Tests', () {
    test('VideoModel correctly deserializes Grade 9 curriculum metadata', () {
      final json = {
        'id': 1,
        'title': 'Grade 9 Mathematics Unit 1 Part 1: Further on Sets',
        'description': 'Ethiopian Grade 9 New Curriculum lesson for Mathematics.',
        'youtube_url': 'https://www.youtube.com/watch?v=EGfzBWLxct0',
        'youtube_video_id': 'EGfzBWLxct0',
        'source_type': 'youtube',
        'thumbnail_url': 'https://img.youtube.com/vi/EGfzBWLxct0/hqdefault.jpg',
        'duration_seconds': 1320,
        'channel_title': 'Z Education Academy',
        'category': 'Mathematics',
        'grade_level': 'Grade 9',
        'subject': 'Mathematics',
        'unit_title': 'Unit 1: Further on Sets',
        'language': 'Amharic/English',
        'is_verified': true,
        'view_count': 1200,
        'progress_percentage': 25.0,
      };

      final video = VideoModel.fromJson(json);

      expect(video.id, 1);
      expect(video.youtubeVideoId, 'EGfzBWLxct0');
      expect(video.sourceType, 'youtube');
      expect(video.gradeLevel, 'Grade 9');
      expect(video.subject, 'Mathematics');
      expect(video.unitTitle, 'Unit 1: Further on Sets');
      expect(video.language, 'Amharic/English');
      expect(video.isVerified, isTrue);
      expect(video.channelTitle, 'Z Education Academy');
      expect((video.durationSeconds! / 60).round(), 22);
    });

    test('VideoBrowseTree correctly structures Grade 9 -> Subject -> Unit hierarchy', () {
      final json = {
        'grade_level': 'Grade 9',
        'total_subjects': 2,
        'total_videos': 46,
        'subjects': [
          {
            'subject': 'Mathematics',
            'total_videos': 30,
            'units': [
              {
                'unit_title': 'Unit 1: Further on Sets',
                'video_count': 13,
                'sample_thumbnail': 'https://img.youtube.com/vi/EGfzBWLxct0/hqdefault.jpg',
              },
              {
                'unit_title': 'Unit 2: The Real Number System',
                'video_count': 8,
                'sample_thumbnail': 'https://img.youtube.com/vi/loMwqB-rbjU/hqdefault.jpg',
              },
            ],
          },
          {
            'subject': 'English',
            'total_videos': 16,
            'units': [
              {
                'unit_title': 'Unit 1: Living in Urban Areas',
                'video_count': 7,
                'sample_thumbnail': 'https://img.youtube.com/vi/VRAnHOJlP80/hqdefault.jpg',
              },
            ],
          },
        ],
      };

      final tree = VideoBrowseTree.fromJson(json);

      expect(tree.gradeLevel, 'Grade 9');
      expect(tree.totalSubjects, 2);
      expect(tree.totalVideos, 46);
      expect(tree.subjects.first.subject, 'Mathematics');
      expect(tree.subjects.first.units.length, 2);
      expect(tree.subjects.first.units.first.unitTitle, 'Unit 1: Further on Sets');
      expect(tree.subjects.first.units.first.videoCount, 13);
    });

    testWidgets('VideosScreen displays Grade 9 Curriculum tab, subjects, and MoE verified badge',
        (WidgetTester tester) async {
      final sampleVideo = VideoModel(
        id: 1,
        title: 'Grade 9 Mathematics Unit 1 Part 1: Further on Sets',
        description: 'Ethiopian Grade 9 New Curriculum lesson for Mathematics.',
        youtubeUrl: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
        youtubeVideoId: 'EGfzBWLxct0',
        thumbnailUrl: 'https://img.youtube.com/vi/EGfzBWLxct0/hqdefault.jpg',
        durationSeconds: 1320,
        channelTitle: 'Z Education Academy',
        category: 'Mathematics',
        gradeLevel: 'Grade 9',
        subject: 'Mathematics',
        unitTitle: 'Unit 1: Further on Sets',
        language: 'Amharic/English',
        isVerified: true,
      );

      final sampleTree = VideoBrowseTree(
        gradeLevel: 'Grade 9',
        totalSubjects: 1,
        totalVideos: 1,
        subjects: [
          VideoBrowseSubject(
            subject: 'Mathematics',
            totalVideos: 1,
            units: [
              VideoBrowseUnit(unitTitle: 'Unit 1: Further on Sets', videoCount: 1),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            grade9VideoListProvider.overrideWith((ref) => Future.value([sampleVideo])),
            grade9BrowseTreeProvider.overrideWith((ref) => Future.value(sampleTree)),
            continueWatchingVideosProvider.overrideWith((ref) => Future.value(const [])),
            recentlyWatchedVideosProvider.overrideWith((ref) => Future.value(const [])),
          ],
          child: const MaterialApp(
            home: VideosScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Video Lectures & Tutorials'), findsOneWidget);
      expect(find.text('High School (9–10)'), findsOneWidget);
      expect(find.text('Preparatory (11–12)'), findsOneWidget);
      expect(find.text('University / College'), findsOneWidget);
      expect(find.text('Sources & Platforms'), findsOneWidget);
      expect(find.text('Ethiopian Grade 9 New Curriculum'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Search Grade 9 lessons, units, teachers...'), findsOneWidget);
      expect(find.text('Mathematics'), findsOneWidget);
      expect(find.text('Grade 9 Mathematics Unit 1 Part 1: Further on Sets'), findsOneWidget);
      expect(find.text('Z Education Academy'), findsOneWidget);
      expect(find.text('MoE Verified'), findsOneWidget);
    });
  });

  group('Adaptive Video & Course Lesson Player Tests', () {
    testWidgets('VideoPlayerScreen renders controls cleanly for hyphenated DB YouTube video IDs',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final hyphenVideo = VideoModel(
        id: 7,
        title: 'Grade 9 Math Full Tutorial',
        description: 'Full Ethiopian Grade 9 Math tutorial.',
        youtubeUrl: 'https://www.youtube.com/watch?v=T7-IqZFPQk4',
        youtubeVideoId: 'T7-IqZFPQk4',
        thumbnailUrl: 'https://img.youtube.com/vi/T7-IqZFPQk4/hqdefault.jpg',
        durationSeconds: 1800,
        channelTitle: 'Ketema Online Academy',
        category: 'Mathematics',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: VideoPlayerScreen(
              video: hyphenVideo,
              forceDisablePlatformPlayerForTest: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Grade 9 Math Full Tutorial'), findsWidgets);
      expect(find.byTooltip('Fullscreen'), findsOneWidget);
      expect(find.byTooltip('Reload Video'), findsOneWidget);
      expect(find.byTooltip('Open in YouTube App'), findsOneWidget);
      expect(find.text('Unable to Play Video In-App'), findsNothing);
    });

    testWidgets('VideoPlayerScreen displays clear error and Open in YouTube for invalid YouTube link',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final invalidVideo = VideoModel(
        id: 12,
        title: 'Grade 11 Trigonometry Video Masterclass',
        description: 'Trigonometry lesson.',
        youtubeUrl: 'https://www.youtube.com/watch?v=trig_grade11',
        youtubeVideoId: '',
        thumbnailUrl: '',
        durationSeconds: 900,
        channelTitle: 'MoE',
        category: 'Mathematics',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: VideoPlayerScreen(
              video: invalidVideo,
              forceDisablePlatformPlayerForTest: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unable to Play Video In-App'), findsOneWidget);
      expect(find.textContaining('invalid or incomplete YouTube video link'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Open in YouTube'), findsOneWidget);
    });

    testWidgets('LessonPlayerScreen displays diagnostic fallback when direct MP4 returns HTML error',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final directLesson = LessonModel(
        id: 101,
        moduleId: 1,
        title: 'Direct MP4 Calculus Stream',
        content: 'Limits overview.',
        youtubeUrl: 'https://cdn.example.com/calculus.mp4',
        durationMinutes: 15,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: LessonPlayerScreen(
              lesson: directLesson,
              courseId: 1,
              forceDisablePlatformPlayerForTest: true,
              directMediaVerifier: (_) async => const DirectMediaCheckResult(
                isPlayable: false,
                errorMessage: 'This URL returned a web page instead of a direct MP4/HLS video file.',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unable to Play Video In-App'), findsOneWidget);
      expect(find.textContaining('returned a web page instead of a direct MP4/HLS'), findsOneWidget);
      expect(find.text('Open Externally'), findsOneWidget);
    });

    testWidgets('SubjectDetailScreen wires unit video lessons and Watch action in Learning Resources',
        (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final subject = CurriculumSubjectModel(
        id: 1,
        name: 'Mathematics (Grade 9)',
        code: 'MATH-G09',
        gradeLevel: 'Grade 9',
        stream: 'General Curriculum',
      );

      final mockDetail = {
        'id': 1,
        'name': 'Mathematics (Grade 9)',
        'grade_level': 'Grade 9',
        'stream': 'General Curriculum',
        'units': [
          {
            'id': 1,
            'unit_number': 1,
            'title': 'Further on Sets',
            'competencies': 'Set operations and Venn diagrams',
            'estimated_periods': 14,
            'lessons': [],
          },
        ],
        'resources': [
          {
            'id': 27,
            'title': 'Grade 9 Mathematics Unit 1 Part 1: Further on Sets',
            'author': 'Z Education Academy',
            'resource_type': 'Video Lecture',
            'resource_url': 'https://www.youtube.com/watch?v=EGfzBWLxct0',
            'verification_status': 'Verified Official',
            'quality_rating': 4.9,
            'publication_year': 2024,
          },
        ],
      };

      final mockVideo = VideoModel(
        id: 1,
        title: 'Grade 9 Mathematics Unit 1 Part 1: Further on Sets',
        description: 'Sets lesson',
        youtubeUrl: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
        youtubeVideoId: 'EGfzBWLxct0',
        thumbnailUrl: '',
        durationSeconds: 1320,
        channelTitle: 'Z Education Academy',
        category: 'Mathematics',
        gradeLevel: 'Grade 9',
        subject: 'Mathematics',
        unitTitle: 'Unit 1: Further on Sets',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            subjectDetailProvider(1).overrideWith((ref) => Future.value(mockDetail)),
            subjectUnitVideosProvider((gradeLevel: 'Grade 9', subjectName: 'Mathematics (Grade 9)'))
                .overrideWith((ref) => Future.value([mockVideo])),
          ],
          child: MaterialApp(
            home: SubjectDetailScreen(subject: subject),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unit 1 expanded displays linked video lessons
      expect(find.text('Unit Video Lessons (1)'), findsOneWidget);
      expect(find.text('Grade 9 Mathematics Unit 1 Part 1: Further on Sets'), findsOneWidget);

      // Learning Resources tab shows "Watch" button for Video Lecture
      await tester.tap(find.text('Learning Resources'));
      await tester.pumpAndSettle();
      expect(find.text('Watch'), findsOneWidget);
    });

    testWidgets('VideosScreen supports Grade 10 without streams, Grade 11-12 streams, 6 University depts & HTTP 502 Source honesty',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeVidRepo = _FakeVideoRepoV();
      final fakeLibRepo = _FakeLibRepoV();
      final student = UserAuthModel(
        id: 1,
        email: 's@smartlearn.ai',
        fullName: 'Abebe',
        role: 'student',
        isActive: true,
        isVerified: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeVidRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(student)),
          ],
          child: const MaterialApp(home: VideosScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Confirm Grade 9 Quick Filter chip is present alongside Grade 10–12 & University
      expect(find.widgetWithText(ChoiceChip, 'Grade 9'), findsOneWidget);

      // Switch to Grade 10 — confirms no stream filter shown & shows Grade 10 lesson without fake duration
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('hs_grade_selector')),
          matching: find.text('Grade 10'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1. Grade 10 Maths Unit 1 Functions and Relations Part 1'), findsOneWidget);
      expect(find.text('Natural Science'), findsNothing);
      expect(find.text('10m'), findsNothing);

      // Switch to Preparatory (11-12) — shows Natural Science / Social Science streams
      await tester.tap(find.text('Preparatory (11–12)'));
      await tester.pumpAndSettle();
      expect(find.text('Natural Science'), findsOneWidget);
      expect(find.text('Social Science'), findsOneWidget);
      expect(find.text('1. Grade 11 Physics Unit 1: Physics and Human Society (Part 1)'), findsOneWidget);

      // Switch to University / College — shows all 6 department tracks & MIT International Reference badge
      await tester.tap(find.text('University / College'));
      await tester.pumpAndSettle();
      expect(find.text('Computer Science (1)'), findsOneWidget);
      expect(find.text('Engineering (0)'), findsOneWidget);
      expect(find.text('Natural Sciences (1)'), findsOneWidget);
      expect(find.text('Business (0)'), findsOneWidget);
      expect(find.text('Social Sciences (0)'), findsOneWidget);
      expect(find.text('Health Sciences (0)'), findsOneWidget);
      expect(find.text('International Reference'), findsAtLeastNWidgets(1));

      // Switch to Sources & Platforms — shows Alpha Ethiopian Education & CIMC HTTP 502 Unavailable
      await tester.tap(find.text('Sources & Platforms'));
      await tester.pumpAndSettle();
      expect(find.text('Alpha Ethiopian Education'), findsOneWidget);
      expect(find.text('CIMC Education Ethiopia'), findsOneWidget);
      expect(find.text('Unavailable (HTTP 502)'), findsOneWidget);
    });

    testWidgets('VideoPlayerScreen enforces no-autoplay, transcript-honest Ask AI, and Continue in AI Tutor',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeVidRepo = _FakeVideoRepoV();
      final g10Lesson = fakeVidRepo._catalog[1]; // durationSeconds == null, hasTranscript == false

      await tester.pumpWidget(
        ProviderScope(
          overrides: [videoRepositoryProvider.overrideWithValue(fakeVidRepo)],
          child: MaterialApp(
            home: VideoPlayerScreen(
              video: g10Lesson,
              forceDisablePlatformPlayerForTest: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify no-autoplay (player widget autoPlay is false) & zero fake duration shown
      final adaptive = tester.widget<AdaptiveLessonPlayer>(find.byType(AdaptiveLessonPlayer));
      expect(adaptive.autoPlay, isFalse);
      expect(find.text('10m'), findsNothing);
      expect(find.byKey(const Key('video_no_transcript_banner')), findsOneWidget);

      // Ask AI Explain Concept calls backend & renders response
      await tester.tap(find.byKey(const Key('video_ai_explain_chip')));
      await tester.pumpAndSettle();
      expect(fakeVidRepo.askAiCalled, isTrue);
      expect(find.textContaining('Relations map inputs'), findsOneWidget);

      // Continue in AI Tutor navigates to AiTutorScreen seeded cleanly
      await tester.ensureVisible(find.byKey(const Key('video_open_in_ai_tutor_btn')));
      await tester.tap(find.byKey(const Key('video_open_in_ai_tutor_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(AiTutorScreen), findsOneWidget);
    });

    testWidgets('AdminVideoManagerScreen enforces RBAC, hides Grade 10 streams, and blocks private SSRF URLs',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeVidRepo = _FakeVideoRepoV();
      final fakeLibRepo = _FakeLibRepoV();
      final student = UserAuthModel(
        id: 10,
        email: 's@smartlearn.ai',
        fullName: 'Student',
        role: 'student',
        isActive: true,
        isVerified: true,
      );
      final teacher = UserAuthModel(
        id: 20,
        email: 't@smartlearn.ai',
        fullName: 'Teacher',
        role: 'teacher',
        isActive: true,
        isVerified: true,
      );
      final admin = UserAuthModel(
        id: 1,
        email: 'admin@smartlearn.ai',
        fullName: 'Admin',
        role: 'admin',
        isActive: true,
        isVerified: true,
      );

      // Student blocked
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeVidRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(student)),
          ],
          child: const MaterialApp(home: AdminVideoManagerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Administrator authorization is required to manage official course videos.'),
        findsOneWidget,
      );

      // Teacher ALSO blocked from modifying official course videos
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('teacher_blocked_scope'),
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeVidRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(teacher)),
          ],
          child: const MaterialApp(home: AdminVideoManagerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Administrator authorization is required to manage official course videos.'),
        findsOneWidget,
      );

      // Admin sees Grade 10 without Stream dropdown & tests SSRF private URL block
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('admin_scope'),
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeVidRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(admin)),
          ],
          child: const MaterialApp(home: AdminVideoManagerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stream (Grade 11–12)'), findsNothing);
      expect(find.byKey(const Key('admin_video_source_type_dropdown')), findsOneWidget);
      expect(find.byKey(const Key('admin_video_download_perm_dropdown')), findsOneWidget);

      final urlField = find.byKey(const Key('admin_video_url_field'));
      await tester.ensureVisible(urlField);
      await tester.enterText(urlField, 'http://127.0.0.1/secret.mp4');
      final validateBtn = find.byKey(const Key('admin_video_validate_btn'));
      await tester.ensureVisible(validateBtn);
      await tester.tap(validateBtn);
      await tester.pumpAndSettle();
      expect(fakeVidRepo.ssrfRejected, isTrue);
      expect(find.textContaining('Private or local network IP'), findsOneWidget);
    });

    testWidgets('Grade 9 Quick Filter filters Grade 9 videos and tapping a card opens VideoPlayerScreen',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeVidRepo = _FakeVideoRepoV();
      final fakeLibRepo = _FakeLibRepoV();
      final student = UserAuthModel(
        id: 1,
        email: 's@smartlearn.ai',
        fullName: 'Abebe',
        role: 'student',
        isActive: true,
        isVerified: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('g9_tap_play_scope'),
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeVidRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(student)),
          ],
          child: const MaterialApp(home: VideosScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Grade 9 quick filter chip
      final g9Chip = find.widgetWithText(ChoiceChip, 'Grade 9');
      expect(g9Chip, findsOneWidget);
      await tester.tap(g9Chip);
      await tester.pumpAndSettle();

      final g9Title = find.text('Grade 9 Mathematics Unit 1 Part 1: Further on Sets');
      expect(g9Title, findsOneWidget);

      // Tap the Grade 9 video card to open VideoPlayerScreen
      await tester.tap(g9Title);
      await tester.pumpAndSettle();

      expect(find.byType(VideoPlayerScreen), findsOneWidget);
      expect(find.byType(AdaptiveLessonPlayer), findsOneWidget);
      expect(find.text('Unable to Play Video In-App'), findsNothing);
    });

    test('YouTubeUtils resolves watch, playlist, direct MP4, backend_hosted, and rejects malformed IDs', () {
      final yt = YouTubeUtils.resolveSource(url: 'https://youtu.be/Mos-9dfoIbo');
      expect(yt.type, VideoSourceType.youtube);
      expect(yt.youtubeVideoId, 'Mos-9dfoIbo');

      final pl = YouTubeUtils.resolveSource(
        url: 'https://www.youtube.com/playlist?list=PL8dPuuaLjXtNlUrzyH5r6jN9ulIgZBpdo',
      );
      expect(pl.type, VideoSourceType.youtubePlaylist);
      expect(pl.playlistId, 'PL8dPuuaLjXtNlUrzyH5r6jN9ulIgZBpdo');

      final mp4 = YouTubeUtils.resolveSource(url: 'https://cdn.example.org/videos/lesson1.mp4');
      expect(mp4.type, VideoSourceType.directMedia);

      final hosted = YouTubeUtils.resolveSource(
        url: '/api/v1/videos/42/stream?token=abc',
        explicitSourceType: 'backend_hosted',
      );
      expect(hosted.type, VideoSourceType.backendHosted);

      final malformed = YouTubeUtils.resolveSource(url: 'https://www.youtube.com/watch?v=TOO_LONG_12CH');
      expect(malformed.type, VideoSourceType.invalid);
    });

    test('VideoDownloadService isolates private downloads per student and rejects YouTube', () async {
      final tempDir = await Directory.systemTemp.createTemp('smartlearn_dl_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dio = Dio()
        ..httpClientAdapter = _FakeBytesAdapter(Uint8List.fromList(utf8.encode('FAKE_MP4_STREAM_PAYLOAD')));

      final service = VideoDownloadService(
        baseDirectoryProvider: () async => tempDir,
        dio: dio,
      );

      final ytVideo = VideoModel(
        id: 1,
        title: 'YouTube Video',
        description: '',
        youtubeUrl: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
        youtubeVideoId: 'EGfzBWLxct0',
        sourceType: 'youtube',
        thumbnailUrl: '',
        channelTitle: 'YouTube',
        category: 'Math',
      );
      expect(VideoDownloadService.canDownloadVideo(ytVideo), isFalse);

      final directVideo = VideoModel(
        id: 77,
        title: 'Offline Math MP4',
        description: 'Hosted lecture',
        youtubeUrl: 'https://cdn.example.org/math77.mp4',
        sourceUrl: 'https://cdn.example.org/math77.mp4',
        sourceType: 'direct_media',
        youtubeVideoId: '',
        thumbnailUrl: '',
        channelTitle: 'SmartLearn Studio',
        category: 'Math',
        downloadPermission: 'all_authenticated',
        downloadAllowed: true,
      );
      const directPlayback = VideoPlaybackModel(
        videoId: 77,
        title: 'Offline Math MP4',
        sourceType: 'direct_media',
        provider: 'external',
        playbackUrl: 'https://cdn.example.org/math77.mp4',
        downloadPermission: 'all_authenticated',
        downloadAllowed: true,
        downloadUrl: 'https://cdn.example.org/math77.mp4',
      );

      final downloaded = await service.downloadVideo(
        studentId: 101,
        video: directVideo,
        playback: directPlayback,
      );
      expect(downloaded.studentId, 101);
      expect(await File(downloaded.filePath).exists(), isTrue);
      expect(await service.getStorageUsageBytes(101), greaterThan(0));

      // Student 101 sees it, Student 202 is strictly isolated
      expect(await service.getDownloadedVideo(101, 77), isNotNull);
      expect(await service.getDownloadedVideo(202, 77), isNull);
      expect(await service.listDownloadsForStudent(202), isEmpty);

      // Delete removes file cleanly
      expect(await service.deleteDownloadedVideo(101, 77), isTrue);
      expect(await service.getStorageUsageBytes(101), 0);
      expect(await service.getDownloadedVideo(101, 77), isNull);
    });

    testWidgets('AdaptiveLessonPlayer displays Desktop Fallback Card instead of blank screen', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdaptiveLessonPlayer(
              title: 'Desktop Test Video',
              url: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
              videoId: 'EGfzBWLxct0',
              forceUnsupportedDesktopForTest: true,
              builder: (_, playerWidget, __) => playerWidget,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('adaptive_player_desktop_fallback')), findsOneWidget);
      expect(find.byKey(const Key('desktop_open_externally_btn')), findsOneWidget);
      expect(find.textContaining('Embedded YouTube WebView is unavailable'), findsOneWidget);
    });

    testWidgets('VideoPlayerScreen shows connection error retry and resume state cleanly', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeRepo = _FakeVideoRepoV()
        ..failPlaybackConnection = true
        ..resumePositionOverride = 85;
      final fakeLibRepo = _FakeLibRepoV();
      final student = UserAuthModel(
        id: 1,
        email: 's@smartlearn.ai',
        fullName: 'Abebe',
        role: 'student',
        isActive: true,
        isVerified: true,
      );

      final sample = VideoModel(
        id: 1,
        title: 'Resume & Retry Video',
        description: 'Testing retry',
        youtubeUrl: 'https://www.youtube.com/watch?v=EGfzBWLxct0',
        youtubeVideoId: 'EGfzBWLxct0',
        thumbnailUrl: '',
        channelTitle: 'Z Academy',
        category: 'Math',
        currentPositionSeconds: 85,
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('retry_resume_scope'),
          overrides: [
            videoRepositoryProvider.overrideWithValue(fakeRepo),
            libraryRepositoryProvider.overrideWithValue(fakeLibRepo),
            authStateProvider.overrideWith((ref) => _StubAuthNotifierV(student)),
          ],
          child: MaterialApp(
            home: VideoPlayerScreen(
              video: sample,
              forceDisablePlatformPlayerForTest: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Connection error banner & Retry visible
      expect(find.byKey(const Key('video_playback_error_banner')), findsOneWidget);
      expect(find.byKey(const Key('video_playback_retry_btn')), findsOneWidget);
      // Resume indicator visible
      expect(find.textContaining('Last position: 01:25'), findsOneWidget);

      // Tap Retry after server recovers
      fakeRepo.failPlaybackConnection = false;
      await tester.tap(find.byKey(const Key('video_playback_retry_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_playback_error_banner')), findsNothing);

      // Mark complete syncs progress cleanly
      await tester.tap(find.byKey(const Key('video_mark_complete_btn')));
      await tester.pumpAndSettle();
      expect(fakeRepo.lastSyncedCompleted, isTrue);
    });
  });
}

class _FakeBytesAdapter implements HttpClientAdapter {
  final Uint8List _payload;
  _FakeBytesAdapter(this._payload);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      _payload,
      200,
      headers: {
        HttpHeaders.contentLengthHeader: ['${_payload.length}'],
        HttpHeaders.contentTypeHeader: ['video/mp4'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
