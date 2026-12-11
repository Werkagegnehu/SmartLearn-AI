import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return LibraryRepository(apiClient, storage);
});

class LibraryEducationLevelModel {
  final int id;
  final String slug;
  final String name;
  final String shortName;
  final String? subtitle;
  final String? description;
  final String icon;
  final String accentColor;
  final int displayOrder;
  final int subjectsCount;
  final int institutionsCount;
  final int resourcesCount;

  const LibraryEducationLevelModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.shortName,
    this.subtitle,
    this.description,
    this.icon = 'school',
    this.accentColor = '#4F46E5',
    this.displayOrder = 1,
    this.subjectsCount = 0,
    this.institutionsCount = 0,
    this.resourcesCount = 0,
  });

  factory LibraryEducationLevelModel.fromJson(Map<String, dynamic> json) {
    return LibraryEducationLevelModel(
      id: json['id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString() ?? '',
      subtitle: json['subtitle']?.toString(),
      description: json['description']?.toString(),
      icon: json['icon']?.toString() ?? 'school',
      accentColor: json['accent_color']?.toString() ?? '#4F46E5',
      displayOrder: json['display_order'] as int? ?? 1,
      subjectsCount: json['subjects_count'] as int? ?? 0,
      institutionsCount: json['institutions_count'] as int? ?? 0,
      resourcesCount: json['resources_count'] as int? ?? 0,
    );
  }
}

class LibraryStreamModel {
  final int id;
  final int educationLevelId;
  final String slug;
  final String name;
  final String? description;
  final String icon;
  final String accentColor;
  final int displayOrder;

  const LibraryStreamModel({
    required this.id,
    required this.educationLevelId,
    required this.slug,
    required this.name,
    this.description,
    this.icon = 'science',
    this.accentColor = '#0891B2',
    this.displayOrder = 1,
  });

  factory LibraryStreamModel.fromJson(Map<String, dynamic> json) {
    return LibraryStreamModel(
      id: json['id'] as int? ?? 0,
      educationLevelId: json['education_level_id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      icon: json['icon']?.toString() ?? 'science',
      accentColor: json['accent_color']?.toString() ?? '#0891B2',
      displayOrder: json['display_order'] as int? ?? 1,
    );
  }
}

class LibraryGradeModel {
  final int id;
  final int educationLevelId;
  final String slug;
  final String name;
  final int gradeNumber;
  final String? description;
  final int displayOrder;
  final int subjectsCount;

  const LibraryGradeModel({
    required this.id,
    required this.educationLevelId,
    required this.slug,
    required this.name,
    required this.gradeNumber,
    this.description,
    this.displayOrder = 1,
    this.subjectsCount = 0,
  });

  factory LibraryGradeModel.fromJson(Map<String, dynamic> json) {
    return LibraryGradeModel(
      id: json['id'] as int? ?? 0,
      educationLevelId: json['education_level_id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      gradeNumber: json['grade_number'] as int? ?? 9,
      description: json['description']?.toString(),
      displayOrder: json['display_order'] as int? ?? 1,
      subjectsCount: json['subjects_count'] as int? ?? 0,
    );
  }
}

class LibrarySubjectModel {
  final int id;
  final int educationLevelId;
  final int gradeId;
  final int? streamId;
  final int? legacyCurriculumSubjectId;
  final String code;
  final String name;
  final String? description;
  final String curriculumEdition;
  final bool isOptional;
  final bool isAvailable;
  final String icon;
  final String colorHex;
  final int displayOrder;
  final bool isOfficial;
  final String? gradeName;
  final String? streamName;
  final int resourcesCount;
  final bool hasTextbook;

  const LibrarySubjectModel({
    required this.id,
    required this.educationLevelId,
    required this.gradeId,
    this.streamId,
    this.legacyCurriculumSubjectId,
    required this.code,
    required this.name,
    this.description,
    this.curriculumEdition = '2023 MoE Edition',
    this.isOptional = false,
    this.isAvailable = true,
    this.icon = 'menu_book',
    this.colorHex = '#2563EB',
    this.displayOrder = 1,
    this.isOfficial = true,
    this.gradeName,
    this.streamName,
    this.resourcesCount = 0,
    this.hasTextbook = false,
  });

  factory LibrarySubjectModel.fromJson(Map<String, dynamic> json) {
    return LibrarySubjectModel(
      id: json['id'] as int? ?? 0,
      educationLevelId: json['education_level_id'] as int? ?? 0,
      gradeId: json['grade_id'] as int? ?? 0,
      streamId: json['stream_id'] as int?,
      legacyCurriculumSubjectId: json['legacy_curriculum_subject_id'] as int?,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      curriculumEdition: json['curriculum_edition']?.toString() ?? '2023 MoE Edition',
      isOptional: json['is_optional'] as bool? ?? false,
      isAvailable: json['is_available'] as bool? ?? true,
      icon: json['icon']?.toString() ?? 'menu_book',
      colorHex: json['color_hex']?.toString() ?? '#2563EB',
      displayOrder: json['display_order'] as int? ?? 1,
      isOfficial: json['is_official'] as bool? ?? true,
      gradeName: json['grade_name']?.toString(),
      streamName: json['stream_name']?.toString(),
      resourcesCount: json['resources_count'] as int? ?? 0,
      hasTextbook: json['has_textbook'] as bool? ?? false,
    );
  }
}

class LibraryInstitutionModel {
  final int id;
  final String name;
  final String code;
  final String institutionType;
  final String city;
  final String country;
  final String? website;
  final bool isVerified;
  final int facultiesCount;

  const LibraryInstitutionModel({
    required this.id,
    required this.name,
    required this.code,
    this.institutionType = 'Public University',
    this.city = 'Addis Ababa',
    this.country = 'Ethiopia',
    this.website,
    this.isVerified = true,
    this.facultiesCount = 0,
  });

  factory LibraryInstitutionModel.fromJson(Map<String, dynamic> json) {
    return LibraryInstitutionModel(
      id: json['id'] as int? ?? 0,
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      institutionType: json['institution_type']?.toString() ?? 'Public University',
      city: json['city']?.toString() ?? 'Addis Ababa',
      country: json['country']?.toString() ?? 'Ethiopia',
      website: json['website']?.toString(),
      isVerified: json['is_verified'] as bool? ?? true,
      facultiesCount: json['faculties_count'] as int? ?? 0,
    );
  }
}

class LibraryFacultyModel {
  final int id;
  final int institutionId;
  final String name;
  final String? code;
  final String? description;
  final int departmentsCount;

  const LibraryFacultyModel({
    required this.id,
    required this.institutionId,
    required this.name,
    this.code,
    this.description,
    this.departmentsCount = 0,
  });

  factory LibraryFacultyModel.fromJson(Map<String, dynamic> json) {
    return LibraryFacultyModel(
      id: json['id'] as int? ?? 0,
      institutionId: json['institution_id'] as int? ?? 0,
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString(),
      description: json['description']?.toString(),
      departmentsCount: json['departments_count'] as int? ?? 0,
    );
  }
}

class LibraryDepartmentModel {
  final int id;
  final int institutionId;
  final int facultyId;
  final String programType;
  final String name;
  final String? code;
  final String degreeAwarded;
  final int durationYears;
  final String? description;
  final int coursesCount;

  const LibraryDepartmentModel({
    required this.id,
    required this.institutionId,
    required this.facultyId,
    required this.programType,
    required this.name,
    this.code,
    this.degreeAwarded = 'BSc',
    this.durationYears = 4,
    this.description,
    this.coursesCount = 0,
  });

  factory LibraryDepartmentModel.fromJson(Map<String, dynamic> json) {
    return LibraryDepartmentModel(
      id: json['id'] as int? ?? 0,
      institutionId: json['institution_id'] as int? ?? 0,
      facultyId: json['faculty_id'] as int? ?? 0,
      programType: json['program_type']?.toString() ?? 'Undergraduate',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString(),
      degreeAwarded: json['degree_awarded']?.toString() ?? 'BSc',
      durationYears: json['duration_years'] as int? ?? 4,
      description: json['description']?.toString(),
      coursesCount: json['courses_count'] as int? ?? 0,
    );
  }
}

class LibraryAcademicYearModel {
  final int id;
  final int departmentId;
  final int yearNumber;
  final String name;

  const LibraryAcademicYearModel({
    required this.id,
    required this.departmentId,
    required this.yearNumber,
    required this.name,
  });

