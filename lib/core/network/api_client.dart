import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(storage);
});

class ApiClient {
  late final Dio dio;
  final SecureStorageService _storage;

  static const String _envApiUrl = String.fromEnvironment('API_URL', defaultValue: '');
  static const String _keyCustomHost = 'smartlearn_server_host';
  static const String _keyCustomBaseUrl = 'smartlearn_server_base_url';

  static final ValueNotifier<String> activeHostNotifier = ValueNotifier<String>('192.168.3.17');
  static String? _customBaseUrlOverride;

  static String get activeHost => activeHostNotifier.value;
  static set activeHost(String host) {
    final trimmed = host.trim();
    if (trimmed.isNotEmpty) {
      _customBaseUrlOverride = null;
      if (activeHostNotifier.value != trimmed) {
        activeHostNotifier.value = trimmed;
      }
    }
  }

  static const List<String> candidateHosts = [
    '192.168.3.17', // Current PC LAN Server IP
    '127.0.0.1',    // USB Cable (adb reverse tcp:8000 tcp:8000) / Local desktop
    '10.0.2.2',     // Android Emulator Loopback
    '192.168.3.18', // Alternate LAN
    '192.168.3.12', // Alternate LAN
    '192.168.3.14', // Alternate LAN
    '192.168.3.13', // Alternate Development LAN
    'localhost',
  ];

