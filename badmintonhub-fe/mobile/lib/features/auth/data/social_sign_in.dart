import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_models.dart';

// Public client identifiers (NOT secrets). Supply at build time, e.g.
//   flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com \
//               --dart-define=GOOGLE_CLIENT_ID=<ios/web client id> --dart-define=FACEBOOK_APP_ID=123456
// The backend (GOOGLE_CLIENT_ID env) must accept the `aud` of the resulting id_token: that is
// GOOGLE_SERVER_CLIENT_ID when set (Android), otherwise GOOGLE_CLIENT_ID.
const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');

/// Result of a provider SDK dialog. `null` = user cancelled (not an error).
abstract class SocialSignIn {
  Future<String?> googleIdToken();
  Future<String?> facebookAccessToken();
}

class SdkSocialSignIn implements SocialSignIn {
  bool _googleReady = false;
  bool _fbReady = false;

  @override
  Future<String?> googleIdToken() async {
    if (googleClientId.isEmpty && googleServerClientId.isEmpty) {
      throw const ApiException('PROVIDER_NOT_CONFIGURED', 'Đăng nhập Google chưa được cấu hình trong app (GOOGLE_CLIENT_ID).');
    }
    final g = GoogleSignIn.instance;
    if (!_googleReady) {
      await g.initialize(
        clientId: googleClientId.isEmpty ? null : googleClientId,
        serverClientId: googleServerClientId.isEmpty ? null : googleServerClientId,
      );
      _googleReady = true;
    }
    if (!g.supportsAuthenticate()) {
      // Web: google_sign_in_web only offers the rendered Google button, not a programmatic dialog.
      throw const ApiException('PROVIDER_UNSUPPORTED', 'Đăng nhập Google chưa hỗ trợ trên web. Hãy dùng app Android/iOS.');
    }
    try {
      final account = await g.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const ApiException('SOCIAL_TOKEN_INVALID', 'Google không trả id_token.');
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      throw ApiException('SOCIAL_SDK_ERROR', 'Đăng nhập Google thất bại (${e.code.name}).');
    }
  }

  @override
  Future<String?> facebookAccessToken() async {
    if (facebookAppId.isEmpty) {
      throw const ApiException('PROVIDER_NOT_CONFIGURED', 'Đăng nhập Facebook chưa được cấu hình trong app (FACEBOOK_APP_ID).');
    }
    if (kIsWeb && !_fbReady) {
      await FacebookAuth.instance.webAndDesktopInitialize(appId: facebookAppId, cookie: true, xfbml: true, version: 'v21.0');
      _fbReady = true;
    }
    final res = await FacebookAuth.instance.login(permissions: const ['public_profile', 'email']);
    switch (res.status) {
      case LoginStatus.success:
        final t = res.accessToken?.tokenString;
        if (t == null) throw const ApiException('SOCIAL_TOKEN_INVALID', 'Facebook không trả access token.');
        return t;
      case LoginStatus.cancelled:
        return null;
      default:
        throw ApiException('SOCIAL_SDK_ERROR', res.message ?? 'Đăng nhập Facebook thất bại.');
    }
  }
}
