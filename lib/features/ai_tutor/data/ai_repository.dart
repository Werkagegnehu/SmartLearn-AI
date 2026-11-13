import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AiRepository(apiClient);
});

class AiMessageModel {
  final int id;
  final String role;
  final String content;

  AiMessageModel({required this.id, required this.role, required this.content});

  factory AiMessageModel.fromJson(Map<String, dynamic> json) {
    return AiMessageModel(
      id: json['id'] ?? 0,
      role: json['role'],
      content: json['content'],
    );
  }
}

class AiConversationModel {
  final int id;
  final String title;
  final String provider;
  final String model;
  final List<AiMessageModel> messages;

  AiConversationModel({
    required this.id,
    required this.title,
    required this.provider,
    required this.model,
    required this.messages,
  });

  factory AiConversationModel.fromJson(Map<String, dynamic> json) {
    var rawMsgs = json['messages'] as List? ?? [];
    return AiConversationModel(
      id: json['id'],
      title: json['title'],
      provider: json['provider'],
      model: json['model'],
      messages: rawMsgs.map((m) => AiMessageModel.fromJson(m)).toList(),
    );
  }
}

class AiRepository {
  final ApiClient _apiClient;

  AiRepository(this._apiClient);

  Future<List<AiConversationModel>> getConversations() async {
    try {
      final response = await _apiClient.dio.get('/ai/conversations');
      final List data = response.data;
      return data.map((c) => AiConversationModel.fromJson(c)).toList();
    } on DioException catch (_) {
      return [];
    }
  }

  Future<AiMessageModel> sendMessage({
    int? conversationId,
    required String message,
    required String provider,
    required String model,
  }) async {
    try {
      final response = await _apiClient.dio.post('/ai/chat', data: {
        if (conversationId != null) 'conversation_id': conversationId,
        'message': message,
        'provider': provider,
        'model': model,
      });
      return AiMessageModel.fromJson(response.data['message']);
    } on DioException catch (_) {
      // Mock Response for fallback
      await Future.delayed(const Duration(seconds: 1));
      return AiMessageModel(
        id: DateTime.now().millisecondsSinceEpoch,
        role: 'assistant',
        content: 'This is a mock fallback response generated locally because the server is unreachable. You said: "$message"',
      );
    }
  }
}
