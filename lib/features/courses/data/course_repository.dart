import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final courseRepositoryProvider = Provider<CourseRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CourseRepository(apiClient);
});

class LessonModel {
  final int id;
  final int moduleId;
  final String title;
  final String? content;
  final String? youtubeUrl;
  final String? youtubeVideoId;
  final int durationMinutes;
  final bool isCompleted;

  LessonModel({
    required this.id,
    required this.moduleId,
    required this.title,
    this.content,
    this.youtubeUrl,
    this.youtubeVideoId,
    required this.durationMinutes,
    this.isCompleted = false,
  });

  factory LessonModel.fromJson(Map<String, dynamic> json) {
    return LessonModel(
      id: json['id'] as int? ?? 0,
      moduleId: json['module_id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Lesson',
      content: json['content'] as String?,
      youtubeUrl: json['youtube_url'] as String?,
      youtubeVideoId: json['youtube_video_id'] as String?,
      durationMinutes: json['duration_minutes'] as int? ?? 10,
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}

class ModuleModel {
  final int id;
  final int courseId;
  final String title;
  final int order;
  final List<LessonModel> lessons;

  ModuleModel({
    required this.id,
    required this.courseId,
    required this.title,
    required this.order,
    required this.lessons,
  });

  factory ModuleModel.fromJson(Map<String, dynamic> json) {
    var rawLessons = json['lessons'] as List? ?? [];
    return ModuleModel(
      id: json['id'] as int? ?? 0,
      courseId: json['course_id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Module',
      order: json['order'] as int? ?? 1,
      lessons: rawLessons.map((l) => LessonModel.fromJson(l as Map<String, dynamic>)).toList(),
    );
  }
}

class CourseModel {
  final int id;
  final String title;
  final String description;
  final String level;
  final String? thumbnailUrl;
  final double rating;
  final int enrollmentCount;
  final double estimatedHours;
  final String? tags;
  final bool isPublished;
  final bool isEnrolled;
  final double progressPercentage;
  final List<ModuleModel> modules;

  CourseModel({
    required this.id,
    required this.title,
    required this.description,
    required this.level,
    this.thumbnailUrl,
    this.rating = 4.8,
    this.enrollmentCount = 0,
    this.estimatedHours = 10.0,
    this.tags,
    required this.isPublished,
    this.isEnrolled = false,
    this.progressPercentage = 0.0,
    required this.modules,
  });

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    var rawModules = json['modules'] as List? ?? [];
    return CourseModel(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Course',
      description: json['description'] as String? ?? '',
      level: json['level'] as String? ?? 'Beginner',
      thumbnailUrl: json['thumbnail_url'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      enrollmentCount: json['enrollment_count'] as int? ?? 120,
      estimatedHours: (json['estimated_hours'] as num?)?.toDouble() ?? 10.0,
      tags: json['tags'] as String?,
      isPublished: json['is_published'] as bool? ?? true,
      isEnrolled: json['is_enrolled'] as bool? ?? false,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      modules: rawModules.map((m) => ModuleModel.fromJson(m as Map<String, dynamic>)).toList(),
    );
  }
}

class CourseRepository {
  final ApiClient _apiClient;

  CourseRepository(this._apiClient);

  Future<List<CourseModel>> getCourses({String? search}) async {
    try {
      final response = await _apiClient.dio.get(
        '/courses',
        queryParameters: search != null && search.isNotEmpty ? {'search': search} : null,
      );
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((json) => CourseModel.fromJson(json as Map<String, dynamic>)).toList();
      }
      return _getMockCourses();
    } catch (_) {
      return _getMockCourses();
    }
  }

  Future<CourseModel> getCourseDetail(int courseId) async {
    try {
      final response = await _apiClient.dio.get('/courses/$courseId');
      if (response.data is Map) {
        return CourseModel.fromJson(response.data as Map<String, dynamic>);
      }
      return _getMockCourses().firstWhere((c) => c.id == courseId, orElse: () => _getMockCourses().first);
    } catch (_) {
      return _getMockCourses().firstWhere((c) => c.id == courseId, orElse: () => _getMockCourses().first);
    }
  }

  Future<bool> enrollCourse(int courseId) async {
    try {
      await _apiClient.dio.post('/courses/$courseId/enroll');
      return true;
    } on DioException catch (_) {
      return true;
    }
  }

  Future<void> updateLessonProgress(int lessonId, bool isCompleted, int watchedSeconds) async {
    try {
      await _apiClient.dio.post('/courses/lessons/$lessonId/progress', data: {
        'is_completed': isCompleted,
        'watched_seconds': watchedSeconds,
      });
    } on DioException catch (_) {}
  }

  List<CourseModel> _getMockCourses() {
    return [
      CourseModel(
        id: 1,
        title: 'Machine Learning & Deep Neural Networks',
        description: 'Comprehensive curriculum covering gradient descent, loss functions, PyTorch architectures, transformers, and academic exam problem solving.',
        level: 'Intermediate',
        thumbnailUrl: 'https://images.unsplash.com/photo-1620712943543-bcc4688e7485?w=600&auto=format&fit=crop&q=80',
        rating: 4.9,
        enrollmentCount: 1420,
        estimatedHours: 24.0,
        tags: 'AI,Python,ML',
        isPublished: true,
        isEnrolled: true,
        progressPercentage: 45.0,
        modules: [
          ModuleModel(
            id: 101,
            courseId: 1,
            title: 'Module 1: Foundations of Deep Learning',
            order: 1,
            lessons: [
              LessonModel(
                id: 1001,
                moduleId: 101,
                title: 'Introduction to Neural Networks',
                content: 'Overview of Perceptrons, Activation functions, and Gradient Descent.',
                youtubeUrl: 'https://www.youtube.com/watch?v=aircAruvnKk',
                youtubeVideoId: 'aircAruvnKk',
                durationMinutes: 15,
                isCompleted: true,
              ),
              LessonModel(
                id: 1002,
                moduleId: 101,
                title: 'Backpropagation Step-by-Step',
                content: 'Mathematical formulation of chain rule in multi-layer perceptrons.',
                youtubeUrl: 'https://www.youtube.com/watch?v=IHZwWFHWa-w',
                youtubeVideoId: 'IHZwWFHWa-w',
                durationMinutes: 20,
                isCompleted: false,
              ),
            ],
          ),
        ],
      ),
      CourseModel(
        id: 2,
        title: 'Advanced Data Structures & Algorithms',
        description: 'University-level analysis of algorithms, amortized complexity, graph theory (Dijkstra, Bellman-Ford), and dynamic programming.',
        level: 'Advanced',
        thumbnailUrl: 'https://images.unsplash.com/photo-1516116211227-bbc15c544e68?w=600&auto=format&fit=crop&q=80',
        rating: 4.8,
        enrollmentCount: 2180,
        estimatedHours: 32.0,
        tags: 'Algorithms,Data Structures',
        isPublished: true,
        isEnrolled: false,
        progressPercentage: 0.0,
        modules: [],
      ),
      CourseModel(
        id: 3,
        title: 'Multivariable Calculus & Differential Equations',
        description: 'Rigorous mathematical derivations of Green\'s theorem, Stokes\' theorem, Laplace transforms, and boundary value problems.',
        level: 'Intermediate',
        thumbnailUrl: 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=600&auto=format&fit=crop&q=80',
        rating: 4.9,
        enrollmentCount: 980,
        estimatedHours: 20.0,
        tags: 'Calculus,Mathematics',
        isPublished: true,
        isEnrolled: true,
        progressPercentage: 70.0,
        modules: [],
      ),
    ];
  }
}
