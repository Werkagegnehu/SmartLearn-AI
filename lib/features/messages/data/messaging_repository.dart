import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:smartlearn_ai/features/messages/data/messaging_models.dart';

final messagingRepositoryProvider = Provider<MessagingRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return MessagingRepository(apiClient, storage);
});

class MessagingRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  MessagingRepository(this._apiClient, this._storage);

  String _extractError(DioException e, String fallback) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Offline or server unreachable. Your message can be retried once reconnected.';
    }
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is Map && detail['detail'] != null) return detail['detail'].toString();
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg']?.toString();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  Future<MessagingSummaryModel> getSummary() async {
    try {
      final res = await _apiClient.dio.get('/messages/summary');
      return MessagingSummaryModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load message summary.'));
    }
  }

  Future<MessagingPrivacySettings> getPrivacySettings() async {
    try {
      final res = await _apiClient.dio.get('/messages/privacy');
      return MessagingPrivacySettings.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load privacy settings.'));
    }
  }

  Future<MessagingPrivacySettings> updatePrivacySettings({
    bool? allowEmailDiscovery,
    bool? allowPhoneDiscovery,
    bool? allowMessageRequests,
    bool? showOnlineStatus,
    bool? notifyMessages,
  }) async {
    try {
      final res = await _apiClient.dio.patch('/messages/privacy', data: {
        if (allowEmailDiscovery != null) 'allow_email_discovery': allowEmailDiscovery,
        if (allowPhoneDiscovery != null) 'allow_phone_discovery': allowPhoneDiscovery,
        if (allowMessageRequests != null) 'allow_message_requests': allowMessageRequests,
        if (showOnlineStatus != null) 'show_online_status': showOnlineStatus,
        if (notifyMessages != null) 'notify_messages': notifyMessages,
      });
      return MessagingPrivacySettings.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to update privacy settings.'));
    }
  }

  Future<({String? username, String? inviteLink})> getMyInvite() async {
    try {
      final res = await _apiClient.dio.get('/messages/me/invite');
      final data = Map<String, dynamic>.from(res.data as Map);
      return (
        username: data['username']?.toString(),
        inviteLink: data['invite_link']?.toString(),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load invite details.'));
    }
  }

  Future<({String username, String inviteLink})> claimUsername(String username) async {
    try {
      final res = await _apiClient.dio.patch('/messages/me/username', data: {
        'username': username.trim(),
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      return (
        username: data['username'].toString(),
        inviteLink: data['invite_link'].toString(),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not claim username.'));
    }
  }

  Future<ChatUserSummary> resolveInvite(String username) async {
    final cleaned = username
        .trim()
        .replaceFirst(RegExp(r'^(https?://[^/]+/connect/|smartlearn://connect/)?@?'), '')
        .replaceFirst('@', '');
    try {
      final res = await _apiClient.dio.get('/messages/invite/$cleaned');
      final data = Map<String, dynamic>.from(res.data as Map);
      return ChatUserSummary.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Invite link not found.'));
    }
  }

  Future<List<ChatUserSummary>> searchUsers({
    required String query,
    String mode = 'username',
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/messages/search',
        queryParameters: {'q': query.trim(), 'mode': mode},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatUserSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Search failed.'));
    }
  }

  Future<List<ChatUserSummary>> listTeacherDirectory({
    String? query,
    String? institution,
    String? department,
    int? courseId,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/messages/directory/teachers',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (institution != null && institution.trim().isNotEmpty) 'institution': institution.trim(),
          if (department != null && department.trim().isNotEmpty) 'department': department.trim(),
          if (courseId != null) 'course_id': courseId,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatUserSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load teacher directory.'));
    }
  }

  Future<List<ChatUserSummary>> listAuthorizedStudentDirectory({
    String? query,
    int? courseId,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/messages/directory/students',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (courseId != null) 'course_id': courseId,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatUserSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Student directory is restricted to authorized teachers.'));
    }
  }

  Future<List<ConversationSummaryModel>> listConversations({
    String tab = 'all',
    String? query,
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/messages/conversations',
        queryParameters: {
          'tab': tab,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          'limit': limit,
          'offset': offset,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ConversationSummaryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load conversations.'));
    }
  }

  Future<ConversationSummaryModel> createOrGetDirectConversation({
    int? targetUserId,
    String? username,
  }) async {
    try {
      final res = await _apiClient.dio.post('/messages/conversations/direct', data: {
        if (targetUserId != null) 'target_user_id': targetUserId,
        if (username != null) 'username': username,
      });
      return ConversationSummaryModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not start conversation.'));
    }
  }

  Future<ConversationSummaryModel> createGroupConversation({
    required String title,
    String? description,
    int? courseId,
    List<int> memberUserIds = const [],
  }) async {
    try {
      final res = await _apiClient.dio.post('/messages/conversations/groups', data: {
        'title': title.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        if (courseId != null) 'course_id': courseId,
        'member_user_ids': memberUserIds,
      });
      return ConversationSummaryModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create group conversation.'));
    }
  }

  Future<ConversationSummaryModel> respondToRequest(int convId, String action) async {
    try {
      final res = await _apiClient.dio.post(
        '/messages/conversations/$convId/request-response',
        data: {'action': action},
      );
      return ConversationSummaryModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update message request.'));
    }
  }

  Future<ConversationSummaryModel> updateConversation(
    int convId, {
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
  }) async {
    try {
      final res = await _apiClient.dio.patch(
        '/messages/conversations/$convId',
        data: {
          if (isPinned != null) 'is_pinned': isPinned,
          if (isMuted != null) 'is_muted': isMuted,
          if (isArchived != null) 'is_archived': isArchived,
        },
      );
      return ConversationSummaryModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update conversation settings.'));
    }
  }

  Future<void> deleteConversation(int convId) async {
    try {
      await _apiClient.dio.delete('/messages/conversations/$convId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not delete conversation.'));
    }
  }

  Future<List<ChatMessageModel>> getMessages(
    int convId, {
    int? beforeId,
    int? afterId,
    int limit = 30,
  }) async {
    try {
      final res = await _apiClient.dio.get(
        '/messages/conversations/$convId/messages',
        queryParameters: {
          if (beforeId != null) 'before_id': beforeId,
          if (afterId != null) 'after_id': afterId,
          'limit': limit,
        },
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatMessageModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load messages.'));
    }
  }

  Future<ChatMessageModel> sendMessageRest({
    required int convId,
    required String clientMsgId,
    required String messageType,
    required String body,
    List<int> attachmentIds = const [],
    int? replyToMessageId,
  }) async {
    try {
      final res = await _apiClient.dio.post(
        '/messages/conversations/$convId/messages',
        data: {
          'client_msg_id': clientMsgId,
          'message_type': messageType,
          'body': body,
          'attachment_ids': attachmentIds,
          if (replyToMessageId != null) 'reply_to_message_id': replyToMessageId,
        },
      );
      return ChatMessageModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to send message.'));
    }
  }

  Future<ChatMessageModel> editMessage(int messageId, String body) async {
    try {
      final res = await _apiClient.dio.patch(
        '/messages/messages/$messageId',
        data: {'body': body.trim()},
      );
      return ChatMessageModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to edit message.'));
    }
  }

  Future<ChatMessageModel> deleteMessage(int messageId) async {
    try {
      final res = await _apiClient.dio.delete('/messages/messages/$messageId');
      return ChatMessageModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to delete message.'));
    }
  }

  Future<void> deleteMessageForSelf(int messageId) async {
    try {
      await _apiClient.dio.post('/messages/messages/$messageId/delete-for-self');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to hide message for yourself.'));
    }
  }

  Future<void> pinConversationMessage(int convId, int messageId) async {
    try {
      await _apiClient.dio.post('/messages/conversations/$convId/messages/$messageId/pin');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to pin message.'));
    }
  }

  Future<List<ChatMessageModel>> forwardMessage(
    int messageId,
    List<int> targetConversationIds,
  ) async {
    try {
      final res = await _apiClient.dio.post(
        '/messages/messages/$messageId/forward',
        data: {'target_conversation_ids': targetConversationIds},
      );
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatMessageModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to forward message.'));
    }
  }

  Future<void> markConversationRead(int convId, {int? lastReadMessageId}) async {
    try {
      await _apiClient.dio.post(
        '/messages/conversations/$convId/read',
        data: {
          if (lastReadMessageId != null) 'last_read_message_id': lastReadMessageId,
        },
      );
    } on DioException catch (_) {}
  }

  Future<ChatAttachmentModel> uploadAttachment({
    required String filePath,
    required String filename,
    int? conversationId,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: filename),
        if (conversationId != null) 'conversation_id': conversationId.toString(),
      });
      final res = await _apiClient.dio.post(
        '/messages/attachments/upload',
        data: form,
        cancelToken: cancelToken,
        onSendProgress: onProgress,
        options: Options(contentType: 'multipart/form-data'),
      );
      return ChatAttachmentModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw Exception('Upload canceled.');
      }
      throw Exception(_extractError(e, 'Attachment upload failed.'));
    }
  }

  String resolveProtectedAttachmentUrl(ChatAttachmentModel att) {
    final baseUri = Uri.parse(ApiClient.baseUrl);
    final origin = '${baseUri.scheme}://${baseUri.host}${baseUri.hasPort ? ':${baseUri.port}' : ''}';
    if (att.downloadUrl.startsWith('http')) return att.downloadUrl;
    if (att.downloadUrl.startsWith('/')) return '$origin${att.downloadUrl}';
    return '${ApiClient.baseUrl}/messages/attachments/${att.id}';
  }

  Future<Map<String, String>> getAuthHeaders() async {
    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return const {};
    return {'Authorization': 'Bearer $token'};
  }

  Future<String> downloadAttachment({
    required ChatAttachmentModel attachment,
    CancelToken? cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final downloadsDir = Directory('${docsDir.path}/smartlearn_downloads');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      final safeName = attachment.originalFilename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final destPath = '${downloadsDir.path}/${attachment.id}_$safeName';
      final url = resolveProtectedAttachmentUrl(attachment);

      await _apiClient.dio.download(
        url,
        destPath,
        cancelToken: cancelToken,
        onReceiveProgress: onProgress,
      );
      return destPath;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw Exception('Download canceled.');
      }
      throw Exception(_extractError(e, 'Download failed.'));
    }
  }

  Future<void> blockUser(int userId) async {
    try {
      await _apiClient.dio.post('/messages/blocks/$userId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to block user.'));
    }
  }

  Future<void> unblockUser(int userId) async {
    try {
      await _apiClient.dio.delete('/messages/blocks/$userId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to unblock user.'));
    }
  }

  Future<List<ChatUserSummary>> listBlockedUsers() async {
    try {
      final res = await _apiClient.dio.get('/messages/blocks');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => ChatUserSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load blocked users.'));
    }
  }

  Future<void> submitReport({
    required int reportedUserId,
    int? conversationId,
    int? messageId,
    required String reason,
    String? details,
  }) async {
    try {
      await _apiClient.dio.post('/messages/reports', data: {
        'reported_user_id': reportedUserId,
        if (conversationId != null) 'conversation_id': conversationId,
        if (messageId != null) 'message_id': messageId,
        'reason': reason,
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to submit report.'));
    }
  }

  Future<List<InAppNotificationModel>> listNotifications() async {
    try {
      final res = await _apiClient.dio.get('/messages/notifications');
      final list = res.data as List<dynamic>;
      return list
          .map((e) => InAppNotificationModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load notifications.'));
    }
  }

  Future<void> markNotificationRead(int notificationId) async {
    try {
      await _apiClient.dio.post('/messages/notifications/$notificationId/read');
    } on DioException catch (_) {}
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _apiClient.dio.post('/messages/notifications/read-all');
    } on DioException catch (_) {}
  }

  Future<void> registerPushToken(String token) async {
    try {
      await _apiClient.dio.post('/messages/push-token', data: {'fcm_device_token': token});
    } on DioException catch (_) {}
  }
}