  static String normalizeBaseUrl(String rawInput) {
    var trimmed = rawInput.trim();
    if (trimmed.isEmpty) return baseUrl;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      final hasPort = trimmed.contains(':');
      const scheme = kReleaseMode ? 'https' : 'http';
      trimmed = '$scheme://$trimmed${hasPort ? '' : ':8000'}';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority) return baseUrl;
    var normalized = trimmed.replaceAll(RegExp(r'/+$'), '');
    if (!normalized.endsWith('/api/v1')) {
      normalized = '$normalized/api/v1';
    }
    return normalized;
  }

  static String get baseUrl {
    if (_envApiUrl.isNotEmpty) {
      return normalizeRawUrl(_envApiUrl);
    }
    if (_customBaseUrlOverride != null && _customBaseUrlOverride!.isNotEmpty) {
      if (kReleaseMode && !_customBaseUrlOverride!.startsWith('https://')) {
        return 'https://api.smartlearn.ai/api/v1';
      }
      return _customBaseUrlOverride!;
    }
    if (kReleaseMode) {
      // Production builds must never default to localhost or unencrypted loopback
      return 'https://api.smartlearn.ai/api/v1';
    }
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api/v1';
    }
    return 'http://$activeHost:8000/api/v1';
  }

  static String normalizeRawUrl(String url) {
    var out = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!out.endsWith('/api/v1')) {
      out = '$out/api/v1';
    }
    return out;
  }

  static String get origin {
    final apiUri = Uri.parse(baseUrl);
    return apiUri.hasPort
        ? '${apiUri.scheme}://${apiUri.host}:${apiUri.port}'
        : '${apiUri.scheme}://${apiUri.host}';
  }

  /// Resolves a stored avatar or media reference to a displayable URI/path.
  ///
  /// Server-relative paths such as `/api/v1/users/avatars/...` or `/api/v1/videos/...`
  /// always prepend the active backend origin rather than being treated as local POSIX paths.
  static String? resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:') ||
        trimmed.startsWith('blob:')) {
      return trimmed;
    }

    final isServerRoute =
        trimmed.startsWith('/api/') ||
        trimmed.startsWith('api/') ||
        trimmed.startsWith('/uploads/') ||
        trimmed.startsWith('uploads/');

    if (!isServerRoute &&
        (trimmed.startsWith('file://') ||
            trimmed.startsWith('/data/') ||
            trimmed.startsWith('/storage/') ||
            trimmed.startsWith('/sdcard/') ||
            trimmed.startsWith('/mnt/') ||
            RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(trimmed) ||
            (!kIsWeb && File(trimmed).existsSync()))) {
      return trimmed;
    }

    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$origin$normalizedPath';
  }

  static bool isReachableError(Object error) {
    if (error is DioException) {
      return error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout;
    }
    final text = error.toString().toLowerCase();
    return text.contains('socketexception') ||
        text.contains('connection') ||
        text.contains('timed out');
  }

  static String friendlyConnectionError(Object error) {
    if (isReachableError(error)) {
      return 'Cannot reach SmartLearn backend ($origin). Verify the server runs on 0.0.0.0:8000, phone and PC are on the same Wi-Fi (or use USB adb reverse), and Windows Firewall allows TCP port 8000.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  ApiClient(this._storage) {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _initHost();

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.baseUrl = baseUrl;
          final token = await _storage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          // Only fall back across local HTTP candidate hosts in debug/local mobile builds
          if (!kReleaseMode &&
              !kIsWeb &&
              _envApiUrl.isEmpty &&
              !error.requestOptions.path.startsWith('http') &&
              (error.type == DioExceptionType.connectionTimeout ||
                  error.type == DioExceptionType.connectionError)) {
            final previousHost = activeHost;
            final detected = await detectWorkingRoute();
            final candidatesToTry = <String>[
              detected,
              ...candidateHosts.where((h) => h != detected && h != previousHost),
            ];
            for (final candidate in candidatesToTry) {
              try {
                final retryDio = Dio(BaseOptions(
                  connectTimeout: const Duration(seconds: 4),
                  receiveTimeout: const Duration(seconds: 15),
                ));
                final response = await retryDio.request(
                  'http://$candidate:8000/api/v1${error.requestOptions.path}',
                  data: error.requestOptions.data,
                  queryParameters: error.requestOptions.queryParameters,
                  options: Options(
                    method: error.requestOptions.method,
                    headers: error.requestOptions.headers,
                  ),
                );
                activeHost = candidate;
                dio.options.baseUrl = baseUrl;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(_keyCustomHost, candidate);
                return handler.resolve(response);
              } catch (_) {}
            }
          }

          final path = error.requestOptions.path;
          final isAuthAttempt = path.startsWith('/auth/login') ||
              path.startsWith('/auth/google') ||
              path.startsWith('/auth/verify') ||
              path.startsWith('/auth/reset');
          if (error.response?.statusCode == 401 && !isAuthAttempt) {
            await _storage.clearAll();
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<void> _initHost() async {
    if (_envApiUrl.isNotEmpty) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBase = prefs.getString(_keyCustomBaseUrl);
      if (savedBase != null && savedBase.isNotEmpty) {
        if (!kReleaseMode || savedBase.startsWith('https://')) {
          _customBaseUrlOverride = savedBase;
          dio.options.baseUrl = baseUrl;
        }
      } else if (!kIsWeb) {
        final saved = prefs.getString(_keyCustomHost);
        if (saved != null && saved.isNotEmpty) {
          activeHost = saved;
          dio.options.baseUrl = baseUrl;
        }
      }
    } catch (_) {}

    if (kReleaseMode || kIsWeb) return;
    await detectWorkingRoute();
    dio.options.baseUrl = baseUrl;
  }

  static Future<String> detectWorkingRoute() async {
    if (_customBaseUrlOverride != null && _customBaseUrlOverride!.isNotEmpty) {
      if (await testBaseUrl(_customBaseUrlOverride!)) {
        return _customBaseUrlOverride!;
      }
    }

    final testDio = Dio(BaseOptions(connectTimeout: const Duration(milliseconds: 1500)));
    final orderedHosts = <String>[
      if (!candidateHosts.contains(activeHost)) activeHost,
      ...candidateHosts,
    ];

    final futures = orderedHosts.map((host) async {
      try {
        final res = await testDio.get('http://$host:8000/api/v1/health');
        if (res.statusCode == 200) return host;
      } catch (_) {
        try {
          final res2 = await testDio.get('http://$host:8000/health');
          if (res2.statusCode == 200) return host;
        } catch (_) {}
      }
      return null;
    });

    final results = await Future.wait(futures);
    for (final host in results) {
      if (host != null) {
        activeHost = host;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyCustomHost, host);
        return activeHost;
      }
    }

    return activeHost;
  }

  static Future<void> setHost(String newHost) async {
    activeHost = newHost.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCustomBaseUrl);
    await prefs.setString(_keyCustomHost, activeHost);
  }

  static Future<void> setCustomEndpoint(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      if (kReleaseMode && !trimmed.startsWith('https://')) {
        throw Exception('Production builds require an HTTPS backend URL.');
      }
      final normalized = normalizeBaseUrl(trimmed);
      _customBaseUrlOverride = normalized;
      final parsed = Uri.tryParse(normalized);
      if (parsed != null && parsed.host.isNotEmpty) {
        activeHostNotifier.value = parsed.host;
      }
      await prefs.setString(_keyCustomBaseUrl, normalized);
      await prefs.setString(_keyCustomHost, activeHostNotifier.value);
    } else {
      _customBaseUrlOverride = null;
      await prefs.remove(_keyCustomBaseUrl);
      activeHost = trimmed;
      await prefs.setString(_keyCustomHost, activeHost);
    }
  }

  static Future<void> resetEndpointToAuto() async {
    _customBaseUrlOverride = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCustomBaseUrl);
    await prefs.remove(_keyCustomHost);
    if (!kIsWeb) {
      await detectWorkingRoute();
    }
  }

  static Future<bool> testBaseUrl(String candidateBase) async {
    final normalized = normalizeBaseUrl(candidateBase);
    final root = normalized.replaceFirst(RegExp(r'/api/v1$'), '');
    final testDio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 2)));
    try {
      final res = await testDio.get('$normalized/health');
      return res.statusCode == 200;
    } catch (_) {
      try {
        final res2 = await testDio.get('$root/health');
        return res2.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }

  static Future<bool> testConnection(String hostOrUrl) async {
    if (hostOrUrl.startsWith('http://') || hostOrUrl.startsWith('https://')) {
      return testBaseUrl(hostOrUrl);
    }
    final testDio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 2)));
    try {
      final res = await testDio.get('http://$hostOrUrl:8000/api/v1/health');
      return res.statusCode == 200;
    } catch (_) {
      try {
        final res2 = await testDio.get('http://$hostOrUrl:8000/health');
        return res2.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }
}
