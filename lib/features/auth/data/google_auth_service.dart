import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return GoogleSignInAdapter();
});

class GoogleSignInUserCanceledException implements Exception {
  final String message;
  GoogleSignInUserCanceledException([this.message = 'Google sign-in was canceled.']);
  @override
  String toString() => message;
}

class GoogleSignInConfigException implements Exception {
  final String message;
  GoogleSignInConfigException(this.message);
  @override
  String toString() => message;
}

class GoogleCredentialPayload {
  final String idToken;
  final String email;
  final String? displayName;

  const GoogleCredentialPayload({
    required this.idToken,
    required this.email,
    this.displayName,
  });
}

abstract class GoogleAuthService {
  Future<GoogleCredentialPayload> authenticate({String? serverClientId});
  Future<void> signOut();
}

class GoogleSignInAdapter implements GoogleAuthService {
  static const String _envServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  String? _initializedClientId;

  String? resolveServerClientId(String? backendServerClientId) {
    if (_envServerClientId.trim().isNotEmpty) {
      return _envServerClientId.trim();
    }
    if (backendServerClientId != null && backendServerClientId.trim().isNotEmpty) {
      return backendServerClientId.trim();
    }
    return null;
  }

  @override
  Future<GoogleCredentialPayload> authenticate({String? serverClientId}) async {
    final resolvedClientId = resolveServerClientId(serverClientId);
    if (resolvedClientId == null) {
      throw GoogleSignInConfigException(
        'Google Sign-In is not configured yet. Configure GOOGLE_WEB_CLIENT_ID on the backend or build with --dart-define=GOOGLE_SERVER_CLIENT_ID=...',
      );
    }

    try {
      if (_initializedClientId != resolvedClientId) {
        await GoogleSignIn.instance.initialize(serverClientId: resolvedClientId);
        _initializedClientId = resolvedClientId;
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw GoogleSignInConfigException(
          'Google did not return an ID token. Verify the Android OAuth client SHA-1/package and Web Client ID.',
        );
      }

      return GoogleCredentialPayload(
        idToken: idToken,
        email: account.email,
        displayName: account.displayName,
      );
    } on GoogleSignInException catch (e) {
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          throw GoogleSignInUserCanceledException(
            'Google sign-in was canceled (or Android OAuth fingerprint/client configuration was rejected).',
          );
        case GoogleSignInExceptionCode.clientConfigurationError:
          throw GoogleSignInConfigException(
            'Google Sign-In configuration error. Verify package name, SHA-1/SHA-256 fingerprint, and OAuth Web Client ID in Google Cloud Console.',
          );
        default:
          throw Exception(e.description ?? 'Google authentication failed (${e.code.name}).');
      }
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