  factory LibraryAcademicYearModel.fromJson(Map<String, dynamic> json) {
    return LibraryAcademicYearModel(
      id: json['id'] as int? ?? 0,
      departmentId: json['department_id'] as int? ?? 0,
      yearNumber: json['year_number'] as int? ?? 1,
      name: json['name']?.toString() ?? 'Year 1',
    );
  }
}

class LibrarySemesterModel {
  final int id;
  final int academicYearId;
  final int semesterNumber;
  final String name;

  const LibrarySemesterModel({
    required this.id,
    required this.academicYearId,
    required this.semesterNumber,
    required this.name,
  });

  factory LibrarySemesterModel.fromJson(Map<String, dynamic> json) {
    return LibrarySemesterModel(
      id: json['id'] as int? ?? 0,
      academicYearId: json['academic_year_id'] as int? ?? 0,
      semesterNumber: json['semester_number'] as int? ?? 1,
      name: json['name']?.toString() ?? 'Semester I',
    );
  }
}

class LibraryCourseModel {
  final int id;
  final int departmentId;
  final int academicYearId;
  final int semesterId;
  final int? legacyUniversityCourseId;
  final String code;
  final String title;
  final double creditHours;
  final String? description;
  final String? prerequisites;
  final bool isCommonCourse;
  final int resourcesCount;

  const LibraryCourseModel({
    required this.id,
    required this.departmentId,
    required this.academicYearId,
    required this.semesterId,
    this.legacyUniversityCourseId,
    required this.code,
    required this.title,
    this.creditHours = 3.0,
    this.description,
    this.prerequisites,
    this.isCommonCourse = false,
    this.resourcesCount = 0,
  });

  factory LibraryCourseModel.fromJson(Map<String, dynamic> json) {
    return LibraryCourseModel(
      id: json['id'] as int? ?? 0,
      departmentId: json['department_id'] as int? ?? 0,
      academicYearId: json['academic_year_id'] as int? ?? 0,
      semesterId: json['semester_id'] as int? ?? 0,
      legacyUniversityCourseId: json['legacy_university_course_id'] as int?,
      code: json['code']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      creditHours: (json['credit_hours'] as num?)?.toDouble() ?? 3.0,
      description: json['description']?.toString(),
      prerequisites: json['prerequisites']?.toString(),
      isCommonCourse: json['is_common_course'] as bool? ?? false,
      resourcesCount: json['resources_count'] as int? ?? 0,
    );
  }
}

class LibraryResourceCategoryModel {
  final int id;
  final String slug;
  final String name;
  final String scope;
  final String icon;
  final int displayOrder;

  const LibraryResourceCategoryModel({
    required this.id,
    required this.slug,
    required this.name,
    this.scope = 'both',
    this.icon = 'description',
    this.displayOrder = 1,
  });

  factory LibraryResourceCategoryModel.fromJson(Map<String, dynamic> json) {
    return LibraryResourceCategoryModel(
      id: json['id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      scope: json['scope']?.toString() ?? 'both',
      icon: json['icon']?.toString() ?? 'description',
      displayOrder: json['display_order'] as int? ?? 1,
    );
  }
}

class LibraryResourceModel {
  final int id;
  final String title;
  final String author;
  final String? edition;
  final String language;
  final String? source;
  final int? sourceId;
  final String? sourceName;
  final String? sourceCollectionUrl;
  final String? license;
  final String? discipline;
  final int? publicationYear;
  final String? description;
  final int categoryId;
  final String? categorySlug;
  final String? categoryName;
  final int? educationLevelId;
  final String? educationLevelSlug;
  final int? gradeId;
  final String? gradeName;
  final int? streamId;
  final String? streamName;
  final int? subjectId;
  final String? subjectName;
  final int? institutionId;
  final String? institutionName;
  final int? departmentId;
  final int? courseId;
  final String? courseCode;
  final String? courseTitle;
  final String resourceKind; // pdf, docx, pptx, video, url, notes, quiz
  final String resourceType; // TEXTBOOK, REFERENCE_BOOK, PDF, DOCUMENT, WEBSITE, RESEARCH_PAPER, VIDEO, ANDROID_APP
  final String? mimeType;
  final String? contentHash;
  final bool hasFile;
  final String? fileUrl;
  final String? thumbnailUrl;
  final String? externalUrl;
  final int fileSizeBytes;
  final double fileSizeMb;
  final int pagesCount;
  final bool isDownloadPermitted;
  final bool isPublished;
  final bool isAuthorized;
  final bool isSample;
  final String verificationStatus;
  final int downloadCount;
  final bool isBookmarked;
  final bool isFavorite;
  final int currentPage;
  final double progressPercentage;
  final bool isCompleted;

  const LibraryResourceModel({
    required this.id,
    required this.title,
    this.author = 'Unknown',
    this.edition,
    this.language = 'en',
    this.source,
    this.sourceId,
    this.sourceName,
    this.sourceCollectionUrl,
    this.license,
    this.discipline,
    this.publicationYear,
    this.description,
    required this.categoryId,
    this.categorySlug,
    this.categoryName,
    this.educationLevelId,
    this.educationLevelSlug,
    this.gradeId,
    this.gradeName,
    this.streamId,
    this.streamName,
    this.subjectId,
    this.subjectName,
    this.institutionId,
    this.institutionName,
    this.departmentId,
    this.courseId,
    this.courseCode,
    this.courseTitle,
    this.resourceKind = 'pdf',
    this.resourceType = 'PDF',
    this.mimeType,
    this.contentHash,
    this.hasFile = false,
    this.fileUrl,
    this.thumbnailUrl,
    this.externalUrl,
    this.fileSizeBytes = 0,
    this.fileSizeMb = 0.0,
    this.pagesCount = 1,
    this.isDownloadPermitted = true,
    this.isPublished = true,
    this.isAuthorized = true,
    this.isSample = false,
    this.verificationStatus = 'Authorized',
    this.downloadCount = 0,
    this.isBookmarked = false,
    this.isFavorite = false,
    this.currentPage = 1,
    this.progressPercentage = 0.0,
    this.isCompleted = false,
  });

