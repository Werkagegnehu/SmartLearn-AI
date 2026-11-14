import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return VideoRepository(client.dio);
});

class VideoModel {
  final int id;
  final String title;
  final String description;
  final String youtubeUrl;
  final String youtubeVideoId;
  final String thumbnailUrl;
  final int durationSeconds;
  final String channelTitle;
  final String category;
  final int? courseId;
  final int viewCount;
  final double progressPercentage;

  VideoModel({
    required this.id,
    required this.title,
    required this.description,
    required this.youtubeUrl,
    required this.youtubeVideoId,
    required this.thumbnailUrl,
    required this.durationSeconds,
    required this.channelTitle,
    required this.category,
    this.courseId,
    this.viewCount = 0,
    this.progressPercentage = 0.0,
  });

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    return VideoModel(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Educational Video',
      description: json['description'] as String? ?? '',
      youtubeUrl: json['youtube_url'] as String? ?? '',
      youtubeVideoId: json['youtube_video_id'] as String? ?? 'aircAruvnKk',
      thumbnailUrl: json['thumbnail_url'] as String? ?? '',
      durationSeconds: json['duration_seconds'] as int? ?? 600,
      channelTitle: json['channel_title'] as String? ?? 'SmartLearn Academy',
      category: json['category'] as String? ?? 'General',
      courseId: json['course_id'] as int?,
      viewCount: json['view_count'] as int? ?? 0,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class VideoRepository {
  final Dio _dio;

  VideoRepository(this._dio);

  Future<List<VideoModel>> getVideos({String? category, String? search}) async {
    try {
      final response = await _dio.get(
        '/videos',
        queryParameters: {
          if (category != null && category != 'All') 'category': category,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );
      if (response.data is List) {
        return (response.data as List)
            .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (_) {
      // Return offline/mock data if network request fails
      return [
        VideoModel(
          id: 1,
          title: "Neural Networks & Deep Learning",
          description: "Visual introduction to backpropagation, gradient descent, and neural layers.",
          youtubeUrl: "https://www.youtube.com/watch?v=aircAruvnKk",
          youtubeVideoId: "aircAruvnKk",
          thumbnailUrl: "https://images.unsplash.com/photo-1620712943543-bcc4688e7485?w=600&auto=format&fit=crop&q=80",
          durationSeconds: 1180,
          channelTitle: "3Blue1Brown",
          category: "Computer Science",
          progressPercentage: 65.0,
        ),
        VideoModel(
          id: 2,
          title: "Graph Algorithms & Tree Traversals",
          description: "Mastering BFS, DFS, Dijkstra, and topological sorting for software engineering exams.",
          youtubeUrl: "https://www.youtube.com/watch?v=RBSGKlAvoiM",
          youtubeVideoId: "RBSGKlAvoiM",
          thumbnailUrl: "https://images.unsplash.com/photo-1516116211227-bbc15c544e68?w=600&auto=format&fit=crop&q=80",
          durationSeconds: 1540,
          channelTitle: "CS Dojo",
          category: "Computer Science",
          progressPercentage: 100.0,
        ),
        VideoModel(
          id: 3,
          title: "Vector Calculus: Green's Theorem & Integrals",
          description: "Intuitive geometrical proofs for surface and line integrals.",
          youtubeUrl: "https://www.youtube.com/watch?v=rB83DpBJQsE",
          youtubeVideoId: "rB83DpBJQsE",
          thumbnailUrl: "https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=600&auto=format&fit=crop&q=80",
          durationSeconds: 2100,
          channelTitle: "MIT OpenCourseWare",
          category: "Mathematics",
          progressPercentage: 20.0,
        ),
      ];
    }
  }

  Future<void> updateProgress(int videoId, int positionSeconds, bool isCompleted) async {
    try {
      await _dio.post(
        '/videos/$videoId/progress',
        data: {
          'current_position_seconds': positionSeconds,
          'is_completed': isCompleted,
        },
      );
    } catch (_) {}
  }
}
