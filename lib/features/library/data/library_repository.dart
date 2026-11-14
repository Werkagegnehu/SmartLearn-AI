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

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Document',
      author: json['author'] as String? ?? 'Academic Author',
      category: json['category'] as String? ?? 'General',
      description: json['description'] as String? ?? '',
      coverImageUrl: json['cover_image_url'] as String? ?? '',
      filePath: json['file_path'] as String? ?? '',
      fileSizeMb: (json['file_size_mb'] as num?)?.toDouble() ?? 1.0,
      pagesCount: json['pages_count'] as int? ?? 10,
      currentPage: json['current_page'] as int? ?? 1,
      isCompleted: json['is_completed'] as bool? ?? false,
      progressPercentage: (json['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      isBook: json['is_book'] as bool? ?? false,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.9,
      downloadCount: json['download_count'] as int? ?? 120,
    );
  }
}

class LibraryRepository {
  final ApiClient _apiClient;

  LibraryRepository(this._apiClient);

  Future<List<DocumentModel>> getDocuments({String? search, String? category, bool? isBook}) async {
    try {
      final response = await _apiClient.dio.get('/documents', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (category != null && category.isNotEmpty && category != 'All') 'category': category,
        if (isBook != null) 'is_book': isBook,
      });
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((d) => DocumentModel.fromJson(d as Map<String, dynamic>)).toList();
      }
      return _getMockDocuments();
    } catch (_) {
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
        title: 'Artificial Intelligence: A Modern Approach',
        author: 'Stuart Russell & Peter Norvig',
        category: 'Computer Science',
        description: 'Comprehensive textbook on algorithmic search, multi-agent logic, knowledge representation, deep neural architectures, and ethical AI systems.',
        coverImageUrl: 'https://images.unsplash.com/photo-1620712943543-bcc4688e7485?w=500&auto=format&fit=crop&q=80',
        filePath: 'https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf',
        fileSizeMb: 14.2,
        pagesCount: 1152,
        currentPage: 45,
        progressPercentage: 31.7,
        isBook: true,
        rating: 4.9,
        downloadCount: 8900,
      ),
      DocumentModel(
        id: 2,
        title: 'Introduction to Algorithms (CLRS 4th Edition)',
        author: 'Thomas H. Cormen et al.',
        category: 'Computer Science',
        description: 'The standard algorithm bible for university students, covering graph algorithms, amortized runtime analysis, dynamic programming, and data structures.',
        coverImageUrl: 'https://images.unsplash.com/photo-1516116211227-bbc15c544e68?w=500&auto=format&fit=crop&q=80',
        filePath: 'https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf',
        fileSizeMb: 22.8,
        pagesCount: 1312,
        currentPage: 25,
        progressPercentage: 18.5,
        isBook: true,
        rating: 5.0,
        downloadCount: 12400,
      ),
      DocumentModel(
        id: 3,
        title: 'Calculus: Early Transcendentals',
        author: 'James Stewart',
        category: 'Mathematics',
        description: 'Classic textbook on single variable and multivariable calculus with rigorous step-by-step problem sets and proofs.',
        coverImageUrl: 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=500&auto=format&fit=crop&q=80',
        filePath: 'https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf',
        fileSizeMb: 18.5,
        pagesCount: 960,
        currentPage: 189,
        progressPercentage: 90.0,
        isBook: true,
        rating: 4.8,
        downloadCount: 7600,
      ),
      DocumentModel(
        id: 4,
        title: 'PostgreSQL 18 Architecture & pgvector Guide',
        author: 'PostgreSQL Global Development Group',
        category: 'Database Systems',
        description: 'Official deep dive into query planning, WAL logging, B-tree indexes, and HNSW high-dimensional vector search for AI agents.',
        coverImageUrl: 'https://images.unsplash.com/photo-1544383835-bda2bc66a55d?w=500&auto=format&fit=crop&q=80',
        filePath: 'https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf',
        fileSizeMb: 6.8,
        pagesCount: 240,
        currentPage: 60,
        progressPercentage: 25.0,
        isBook: false,
        rating: 4.9,
        downloadCount: 4200,
      ),
    ];
  }
}