  LibraryResourceModel copyWith({
    bool? isBookmarked,
    bool? isFavorite,
    int? currentPage,
    double? progressPercentage,
    bool? isCompleted,
    int? pagesCount,
    bool? isPublished,
    String? title,
    String? author,
    String? edition,
    String? source,
    bool? hasFile,
    String? fileUrl,
    String? thumbnailUrl,
  }) {
    return LibraryResourceModel(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      edition: edition ?? this.edition,
      language: language,
      source: source ?? this.source,
      sourceId: sourceId,
      sourceName: sourceName,
      sourceCollectionUrl: sourceCollectionUrl,
      license: license,
      discipline: discipline,
      publicationYear: publicationYear,
      description: description,
      categoryId: categoryId,
      categorySlug: categorySlug,
      categoryName: categoryName,
      educationLevelId: educationLevelId,
      educationLevelSlug: educationLevelSlug,
      gradeId: gradeId,
      gradeName: gradeName,
      streamId: streamId,
      streamName: streamName,
      subjectId: subjectId,
      subjectName: subjectName,
      institutionId: institutionId,
      institutionName: institutionName,
      departmentId: departmentId,
      courseId: courseId,
      courseCode: courseCode,
      courseTitle: courseTitle,
      resourceKind: resourceKind,
      resourceType: resourceType,
      mimeType: mimeType,
      contentHash: contentHash,
      hasFile: hasFile ?? this.hasFile,
      fileUrl: fileUrl ?? this.fileUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      externalUrl: externalUrl,
      fileSizeBytes: fileSizeBytes,
      fileSizeMb: fileSizeMb,
      pagesCount: pagesCount ?? this.pagesCount,
      isDownloadPermitted: isDownloadPermitted,
      isPublished: isPublished ?? this.isPublished,
      isAuthorized: isAuthorized,
      isSample: isSample,
      verificationStatus: verificationStatus,
      downloadCount: downloadCount,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      isFavorite: isFavorite ?? this.isFavorite,
      currentPage: currentPage ?? this.currentPage,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  factory LibraryResourceModel.fromJson(Map<String, dynamic> json) {
    return LibraryResourceModel(
      id: json['id'] as int? ?? 0,
      title: json['title']?.toString() ?? 'Resource',
      author: json['author']?.toString() ?? 'Unknown',
      edition: json['edition']?.toString(),
      language: json['language']?.toString() ?? 'en',
      source: json['source']?.toString(),
      sourceId: json['source_id'] as int?,
      sourceName: json['source_name']?.toString(),
      sourceCollectionUrl: json['source_collection_url']?.toString(),
      license: json['license']?.toString(),
      discipline: json['discipline']?.toString(),
      publicationYear: json['publication_year'] as int?,
      description: json['description']?.toString(),
      categoryId: json['category_id'] as int? ?? 0,
      categorySlug: json['category_slug']?.toString(),
      categoryName: json['category_name']?.toString(),
      educationLevelId: json['education_level_id'] as int?,
      educationLevelSlug: json['education_level_slug']?.toString(),
      gradeId: json['grade_id'] as int?,
      gradeName: json['grade_name']?.toString(),
      streamId: json['stream_id'] as int?,
      streamName: json['stream_name']?.toString(),
      subjectId: json['subject_id'] as int?,
      subjectName: json['subject_name']?.toString(),
      institutionId: json['institution_id'] as int?,
      institutionName: json['institution_name']?.toString(),
      departmentId: json['department_id'] as int?,
      courseId: json['course_id'] as int?,
      courseCode: json['course_code']?.toString(),
      courseTitle: json['course_title']?.toString(),
      resourceKind: json['resource_kind']?.toString() ?? 'pdf',
      resourceType: json['resource_type']?.toString() ?? 'PDF',
      mimeType: json['mime_type']?.toString(),
      contentHash: json['content_hash']?.toString(),
      hasFile: json['has_file'] as bool? ?? false,
      fileUrl: json['file_url']?.toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      externalUrl: json['external_url']?.toString(),
      fileSizeBytes: json['file_size_bytes'] as int? ?? 0,
      fileSizeMb: (json['file_size_mb'] as num?)?.toDouble() ?? 0.0,
      pagesCount: json['pages_count'] as int? ?? 1,
      isDownloadPermitted: json['is_download_permitted'] as bool? ?? true,
      isPublished: json['is_published'] as bool? ?? true,
      isAuthorized: json['is_authorized'] as bool? ?? true,
      isSample: json['is_sample'] as bool? ?? false,
      verificationStatus: json['verification_status']?.toString() ?? 'Authorized',
      downloadCount: json['download_count'] as int? ?? 0,
      isBookmarked: json['is_bookmarked'] as bool? ?? false,
      isFavorite: json['is_favorite'] as bool? ?? false,
      currentPage: json['current_page'] as int? ?? 1,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'edition': edition,
      'language': language,
      'source': source,
      'source_id': sourceId,
      'source_name': sourceName,
      'source_collection_url': sourceCollectionUrl,
      'license': license,
      'discipline': discipline,
      'publication_year': publicationYear,
      'description': description,
      'category_id': categoryId,
      'category_slug': categorySlug,
      'category_name': categoryName,
      'education_level_id': educationLevelId,
      'education_level_slug': educationLevelSlug,
      'grade_id': gradeId,
      'grade_name': gradeName,
      'stream_id': streamId,
      'stream_name': streamName,
      'subject_id': subjectId,
      'subject_name': subjectName,
      'institution_id': institutionId,
      'institution_name': institutionName,
      'department_id': departmentId,
      'course_id': courseId,
      'course_code': courseCode,
      'course_title': courseTitle,
      'resource_kind': resourceKind,
      'resource_type': resourceType,
      'mime_type': mimeType,
      'content_hash': contentHash,
      'has_file': hasFile,
      'file_url': fileUrl,
      'thumbnail_url': thumbnailUrl,
      'external_url': externalUrl,
      'file_size_bytes': fileSizeBytes,
      'file_size_mb': fileSizeMb,
      'pages_count': pagesCount,
      'is_download_permitted': isDownloadPermitted,
      'is_published': isPublished,
      'is_authorized': isAuthorized,
      'is_sample': isSample,
      'verification_status': verificationStatus,
      'download_count': downloadCount,
      'is_bookmarked': isBookmarked,
      'is_favorite': isFavorite,
      'current_page': currentPage,
      'progress_percentage': progressPercentage,
      'is_completed': isCompleted,
    };
  }

  String? get resolvedFileUrl => ApiClient.resolveMediaUrl(fileUrl);
  String? get resolvedThumbnailUrl => ApiClient.resolveMediaUrl(thumbnailUrl);
  bool get isVideo => resourceKind == 'video';
  bool get isWordDoc => resourceKind == 'docx';
  bool get isSlides => resourceKind == 'pptx';
  bool get isPdf =>
      resourceKind == 'pdf' ||
      (hasFile && !isWordDoc && !isSlides) ||
      (externalUrl?.toLowerCase().endsWith('.pdf') ?? false);
  String get fileExtension => isWordDoc ? 'docx' : (isSlides ? 'pptx' : 'pdf');
  bool get isTextbookCategory => const {
        'official_textbook',
        'student_textbook',
        'teacher_guide',
        'course_textbook',
      }.contains(categorySlug);
}

class PaginatedLibraryResources {
  final List<LibraryResourceModel> items;
  final int total;
  final int limit;
  final int offset;
  final bool hasMore;

  const PaginatedLibraryResources({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    required this.hasMore,
  });

  factory PaginatedLibraryResources.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] as List<dynamic>? ?? const [];
    return PaginatedLibraryResources(
      items: raw
          .map((e) => LibraryResourceModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: json['total'] as int? ?? 0,
      limit: json['limit'] as int? ?? 20,
      offset: json['offset'] as int? ?? 0,
      hasMore: json['has_more'] as bool? ?? false,
    );
  }
}

class ResourcePageTextModel {
  final int resourceId;
  final int pageNumber;
  final int totalPages;
  final String textContent;
  final bool hasPdfFile;
  final bool hasExtractedText;
  final bool isScannedWithoutOcr;
  final String? extractionNotice;

  const ResourcePageTextModel({
    required this.resourceId,
    required this.pageNumber,
    required this.totalPages,
    required this.textContent,
    required this.hasPdfFile,
    this.hasExtractedText = true,
    this.isScannedWithoutOcr = false,
    this.extractionNotice,
  });

  factory ResourcePageTextModel.fromJson(Map<String, dynamic> json) {
    final text = json['text_content']?.toString() ?? '';
    return ResourcePageTextModel(
      resourceId: json['resource_id'] as int? ?? 0,
      pageNumber: json['page_number'] as int? ?? 1,
      totalPages: json['total_pages'] as int? ?? 1,
      textContent: text,
      hasPdfFile: json['has_pdf_file'] as bool? ?? false,
      hasExtractedText: json['has_extracted_text'] as bool? ?? text.trim().isNotEmpty,
      isScannedWithoutOcr: json['is_scanned_without_ocr'] as bool? ?? false,
      extractionNotice: json['extraction_notice']?.toString(),
    );
  }
}

class ResourceTextSearchHitModel {
  final int pageNumber;
  final String snippet;

  const ResourceTextSearchHitModel({
    required this.pageNumber,
    required this.snippet,
  });

  factory ResourceTextSearchHitModel.fromJson(Map<String, dynamic> json) {
    return ResourceTextSearchHitModel(
      pageNumber: json['page_number'] as int? ?? 1,
      snippet: json['snippet']?.toString() ?? '',
    );
  }
}

class ResourceTextSearchResultModel {
  final int resourceId;
  final String query;
  final bool hasExtractedText;
  final bool isScannedWithoutOcr;
  final List<ResourceTextSearchHitModel> hits;

  const ResourceTextSearchResultModel({
    required this.resourceId,
    required this.query,
    this.hasExtractedText = false,
    this.isScannedWithoutOcr = false,
    this.hits = const [],
  });

