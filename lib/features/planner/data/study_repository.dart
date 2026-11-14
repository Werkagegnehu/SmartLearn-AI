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
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((t) => StudyTaskModel.fromJson(t as Map<String, dynamic>)).toList();
      }
      return _getMockTasks();
    } catch (_) {
      return _getMockTasks();
    }
  }

  List<StudyTaskModel> _getMockTasks() {
    return [
      StudyTaskModel(id: 1, title: 'Review Machine Learning Chapter 3', priority: 'High', isCompleted: false),
      StudyTaskModel(id: 2, title: 'Complete FastAPI Assignment', priority: 'Medium', isCompleted: true),
      StudyTaskModel(id: 3, title: 'Practice Graph Search Problems', priority: 'High', isCompleted: false),
    ];
  }

  Future<StudyTaskModel> createTask(String title, String priority) async {
    try {
      final response = await _apiClient.dio.post('/study/tasks', data: {
        'title': title,
        'priority': priority,
      });
      if (response.data is Map) {
        return StudyTaskModel.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return StudyTaskModel(
      id: DateTime.now().millisecondsSinceEpoch % 1000,
      title: title,
      priority: priority,
      isCompleted: false,
    );
  }

  Future<void> completeTask(int taskId) async {
    try {
      await _apiClient.dio.put('/study/tasks/$taskId/complete');
    } catch (_) {}
  }

  Future<List<FlashcardDeckModel>> getDecks() async {
    try {
      final response = await _apiClient.dio.get('/study/decks');
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((d) => FlashcardDeckModel.fromJson(d as Map<String, dynamic>)).toList();
      }
      return _getMockDecks();
    } catch (_) {
      return _getMockDecks();
    }
  }

  List<FlashcardDeckModel> _getMockDecks() {
    return [
      FlashcardDeckModel(id: 1, title: 'AI & Machine Learning Glossary', description: 'Core neural & algorithmic terminology', cards: [
        FlashcardModel(id: 101, frontContent: 'What is RAG in AI?', backContent: 'Retrieval-Augmented Generation: Grounding LLM responses on proprietary external documents.'),
        FlashcardModel(id: 102, frontContent: 'What does pgvector do?', backContent: 'Allows PostgreSQL to store and query high-dimensional vector embeddings natively with cosine similarity.'),
        FlashcardModel(id: 103, frontContent: 'Explain Vanishing Gradient', backContent: 'In deep networks, backpropagated gradients shrink exponentially through saturated activation functions.'),
      ]),
    ];
  }

  Future<void> reviewFlashcard(int cardId, int qualityScore) async {
    await _apiClient.dio.post('/study/flashcards/$cardId/review', data: {'quality': qualityScore});
  }
}
