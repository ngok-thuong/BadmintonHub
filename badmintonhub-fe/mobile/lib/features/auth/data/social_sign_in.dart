import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'auth_models.dart';

// Public client identifiers (NOT secrets). Supply at build time, e.g.
//   flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com \
//               --dart-define=GOOGLE_CLIENT_ID=<ios/web client id> --dart-define=FACEBOOK_APP_ID=123456
// The backend (GOOGLE_CLIENT_ID env) must accept the `aud` of the resulting id_token: that is
// GOOGLE_SERVER_CLIENT_ID when set (Android), otherwise GOOGLE_CLIENT_ID.
const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');
// Android/web Apple sign-in goes through the web flow (BR-01-13): Services ID + a redirect URL that
// bounces back to the app (sign_in_with_apple docs). iOS uses the native sheet and needs neither.
const appleServiceId = String.fromEnvironment('APPLE_SERVICE_ID');
const appleRedirectUri = String.fromEnvironment('APPLE_REDIRECT_URI');

/// What the backend needs from Sign in with Apple (F01 UC-01-02).
class AppleCredential {
  const AppleCredential({required this.idToken, required this.rawNonce, this.authorizationCode, this.fullName});
  final String idToken;
  final String rawNonce;
  final String? authorizationCode;

  /// Apple only returns the name on the very first sign-in.
  final String? fullName;
}

String _randomNonce([int length = 32]) {
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
  final r = Random.secure();
  return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Result of a provider SDK dialog. `null` = user cancelled (not an error).
abstract class SocialSignIn {
  Future<String?> googleIdToken();
  Future<String?> facebookAccessToken();
  Future<AppleCredential?> apple();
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
      await g.initialize(clientId: googleClientId.isEmpty ? null : googleClientId, serverClientId: googleServerClientId.isEmpty ? null : googleServerClientId);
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

  @override
  Future<AppleCredential?> apple() async {
    final useWeb = kIsWeb || !(await SignInWithApple.isAvailable());
    if (useWeb && (appleServiceId.isEmpty || appleRedirectUri.isEmpty)) {
      throw const ApiException('PROVIDER_NOT_CONFIGURED', 'Đăng nhập Apple chưa được cấu hình trong app (APPLE_SERVICE_ID).');
    }
    // The SDK gets sha256(nonce); the raw nonce goes to our server, which re-hashes it (UC-01-02 step 1).
    final raw = _randomNonce();
    try {
      final c = await SignInWithApple.getAppleIDCredential(
        scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: sha256.convert(utf8.encode(raw)).toString(),
        webAuthenticationOptions: useWeb ? WebAuthenticationOptions(clientId: appleServiceId, redirectUri: Uri.parse(appleRedirectUri)) : null,
      );
      final token = c.identityToken;
      if (token == null) throw const ApiException('SOCIAL_TOKEN_INVALID', 'Apple không trả identity token.');
      final name = [c.familyName, c.givenName].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
      return AppleCredential(idToken: token, rawNonce: raw, authorizationCode: c.authorizationCode, fullName: name.isEmpty ? null : name);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      throw ApiException('SOCIAL_SDK_ERROR', 'Đăng nhập Apple thất bại (${e.code.name}).');
    }
  }
}