  factory ResourceTextSearchResultModel.fromJson(Map<String, dynamic> json) {
    final raw = json['hits'] as List<dynamic>? ?? const [];
    return ResourceTextSearchResultModel(
      resourceId: json['resource_id'] as int? ?? 0,
      query: json['query']?.toString() ?? '',
      hasExtractedText: json['has_extracted_text'] as bool? ?? false,
      isScannedWithoutOcr: json['is_scanned_without_ocr'] as bool? ?? false,
      hits: raw
          .map((e) => ResourceTextSearchHitModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class ResourceAiAnswerModel {
  final String answer;
  final int resourceId;
  final String resourceTitle;
  final int? pageNumber;
  final bool usedExtractedText;
  final bool isScannedWithoutOcr;

  const ResourceAiAnswerModel({
    required this.answer,
    required this.resourceId,
    required this.resourceTitle,
    this.pageNumber,
    this.usedExtractedText = false,
    this.isScannedWithoutOcr = false,
  });

  factory ResourceAiAnswerModel.fromJson(Map<String, dynamic> json) {
    return ResourceAiAnswerModel(
      answer: json['answer']?.toString() ?? '',
      resourceId: json['resource_id'] as int? ?? 0,
      resourceTitle: json['resource_title']?.toString() ?? '',
      pageNumber: json['page_number'] as int?,
      usedExtractedText: json['used_extracted_text'] as bool? ?? false,
      isScannedWithoutOcr: json['is_scanned_without_ocr'] as bool? ?? false,
    );
  }
}

class LibraryResourceSourceModel {
  final int id;
  final String slug;
  final String name;
  final String sourceType;
  final String collectionUrl;
  final String? ownerOrganization;
  final String licenseSummary;
  final String? accessConditions;
  final String verificationStatus;
  final int? httpStatusCode;
  final String? description;
  final bool isOfficial;
  final bool isActive;
  final int displayOrder;
  final int resourcesCount;

  const LibraryResourceSourceModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.sourceType,
    required this.collectionUrl,
    this.ownerOrganization,
    this.licenseSummary = '',
    this.accessConditions,
    this.verificationStatus = 'Verified Collection',
    this.httpStatusCode,
    this.description,
    this.isOfficial = true,
    this.isActive = true,
    this.displayOrder = 1,
    this.resourcesCount = 0,
  });

  factory LibraryResourceSourceModel.fromJson(Map<String, dynamic> json) {
    return LibraryResourceSourceModel(
      id: json['id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sourceType: json['source_type']?.toString() ?? 'ethiopian_curriculum',
      collectionUrl: json['collection_url']?.toString() ?? '',
      ownerOrganization: json['owner_organization']?.toString(),
      licenseSummary: json['license_summary']?.toString() ?? '',
      accessConditions: json['access_conditions']?.toString(),
      verificationStatus: json['verification_status']?.toString() ?? 'Verified Collection',
      httpStatusCode: json['http_status_code'] as int?,
      description: json['description']?.toString(),
      isOfficial: json['is_official'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
      displayOrder: json['display_order'] as int? ?? 1,
      resourcesCount: json['resources_count'] as int? ?? 0,
    );
  }
}

class LibraryDisciplineModel {
  final String slug;
  final String name;
  final int resourcesCount;

  const LibraryDisciplineModel({
    required this.slug,
    required this.name,
    this.resourcesCount = 0,
  });

  factory LibraryDisciplineModel.fromJson(Map<String, dynamic> json) {
    return LibraryDisciplineModel(
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      resourcesCount: json['resources_count'] as int? ?? 0,
    );
  }
}

class UnifiedLibrarySearchModel {
  final String query;
  final int totalResources;
  final List<LibraryResourceModel> resources;
  final List<LibrarySubjectModel> subjects;
  final List<LibraryCourseModel> courses;
  final List<EduAppModel> apps;
  final List<LibraryResourceSourceModel> sources;

  const UnifiedLibrarySearchModel({
    required this.query,
    this.totalResources = 0,
    this.resources = const [],
    this.subjects = const [],
    this.courses = const [],
    this.apps = const [],
    this.sources = const [],
  });

  factory UnifiedLibrarySearchModel.fromJson(Map<String, dynamic> json) {
    final resRaw = json['resources'] as List<dynamic>? ?? const [];
    final subjRaw = json['subjects'] as List<dynamic>? ?? const [];
    final courseRaw = json['courses'] as List<dynamic>? ?? const [];
    final appRaw = json['apps'] as List<dynamic>? ?? const [];
    final srcRaw = json['sources'] as List<dynamic>? ?? const [];
    return UnifiedLibrarySearchModel(
      query: json['query']?.toString() ?? '',
      totalResources: json['total_resources'] as int? ?? resRaw.length,
      resources: resRaw.map((e) => LibraryResourceModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      subjects: subjRaw.map((e) => LibrarySubjectModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      courses: courseRaw.map((e) => LibraryCourseModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      apps: appRaw.map((e) => EduAppModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      sources: srcRaw.map((e) => LibraryResourceSourceModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
    );
  }
}

class LibraryBulkUploadResponse {
  final int uploadedCount;
  final int duplicateCount;
  final int failedCount;
  final List<String> errors;

  const LibraryBulkUploadResponse({
    required this.uploadedCount,
    this.duplicateCount = 0,
    required this.failedCount,
    this.errors = const [],
  });

  factory LibraryBulkUploadResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'] as List<dynamic>? ?? const [];
    final errors = <String>[];
    for (final item in rawResults) {
      if (item is Map && item['error'] != null) {
        errors.add('${item['filename']}: ${item['error']}');
      }
    }
    return LibraryBulkUploadResponse(
      uploadedCount: json['uploaded_count'] as int? ?? 0,
      duplicateCount: json['duplicate_count'] as int? ?? 0,
      failedCount: json['failed_count'] as int? ?? 0,
      errors: errors,
    );
  }
}

class LibraryExplorerPrefsState {
  final String? lastEducationLevelSlug;
  final int? lastOpenedResourceId;
  final String? lastOpenedResourceTitle;

  const LibraryExplorerPrefsState({
    this.lastEducationLevelSlug,
    this.lastOpenedResourceId,
    this.lastOpenedResourceTitle,
  });
}

/// Legacy compatible model retained for BookDetailScreen/PdfReaderScreen compatibility if called directly.
class DocumentModel {
  final int id;
  final String title;
  final String author;
  final String category;
  final String description;
  final String coverImageUrl;
  final String filePath;
  final double fileSizeMb;
  final int pagesCount;
  final int currentPage;
  final bool isCompleted;
  final double progressPercentage;
  final bool isBook;
  final double rating;
  final int downloadCount;

  DocumentModel({
    required this.id,
    required this.title,
    this.author = 'Unknown Author',
    required this.category,
    this.description = '',
    this.coverImageUrl = '',
    required this.filePath,
    required this.fileSizeMb,
    required this.pagesCount,
    this.currentPage = 1,
    this.isCompleted = false,
    this.progressPercentage = 0.0,
    this.isBook = false,
    this.rating = 4.9,
    this.downloadCount = 0,
  });

  factory DocumentModel.fromLibraryResource(LibraryResourceModel r) {
    return DocumentModel(
      id: r.id,
      title: r.title,
      author: r.author,
      category: r.categoryName ?? r.subjectName ?? r.courseTitle ?? 'Library',
      description: r.description ?? '',
      coverImageUrl: r.resolvedThumbnailUrl ?? '',
      filePath: r.resolvedFileUrl ?? r.externalUrl ?? '',
      fileSizeMb: r.fileSizeMb,
      pagesCount: r.pagesCount,
      currentPage: r.currentPage,
      isCompleted: r.isCompleted,
      progressPercentage: r.progressPercentage,
      isBook: r.isTextbookCategory || r.resourceKind == 'pdf',
      downloadCount: r.downloadCount,
    );
  }
}

class EduAppCategoryModel {
  final int id;
  final String slug;
  final String name;
  final String? subtitle;
  final String icon;
  final String accentColor;
  final int displayOrder;
  final int appCount;

  const EduAppCategoryModel({
    required this.id,
    required this.slug,
    required this.name,
    this.subtitle,
    this.icon = 'apps',
    this.accentColor = '#2563EB',
    this.displayOrder = 1,
    this.appCount = 0,
  });

  factory EduAppCategoryModel.fromJson(Map<String, dynamic> json) {
    return EduAppCategoryModel(
      id: json['id'] as int? ?? 0,
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      subtitle: json['subtitle']?.toString(),
      icon: json['icon']?.toString() ?? 'apps',
      accentColor: json['accent_color']?.toString() ?? '#2563EB',
      displayOrder: json['display_order'] as int? ?? 1,
      appCount: json['app_count'] as int? ?? 0,
    );
  }
}

class EduAppCurriculumLinkModel {
  final int id;
  final int? gradeId;
  final int? gradeNumber;
  final String? gradeName;
  final int? streamId;
  final String? streamName;
  final int? subjectId;
  final String? subjectName;

  const EduAppCurriculumLinkModel({
    required this.id,
    this.gradeId,
    this.gradeNumber,
    this.gradeName,
    this.streamId,
    this.streamName,
    this.subjectId,
    this.subjectName,
  });

  factory EduAppCurriculumLinkModel.fromJson(Map<String, dynamic> json) {
    return EduAppCurriculumLinkModel(
      id: json['id'] as int? ?? 0,
      gradeId: json['grade_id'] as int?,
      gradeNumber: json['grade_number'] as int?,
      gradeName: json['grade_name']?.toString(),
      streamId: json['stream_id'] as int?,
      streamName: json['stream_name']?.toString(),
      subjectId: json['subject_id'] as int?,
      subjectName: json['subject_name']?.toString(),
    );
  }
}

class EduAppModel {
  final int id;
  final String name;
  final String? developer;
  final String description;
  final String category;
  final String categorySlug;
  final String? iconUrl;
  final String iconName;
  final String accentColor;
  final String androidPackageName;
  final String playStoreUrl;
  final String? iosAppStoreUrl;
  final String? webAlternativeUrl;
  final bool supportsGrade9;
  final bool supportsGrade10;
  final bool supportsGrade11;
  final bool supportsGrade12;
  final bool supportsNaturalScience;
  final bool supportsSocialScience;
  final String? disclaimerNote;
  final bool published;
  final int displayOrder;
  final bool isFavorite;
  final String? lastOpenedAt;
  final int openCount;
  final List<EduAppCurriculumLinkModel> curriculumLinks;
  final String? createdAt;

  const EduAppModel({
    required this.id,
    required this.name,
    this.developer,
    required this.description,
    required this.category,
    required this.categorySlug,
    this.iconUrl,
    this.iconName = 'apps',
    this.accentColor = '#2563EB',
    required this.androidPackageName,
    required this.playStoreUrl,
    this.iosAppStoreUrl,
    this.webAlternativeUrl,
    this.supportsGrade9 = false,
    this.supportsGrade10 = false,
    this.supportsGrade11 = false,
    this.supportsGrade12 = false,
    this.supportsNaturalScience = false,
    this.supportsSocialScience = false,
    this.disclaimerNote,
    this.published = true,
    this.displayOrder = 1,
    this.isFavorite = false,
    this.lastOpenedAt,
    this.openCount = 0,
    this.curriculumLinks = const [],
    this.createdAt,
  });

  EduAppModel copyWith({
    bool? isFavorite,
    String? lastOpenedAt,
    int? openCount,
    bool? published,
  }) {
    return EduAppModel(
      id: id,
      name: name,
      developer: developer,
      description: description,
      category: category,
      categorySlug: categorySlug,
      iconUrl: iconUrl,
      iconName: iconName,
      accentColor: accentColor,
      androidPackageName: androidPackageName,
      playStoreUrl: playStoreUrl,
      iosAppStoreUrl: iosAppStoreUrl,
      webAlternativeUrl: webAlternativeUrl,
      supportsGrade9: supportsGrade9,
      supportsGrade10: supportsGrade10,
      supportsGrade11: supportsGrade11,
      supportsGrade12: supportsGrade12,
      supportsNaturalScience: supportsNaturalScience,
      supportsSocialScience: supportsSocialScience,
      disclaimerNote: disclaimerNote,
      published: published ?? this.published,
      displayOrder: displayOrder,
      isFavorite: isFavorite ?? this.isFavorite,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      openCount: openCount ?? this.openCount,
      curriculumLinks: curriculumLinks,
      createdAt: createdAt,
    );
  }

  List<int> get supportedGrades {
    final grades = <int>[];
    if (supportsGrade9) grades.add(9);
    if (supportsGrade10) grades.add(10);
    if (supportsGrade11) grades.add(11);
    if (supportsGrade12) grades.add(12);
    return grades;
  }

  String? get gradeRangeBadge {
    final g = supportedGrades;
    if (g.isEmpty) return null;
    if (g.length == 4) return 'Grades 9–12';
    return 'Grade ${g.join(', ')}';
  }

  factory EduAppModel.fromJson(Map<String, dynamic> json) {
    final rawLinks = json['curriculum_links'] as List<dynamic>? ?? const [];
    return EduAppModel(
      id: json['id'] as int? ?? 0,
      name: json['name']?.toString() ?? '',
      developer: json['developer']?.toString(),
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      categorySlug: json['category_slug']?.toString() ?? '',
      iconUrl: json['icon_url']?.toString(),
      iconName: json['icon_name']?.toString() ?? 'apps',
      accentColor: json['accent_color']?.toString() ?? '#2563EB',
      androidPackageName: json['android_package_name']?.toString() ?? '',
      playStoreUrl: json['play_store_url']?.toString() ?? '',
      iosAppStoreUrl: json['ios_app_store_url']?.toString(),
      webAlternativeUrl: json['web_alternative_url']?.toString(),
      supportsGrade9: json['supports_grade_9'] as bool? ?? false,
      supportsGrade10: json['supports_grade_10'] as bool? ?? false,
      supportsGrade11: json['supports_grade_11'] as bool? ?? false,
      supportsGrade12: json['supports_grade_12'] as bool? ?? false,
      supportsNaturalScience: json['supports_natural_science'] as bool? ?? false,
      supportsSocialScience: json['supports_social_science'] as bool? ?? false,
      disclaimerNote: json['disclaimer_note']?.toString(),
      published: json['published'] as bool? ?? true,
      displayOrder: json['display_order'] as int? ?? 1,
      isFavorite: json['is_favorite'] as bool? ?? false,
      lastOpenedAt: json['last_opened_at']?.toString(),
      openCount: json['open_count'] as int? ?? 0,
      curriculumLinks: rawLinks
          .map((e) => EduAppCurriculumLinkModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class LibraryRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  LibraryRepository(this._apiClient, this._storage);

  static const String _keyLastLevelSlug = 'library_last_education_level_slug';
  static const String _keyLastResId = 'library_last_opened_resource_id';
  static const String _keyLastResTitle = 'library_last_opened_resource_title';

  String _extractError(DioException e, String fallback) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Offline or server unreachable. Check your connection and try again.';
    }
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg']?.toString();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  Future<Map<String, String>> getAuthHeaders() async {
    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return const {};
    return {'Authorization': 'Bearer $token'};
  }

  Future<void> saveLastSelectedLevel(String? levelSlug) async {
    final prefs = await SharedPreferences.getInstance();
    if (levelSlug == null || levelSlug.isEmpty) {
      await prefs.remove(_keyLastLevelSlug);
    } else {
      await prefs.setString(_keyLastLevelSlug, levelSlug);
    }
  }

  Future<void> saveLastOpenedResource(LibraryResourceModel resource) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastResId, resource.id);
    await prefs.setString(_keyLastResTitle, resource.title);
  }

  Future<LibraryExplorerPrefsState> loadExplorerPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return LibraryExplorerPrefsState(
      lastEducationLevelSlug: prefs.getString(_keyLastLevelSlug),
      lastOpenedResourceId: prefs.getInt(_keyLastResId),
      lastOpenedResourceTitle: prefs.getString(_keyLastResTitle),
    );
  }

  // ==========================================
  // HIERARCHY NAVIGATION
  // ==========================================

  Future<List<LibraryEducationLevelModel>> getEducationLevels() async {
    try {
      final res = await _apiClient.dio.get('/library/education-levels');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryEducationLevelModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load library education levels.'));
    }
  }

  Future<List<LibraryStreamModel>> getStreams({required int educationLevelId}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/streams',
        queryParameters: {'education_level_id': educationLevelId},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryStreamModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load academic streams.'));
    }
  }

  Future<List<LibraryGradeModel>> getGrades({
    required int educationLevelId,
    int? streamId,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/grades',
        queryParameters: {
          'education_level_id': educationLevelId,
          if (streamId != null) 'stream_id': streamId,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryGradeModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load grade levels.'));
    }
  }

  Future<List<String>> getEditions() async {
    try {
      final res = await _apiClient.dio.get('/library/editions');
      final list = res.data as List<dynamic>;
      return list.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    } on DioException catch (_) {
      return const ['2023 MoE Edition'];
    }
  }

  Future<List<LibrarySubjectModel>> getSubjects({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    String? curriculumEdition,
    String? search,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/subjects',
        queryParameters: {
          if (educationLevelId != null) 'education_level_id': educationLevelId,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (curriculumEdition != null && curriculumEdition.trim().isNotEmpty)
            'curriculum_edition': curriculumEdition.trim(),
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibrarySubjectModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load subjects.'));
    }
  }

  Future<List<LibraryInstitutionModel>> getUniversityInstitutions() async {
    try {
      final res = await _apiClient.dio.get('/library/universities/institutions');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryInstitutionModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load universities and colleges.'));
    }
  }

  Future<List<LibraryFacultyModel>> getFaculties({
    required int institutionId,
    String? programType,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/universities/faculties',
        queryParameters: {
          'institution_id': institutionId,
          if (programType != null && programType.isNotEmpty) 'program_type': programType,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryFacultyModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load faculties.'));
    }
  }

  Future<List<LibraryDepartmentModel>> getDepartments({
    required int institutionId,
    required int facultyId,
    String? programType,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/universities/departments',
        queryParameters: {
          'institution_id': institutionId,
          'faculty_id': facultyId,
          if (programType != null && programType.isNotEmpty) 'program_type': programType,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryDepartmentModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load departments.'));
    }
  }

  Future<List<LibraryAcademicYearModel>> getAcademicYears({required int departmentId}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/universities/years',
        queryParameters: {'department_id': departmentId},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryAcademicYearModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load academic years.'));
    }
  }

  Future<List<LibrarySemesterModel>> getSemesters({required int academicYearId}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/universities/semesters',
        queryParameters: {'academic_year_id': academicYearId},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibrarySemesterModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load semesters.'));
    }
  }

  Future<List<LibraryCourseModel>> getUniversityCourses({
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    String? search,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/universities/courses',
        queryParameters: {
          if (departmentId != null) 'department_id': departmentId,
          if (academicYearId != null) 'academic_year_id': academicYearId,
          if (semesterId != null) 'semester_id': semesterId,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryCourseModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load university courses.'));
    }
  }

  Future<List<LibraryResourceCategoryModel>> getCategories({String? scope}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/categories',
        queryParameters: {
          if (scope != null && scope.isNotEmpty) 'scope': scope,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryResourceCategoryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load resource categories.'));
    }
  }

  // ==========================================
  // RESOURCES, SEARCH, READER & OFFLINE CACHE
  // ==========================================

  Future<PaginatedLibraryResources> listResources({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    int? courseId,
    String? categorySlug,
    String? resourceKind,
    String? search,
    bool bookmarkedOnly = false,
    bool inProgressOnly = false,
    String sort = 'recent',
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/resources',
        queryParameters: {
          if (educationLevelId != null) 'education_level_id': educationLevelId,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
          if (institutionId != null) 'institution_id': institutionId,
          if (facultyId != null) 'faculty_id': facultyId,
          if (departmentId != null) 'department_id': departmentId,
          if (academicYearId != null) 'academic_year_id': academicYearId,
          if (semesterId != null) 'semester_id': semesterId,
          if (courseId != null) 'course_id': courseId,
          if (categorySlug != null && categorySlug.isNotEmpty && categorySlug != 'all')
            'category_slug': categorySlug,
          if (resourceKind != null && resourceKind.isNotEmpty) 'resource_kind': resourceKind,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (bookmarkedOnly) 'bookmarked_only': true,
          if (inProgressOnly) 'in_progress_only': true,
          'sort': sort,
          'limit': limit,
          'offset': offset,
        },
      );
      return PaginatedLibraryResources.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load learning resources.'));
    }
  }

  Future<PaginatedLibraryResources> listResourcesFiltered({
    int? educationLevelId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? institutionId,
    int? facultyId,
    int? departmentId,
    int? academicYearId,
    int? semesterId,
    int? courseId,
    String? categorySlug,
    String? resourceKind,
    String? resourceType,
    String? discipline,
    String? language,
    int? sourceId,
    String? search,
    bool bookmarkedOnly = false,
    bool favoritesOnly = false,
    bool inProgressOnly = false,
    String sort = 'recent',
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/resources',
        queryParameters: {
          if (educationLevelId != null) 'education_level_id': educationLevelId,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
          if (institutionId != null) 'institution_id': institutionId,
          if (facultyId != null) 'faculty_id': facultyId,
          if (departmentId != null) 'department_id': departmentId,
          if (academicYearId != null) 'academic_year_id': academicYearId,
          if (semesterId != null) 'semester_id': semesterId,
          if (courseId != null) 'course_id': courseId,
          if (categorySlug != null && categorySlug.isNotEmpty && categorySlug != 'all')
            'category_slug': categorySlug,
          if (resourceKind != null && resourceKind.isNotEmpty) 'resource_kind': resourceKind,
          if (resourceType != null && resourceType.isNotEmpty && resourceType != 'ALL')
            'resource_type': resourceType,
          if (discipline != null && discipline.trim().isNotEmpty) 'discipline': discipline.trim(),
          if (language != null && language.trim().isNotEmpty && language != 'all')
            'language': language.trim(),
          if (sourceId != null) 'source_id': sourceId,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (bookmarkedOnly) 'bookmarked_only': true,
          if (favoritesOnly) 'favorites_only': true,
          if (inProgressOnly) 'in_progress_only': true,
          'sort': sort,
          'limit': limit,
          'offset': offset,
        },
      );
      return PaginatedLibraryResources.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load learning resources.'));
    }
  }

  Future<List<LibraryResourceSourceModel>> getSources({String? sourceType}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/sources',
        queryParameters: {
          if (sourceType != null && sourceType.isNotEmpty && sourceType != 'all')
            'source_type': sourceType,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryResourceSourceModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load curated resource collections.'));
    }
  }

  Future<List<LibraryDisciplineModel>> getDisciplines() async {
    try {
      final res = await _apiClient.dio.get('/library/disciplines');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryDisciplineModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load academic disciplines.'));
    }
  }

  Future<UnifiedLibrarySearchModel> unifiedSearch(String query, {int limit = 12}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/search',
        queryParameters: {'q': query.trim(), 'limit': limit},
      );
      return UnifiedLibrarySearchModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Search failed. Please try again.'));
    }
  }

  Future<ResourceTextSearchResultModel> searchInsideResource(int resourceId, String query) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/resources/$resourceId/search',
        queryParameters: {'q': query.trim()},
      );
      return ResourceTextSearchResultModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to search inside document.'));
    }
  }

  Future<LibraryResourceModel> toggleResourceFavorite(int resourceId, bool isFavorite) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/resources/$resourceId/favorite',
        data: {'is_favorite': isFavorite},
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update favorite status.'));
    }
  }

