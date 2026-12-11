import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

final curriculumRepositoryProvider = Provider<CurriculumRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CurriculumRepository(apiClient);
});

class CurriculumGradeSummary {
  final int id;
  final String slug;
  final String name;
  final int gradeNumber;
  final String? description;
  final bool requiresStream;
  final int subjectsCount;
  final int publishedSubjectsCount;

  const CurriculumGradeSummary({
    required this.id,
    required this.slug,
    required this.name,
    required this.gradeNumber,
    this.description,
    this.requiresStream = false,
    this.subjectsCount = 0,
    this.publishedSubjectsCount = 0,
  });

  factory CurriculumGradeSummary.fromJson(Map<String, dynamic> json) {
    return CurriculumGradeSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      gradeNumber: (json['grade_number'] as num?)?.toInt() ?? 0,
      description: json['description']?.toString(),
      requiresStream: json['requires_stream'] == true,
      subjectsCount: (json['subjects_count'] as num?)?.toInt() ?? 0,
      publishedSubjectsCount: (json['published_subjects_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CurriculumStreamSummary {
  final int id;
  final String slug;
  final String name;
  final String? description;
  final String icon;
  final String accentColor;

  const CurriculumStreamSummary({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    this.icon = 'science',
    this.accentColor = '#0891B2',
  });

  factory CurriculumStreamSummary.fromJson(Map<String, dynamic> json) {
    return CurriculumStreamSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      icon: json['icon']?.toString() ?? 'science',
      accentColor: json['accent_color']?.toString() ?? '#0891B2',
    );
  }
}

class CurriculumVersionModel {
  final int id;
  final String versionCode;
  final String title;
  final String educationLevel;
  final String effectiveYear;
  final String status;
  final bool isDefault;
  final String? description;
  final int subjectsCount;

  const CurriculumVersionModel({
    required this.id,
    required this.versionCode,
    required this.title,
    this.educationLevel = 'Secondary & Preparatory (Grades 9-12)',
    this.effectiveYear = '2023/2024 - Present',
    this.status = 'Active',
    this.isDefault = false,
    this.description,
    this.subjectsCount = 0,
  });

  factory CurriculumVersionModel.fromJson(Map<String, dynamic> json) {
    return CurriculumVersionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      versionCode: json['version_code']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      educationLevel: json['education_level']?.toString() ?? 'Secondary & Preparatory (Grades 9-12)',
      effectiveYear: json['effective_year']?.toString() ?? '2023/2024 - Present',
      status: json['status']?.toString() ?? 'Active',
      isDefault: json['is_default'] == true,
      description: json['description']?.toString(),
      subjectsCount: (json['subjects_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CurriculumPracticeQuestion {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String? explanation;

  const CurriculumPracticeQuestion({
    required this.question,
    this.options = const [],
    this.correctIndex = 0,
    this.explanation,
  });

  factory CurriculumPracticeQuestion.fromJson(Map<String, dynamic> json) {
    return CurriculumPracticeQuestion(
      question: json['question']?.toString() ?? '',
      options: (json['options'] as List? ?? []).map((e) => e.toString()).toList(),
      correctIndex: (json['correct_index'] as num?)?.toInt() ?? 0,
      explanation: json['explanation']?.toString(),
    );
  }
}

class CurriculumSubjectModel {
  final int id;
  final String name;
  final String code;
  final String gradeLevel;
  final String stream;
  final String? description;
  final String? learningObjectives;
  final String? icon;
  final String colorHex;
  final int orderIndex;
  final int unitsCount;
  final int lessonsCount;
  final int resourcesCount;
  final int verifiedTextbooksCount;
  final int webResourcesCount;
  final int videosCount;
  final int quizzesCount;
  final bool hasApprovedContent;
  final double progressPercentage;
  final bool isEnrolled;
  final bool isCommon;
  final bool isPublished;
  final bool isArchived;
  final bool isOfficial;
  final String verificationStatus;
  final String? curriculumVersionCode;
  final String? curriculumVersionTitle;

  CurriculumSubjectModel({
    required this.id,
    required this.name,
    required this.code,
    required this.gradeLevel,
    required this.stream,
    this.description,
    this.learningObjectives,
    this.icon,
    this.colorHex = '#4338CA',
    this.orderIndex = 1,
    this.unitsCount = 0,
    this.lessonsCount = 0,
    this.resourcesCount = 0,
    this.verifiedTextbooksCount = 0,
    this.webResourcesCount = 0,
    this.videosCount = 0,
    this.quizzesCount = 0,
    this.hasApprovedContent = false,
    this.progressPercentage = 0.0,
    this.isEnrolled = false,
    this.isCommon = false,
    this.isPublished = true,
    this.isArchived = false,
    this.isOfficial = true,
    this.verificationStatus = 'Curriculum Catalog Mapped',
    this.curriculumVersionCode,
    this.curriculumVersionTitle,
  });

  factory CurriculumSubjectModel.fromJson(Map<String, dynamic> json) {
    final uCount = (json['units_count'] as num?)?.toInt() ?? 0;
    final lCount = (json['lessons_count'] as num?)?.toInt() ?? 0;
    final pdfCount = (json['verified_textbooks_count'] as num?)?.toInt() ?? 0;
    final vCount = (json['videos_count'] as num?)?.toInt() ?? 0;
    final qCount = (json['quizzes_count'] as num?)?.toInt() ?? 0;
    final wCount = (json['web_resources_count'] as num?)?.toInt() ?? 0;
    return CurriculumSubjectModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      gradeLevel: json['grade_level']?.toString() ?? '',
      stream: json['stream']?.toString() ?? 'General',
      description: json['description']?.toString(),
      learningObjectives: json['learning_objectives']?.toString(),
      icon: json['icon']?.toString(),
      colorHex: json['color_hex']?.toString() ?? '#4338CA',
      orderIndex: (json['order_index'] as num?)?.toInt() ?? 1,
      unitsCount: uCount,
      lessonsCount: lCount,
      resourcesCount: (json['resources_count'] as num?)?.toInt() ?? 0,
      verifiedTextbooksCount: pdfCount,
      webResourcesCount: wCount,
      videosCount: vCount,
      quizzesCount: qCount,
      hasApprovedContent: json['has_approved_content'] == true ||
          (uCount > 0 && lCount > 0) ||
          pdfCount > 0 ||
          vCount > 0 ||
          qCount > 0,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isEnrolled: json['is_enrolled'] == true,
      isCommon: json['is_common'] == true,
      isPublished: json['is_published'] != false,
      isArchived: json['is_archived'] == true,
      isOfficial: json['is_official'] != false,
      verificationStatus: json['verification_status']?.toString() ?? 'Curriculum Catalog Mapped',
      curriculumVersionCode: json['curriculum_version_code']?.toString(),
      curriculumVersionTitle: json['curriculum_version_title']?.toString(),
    );
  }
}

class CurriculumResourceModel {
  final int id;
  final int? subjectId;
  final int? unitId;
  final int? libraryResourceId;
  final String title;
  final String author;
  final String resourceType;
  final String resourceCategory; // direct_pdf, uploaded_pdf, textbook_webpage, external_website, video_lesson
  final String resourceUrl;
  final String? filePath;
  final double fileSizeMb;
  final String language;
  final String verificationStatus;
  final bool isVerified;
  final bool isPublished;
  final bool isArchived;
  final int? httpStatusCode;
  final bool hasFile;
  final String? fileUrl;
  final bool isDownloadPermitted;
  final int pagesCount;
  final int currentPage;
  final double progressPercentage;
  final String? edition;
  final double qualityRating;
  final int publicationYear;

  CurriculumResourceModel({
    required this.id,
    this.subjectId,
    this.unitId,
    this.libraryResourceId,
    required this.title,
    required this.author,
    required this.resourceType,
    this.resourceCategory = 'external_website',
    required this.resourceUrl,
    this.filePath,
    this.fileSizeMb = 0.0,
    this.language = 'en',
    this.verificationStatus = 'Pending Verification',
    this.isVerified = false,
    this.isPublished = true,
    this.isArchived = false,
    this.httpStatusCode,
    this.hasFile = false,
    this.fileUrl,
    this.isDownloadPermitted = true,
    this.pagesCount = 1,
    this.currentPage = 1,
    this.progressPercentage = 0.0,
    this.edition,
    this.qualityRating = 4.9,
    this.publicationYear = 2024,
  });

  bool get isPdfDocument =>
      resourceCategory == 'uploaded_pdf' ||
      resourceCategory == 'direct_pdf' ||
      hasFile ||
      resourceUrl.toLowerCase().endsWith('.pdf') ||
      resourceType.toLowerCase() == 'pdf';

  bool get isWebpage =>
      !isPdfDocument &&
      (resourceCategory == 'textbook_webpage' ||
          resourceCategory == 'external_website' ||
          resourceType.toLowerCase().contains('webpage') ||
          resourceType.toLowerCase().contains('website'));

  bool get isVideo =>
      resourceCategory == 'video_lesson' ||
      resourceType.toLowerCase().contains('video') ||
      resourceUrl.toLowerCase().contains('youtube.com') ||
      resourceUrl.toLowerCase().contains('youtu.be');

  LibraryResourceModel toLibraryResource({CurriculumSubjectModel? subject}) {
    final resolvedId = libraryResourceId ?? id;
    return LibraryResourceModel(
      id: resolvedId,
      title: title,
      author: author,
      edition: edition,
      language: language,
      publicationYear: publicationYear,
      categoryId: 1,
      categoryName: isPdfDocument ? 'Curriculum Textbook' : resourceType,
      gradeName: subject?.gradeLevel,
      streamName: subject?.stream,
      subjectName: subject?.name,
      resourceKind: isPdfDocument ? 'pdf' : 'url',
      resourceType: isPdfDocument ? 'TEXTBOOK' : 'WEBSITE',
      mimeType: isPdfDocument ? 'application/pdf' : 'text/html',
      hasFile: hasFile || (fileUrl ?? '').isNotEmpty,
      fileUrl: fileUrl,
      externalUrl: resourceUrl,
      fileSizeMb: fileSizeMb,
      pagesCount: pagesCount > 0 ? pagesCount : 1,
      isDownloadPermitted: isDownloadPermitted,
      isPublished: isPublished,
      isAuthorized: isVerified,
      verificationStatus: verificationStatus,
      currentPage: currentPage > 0 ? currentPage : 1,
      progressPercentage: progressPercentage,
    );
  }

  factory CurriculumResourceModel.fromJson(Map<String, dynamic> json) {
    final rType = json['resource_type']?.toString() ?? 'Resource';
    final rUrl = json['resource_url']?.toString() ?? '';
    final rawCat = json['resource_category']?.toString();
    final inferredCat = rawCat != null && rawCat.isNotEmpty
        ? rawCat
        : (rType.toLowerCase().contains('video') || rUrl.contains('youtube.com')
            ? 'video_lesson'
            : (rUrl.toLowerCase().endsWith('.pdf') ? 'direct_pdf' : 'external_website'));
    return CurriculumResourceModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      subjectId: (json['subject_id'] as num?)?.toInt(),
      unitId: (json['unit_id'] as num?)?.toInt(),
      libraryResourceId: (json['library_resource_id'] as num?)?.toInt(),
      title: json['title']?.toString() ?? 'Textbook',
      author: json['author']?.toString() ?? 'Ethiopian Ministry of Education',
      resourceType: rType,
      resourceCategory: inferredCat,
      resourceUrl: rUrl,
      filePath: json['file_path']?.toString(),
      fileSizeMb: (json['file_size_mb'] as num?)?.toDouble() ?? 0.0,
      language: json['language']?.toString() ?? 'en',
      verificationStatus: json['verification_status']?.toString() ?? 'Pending Verification',
      isVerified: json['is_verified'] == true,
      isPublished: json['is_published'] != false,
      isArchived: json['is_archived'] == true,
      httpStatusCode: (json['http_status_code'] as num?)?.toInt(),
      hasFile: json['has_file'] == true,
      fileUrl: json['file_url']?.toString(),
      isDownloadPermitted: json['is_download_permitted'] != false,
      pagesCount: (json['pages_count'] as num?)?.toInt() ?? 1,
      currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      edition: json['edition']?.toString(),
      qualityRating: (json['quality_rating'] as num?)?.toDouble() ?? 4.9,
      publicationYear: (json['publication_year'] as num?)?.toInt() ?? 2024,
    );
  }
}

class CurriculumVideoSummaryModel {
  final int id;
  final String title;
  final String? description;
  final String youtubeUrl;
  final String youtubeVideoId;
  final String sourceType;
  final String? thumbnailUrl;
  final int? durationSeconds;
  final String channelTitle;
  final String? gradeLevel;
  final String? subject;
  final String? unitTitle;
  final int? unitId;
  final String language;
  final bool isVerified;

  const CurriculumVideoSummaryModel({
    required this.id,
    required this.title,
    this.description,
    required this.youtubeUrl,
    this.youtubeVideoId = '',
    this.sourceType = 'youtube',
    this.thumbnailUrl,
    this.durationSeconds,
    this.channelTitle = 'SmartLearn Academy',
    this.gradeLevel,
    this.subject,
    this.unitTitle,
    this.unitId,
    this.language = 'English',
    this.isVerified = true,
  });

  factory CurriculumVideoSummaryModel.fromJson(Map<String, dynamic> json) {
    return CurriculumVideoSummaryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      youtubeUrl: json['youtube_url']?.toString() ?? '',
      youtubeVideoId: json['youtube_video_id']?.toString() ?? '',
      sourceType: json['source_type']?.toString() ?? 'youtube',
      thumbnailUrl: json['thumbnail_url']?.toString(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
      channelTitle: json['channel_title']?.toString() ?? 'SmartLearn Academy',
      gradeLevel: json['grade_level']?.toString(),
      subject: json['subject']?.toString(),
      unitTitle: json['unit_title']?.toString(),
      unitId: (json['unit_id'] as num?)?.toInt(),
      language: json['language']?.toString() ?? 'English',
      isVerified: json['is_verified'] != false,
    );
  }
}

class CurriculumQuizSummaryModel {
  final int id;
  final String title;
  final String? topic;
  final String difficulty;
  final int timeLimitMinutes;
  final double passPercentage;
  final int maxAttempts;
  final int questionsCount;
  final String status;
  final bool isPublished;
  final int? curriculumSubjectId;
  final int? curriculumUnitId;

  const CurriculumQuizSummaryModel({
    required this.id,
    required this.title,
    this.topic,
    this.difficulty = 'medium',
    this.timeLimitMinutes = 15,
    this.passPercentage = 70.0,
    this.maxAttempts = 1,
    this.questionsCount = 0,
    this.status = 'published',
    this.isPublished = true,
    this.curriculumSubjectId,
    this.curriculumUnitId,
  });

  factory CurriculumQuizSummaryModel.fromJson(Map<String, dynamic> json) {
    return CurriculumQuizSummaryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      topic: json['topic']?.toString(),
      difficulty: json['difficulty']?.toString() ?? 'medium',
      timeLimitMinutes: (json['time_limit_minutes'] as num?)?.toInt() ?? 15,
      passPercentage: (json['pass_percentage'] as num?)?.toDouble() ?? 70.0,
      maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 1,
      questionsCount: (json['questions_count'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'published',
      isPublished: json['is_published'] != false,
      curriculumSubjectId: (json['curriculum_subject_id'] as num?)?.toInt(),
      curriculumUnitId: (json['curriculum_unit_id'] as num?)?.toInt(),
    );
  }
}

class CurriculumLessonModel {
  final int id;
  final int unitId;
  final int lessonNumber;
  final String title;
  final String? contentSummary;
  final String? contentBody;
  final String? keyConcepts;
  final String? learningOutcomes;
  final String? textbookPages;
  final List<CurriculumPracticeQuestion> practiceQuestions;
  final int? videoId;
  final int? resourceId;
  final int? libraryResourceId;
  final int? quizId;
  final int estimatedMinutes;
  final bool isPublished;
  final bool isArchived;
  final bool isCompleted;
  final int watchedSeconds;
  final int lastPositionSeconds;
  final int? prevLessonId;
  final int? nextLessonId;
  final CurriculumResourceModel? linkedResource;
  final CurriculumVideoSummaryModel? linkedVideo;
  final CurriculumQuizSummaryModel? linkedQuiz;

  CurriculumLessonModel({
    required this.id,
    this.unitId = 0,
    required this.lessonNumber,
    required this.title,
    this.contentSummary,
    this.contentBody,
    this.keyConcepts,
    this.learningOutcomes,
    this.textbookPages,
    this.practiceQuestions = const [],
    this.videoId,
    this.resourceId,
    this.libraryResourceId,
    this.quizId,
    this.estimatedMinutes = 20,
    this.isPublished = true,
    this.isArchived = false,
    this.isCompleted = false,
    this.watchedSeconds = 0,
    this.lastPositionSeconds = 0,
    this.prevLessonId,
    this.nextLessonId,
    this.linkedResource,
    this.linkedVideo,
    this.linkedQuiz,
  });

  factory CurriculumLessonModel.fromJson(Map<String, dynamic> json) {
    return CurriculumLessonModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      unitId: (json['unit_id'] as num?)?.toInt() ?? 0,
      lessonNumber: (json['lesson_number'] as num?)?.toInt() ?? 1,
      title: json['title']?.toString() ?? '',
      contentSummary: json['content_summary']?.toString(),
      contentBody: json['content_body']?.toString(),
      keyConcepts: json['key_concepts']?.toString(),
      learningOutcomes: json['learning_outcomes']?.toString(),
      textbookPages: json['textbook_pages']?.toString(),
      practiceQuestions: (json['practice_questions'] as List? ?? [])
          .map((e) => CurriculumPracticeQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      videoId: (json['video_id'] as num?)?.toInt(),
      resourceId: (json['resource_id'] as num?)?.toInt(),
      libraryResourceId: (json['library_resource_id'] as num?)?.toInt(),
      quizId: (json['quiz_id'] as num?)?.toInt(),
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 20,
      isPublished: json['is_published'] != false,
      isArchived: json['is_archived'] == true,
      isCompleted: json['is_completed'] == true,
      watchedSeconds: (json['watched_seconds'] as num?)?.toInt() ?? 0,
      lastPositionSeconds: (json['last_position_seconds'] as num?)?.toInt() ?? 0,
      prevLessonId: (json['prev_lesson_id'] as num?)?.toInt(),
      nextLessonId: (json['next_lesson_id'] as num?)?.toInt(),
      linkedResource: json['linked_resource'] is Map
          ? CurriculumResourceModel.fromJson(Map<String, dynamic>.from(json['linked_resource'] as Map))
          : null,
      linkedVideo: json['linked_video'] is Map
          ? CurriculumVideoSummaryModel.fromJson(Map<String, dynamic>.from(json['linked_video'] as Map))
          : null,
      linkedQuiz: json['linked_quiz'] is Map
          ? CurriculumQuizSummaryModel.fromJson(Map<String, dynamic>.from(json['linked_quiz'] as Map))
          : null,
    );
  }
}

class CurriculumUnitModel {
  final int id;
  final int subjectId;
  final int unitNumber;
  final String title;
  final String? description;
  final String? learningObjectives;
  final String? competencies;
  final String? textbookChapter;
  final String? textbookPageRange;
  final int estimatedPeriods;
  final int completedLessonsCount;
  final bool isPublished;
  final bool isArchived;
  final List<CurriculumLessonModel> lessons;
  final List<CurriculumResourceModel> resources;
  final List<CurriculumVideoSummaryModel> videos;
  final List<CurriculumQuizSummaryModel> quizzes;

  CurriculumUnitModel({
    required this.id,
    this.subjectId = 0,
    required this.unitNumber,
    required this.title,
    this.description,
    this.learningObjectives,
    this.competencies,
    this.textbookChapter,
    this.textbookPageRange,
    this.estimatedPeriods = 12,
    this.completedLessonsCount = 0,
    this.isPublished = true,
    this.isArchived = false,
    this.lessons = const [],
    this.resources = const [],
    this.videos = const [],
    this.quizzes = const [],
  });

  factory CurriculumUnitModel.fromJson(Map<String, dynamic> json) {
    final rawLessons = json['lessons'] as List? ?? [];
    final rawResources = json['resources'] as List? ?? [];
    final rawVideos = json['videos'] as List? ?? [];
    final rawQuizzes = json['quizzes'] as List? ?? [];
    return CurriculumUnitModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      subjectId: (json['subject_id'] as num?)?.toInt() ?? 0,
      unitNumber: (json['unit_number'] as num?)?.toInt() ?? 1,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      learningObjectives: json['learning_objectives']?.toString(),
      competencies: json['competencies']?.toString(),
      textbookChapter: json['textbook_chapter']?.toString(),
      textbookPageRange: json['textbook_page_range']?.toString(),
      estimatedPeriods: (json['estimated_periods'] as num?)?.toInt() ?? 12,
      completedLessonsCount: (json['completed_lessons_count'] as num?)?.toInt() ?? 0,
      isPublished: json['is_published'] != false,
      isArchived: json['is_archived'] == true,
      lessons: rawLessons.map((l) => CurriculumLessonModel.fromJson(Map<String, dynamic>.from(l as Map))).toList(),
      resources: rawResources.map((r) => CurriculumResourceModel.fromJson(Map<String, dynamic>.from(r as Map))).toList(),
      videos: rawVideos.map((v) => CurriculumVideoSummaryModel.fromJson(Map<String, dynamic>.from(v as Map))).toList(),
      quizzes: rawQuizzes.map((q) => CurriculumQuizSummaryModel.fromJson(Map<String, dynamic>.from(q as Map))).toList(),
    );
  }
}

class CurriculumContinueItem {
  final String itemType; // lesson, textbook, subject
  final int subjectId;
  final String subjectName;
  final String gradeLevel;
  final String stream;
  final int? unitId;
  final String? unitTitle;
  final int? lessonId;
  final int? libraryResourceId;
  final String title;
  final String subtitle;
  final double progressPercentage;

  const CurriculumContinueItem({
    required this.itemType,
    required this.subjectId,
    required this.subjectName,
    required this.gradeLevel,
    this.stream = 'General',
    this.unitId,
    this.unitTitle,
    this.lessonId,
    this.libraryResourceId,
    required this.title,
    required this.subtitle,
    this.progressPercentage = 0.0,
  });

  factory CurriculumContinueItem.fromJson(Map<String, dynamic> json) {
    return CurriculumContinueItem(
      itemType: json['item_type']?.toString() ?? 'subject',
      subjectId: (json['subject_id'] as num?)?.toInt() ?? 0,
      subjectName: json['subject_name']?.toString() ?? '',
      gradeLevel: json['grade_level']?.toString() ?? '',
      stream: json['stream']?.toString() ?? 'General',
      unitId: (json['unit_id'] as num?)?.toInt(),
      unitTitle: json['unit_title']?.toString(),
      lessonId: (json['lesson_id'] as num?)?.toInt(),
      libraryResourceId: (json['library_resource_id'] as num?)?.toInt(),
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class UniversityCourseModel {
  final int id;
  final String courseCode;
  final String courseTitle;
  final double creditHours;
  final int yearLevel;
  final int semester;
  final String? prerequisites;
  final String? courseDescription;
  final bool isCommonCourse;

  UniversityCourseModel({
    required this.id,
    required this.courseCode,
    required this.courseTitle,
    required this.creditHours,
    required this.yearLevel,
    required this.semester,
    this.prerequisites,
    this.courseDescription,
    this.isCommonCourse = false,
  });

  factory UniversityCourseModel.fromJson(Map<String, dynamic> json) {
    return UniversityCourseModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      courseCode: json['course_code']?.toString() ?? '',
      courseTitle: json['course_title']?.toString() ?? '',
      creditHours: (json['credit_hours'] as num?)?.toDouble() ?? 3.0,
      yearLevel: (json['year_level'] as num?)?.toInt() ?? 1,
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      prerequisites: json['prerequisites']?.toString(),
      courseDescription: json['course_description']?.toString(),
      isCommonCourse: json['is_common_course'] == true,
    );
  }
}

class UnifiedSearchResultModel {
  final int id;
  final String category;
  final String title;
  final String subtitle;
  final String? badge;
  final String? gradeOrLevel;
  final String targetType;
  final int targetId;
  final int? parentId;

  UnifiedSearchResultModel({
    required this.id,
    required this.category,
    required this.title,
    required this.subtitle,
    this.badge,
    this.gradeOrLevel,
    required this.targetType,
    required this.targetId,
    this.parentId,
  });

  factory UnifiedSearchResultModel.fromJson(Map<String, dynamic> json) {
    return UnifiedSearchResultModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      category: json['category']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      badge: json['badge']?.toString(),
      gradeOrLevel: json['grade_or_level']?.toString(),
      targetType: json['target_type']?.toString() ?? 'subject',
      targetId: (json['target_id'] as num?)?.toInt() ?? 0,
      parentId: (json['parent_id'] as num?)?.toInt(),
    );
  }
}

class TvetSectorModel {
  final String id;
  final String title;
  final String icon;
  final String description;
  final List<String> qualifications;
  final List<String> programs;

  TvetSectorModel({
    required this.id,
    required this.title,
    required this.icon,
    required this.description,
    required this.qualifications,
    required this.programs,
  });

  factory TvetSectorModel.fromJson(Map<String, dynamic> json) {
    return TvetSectorModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      icon: json['icon']?.toString() ?? 'computer',
      description: json['description']?.toString() ?? '',
      qualifications: List<String>.from(json['qualifications'] ?? []),
      programs: List<String>.from(json['programs'] ?? []),
    );
  }
}

class SubjectEnrollmentStatusModel {
  final bool isEnrolled;
  final bool isCompleted;
  final double progressPercentage;

  SubjectEnrollmentStatusModel({
    required this.isEnrolled,
    this.isCompleted = false,
    this.progressPercentage = 0.0,
  });

  factory SubjectEnrollmentStatusModel.fromJson(Map<String, dynamic> json) {
    return SubjectEnrollmentStatusModel(
      isEnrolled: json['is_enrolled'] == true,
      isCompleted: json['is_completed'] == true,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CurriculumCoverageSubjectItem {
  final int subjectId;
  final String code;
  final String name;
  final String gradeLevel;
  final String stream;
  final bool isCommon;
  final bool isPublished;
  final int unitsCount;
  final int lessonsCount;
  final int verifiedTextbooksCount;
  final int webResourcesCount;
  final int videosCount;
  final int quizzesCount;
  final int brokenLinksCount;
  final List<String> missingItems;

  const CurriculumCoverageSubjectItem({
    required this.subjectId,
    required this.code,
    required this.name,
    required this.gradeLevel,
    required this.stream,
    this.isCommon = false,
    this.isPublished = true,
    this.unitsCount = 0,
    this.lessonsCount = 0,
    this.verifiedTextbooksCount = 0,
    this.webResourcesCount = 0,
    this.videosCount = 0,
    this.quizzesCount = 0,
    this.brokenLinksCount = 0,
    this.missingItems = const [],
  });

  factory CurriculumCoverageSubjectItem.fromJson(Map<String, dynamic> json) {
    return CurriculumCoverageSubjectItem(
      subjectId: (json['subject_id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      gradeLevel: json['grade_level']?.toString() ?? '',
      stream: json['stream']?.toString() ?? 'General',
      isCommon: json['is_common'] == true,
      isPublished: json['is_published'] != false,
      unitsCount: (json['units_count'] as num?)?.toInt() ?? 0,
      lessonsCount: (json['lessons_count'] as num?)?.toInt() ?? 0,
      verifiedTextbooksCount: (json['verified_textbooks_count'] as num?)?.toInt() ?? 0,
      webResourcesCount: (json['web_resources_count'] as num?)?.toInt() ?? 0,
      videosCount: (json['videos_count'] as num?)?.toInt() ?? 0,
      quizzesCount: (json['quizzes_count'] as num?)?.toInt() ?? 0,
      brokenLinksCount: (json['broken_links_count'] as num?)?.toInt() ?? 0,
      missingItems: (json['missing_items'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class CurriculumCoverageReport {
  final int totalSubjects;
  final int subjectsWithUnits;
  final int subjectsWithLessons;
  final int subjectsWithVerifiedTextbooks;
  final int subjectsWithVideos;
  final int subjectsWithQuizzes;
  final int brokenLinksTotal;
  final Map<String, List<CurriculumCoverageSubjectItem>> groups;
  final List<CurriculumCoverageSubjectItem> items;

  const CurriculumCoverageReport({
    required this.totalSubjects,
    this.subjectsWithUnits = 0,
    this.subjectsWithLessons = 0,
    this.subjectsWithVerifiedTextbooks = 0,
    this.subjectsWithVideos = 0,
    this.subjectsWithQuizzes = 0,
    this.brokenLinksTotal = 0,
    this.groups = const {},
    this.items = const [],
  });

  factory CurriculumCoverageReport.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['groups'] as Map? ?? {};
    final parsedGroups = <String, List<CurriculumCoverageSubjectItem>>{};
    rawGroups.forEach((k, v) {
      if (v is List) {
        parsedGroups[k.toString()] = v
            .map((e) => CurriculumCoverageSubjectItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    });
    return CurriculumCoverageReport(
      totalSubjects: (json['total_subjects'] as num?)?.toInt() ?? 0,
      subjectsWithUnits: (json['subjects_with_units'] as num?)?.toInt() ?? 0,
      subjectsWithLessons: (json['subjects_with_lessons'] as num?)?.toInt() ?? 0,
      subjectsWithVerifiedTextbooks: (json['subjects_with_verified_textbooks'] as num?)?.toInt() ?? 0,
      subjectsWithVideos: (json['subjects_with_videos'] as num?)?.toInt() ?? 0,
      subjectsWithQuizzes: (json['subjects_with_quizzes'] as num?)?.toInt() ?? 0,
      brokenLinksTotal: (json['broken_links_total'] as num?)?.toInt() ?? 0,
      groups: parsedGroups,
      items: (json['items'] as List? ?? [])
          .map((e) => CurriculumCoverageSubjectItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class VerifyUrlResultModel {
  final bool isValid;
  final bool isPdf;
  final int? httpStatusCode;
  final String? mimeType;
  final int? pagesCount;
  final int? fileSizeBytes;
  final String finalUrl;
  final String? error;

  const VerifyUrlResultModel({
    required this.isValid,
    required this.isPdf,
    this.httpStatusCode,
    this.mimeType,
    this.pagesCount,
    this.fileSizeBytes,
    required this.finalUrl,
    this.error,
  });

  factory VerifyUrlResultModel.fromJson(Map<String, dynamic> json) {
    return VerifyUrlResultModel(
      isValid: json['is_valid'] == true,
      isPdf: json['is_pdf'] == true,
      httpStatusCode: (json['http_status_code'] as num?)?.toInt(),
      mimeType: json['mime_type']?.toString(),
      pagesCount: (json['pages_count'] as num?)?.toInt(),
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt(),
      finalUrl: json['final_url']?.toString() ?? '',
      error: json['error']?.toString(),
    );
  }
}

class CurriculumAuditLogItem {
  final int id;
  final String action;
  final String targetType;
  final int? targetId;
  final String? actorEmail;
  final String? reason;
  final Map<String, dynamic>? metadata;
  final String? createdAt;

  const CurriculumAuditLogItem({
    required this.id,
    required this.action,
    required this.targetType,
    this.targetId,
    this.actorEmail,
    this.reason,
    this.metadata,
    this.createdAt,
  });

  factory CurriculumAuditLogItem.fromJson(Map<String, dynamic> json) {
    return CurriculumAuditLogItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      action: json['action']?.toString() ?? '',
      targetType: json['target_type']?.toString() ?? '',
      targetId: (json['target_id'] as num?)?.toInt(),
      actorEmail: json['actor_email']?.toString(),
      reason: json['reason']?.toString(),
      metadata: json['metadata'] is Map ? Map<String, dynamic>.from(json['metadata'] as Map) : null,
      createdAt: json['created_at']?.toString(),
    );
  }
}

class CurriculumRepository {
  final ApiClient _apiClient;

  CurriculumRepository(this._apiClient);

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) {
      return data['detail'].toString();
    }
    return e.message ?? fallback;
  }

  Future<List<CurriculumGradeSummary>> getGrades() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/grades');
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumGradeSummary.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load curriculum grades.'));
    }
  }

  Future<List<CurriculumStreamSummary>> getStreams() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/streams');
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumStreamSummary.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load curriculum streams.'));
    }
  }

  Future<List<CurriculumVersionModel>> getVersions() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/versions');
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumVersionModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load curriculum versions.'));
    }
  }

  Future<List<CurriculumSubjectModel>> getSubjects({
    String? gradeLevel,
    String? stream,
    String? search,
    bool hasContentOnly = false,
  }) async {
    try {
      final sendStream = (gradeLevel == null || gradeLevel == 'Grade 11' || gradeLevel == 'Grade 12') ? stream : null;
      final res = await _apiClient.dio.get('/curriculum/subjects', queryParameters: {
        if (gradeLevel != null && gradeLevel.isNotEmpty) 'grade_level': gradeLevel,
        if (sendStream != null && sendStream.isNotEmpty) 'stream': sendStream,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (hasContentOnly) 'has_content_only': true,
      });
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumSubjectModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load Ethiopian curriculum subjects.'));
    }
  }

  Future<Map<String, dynamic>> getSubjectDetail(int subjectId, {bool includeUnpublished = false}) async {
    try {
      final res = await _apiClient.dio.get(
        '/curriculum/subjects/$subjectId',
        queryParameters: {if (includeUnpublished) 'include_unpublished': true},
      );
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data as Map);
      }
      throw Exception('Invalid subject detail response.');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load subject overview.'));
    }
  }

  Future<CurriculumLessonModel> getLessonDetail(int lessonId) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/lessons/$lessonId');
      return CurriculumLessonModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load lesson content.'));
    }
  }

  Future<List<CurriculumContinueItem>> getContinueLearning() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/continue-learning');
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumContinueItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<List<UniversityCourseModel>> getUniversityCourses({int? yearLevel}) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/universities/programs/1/courses', queryParameters: {
        if (yearLevel != null) 'year_level': yearLevel,
      });
      if (res.data is List) {
        return (res.data as List)
            .map((e) => UniversityCourseModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<UnifiedSearchResultModel>> searchCurriculum(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final res = await _apiClient.dio.get('/curriculum/search', queryParameters: {
        'q': query.trim(),
      });
      if (res.data is Map && res.data['results'] is List) {
        return (res.data['results'] as List)
            .map((e) => UnifiedSearchResultModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<TvetSectorModel>> getTvetSectors() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/tvet/sectors');
      if (res.data is List) {
        return (res.data as List)
            .map((e) => TvetSectorModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<SubjectEnrollmentStatusModel> getSubjectEnrollmentStatus(int subjectId) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/subjects/$subjectId/enrollment');
      if (res.data is Map) {
        return SubjectEnrollmentStatusModel.fromJson(Map<String, dynamic>.from(res.data as Map));
      }
    } catch (_) {}
    return SubjectEnrollmentStatusModel(isEnrolled: false);
  }

  Future<bool> enrollInSubject(int subjectId) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/subjects/$subjectId/enroll');
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  Future<SubjectEnrollmentStatusModel> getUniversityCourseEnrollment(int courseId) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/universities/courses/$courseId/enrollment');
      if (res.data is Map) {
        return SubjectEnrollmentStatusModel.fromJson(Map<String, dynamic>.from(res.data as Map));
      }
    } catch (_) {}
    return SubjectEnrollmentStatusModel(isEnrolled: false);
  }

  Future<bool> enrollInUniversityCourse(int courseId) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/universities/courses/$courseId/enroll');
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  Future<bool> recordCurriculumLessonProgress(
    int lessonId, {
    bool isCompleted = true,
    int watchedSeconds = 0,
    int lastPositionSeconds = 0,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/lessons/$lessonId/progress', data: {
        'is_completed': isCompleted,
        'watched_seconds': watchedSeconds,
        'last_position_seconds': lastPositionSeconds,
      });
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getMyEnrollments() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/my-enrollments');
      if (res.data is List) {
        return List<Map<String, dynamic>>.from(res.data as List);
      }
    } catch (_) {}
    return [];
  }

  // ==========================================
  // ADMIN CURRICULUM MANAGER APIs
  // ==========================================

  Future<CurriculumCoverageReport> adminGetCoverageReport() async {
    try {
      final res = await _apiClient.dio.get('/curriculum/admin/coverage-report');
      return CurriculumCoverageReport.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not load curriculum coverage report.'));
    }
  }

  Future<List<CurriculumSubjectModel>> adminListSubjects({
    String? gradeLevel,
    String? stream,
  }) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/admin/subjects', queryParameters: {
        if (gradeLevel != null && gradeLevel.isNotEmpty) 'grade_level': gradeLevel,
        if (stream != null && stream.isNotEmpty) 'stream': stream,
      });
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumSubjectModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not list curriculum subjects.'));
    }
  }

