import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return LibraryRepository(apiClient);
});

class DocumentModel {
  final int id;
  final String title;
  final String category;
  final String filePath;
  final double fileSizeMb;
  final int pagesCount;
  final int currentPage;
  final bool isCompleted;
  final double progressPercentage;

  DocumentModel({
    required this.id,
    required this.title,
    required this.category,
    required this.filePath,
    required this.fileSizeMb,
    required this.pagesCount,
    this.currentPage = 1,
    this.isCompleted = false,
    this.progressPercentage = 0.0,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      id: json['id'],
      title: json['title'],
      category: json['category'] ?? 'General',
      filePath: json['file_path'],
      fileSizeMb: (json['file_size_mb'] as num?)?.toDouble() ?? 1.0,
      pagesCount: json['pages_count'] ?? 10,
      currentPage: json['current_page'] ?? 1,
      isCompleted: json['is_completed'] ?? false,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LibraryRepository {
  final ApiClient _apiClient;

  LibraryRepository(this._apiClient);

  Future<List<DocumentModel>> getDocuments({String? search, String? category}) async {
    try {
      final response = await _apiClient.dio.get('/documents', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (category != null && category.isNotEmpty) 'category': category,
      });
      final List data = response.data;
      return data.map((d) => DocumentModel.fromJson(d)).toList();
    } on DioException catch (_) {
      return _getMockDocuments();
    }
  }

  Future<void> updateReadingProgress(int documentId, int currentPage, int totalPages, bool isCompleted) async {
    try {
      await _apiClient.dio.post('/documents/$documentId/progress', data: {
        'current_page': currentPage,
        'total_pages': totalPages,
        'is_completed': isCompleted,
      });
    } on DioException catch (_) {}
  }

  List<DocumentModel> _getMockDocuments() {
    return [
      DocumentModel(
        id: 1,
        title: 'PostgreSQL 18 Architecture & pgvector Guide.pdf',
        category: 'Database Systems',
        filePath: '/docs/pg18_guide.pdf',
        fileSizeMb: 4.2,
        pagesCount: 142,
        currentPage: 45,
        progressPercentage: 31.7,
      ),
      DocumentModel(
        id: 2,
        title: 'Flutter Clean Architecture & Riverpod Handbook.pdf',
        category: 'Software Engineering',
        filePath: '/docs/flutter_clean.pdf',
        fileSizeMb: 2.8,
        pagesCount: 98,
        currentPage: 25,
        progressPercentage: 25.5,
      ),
      DocumentModel(
        id: 3,
        title: 'Advanced Machine Learning Lecture Notes.pdf',
        category: 'Artificial Intelligence',
        filePath: '/docs/ml_notes.pdf',
        fileSizeMb: 7.5,
        pagesCount: 210,
        currentPage: 189,
        progressPercentage: 90.0,
      ),
    ];
  }
}