  Future<LibraryResourceModel> getResourceDetail(int resourceId) async {
    try {
      final res = await _apiClient.dio.get('/library/resources/$resourceId');
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load resource details.'));
    }
  }

  Future<ResourcePageTextModel> getResourcePageText(int resourceId, int pageNumber) async {
    try {
      final res = await _apiClient.dio.get('/library/resources/$resourceId/pages/$pageNumber');
      return ResourcePageTextModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load page content.'));
    }
  }

  Future<String> askAiAboutResource({
    required int resourceId,
    required String question,
    int? pageNumber,
  }) async {
    final detailed = await askAiAboutResourceDetailed(
      resourceId: resourceId,
      question: question,
      pageNumber: pageNumber,
    );
    return detailed.answer;
  }

  Future<ResourceAiAnswerModel> askAiAboutResourceDetailed({
    required int resourceId,
    required String question,
    int? pageNumber,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/resources/$resourceId/ask-ai',
        data: {
          'question': question,
          if (pageNumber != null) 'page_number': pageNumber,
        },
      );
      return ResourceAiAnswerModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'AI Tutor could not answer right now.'));
    }
  }

  Future<Directory> _offlineDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/smartlearn_library_offline');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String?> getLocalOfflineFilePath(int resourceId) async {
    try {
      final dir = await _offlineDir();
      for (final ext in const ['pdf', 'docx', 'pptx']) {
        final f = File('${dir.path}/res_$resourceId.$ext');
        if (await f.exists() && await f.length() > 0) {
          return f.path;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String> downloadResourcePdfToLocal({
    required LibraryResourceModel resource,
    bool saveOffline = true,
    CancelToken? cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final targetDir = saveOffline ? await _offlineDir() : await getTemporaryDirectory();
      final destPath = '${targetDir.path}/res_${resource.id}.${resource.fileExtension}';
      final url = resource.hasFile
          ? '/library/resources/${resource.id}/file${saveOffline ? '?download=true' : ''}'
          : (resource.externalUrl ?? '');
      if (url.isEmpty) {
        throw Exception('No downloadable file source available for this resource.');
      }

      final isExternalDirect = !resource.hasFile && url.startsWith('http');
      if (isExternalDirect) {
        final externalDio = Dio(
          BaseOptions(
            followRedirects: true,
            maxRedirects: 5,
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 60),
          ),
        );
        await externalDio.download(
          url,
          destPath,
          cancelToken: cancelToken,
          onReceiveProgress: onProgress,
        );
      } else {
        await _apiClient.dio.download(
          url,
          destPath,
          cancelToken: cancelToken,
          onReceiveProgress: onProgress,
        );
      }

      if (resource.isPdf) {
        final file = File(destPath);
        if (!await file.exists() || await file.length() < 8) {
          throw Exception('Downloaded PDF file is empty or incomplete.');
        }
        final header = await file.openRead(0, 8).fold<List<int>>([], (prev, e) => [...prev, ...e]);
        final sig = String.fromCharCodes(header.take(5));
        if (!sig.startsWith('%PDF')) {
          try {
            await file.delete();
          } catch (_) {}
          throw Exception('This link did not return a valid PDF document (received non-PDF content). Open it as a webpage instead.');
        }
      }
      if (saveOffline) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('smartlearn_lib_offline_${resource.id}', true);
        await prefs.setString(
          'smartlearn_lib_offline_meta_${resource.id}',
          jsonEncode(resource.toJson()),
        );
      }
      return destPath;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw Exception('Download canceled.');
      }
      throw Exception(_extractError(e, 'Could not download resource file.'));
    }
  }

