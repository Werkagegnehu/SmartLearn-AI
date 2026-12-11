import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final ragRepositoryProvider = Provider<RagRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return RagRepository(apiClient);
});

class SearchResultChunkModel {
  final int documentId;
  final String documentTitle;
  final int pageNumber;
  final String textContent;
  final double similarityScore;

  SearchResultChunkModel({
    required this.documentId,
    required this.documentTitle,
    required this.pageNumber,
    required this.textContent,
    required this.similarityScore,
  });

  factory SearchResultChunkModel.fromJson(Map<String, dynamic> json) {
    return SearchResultChunkModel(
      documentId: json['document_id'] ?? 0,
      documentTitle: json['document_title'] ?? '',
      pageNumber: json['page_number'] ?? 1,
      textContent: json['text_content'] ?? '',
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class RagAnswerResponseModel {
  final String answer;
  final List<SearchResultChunkModel> sources;

  RagAnswerResponseModel({
    required this.answer,
    required this.sources,
  });

  factory RagAnswerResponseModel.fromJson(Map<String, dynamic> json) {
    var rawSources = json['sources'] as List? ?? [];
    return RagAnswerResponseModel(
      answer: json['answer'] ?? '',
      sources: rawSources.map((s) => SearchResultChunkModel.fromJson(s)).toList(),
    );
  }
}

class RagRepository {
  final ApiClient _apiClient;

  RagRepository(this._apiClient);

  Future<RagAnswerResponseModel> askDocument({
    required String query,
    int? documentId,
    String provider = 'openrouter',
    String model = 'openai/gpt-4o',
  }) async {
    try {
      final response = await _apiClient.dio.post('/rag/ask', data: {
        'query': query,
        if (documentId != null) 'document_id': documentId,
        'provider': provider,
        'model': model,
      });
      return RagAnswerResponseModel.fromJson(response.data);
    } on DioException catch (_) {
      // Mock Fallback
      await Future.delayed(const Duration(seconds: 1));
      return RagAnswerResponseModel(
        answer: 'This is a mock RAG answer retrieved locally because the server is offline. Vector embeddings and pgvector semantic search are foundational to RAG systems as they allow finding relevant document chunks based on conceptual similarity rather than keyword matching.',
        sources: [
          SearchResultChunkModel(
            documentId: documentId ?? 1,
            documentTitle: 'PostgreSQL 18 Architecture Guide.pdf',
            pageNumber: 42,
            textContent: 'Vector embeddings and pgvector semantic search are foundational to RAG systems...',
            similarityScore: 0.95,
          )
        ],
      );
    }
  }
}
