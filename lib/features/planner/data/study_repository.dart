import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final studyRepositoryProvider = Provider<StudyRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return StudyRepository(apiClient);
});

class StudyTaskModel {
  final int id;
  final String title;
  final String? description;
  final String priority;
  final bool isCompleted;

  StudyTaskModel({
    required this.id,
    required this.title,
    this.description,
    required this.priority,
    required this.isCompleted,
  });

  factory StudyTaskModel.fromJson(Map<String, dynamic> json) {
    return StudyTaskModel(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      priority: json['priority'] ?? 'Medium',
      isCompleted: json['is_completed'] ?? false,
    );
  }
}

class FlashcardModel {
  final int id;
  final String frontContent;
  final String backContent;

  FlashcardModel({required this.id, required this.frontContent, required this.backContent});

  factory FlashcardModel.fromJson(Map<String, dynamic> json) {
    return FlashcardModel(
      id: json['id'],
      frontContent: json['front_content'],
      backContent: json['back_content'],
    );
  }
}

class FlashcardDeckModel {
  final int id;
  final String title;
  final String? description;
  final List<FlashcardModel> cards;

  FlashcardDeckModel({required this.id, required this.title, this.description, required this.cards});

  factory FlashcardDeckModel.fromJson(Map<String, dynamic> json) {
    var rawCards = json['cards'] as List? ?? [];
    return FlashcardDeckModel(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      cards: rawCards.map((c) => FlashcardModel.fromJson(c)).toList(),
    );
  }
}

class StudyRepository {
  final ApiClient _apiClient;

  StudyRepository(this._apiClient);

  Future<List<StudyTaskModel>> getTasks() async {
    try {
      final response = await _apiClient.dio.get('/study/tasks');
      final List data = response.data;
      return data.map((t) => StudyTaskModel.fromJson(t)).toList();
    } on DioException catch (_) {
      return [
        StudyTaskModel(id: 1, title: 'Review Machine Learning Chapter 3', priority: 'High', isCompleted: false),
        StudyTaskModel(id: 2, title: 'Complete FastAPI Assignment', priority: 'Medium', isCompleted: true),
      ];
    }
  }

  Future<StudyTaskModel> createTask(String title, String priority) async {
    final response = await _apiClient.dio.post('/study/tasks', data: {
      'title': title,
      'priority': priority,
    });
    return StudyTaskModel.fromJson(response.data);
  }

  Future<void> completeTask(int taskId) async {
    await _apiClient.dio.put('/study/tasks/$taskId/complete');
  }

  Future<List<FlashcardDeckModel>> getDecks() async {
    try {
      final response = await _apiClient.dio.get('/study/decks');
      final List data = response.data;
      return data.map((d) => FlashcardDeckModel.fromJson(d)).toList();
    } on DioException catch (_) {
      return [
        FlashcardDeckModel(id: 1, title: 'AI Glossary', description: 'Core AI terminology', cards: [
          FlashcardModel(id: 101, frontContent: 'What is RAG?', backContent: 'Retrieval-Augmented Generation'),
          FlashcardModel(id: 102, frontContent: 'What does pgvector do?', backContent: 'Allows PostgreSQL to store and query vector embeddings natively.'),
        ]),
      ];
    }
  }

  Future<void> reviewFlashcard(int cardId, int qualityScore) async {
    await _apiClient.dio.post('/study/flashcards/$cardId/review', data: {'quality': qualityScore});
  }
}