  Future<void> cacheExtractedPageText(int resourceId, int pageNumber, String text) async {
    if (text.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'smartlearn_lib_offline_pages_$resourceId';
      final raw = prefs.getString(key);
      final Map<String, dynamic> map = raw != null && raw.isNotEmpty
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};
      map['$pageNumber'] = text;
      await prefs.setString(key, jsonEncode(map));
    } catch (_) {}
  }

  Future<String?> getCachedOfflinePageText(int resourceId, int pageNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('smartlearn_lib_offline_pages_$resourceId');
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map;
      return map['$pageNumber']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<List<LibraryResourceModel>> listOfflineDownloadedResources() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final out = <LibraryResourceModel>[];
      for (final key in prefs.getKeys()) {
        if (!key.startsWith('smartlearn_lib_offline_meta_')) continue;
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) continue;
        try {
          final parsed = LibraryResourceModel.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          );
          final local = await getLocalOfflineFilePath(parsed.id);
          if (local != null) {
            out.add(parsed);
          }
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> removeLocalOfflineFile(int resourceId) async {
    try {
      final dir = await _offlineDir();
      for (final ext in const ['pdf', 'docx', 'pptx']) {
        final f = File('${dir.path}/res_$resourceId.$ext');
        if (await f.exists()) {
          await f.delete();
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('smartlearn_lib_offline_$resourceId');
      await prefs.remove('smartlearn_lib_offline_meta_$resourceId');
      await prefs.remove('smartlearn_lib_offline_pages_$resourceId');
    } catch (_) {}
  }

  // ==========================================
  // BOOKMARKS & READING PROGRESS
  // ==========================================

  Future<List<LibraryResourceModel>> getReadingHistory({int limit = 10}) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/reading-history',
        queryParameters: {'limit': limit},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryResourceModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load reading history.'));
    }
  }

  Future<void> upsertBookmark({
    required int resourceId,
    int pageNumber = 1,
    bool isFavorite = true,
    String? note,
  }) async {
    try {
      await _apiClient.dio.post(
        '/library/resources/$resourceId/bookmarks',
        data: {
          'page_number': pageNumber,
          'is_favorite': isFavorite,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update bookmark.'));
    }
  }

  Future<void> removeBookmark({required int resourceId, int? pageNumber}) async {
    try {
      await _apiClient.dio.delete(
        '/library/resources/$resourceId/bookmarks',
        queryParameters: {
          if (pageNumber != null) 'page_number': pageNumber,
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not remove bookmark.'));
    }
  }

  Future<void> updateReadingProgress({
    required int resourceId,
    required int currentPage,
    required int totalPages,
    bool? isCompleted,
  }) async {
    try {
      await _apiClient.dio.post(
        '/library/resources/$resourceId/progress',
        data: {
          'current_page': currentPage,
          'total_pages': totalPages,
          if (isCompleted != null) 'is_completed': isCompleted,
        },
      );
    } on DioException catch (_) {}
  }

  // ==========================================
  // ADMIN & TEACHER MANAGEMENT
  // ==========================================

  Future<LibraryInstitutionModel> adminCreateInstitution({
    required String name,
    required String code,
    String institutionType = 'Public University',
    String city = 'Addis Ababa',
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/institutions',
        data: {
          'name': name.trim(),
          'code': code.trim().toUpperCase(),
          'institution_type': institutionType,
          'city': city.trim(),
          'country': 'Ethiopia',
        },
      );
      return LibraryInstitutionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create institution.'));
    }
  }

  Future<LibraryFacultyModel> adminCreateFaculty({
    required int institutionId,
    required String name,
    String? code,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/faculties',
        data: {
          'institution_id': institutionId,
          'name': name.trim(),
          if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
        },
      );
      return LibraryFacultyModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create faculty.'));
    }
  }

  Future<LibraryDepartmentModel> adminCreateDepartment({
    required int institutionId,
    required int facultyId,
    required String programType,
    required String name,
    String degreeAwarded = 'BSc',
    int durationYears = 4,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/departments',
        data: {
          'institution_id': institutionId,
          'faculty_id': facultyId,
          'program_type': programType,
          'name': name.trim(),
          'degree_awarded': degreeAwarded.trim(),
          'duration_years': durationYears,
        },
      );
      return LibraryDepartmentModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create department.'));
    }
  }

  Future<LibraryCourseModel> adminCreateCourse({
    required int departmentId,
    required int academicYearId,
    required int semesterId,
    required String code,
    required String title,
    double creditHours = 3.0,
    String? description,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/courses',
        data: {
          'department_id': departmentId,
          'academic_year_id': academicYearId,
          'semester_id': semesterId,
          'code': code.trim(),
          'title': title.trim(),
          'credit_hours': creditHours,
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        },
      );
      return LibraryCourseModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create course.'));
    }
  }

  Future<PaginatedLibraryResources> adminListResources({
    String? search,
    int? subjectId,
    int? courseId,
    bool? isPublished,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/admin/resources',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (subjectId != null) 'subject_id': subjectId,
          if (courseId != null) 'course_id': courseId,
          if (isPublished != null) 'is_published': isPublished,
          'limit': limit,
          'offset': offset,
        },
      );
      return PaginatedLibraryResources.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load admin resource list.'));
    }
  }

  Future<List<LibraryResourceSourceModel>> adminListSources() async {
    try {
      final res = await _apiClient.dio.get('/library/admin/sources');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => LibraryResourceSourceModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load source collections.'));
    }
  }

  Future<LibraryResourceSourceModel> adminCreateSource({
    required String name,
    required String collectionUrl,
    String sourceType = 'ethiopian_curriculum',
    String? ownerOrganization,
    String licenseSummary = 'Verify license before redistribution',
    String? accessConditions,
    String? description,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/sources',
        data: {
          'name': name.trim(),
          'collection_url': collectionUrl.trim(),
          'source_type': sourceType,
          if (ownerOrganization != null && ownerOrganization.trim().isNotEmpty)
            'owner_organization': ownerOrganization.trim(),
          'license_summary': licenseSummary.trim(),
          if (accessConditions != null && accessConditions.trim().isNotEmpty)
            'access_conditions': accessConditions.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
      );
      return LibraryResourceSourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create resource source.'));
    }
  }

  Future<void> adminDeleteSource(int sourceId) async {
    try {
      await _apiClient.dio.delete('/library/admin/sources/$sourceId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not delete resource source.'));
    }
  }

  Future<LibraryResourceModel> adminImportFromUrl({
    required String url,
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? resourceType,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources/import-url',
        data: {
          'url': url.trim(),
          'title': title.trim(),
          'author': author.trim().isEmpty ? 'Unknown' : author.trim(),
          'category_id': categoryId,
          if (sourceId != null) 'source_id': sourceId,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
          if (courseId != null) 'course_id': courseId,
          if (edition != null && edition.trim().isNotEmpty) 'edition': edition.trim(),
          'language': language,
          if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
          if (license != null && license.trim().isNotEmpty) 'license': license.trim(),
          if (discipline != null && discipline.trim().isNotEmpty) 'discipline': discipline.trim(),
          if (resourceType != null && resourceType.trim().isNotEmpty) 'resource_type': resourceType.trim(),
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
          'is_download_permitted': isDownloadPermitted,
          'is_published': isPublished,
          'allow_duplicate': allowDuplicate,
        },
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not import authorized document URL.'));
    }
  }

  Future<LibraryResourceModel> adminCreateLinkResource({
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    required String resourceKind,
    String? resourceType,
    required String externalUrl,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources',
        data: {
          'title': title.trim(),
          'author': author.trim(),
          'category_id': categoryId,
          if (sourceId != null) 'source_id': sourceId,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
          if (courseId != null) 'course_id': courseId,
          'resource_kind': resourceKind,
          if (resourceType != null && resourceType.trim().isNotEmpty) 'resource_type': resourceType.trim(),
          'external_url': externalUrl.trim(),
          if (edition != null && edition.trim().isNotEmpty) 'edition': edition.trim(),
          'language': language,
          if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
          if (license != null && license.trim().isNotEmpty) 'license': license.trim(),
          if (discipline != null && discipline.trim().isNotEmpty) 'discipline': discipline.trim(),
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
          'is_download_permitted': isDownloadPermitted,
          'is_published': isPublished,
          'allow_duplicate': allowDuplicate,
          'verification_status': resourceKind == 'video' ? 'Verified Video' : 'Official Link',
        },
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not add online resource.'));
    }
  }

  Future<LibraryResourceModel> adminUploadPdf({
    required File file,
    required String title,
    required String author,
    required int categoryId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
    void Function(int sent, int total)? onProgress,
  }) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: filename),
      'title': title.trim(),
      'author': author.trim().isEmpty ? 'Unknown' : author.trim(),
      'category_id': categoryId,
      if (gradeId != null) 'grade_id': gradeId,
      if (streamId != null) 'stream_id': streamId,
      if (subjectId != null) 'subject_id': subjectId,
      if (courseId != null) 'course_id': courseId,
      if (edition != null && edition.trim().isNotEmpty) 'edition': edition.trim(),
      'language': language,
      if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      'is_download_permitted': isDownloadPermitted,
      'is_published': isPublished,
      'allow_duplicate': allowDuplicate,
    });
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources/upload',
        data: formData,
        onSendProgress: onProgress,
        options: Options(contentType: 'multipart/form-data'),
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not upload document resource.'));
    }
  }

  Future<LibraryResourceModel> adminUploadDocumentWithMeta({
    required File file,
    required String title,
    required String author,
    required int categoryId,
    int? sourceId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    String? edition,
    String language = 'en',
    String? source,
    String? license,
    String? discipline,
    String? resourceType,
    String? description,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
    void Function(int sent, int total)? onProgress,
  }) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: filename),
      'title': title.trim(),
      'author': author.trim().isEmpty ? 'Unknown' : author.trim(),
      'category_id': categoryId,
      if (sourceId != null) 'source_id': sourceId,
      if (gradeId != null) 'grade_id': gradeId,
      if (streamId != null) 'stream_id': streamId,
      if (subjectId != null) 'subject_id': subjectId,
      if (courseId != null) 'course_id': courseId,
      if (edition != null && edition.trim().isNotEmpty) 'edition': edition.trim(),
      'language': language,
      if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
      if (license != null && license.trim().isNotEmpty) 'license': license.trim(),
      if (discipline != null && discipline.trim().isNotEmpty) 'discipline': discipline.trim(),
      if (resourceType != null && resourceType.trim().isNotEmpty) 'resource_type': resourceType.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      'is_download_permitted': isDownloadPermitted,
      'is_published': isPublished,
      'allow_duplicate': allowDuplicate,
    });
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources/upload',
        data: formData,
        onSendProgress: onProgress,
        options: Options(contentType: 'multipart/form-data'),
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not upload document resource.'));
    }
  }

  Future<LibraryBulkUploadResponse> adminBulkUploadPdfs({
    required List<File> files,
    required List<String> titles,
    required int categoryId,
    int? gradeId,
    int? streamId,
    int? subjectId,
    int? courseId,
    required String author,
    String? edition,
    String language = 'en',
    String? source,
    bool isDownloadPermitted = true,
    bool isPublished = true,
    bool allowDuplicate = false,
    void Function(int sent, int total)? onProgress,
  }) async {
    final multipartFiles = <MultipartFile>[];
    for (final file in files) {
      final fname = file.path.split(Platform.pathSeparator).last;
      multipartFiles.add(await MultipartFile.fromFile(file.path, filename: fname));
    }
    final formData = FormData.fromMap({
      'files': multipartFiles,
      'category_id': categoryId,
      if (gradeId != null) 'grade_id': gradeId,
      if (streamId != null) 'stream_id': streamId,
      if (subjectId != null) 'subject_id': subjectId,
      if (courseId != null) 'course_id': courseId,
      'author': author.trim().isEmpty ? 'Ethiopian Ministry of Education' : author.trim(),
      if (edition != null && edition.trim().isNotEmpty) 'edition': edition.trim(),
      'language': language,
      if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
      'is_download_permitted': isDownloadPermitted,
      'is_published': isPublished,
      'allow_duplicate': allowDuplicate,
      'titles_json': jsonEncode(titles),
    });
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources/bulk-upload',
        data: formData,
        onSendProgress: onProgress,
        options: Options(contentType: 'multipart/form-data'),
      );
      return LibraryBulkUploadResponse.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Bulk document upload failed.'));
    }
  }

  Future<LibraryResourceModel> adminReplacePdfFile(int resourceId, File file) async {
    final fname = file.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: fname),
    });
    try {
      final res = await _apiClient.dio.post(
        '/library/admin/resources/$resourceId/file',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not replace PDF file.'));
    }
  }

  Future<LibraryResourceModel> adminUpdateResource(
    int resourceId, {
    String? title,
    String? author,
    String? edition,
    String? language,
    String? source,
    int? sourceId,
    String? license,
    String? discipline,
    String? resourceType,
    String? description,
    String? externalUrl,
    bool? isPublished,
    bool? isDownloadPermitted,
  }) async {
    try {
      final res = await _apiClient.dio.patch(
        '/library/admin/resources/$resourceId',
        data: {
          if (title != null) 'title': title.trim(),
          if (author != null) 'author': author.trim(),
          if (edition != null) 'edition': edition.trim(),
          if (language != null) 'language': language,
          if (source != null) 'source': source.trim(),
          if (sourceId != null) 'source_id': sourceId,
          if (license != null) 'license': license.trim(),
          if (discipline != null) 'discipline': discipline.trim(),
          if (resourceType != null) 'resource_type': resourceType.trim(),
          if (description != null) 'description': description,
          if (externalUrl != null) 'external_url': externalUrl.trim(),
          if (isPublished != null) 'is_published': isPublished,
          if (isDownloadPermitted != null) 'is_download_permitted': isDownloadPermitted,
        },
      );
      return LibraryResourceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update resource metadata.'));
    }
  }

  Future<void> adminDeleteResource(int resourceId) async {
    try {
      await _apiClient.dio.delete('/library/admin/resources/$resourceId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not delete resource.'));
    }
  }

  // ==========================================
  // EDUCATION APP STORE CATALOG
  // ==========================================

  Future<List<EduAppCategoryModel>> getAppCategories() async {
    try {
      final res = await _apiClient.dio.get('/library/apps/categories');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => EduAppCategoryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load educational app categories.'));
    }
  }

  Future<List<EduAppModel>> listEduApps({
    String? categorySlug,
    String? search,
    bool favoritesOnly = false,
    bool recentOnly = false,
    int? gradeId,
    int? streamId,
    int? subjectId,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/library/apps',
        queryParameters: {
          if (categorySlug != null && categorySlug.isNotEmpty) 'category_slug': categorySlug,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (favoritesOnly) 'favorites_only': true,
          if (recentOnly) 'recent_only': true,
          if (gradeId != null) 'grade_id': gradeId,
          if (streamId != null) 'stream_id': streamId,
          if (subjectId != null) 'subject_id': subjectId,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => EduAppModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load educational apps.'));
    }
  }

  Future<EduAppModel> getEduAppDetail(int appId) async {
    try {
      final res = await _apiClient.dio.get('/library/apps/$appId');
      return EduAppModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load app details.'));
    }
  }

  Future<EduAppModel> setEduAppFavorite(int appId, bool isFavorite) async {
    try {
      final res = await _apiClient.dio.post(
        '/library/apps/$appId/favorite',
        data: {'is_favorite': isFavorite},
      );
      return EduAppModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update favorite status.'));
    }
  }

  Future<EduAppModel> recordEduAppOpened(int appId) async {
    try {
      final res = await _apiClient.dio.post('/library/apps/$appId/opened');
      return EduAppModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not record app launch.'));
    }
  }

  Future<List<EduAppModel>> adminListEduApps() async {
    try {
      final res = await _apiClient.dio.get('/library/admin/apps');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => EduAppModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load admin app catalog.'));
    }
  }

  Future<EduAppModel> adminCreateEduApp(Map<String, dynamic> payload) async {
    try {
      final res = await _apiClient.dio.post('/library/admin/apps', data: payload);
      return EduAppModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not add app to catalog.'));
    }
  }

  Future<EduAppModel> adminUpdateEduApp(int appId, Map<String, dynamic> payload) async {
    try {
      final res = await _apiClient.dio.patch('/library/admin/apps/$appId', data: payload);
      return EduAppModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update catalog app.'));
    }
  }

  Future<void> adminDeleteEduApp(int appId) async {
    try {
      await _apiClient.dio.delete('/library/admin/apps/$appId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not remove app from catalog.'));
    }
  }
}
