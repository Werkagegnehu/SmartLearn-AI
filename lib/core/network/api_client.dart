import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartlearn_ai/core/storage/secure_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(storage);
});

class ApiClient {
  late final Dio dio;
  final SecureStorageService _storage;

  static const String _envApiUrl = String.fromEnvironment('API_URL', defaultValue: '');
  static const String _keyCustomHost = 'smartlearn_server_host';
  static String activeHost = '192.168.3.14';

  static const List<String> candidateHosts = [
    '192.168.3.14', // Local Development LAN (Primary Computer IP)
    '127.0.0.1',    // USB Cable (adb reverse) / Local desktop
    '10.0.2.2',     // Android Emulator Loopback
    '192.168.3.13', // Alternate Development LAN
    'localhost',
  ];

  static String get baseUrl {
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl;
    }
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api/v1';
    }
    return 'http://$activeHost:8000/api/v1';
  }

  ApiClient(this._storage) {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _initHost();

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Always ensure the latest baseUrl is applied
          options.baseUrl = baseUrl;
          final token = await _storage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          // Auto-fallback: If request failed on current activeHost, try alternate candidate hosts
          if (error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.connectionError) {
            for (final candidate in candidateHosts) {
              if (candidate == activeHost) continue;
              try {
                final retryDio = Dio(BaseOptions(
                  connectTimeout: const Duration(seconds: 4),
                  receiveTimeout: const Duration(seconds: 4),
                ));
                final path = error.requestOptions.path.startsWith('http')
                    ? error.requestOptions.path
                    : 'http://$candidate:8000/api/v1${error.requestOptions.path}';
                final response = await retryDio.request(
                  path,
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

          if (error.response?.statusCode == 401) {
            await _storage.clearAll();
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<void> _initHost() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyCustomHost);
    if (saved != null && saved.isNotEmpty) {
      activeHost = saved;
      dio.options.baseUrl = baseUrl;
    }
    // Auto-detect fastest working host in parallel
    detectWorkingRoute();
  }

  static Future<String> detectWorkingRoute() async {
    final testDio =
        Dio(BaseOptions(connectTimeout: const Duration(milliseconds: 1500)));

    final futures = candidateHosts.map((host) async {
      try {
        final res = await testDio.get('http://$host:8000/api/v1/health');
        if (res.statusCode == 200) {
          return host;
        }
      } catch (_) {
        try {
          final res2 = await testDio.get('http://$host:8000/health');
          if (res2.statusCode == 200) {
            return host;
          }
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
    await prefs.setString(_keyCustomHost, activeHost);
  }

  static Future<bool> testConnection(String host) async {
    final testDio =
        Dio(BaseOptions(connectTimeout: const Duration(seconds: 2)));
    try {
      final res = await testDio.get('http://$host:8000/api/v1/health');
      return res.statusCode == 200;
    } catch (_) {
      try {
        final res2 = await testDio.get('http://$host:8000/health');
        return res2.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }
}