  Future<CurriculumVersionModel> adminCreateVersion({
    required String versionCode,
    required String title,
    String educationLevel = 'Secondary & Preparatory (Grades 9-12)',
    String effectiveYear = '2023/2024 - Present',
    bool isDefault = false,
    String? description,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/versions', data: {
        'version_code': versionCode,
        'title': title,
        'education_level': educationLevel,
        'effective_year': effectiveYear,
        'is_default': isDefault,
        if (description != null) 'description': description,
      });
      return CurriculumVersionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create curriculum version.'));
    }
  }

  Future<CurriculumVersionModel> adminSetDefaultVersion(int versionId) async {
    try {
      final res = await _apiClient.dio.patch('/curriculum/admin/versions/$versionId', data: {
        'is_default': true,
        'status': 'Active',
      });
      return CurriculumVersionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update curriculum version.'));
    }
  }

  Future<CurriculumSubjectModel> adminCreateSubject({
    required String name,
    required String code,
    required String gradeLevel,
    required String stream,
    int? curriculumVersionId,
    String? description,
    String? learningObjectives,
    bool isCommon = false,
    bool isPublished = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/subjects', data: {
        'name': name,
        'code': code,
        'grade_level': gradeLevel,
        'stream': stream,
        if (curriculumVersionId != null) 'curriculum_version_id': curriculumVersionId,
        if (description != null) 'description': description,
        if (learningObjectives != null) 'learning_objectives': learningObjectives,
        'is_common': isCommon,
        'is_published': isPublished,
      });
      return CurriculumSubjectModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create subject.'));
    }
  }

  Future<CurriculumSubjectModel> adminUpdateSubject(
    int subjectId,
    Map<String, dynamic> patch,
  ) async {
    try {
      final res = await _apiClient.dio.patch('/curriculum/admin/subjects/$subjectId', data: patch);
      return CurriculumSubjectModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update subject.'));
    }
  }

  Future<void> adminReorderSubjects(List<int> orderedIds) async {
    try {
      await _apiClient.dio.post('/curriculum/admin/subjects/reorder', data: {'ordered_ids': orderedIds});
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not reorder subjects.'));
    }
  }

  Future<CurriculumUnitModel> adminCreateUnit({
    required int subjectId,
    required int unitNumber,
    required String title,
    String? description,
    String? learningObjectives,
    String? textbookChapter,
    String? textbookPageRange,
    int estimatedPeriods = 12,
    bool isPublished = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/subjects/$subjectId/units', data: {
        'unit_number': unitNumber,
        'title': title,
        if (description != null) 'description': description,
        if (learningObjectives != null) 'learning_objectives': learningObjectives,
        if (textbookChapter != null) 'textbook_chapter': textbookChapter,
        if (textbookPageRange != null) 'textbook_page_range': textbookPageRange,
        'estimated_periods': estimatedPeriods,
        'is_published': isPublished,
      });
      return CurriculumUnitModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create unit.'));
    }
  }

  Future<CurriculumUnitModel> adminUpdateUnit(int unitId, Map<String, dynamic> patch) async {
    try {
      final res = await _apiClient.dio.patch('/curriculum/admin/units/$unitId', data: patch);
      return CurriculumUnitModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update unit.'));
    }
  }

  Future<void> adminReorderUnits(int subjectId, List<int> orderedIds) async {
    try {
      await _apiClient.dio.post('/curriculum/admin/subjects/$subjectId/units/reorder', data: {'ordered_ids': orderedIds});
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not reorder units.'));
    }
  }

  Future<CurriculumLessonModel> adminCreateLesson({
    required int unitId,
    required int lessonNumber,
    required String title,
    String? contentSummary,
    String? contentBody,
    String? keyConcepts,
    String? learningOutcomes,
    String? textbookPages,
    int estimatedMinutes = 20,
    bool isPublished = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/units/$unitId/lessons', data: {
        'lesson_number': lessonNumber,
        'title': title,
        if (contentSummary != null) 'content_summary': contentSummary,
        if (contentBody != null) 'content_body': contentBody,
        if (keyConcepts != null) 'key_concepts': keyConcepts,
        if (learningOutcomes != null) 'learning_outcomes': learningOutcomes,
        if (textbookPages != null) 'textbook_pages': textbookPages,
        'estimated_minutes': estimatedMinutes,
        'is_published': isPublished,
      });
      return CurriculumLessonModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create lesson.'));
    }
  }

  Future<CurriculumLessonModel> adminUpdateLesson(int lessonId, Map<String, dynamic> patch) async {
    try {
      final res = await _apiClient.dio.patch('/curriculum/admin/lessons/$lessonId', data: patch);
      return CurriculumLessonModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update lesson.'));
    }
  }

  Future<void> adminReorderLessons(int unitId, List<int> orderedIds) async {
    try {
      await _apiClient.dio.post('/curriculum/admin/units/$unitId/lessons/reorder', data: {'ordered_ids': orderedIds});
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not reorder lessons.'));
    }
  }

  Future<VerifyUrlResultModel> adminVerifyResourceUrl(
    String url, {
    String expectedCategory = 'direct_pdf',
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/resources/verify-url', data: {
        'url': url.trim(),
        'expected_category': expectedCategory,
      });
      return VerifyUrlResultModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'URL verification failed.'));
    }
  }

  Future<CurriculumResourceModel> adminAddDirectPdf({
    required int subjectId,
    required String title,
    required String resourceUrl,
    int? unitId,
    String author = 'Ethiopian Ministry of Education',
    String edition = '2023 MoE Edition',
    bool importToServer = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/resources/direct-pdf', data: {
        'subject_id': subjectId,
        if (unitId != null) 'unit_id': unitId,
        'title': title.trim(),
        'author': author.trim(),
        'edition': edition.trim(),
        'resource_url': resourceUrl.trim(),
        'import_to_server': importToServer,
        'is_download_permitted': true,
        'is_published': true,
      });
      return CurriculumResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not verify and attach PDF URL.'));
    }
  }

  Future<CurriculumResourceModel> adminUploadPdfFile({
    required int subjectId,
    required String title,
    required String filePath,
    required String filename,
    int? unitId,
    String author = 'Ethiopian Ministry of Education',
    String edition = '2023 MoE Edition',
  }) async {
    try {
      final form = FormData.fromMap({
        'subject_id': subjectId,
        if (unitId != null) 'unit_id': unitId,
        'title': title.trim(),
        'author': author.trim(),
        'edition': edition.trim(),
        'file': await MultipartFile.fromFile(filePath, filename: filename),
      });
      final res = await _apiClient.dio.post('/curriculum/admin/resources/upload', data: form);
      return CurriculumResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not upload PDF file.'));
    }
  }

  Future<CurriculumResourceModel> adminAddWebResource({
    required int subjectId,
    required String title,
    required String resourceUrl,
    String resourceCategory = 'textbook_webpage',
    int? unitId,
    String author = 'Ethiopian Ministry of Education',
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/resources/webpage', data: {
        'subject_id': subjectId,
        if (unitId != null) 'unit_id': unitId,
        'title': title.trim(),
        'author': author.trim(),
        'resource_category': resourceCategory,
        'resource_url': resourceUrl.trim(),
        'verify_reachability': true,
        'is_published': true,
      });
      return CurriculumResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not save web link.'));
    }
  }

  Future<CurriculumResourceModel> adminReverifyResource(int resourceId) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/resources/$resourceId/verify');
      return CurriculumResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not re-verify resource link.'));
    }
  }

  Future<CurriculumResourceModel> adminReplaceResource(
    int resourceId, {
    String? newTitle,
    String? newUrl,
    bool archiveOld = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/resources/$resourceId/replace', data: {
        if (newTitle != null) 'new_title': newTitle.trim(),
        if (newUrl != null) 'new_url': newUrl.trim(),
        'archive_old': archiveOld,
      });
      return CurriculumResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not replace resource.'));
    }
  }

  Future<Map<String, dynamic>> adminCheckBrokenLinks({int limit = 25}) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/broken-links/check', queryParameters: {'limit': limit});
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Broken-link check failed.'));
    }
  }

  Future<Map<String, dynamic>> adminBulkImport({
    required String format,
    String? csvText,
    List<Map<String, dynamic>>? rows,
  }) async {
    try {
      final res = await _apiClient.dio.post('/curriculum/admin/import', data: {
        'format': format,
        if (csvText != null) 'csv_text': csvText,
        if (rows != null) 'rows': rows,
      });
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Bulk curriculum import failed.'));
    }
  }

  Future<List<CurriculumAuditLogItem>> adminGetAuditLogs({int limit = 50}) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/admin/audit-logs', queryParameters: {'limit': limit});
      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumAuditLogItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
