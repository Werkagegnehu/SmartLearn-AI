import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AiRepository(apiClient);
});

class AiAttachmentModel {
  final int id;
  final String originalFilename;
  final String mimeType;
  final int fileSize;
  final String attachmentType; // "image" or "document"
  final String extractionStatus;
  final String? extractedText;
  final DateTime? createdAt;

  AiAttachmentModel({
    required this.id,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSize,
    required this.attachmentType,
    required this.extractionStatus,
    this.extractedText,
    this.createdAt,
  });

  factory AiAttachmentModel.fromJson(Map<String, dynamic> json) {
    return AiAttachmentModel(
      id: json['id'] ?? 0,
      originalFilename: json['original_filename'] ?? 'file',
      mimeType: json['mime_type'] ?? '',
      fileSize: json['file_size'] ?? 0,
      attachmentType: json['attachment_type'] ?? 'document',
      extractionStatus: json['extraction_status'] ?? 'pending',
      extractedText: json['extracted_text'],
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at']) : null,
    );
  }

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class AiMessageModel {
  final int id;
  final String role;
  final String content;
  final List<AiAttachmentModel> attachments;

  AiMessageModel({
    required this.id,
    required this.role,
    required this.content,
    this.attachments = const [],
  });

  factory AiMessageModel.fromJson(Map<String, dynamic> json) {
    var rawAtts = json['attachments'] as List? ?? [];
    return AiMessageModel(
      id: json['id'] ?? 0,
      role: json['role'],
      content: json['content'],
      attachments: rawAtts.map((a) => AiAttachmentModel.fromJson(a)).toList(),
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

  Future<AiAttachmentModel> uploadAttachment({
    required String filePath,
    required String fileName,
    int? conversationId,
    void Function(int, int)? onSendProgress,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
        if (conversationId != null) 'conversation_id': conversationId,
      });

      final response = await _apiClient.dio.post(
        '/ai/attachments/upload',
        data: formData,
        onSendProgress: onSendProgress,
      );
      return AiAttachmentModel.fromJson(response.data);
    } on DioException catch (e) {
      final errorData = e.response?.data;
      String errorMessage = 'Upload failed. Please try again.';
      if (errorData is Map && errorData.containsKey('detail')) {
        errorMessage = errorData['detail'].toString();
      } else if (e.message != null && e.message!.isNotEmpty) {
        errorMessage = e.message!;
      }
      throw Exception(errorMessage);
    }
  }

  Future<void> deleteAttachment(int id) async {
    try {
      await _apiClient.dio.delete('/ai/attachments/$id');
    } on DioException catch (e) {
      final errorData = e.response?.data;
      String errorMessage = 'Failed to delete attachment.';
      if (errorData is Map && errorData.containsKey('detail')) {
        errorMessage = errorData['detail'].toString();
      }
      throw Exception(errorMessage);
    }
  }

  Future<List<AiAttachmentModel>> getConversationAttachments(int conversationId) async {
    try {
      final response = await _apiClient.dio.get('/ai/conversations/$conversationId/attachments');
      final List data = response.data;
      return data.map((a) => AiAttachmentModel.fromJson(a)).toList();
    } on DioException catch (_) {
      return [];
    }
  }

  Future<AiMessageModel> sendMessage({
    int? conversationId,
    required String message,
    required String provider,
    required String model,
    List<int>? attachmentIds,
  }) async {
    try {
      final response = await _apiClient.dio.post('/ai/chat', data: {
        if (conversationId != null) 'conversation_id': conversationId,
        'message': message,
        'provider': provider,
        'model': model,
        if (attachmentIds != null && attachmentIds.isNotEmpty)
          'attachment_ids': attachmentIds,
      });
      return AiMessageModel.fromJson(response.data['message']);
    } on DioException catch (e) {
      final errorData = e.response?.data;
      String errorMessage = 'Server unreachable. Please verify backend is running.';
      if (errorData is Map && errorData.containsKey('detail')) {
        errorMessage = errorData['detail'].toString();
      } else if (e.message != null && e.message!.isNotEmpty) {
        errorMessage = e.message!;
      }
      throw Exception(errorMessage);
    }
  }
}
