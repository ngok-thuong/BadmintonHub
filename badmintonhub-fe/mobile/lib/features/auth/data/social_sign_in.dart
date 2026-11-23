import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_models.dart';

// Public client identifiers (NOT secrets). Supply at build time, e.g.
//   flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com \
//               --dart-define=GOOGLE_CLIENT_ID=<ios client id> --dart-define=FACEBOOK_APP_ID=123456
// The backend (GOOGLE_CLIENT_ID env, comma-separated) must accept the `aud` of the resulting id_token:
// that is GOOGLE_SERVER_CLIENT_ID when set, otherwise GOOGLE_CLIENT_ID. Native SDK config (Facebook
// App ID / client token, URL schemes) lives in android/secrets.properties and ios/Flutter/Secrets.xcconfig,
// see docs/AUTH-SETUP.md.
const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');

/// What `POST /auth/social` and `POST /me/identities` need from a provider SDK.
class SocialCredential {
  const SocialCredential({required this.token, this.nonce});

  /// Google: id_token. Facebook: classic access token (Android) or the Limited Login OIDC
  /// `authentication_token` JWT (iOS).
  final String token;

  /// Raw nonce whose sha256 the SDK embedded in the JWT; only set for Facebook Limited Login.
  final String? nonce;
}

/// Cryptographically secure random nonce (URL-safe alphabet).
String randomNonce([int length = 32]) {
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
  final r = Random.secure();
  return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
}

/// sha256(raw) as lowercase hex: what the Facebook iOS SDK expects as `nonce`.
String sha256Hex(String raw) => sha256.convert(utf8.encode(raw)).toString();

/// `FacebookAuth.instance.login` seam so the platform/nonce rule is unit-testable.
typedef FacebookLoginFn = Future<LoginResult> Function({required List<String> permissions, required LoginTracking loginTracking, String? nonce});

Future<LoginResult> _sdkFacebookLogin({required List<String> permissions, required LoginTracking loginTracking, String? nonce}) =>
    FacebookAuth.instance.login(permissions: permissions, loginTracking: loginTracking, nonce: nonce);

bool _isIOS() => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Client id for the web build: the "Web application" OAuth client (its origin list must contain the
/// page origin, e.g. http://localhost:8092). Same value as GOOGLE_SERVER_CLIENT_ID on Android.
String get googleWebClientId => googleServerClientId.isNotEmpty ? googleServerClientId : googleClientId;

bool get googleConfigured => googleClientId.isNotEmpty || googleServerClientId.isNotEmpty;

Future<void>? _googleInit;

/// One-time `GoogleSignIn.instance.initialize` shared by the native dialog and the web button.
/// Web takes only `clientId` (serverClientId is not supported there).
Future<void> initGoogleSignIn() => _googleInit ??= GoogleSignIn.instance.initialize(
  clientId: kIsWeb ? googleWebClientId : (googleClientId.isEmpty ? null : googleClientId),
  serverClientId: kIsWeb || googleServerClientId.isEmpty ? null : googleServerClientId,
);

/// Result of a provider SDK dialog. `null` = user cancelled (not an error).
abstract class SocialSignIn {
  Future<String?> googleIdToken();
  Future<SocialCredential?> facebook();
}

class SdkSocialSignIn implements SocialSignIn {
  SdkSocialSignIn({FacebookLoginFn? facebookLogin, bool Function()? isIOS, String Function()? nonce, String? fbAppId})
    : _fbLogin = facebookLogin ?? _sdkFacebookLogin,
      _isIos = isIOS ?? _isIOS,
      _nonce = nonce ?? randomNonce,
      _fbAppId = fbAppId ?? facebookAppId;

  final FacebookLoginFn _fbLogin;
  final bool Function() _isIos;
  final String Function() _nonce;
  final String _fbAppId;
  bool _googleReady = false;
  bool _fbReady = false;

  @override
  Future<String?> googleIdToken() async {
    if (googleClientId.isEmpty && googleServerClientId.isEmpty) {
      throw const ApiException('PROVIDER_NOT_CONFIGURED', 'Đăng nhập Google chưa được cấu hình trong app (GOOGLE_CLIENT_ID).');
    }
    final g = GoogleSignIn.instance;
    if (!_googleReady) {
      await initGoogleSignIn();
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

  /// iOS: Limited Login (no ATT prompt needed) — the SDK gets sha256(rawNonce) and returns an OIDC JWT;
  /// the server verifies the JWT and that its `nonce` equals sha256(raw nonce we send).
  /// Android/web: classic access token, no nonce.
  @override
  Future<SocialCredential?> facebook() async {
    if (_fbAppId.isEmpty) {
      throw const ApiException('PROVIDER_NOT_CONFIGURED', 'Đăng nhập Facebook chưa được cấu hình trong app (FACEBOOK_APP_ID).');
    }
    if (kIsWeb && !_fbReady) {
      await FacebookAuth.instance.webAndDesktopInitialize(appId: _fbAppId, cookie: true, xfbml: true, version: 'v21.0');
      _fbReady = true;
    }
    final ios = _isIos();
    final raw = ios ? _nonce() : null;
    final res = await _fbLogin(
      permissions: const ['public_profile', 'email'],
      loginTracking: ios ? LoginTracking.limited : LoginTracking.enabled,
      nonce: raw == null ? null : sha256Hex(raw),
    );
    switch (res.status) {
      case LoginStatus.success:
        final t = res.accessToken;
        if (t == null || t.tokenString.isEmpty) throw const ApiException('SOCIAL_TOKEN_INVALID', 'Facebook không trả token.');
        // If the user already allowed tracking, iOS may still hand back a classic token: no nonce then.
        return SocialCredential(token: t.tokenString, nonce: t.type == AccessTokenType.limited ? raw : null);
      case LoginStatus.cancelled:
        return null;
      default:
        throw ApiException('SOCIAL_SDK_ERROR', res.message ?? 'Đăng nhập Facebook thất bại.');
    }
  }
}
