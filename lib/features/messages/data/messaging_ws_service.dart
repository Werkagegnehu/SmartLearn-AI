import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

final messagingSocketProvider = Provider<MessagingSocketService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  final svc = IoMessagingSocketService(apiClient, storage);
  ref.onDispose(svc.dispose);
  return svc;
});

abstract class MessagingSocketService {
  Stream<Map<String, dynamic>> get events;
  Stream<bool> get connectionState;
  bool get isConnected;

  Future<void> connect();
  Future<void> disconnect();
  void sendEvent(Map<String, dynamic> payload);
}

class IoMessagingSocketService implements MessagingSocketService {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  WebSocket? _socket;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _shouldStayConnected = false;
  bool _isConnected = false;
  bool _isConnecting = false;
  int _reconnectAttempt = 0;

  IoMessagingSocketService(this._apiClient, this._storage);

  @override
  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  @override
  Stream<bool> get connectionState => _stateController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  Future<void> connect() async {
    if (kIsWeb) {
      // Browser/WebSocket header restriction: falls back gracefully or uses ticket
      return;
    }
    _shouldStayConnected = true;
    if (_isConnected || _isConnecting) return;

    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return;

    _isConnecting = true;
    try {
      // Issue single-use short-lived ticket so JWT never appears in WebSocket URL
      String? ticket;
      try {
        final ticketRes = await _apiClient.dio.post('/messages/ws-ticket');
        if (ticketRes.data is Map) {
          ticket = (ticketRes.data as Map)['ticket']?.toString();
        }
      } catch (_) {}

      final httpUri = Uri.parse(ApiClient.baseUrl);
      final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = Uri(
        scheme: wsScheme,
        host: httpUri.host,
        port: httpUri.hasPort ? httpUri.port : null,
        path: '${httpUri.path}/messages/ws',
        queryParameters: ticket != null ? {'ticket': ticket} : null,
      );

      final socket = await WebSocket.connect(
        wsUri.toString(),
        headers: ticket == null ? {'Authorization': 'Bearer $token'} : null,
      ).timeout(const Duration(seconds: 6));

      if (!_shouldStayConnected) {
        await socket.close();
        _isConnecting = false;
        return;
      }

      _socket = socket;
      _isConnected = true;
      _isConnecting = false;
      _reconnectAttempt = 0;
      _stateController.add(true);
      _eventsController.add({'event': 'ws.reconnected'});

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        sendEvent({'type': 'ping'});
      });

      socket.listen(
        (raw) {
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                _eventsController.add(decoded);
              } else if (decoded is Map) {
                _eventsController.add(Map<String, dynamic>.from(decoded));
              }
            } catch (_) {}
          }
        },
        onError: (_) => _handleSocketClosed(),
        onDone: _handleSocketClosed,
        cancelOnError: true,
      );
    } catch (_) {
      _isConnecting = false;
      _handleSocketClosed();
    }
  }

  void _handleSocketClosed() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _socket = null;
    if (_isConnected) {
      _isConnected = false;
      _stateController.add(false);
    }
    if (_shouldStayConnected) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_reconnectTimer?.isActive == true) return;
    _reconnectAttempt += 1;
    final delaySecs = (_reconnectAttempt * 2).clamp(2, 20);
    _reconnectTimer = Timer(Duration(seconds: delaySecs), () {
      if (_shouldStayConnected) {
        connect();
      }
    });
  }

  @override
  Future<void> disconnect() async {
    _shouldStayConnected = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _isConnecting = false;
    _isConnected = false;
    _stateController.add(false);
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
  }

  @override
  void sendEvent(Map<String, dynamic> payload) {
    final ws = _socket;
    if (ws != null && _isConnected) {
      try {
        ws.add(jsonEncode(payload));
      } catch (_) {}
    }
  }

  void dispose() {
    disconnect();
    _eventsController.close();
    _stateController.close();
  }
}
