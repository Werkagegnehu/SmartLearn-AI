import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';

final selectedVideoCategoryProvider = StateProvider<String>((ref) => 'All');
final selectedGrade9SubjectProvider = StateProvider<String>((ref) => 'All');
final selectedGrade9UnitProvider = StateProvider<String>((ref) => 'All');
final selectedGrade9LanguageProvider = StateProvider<String>((ref) => 'All');
final grade9SearchQueryProvider = StateProvider<String>((ref) => '');

// Hierarchical browse tree provider (backward-compatible default Grade 9)
final grade9BrowseTreeProvider = FutureProvider<VideoBrowseTree>((ref) async {
  final repo = ref.watch(videoRepositoryProvider);
  return repo.getVideoBrowseTree(gradeLevel: 'Grade 9');
});

final videoBrowseTreeByGradeProvider = FutureProvider.family<VideoBrowseTree, String>((ref, grade) async {
  final repo = ref.watch(videoRepositoryProvider);
  return repo.getVideoBrowseTree(gradeLevel: grade);
});

// General video list provider (backward compatible)
final videoListProvider = FutureProvider<List<VideoModel>>((ref) async {
  final repo = ref.watch(videoRepositoryProvider);
  final category = ref.watch(selectedVideoCategoryProvider);
  return repo.getVideos(category: category);
});

// Grade 9 filtered video lessons provider (backward compatible)
final grade9VideoListProvider = FutureProvider<List<VideoModel>>((ref) async {
  final repo = ref.watch(videoRepositoryProvider);
  final subject = ref.watch(selectedGrade9SubjectProvider);
  final unit = ref.watch(selectedGrade9UnitProvider);
  final language = ref.watch(selectedGrade9LanguageProvider);
  final search = ref.watch(grade9SearchQueryProvider);

  return repo.getVideos(
    gradeLevel: 'Grade 9',
    subject: subject,
    unit: unit,
    language: language,
    search: search,
    isVerified: true,
    limit: 150,
  );
});

// New Video Library Discovery Providers
final videoSourcesProvider = FutureProvider<List<VideoSourceModel>>((ref) async {
  return ref.watch(videoRepositoryProvider).getSources();
});

final videoDepartmentTracksProvider = FutureProvider<List<VideoDepartmentTrackModel>>((ref) async {
  return ref.watch(videoRepositoryProvider).getDepartmentTracks();
});

final continueWatchingVideosProvider = FutureProvider<List<VideoModel>>((ref) async {
  return ref.watch(videoRepositoryProvider).getContinueWatching();
});

final recentlyWatchedVideosProvider = FutureProvider<List<VideoModel>>((ref) async {
  return ref.watch(videoRepositoryProvider).getRecentlyWatched();
});

final favoriteVideosProvider = FutureProvider<List<VideoModel>>((ref) async {
  return ref.watch(videoRepositoryProvider).getFavoriteVideos();
});

class VideoFilterQuery {
  final String? gradeLevel;
  final int? gradeId;
  final int? streamId;
  final int? subjectId;
  final String? subject;
  final String? unit;
  final int? institutionId;
  final int? facultyId;
  final int? departmentId;
  final String? departmentName;
  final int? academicYearId;
  final int? semesterId;
  final int? libraryCourseId;
  final int? sourceId;
  final String? language;
  final bool favoritesOnly;
  final String? search;

  const VideoFilterQuery({
    this.gradeLevel,
    this.gradeId,
    this.streamId,
    this.subjectId,
    this.subject,
    this.unit,
    this.institutionId,
    this.facultyId,
    this.departmentId,
    this.departmentName,
    this.academicYearId,
    this.semesterId,
    this.libraryCourseId,
    this.sourceId,
    this.language,
    this.favoritesOnly = false,
    this.search,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoFilterQuery &&
          gradeLevel == other.gradeLevel &&
          gradeId == other.gradeId &&
          streamId == other.streamId &&
          subjectId == other.subjectId &&
          subject == other.subject &&
          unit == other.unit &&
          institutionId == other.institutionId &&
          facultyId == other.facultyId &&
          departmentId == other.departmentId &&
          departmentName == other.departmentName &&
          academicYearId == other.academicYearId &&
          semesterId == other.semesterId &&
          libraryCourseId == other.libraryCourseId &&
          sourceId == other.sourceId &&
          language == other.language &&
          favoritesOnly == other.favoritesOnly &&
          search == other.search;

  @override
  int get hashCode => Object.hash(
        gradeLevel,
        gradeId,
        streamId,
        subjectId,
        subject,
        unit,
        institutionId,
        facultyId,
        departmentId,
        departmentName,
        academicYearId,
        semesterId,
        libraryCourseId,
        sourceId,
        language,
        favoritesOnly,
        search,
      );
}

final filteredVideoLessonsProvider =
    FutureProvider.family<List<VideoModel>, VideoFilterQuery>((ref, q) async {
  return ref.watch(videoRepositoryProvider).getVideos(
        gradeLevel: q.gradeLevel,
        gradeId: q.gradeId,
        streamId: q.streamId,
        subjectId: q.subjectId,
        subject: q.subject,
        unit: q.unit,
        institutionId: q.institutionId,
        facultyId: q.facultyId,
        departmentId: q.departmentId,
        departmentName: q.departmentName,
        academicYearId: q.academicYearId,
        semesterId: q.semesterId,
        libraryCourseId: q.libraryCourseId,
        sourceId: q.sourceId,
        language: q.language,
        favoritesOnly: q.favoritesOnly,
        search: q.search,
        limit: 150,
      );
});
