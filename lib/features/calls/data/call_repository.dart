import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final callRepositoryProvider = Provider<CallRepository>((ref) {
  return CallRepository(ref.watch(apiClientProvider));
});

class IceServerConfig {
  final List<String> urls;
  final String? username;
  final String? credential;

  const IceServerConfig({
    required this.urls,
    this.username,
    this.credential,
  });

  factory IceServerConfig.fromJson(Map<String, dynamic> json) {
    return IceServerConfig(
      urls: (json['urls'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      username: json['username']?.toString(),
      credential: json['credential']?.toString(),
    );
  }

  Map<String, dynamic> toRtcMap() => {
        'urls': urls.length == 1 ? urls.first : urls,
        if (username != null && username!.isNotEmpty) 'username': username,
        if (credential != null && credential!.isNotEmpty) 'credential': credential,
      };
}

class CallConfigModel {
  final bool configured;
  final String provider;
  final List<IceServerConfig> iceServers;
  final String? livekitUrl;
  final String setupMessage;

  const CallConfigModel({
    this.configured = false,
    this.provider = 'webrtc',
    this.iceServers = const [],
    this.livekitUrl,
    this.setupMessage = '',
  });

  factory CallConfigModel.fromJson(Map<String, dynamic> json) {
    return CallConfigModel(
      configured: json['configured'] as bool? ?? false,
      provider: json['provider']?.toString() ?? 'webrtc',
      iceServers: (json['ice_servers'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => IceServerConfig.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      livekitUrl: json['livekit_url']?.toString(),
      setupMessage: json['setup_message']?.toString() ?? '',
    );
  }
}

class CallParticipantModel {
  final int userId;
  final String fullName;
  final String role;
  final String? state;

  const CallParticipantModel({
    required this.userId,
    required this.fullName,
    this.role = 'student',
    this.state,
  });

  factory CallParticipantModel.fromJson(Map<String, dynamic> json) {
    return CallParticipantModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: json['full_name']?.toString() ?? 'Participant',
      role: json['role']?.toString() ?? 'student',
      state: json['state']?.toString(),
    );
  }
}

class CallSessionModel {
  final int id;
  final String roomCode;
  final String callType;
  final String mediaMode;
  final int? conversationId;
  final int? groupId;
  final int? courseId;
  final int initiatedById;
  final String? initiatorName;
  final String provider;
  final String status;
  final String? roomToken;
  final List<IceServerConfig> iceServers;
  final String? livekitUrl;
  final List<CallParticipantModel> participants;
  final DateTime? startedAt;
  final DateTime? answeredAt;
  final DateTime? endedAt;

  const CallSessionModel({
    required this.id,
    required this.roomCode,
    required this.callType,
    required this.mediaMode,
    this.conversationId,
    this.groupId,
    this.courseId,
    required this.initiatedById,
    this.initiatorName,
    this.provider = 'webrtc',
    required this.status,
    this.roomToken,
    this.iceServers = const [],
    this.livekitUrl,
    this.participants = const [],
    this.startedAt,
    this.answeredAt,
    this.endedAt,
  });

  factory CallSessionModel.fromJson(Map<String, dynamic> json) {
    return CallSessionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      roomCode: json['room_code']?.toString() ?? '',
      callType: json['call_type']?.toString() ?? 'direct',
      mediaMode: json['media_mode']?.toString() ?? 'video',
      conversationId: (json['conversation_id'] as num?)?.toInt(),
      groupId: (json['group_id'] as num?)?.toInt(),
      courseId: (json['course_id'] as num?)?.toInt(),
      initiatedById: (json['initiated_by_id'] as num?)?.toInt() ?? 0,
      initiatorName: json['initiator_name']?.toString(),
      provider: json['provider']?.toString() ?? 'webrtc',
      status: json['status']?.toString() ?? 'ringing',
      roomToken: json['room_token']?.toString(),
      iceServers: (json['ice_servers'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => IceServerConfig.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      livekitUrl: json['livekit_url']?.toString(),
      participants: (json['participants'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => CallParticipantModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      startedAt: json['started_at'] != null
          ? DateTime.tryParse(json['started_at'].toString())
          : null,
      answeredAt: json['answered_at'] != null
          ? DateTime.tryParse(json['answered_at'].toString())
          : null,
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'].toString())
          : null,
    );
  }
}

class CallUnavailableException implements Exception {
  final String message;
  const CallUnavailableException(this.message);
  @override
  String toString() => message;
}

class CallRepository {
  final ApiClient _apiClient;

  CallRepository(this._apiClient);

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is Map && detail['detail'] != null) return detail['detail'].toString();
    }
    return fallback;
  }

  Future<CallConfigModel> getCallConfig() async {
    try {
      final res = await _apiClient.dio.get('/calls/config');
      return CallConfigModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      return CallConfigModel(
        configured: false,
        setupMessage: _extractError(e, 'Video calling service could not be reached.'),
      );
    }
  }

  Future<CallSessionModel> initiateCall({
    String callType = 'direct',
    String mediaMode = 'video',
    int? targetUserId,
    int? conversationId,
    int? groupId,
    int? scheduledSessionId,
  }) async {
    try {
      final res = await _apiClient.dio.post('/calls/', data: {
        'call_type': callType,
        'media_mode': mediaMode,
        if (targetUserId != null) 'target_user_id': targetUserId,
        if (conversationId != null) 'conversation_id': conversationId,
        if (groupId != null) 'group_id': groupId,
        if (scheduledSessionId != null) 'scheduled_session_id': scheduledSessionId,
      });
      return CallSessionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      final msg = _extractError(e, 'Unable to start call.');
      if (e.response?.statusCode == 503) {
        throw CallUnavailableException(msg);
      }
      throw Exception(msg);
    }
  }

  Future<List<CallSessionModel>> listActiveCalls() async {
    try {
      final res = await _apiClient.dio.get('/calls/active');
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => CallSessionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to check active calls.'));
    }
  }

  Future<CallSessionModel> getCall(int callId) async {
    try {
      final res = await _apiClient.dio.get('/calls/$callId');
      return CallSessionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load call details.'));
    }
  }

  Future<CallSessionModel> acceptCall(int callId) async {
    try {
      final res = await _apiClient.dio.post('/calls/$callId/accept');
      return CallSessionModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      final msg = _extractError(e, 'Could not accept call.');
      if (e.response?.statusCode == 503) {
        throw CallUnavailableException(msg);
      }
      throw Exception(msg);
    }
  }

  Future<void> declineCall(int callId) async {
    try {
      await _apiClient.dio.post('/calls/$callId/decline');
    } on DioException catch (_) {}
  }

  Future<void> endCall(int callId) async {
    try {
      await _apiClient.dio.post('/calls/$callId/end');
    } on DioException catch (_) {}
  }

  Future<bool> sendSignal(
    int callId, {
    int? targetUserId,
    required String signalType,
    required Map<String, dynamic> payload,
  }) async {
    try {
      await _apiClient.dio.post('/calls/$callId/signal', data: {
        if (targetUserId != null) 'target_user_id': targetUserId,
        'signal_type': signalType,
        'payload': payload,
      });
      return true;
    } on DioException catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getSignals(int callId, {int sinceSeq = 0}) async {
    try {
      final res = await _apiClient.dio.get(
        '/calls/$callId/signals',
        queryParameters: {'since_seq': sinceSeq},
      );
      if (res.data is Map) {
        final raw = (res.data as Map)['signals'] as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return const [];
    } on DioException catch (_) {
      return const [];
    }
  }
}
