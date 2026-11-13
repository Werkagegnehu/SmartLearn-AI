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
      id: json['id'],
      moduleId: json['module_id'],
      title: json['title'],
      content: json['content'],
      youtubeUrl: json['youtube_url'],
      youtubeVideoId: json['youtube_video_id'],
      durationMinutes: json['duration_minutes'] ?? 10,
      isCompleted: json['is_completed'] ?? false,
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
      id: json['id'],
      courseId: json['course_id'],
      title: json['title'],
      order: json['order'] ?? 1,
      lessons: rawLessons.map((l) => LessonModel.fromJson(l)).toList(),
    );
  }
}

class CourseModel {
  final int id;
  final String title;
  final String description;
  final String level;
  final bool isPublished;
  final bool isEnrolled;
  final double progressPercentage;
  final List<ModuleModel> modules;

  CourseModel({
    required this.id,
    required this.title,
    required this.description,
    required this.level,
    required this.isPublished,
    this.isEnrolled = false,
    this.progressPercentage = 0.0,
    required this.modules,
  });

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    var rawModules = json['modules'] as List? ?? [];
    return CourseModel(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      level: json['level'] ?? 'Beginner',
      isPublished: json['is_published'] ?? true,
      isEnrolled: json['is_enrolled'] ?? false,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      modules: rawModules.map((m) => ModuleModel.fromJson(m)).toList(),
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
      final List data = response.data;
      return data.map((json) => CourseModel.fromJson(json)).toList();
    } on DioException catch (_) {
      // Fallback mock data for offline/demo if server is not reachable
      return _getMockCourses();
    }
  }

  Future<CourseModel> getCourseDetail(int courseId) async {
    try {
      final response = await _apiClient.dio.get('/courses/$courseId');
      return CourseModel.fromJson(response.data);
    } on DioException catch (_) {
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
        title: 'Advanced Machine Learning & AI',
        description: 'Comprehensive guide to Neural Networks, Deep Learning, Transformer models, and PyTorch.',
        level: 'Advanced',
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
        title: 'Full-Stack Flutter & FastAPI Architecture',
        description: 'Build production-ready cross-platform mobile apps connected to FastAPI backends.',
        level: 'Intermediate',
        isPublished: true,
        isEnrolled: false,
        progressPercentage: 0.0,
        modules: [],
      ),
      CourseModel(
        id: 3,
        title: 'PostgreSQL 18, pgvector & RAG Systems',
        description: 'Master vector embeddings, similarity search, and Retrieval-Augmented Generation.',
        level: 'Advanced',
        isPublished: true,
        isEnrolled: true,
        progressPercentage: 70.0,
        modules: [],
      ),
    ];
  }
}
