import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Firebase App Check seam (F01 UC-01-08 step 3). When a provider is configured its token goes in the
/// `X-Firebase-AppCheck` header of `/auth/otp/request`; the default sends nothing.
abstract class AppCheckProvider {
  /// Null = no token (provider not configured or unavailable): the header is omitted.
  Future<String?> token();
}

class NoAppCheckProvider implements AppCheckProvider {
  const NoAppCheckProvider();
  @override
  Future<String?> token() async => null;
}

/// CAPTCHA (Cloudflare Turnstile) seam for `CAPTCHA_REQUIRED` (428, BR-01-33).
///
/// TODO(auth): plug a Turnstile webview widget in here: show it, return the solved token, and the login
/// screen re-sends `/auth/otp/request` with `captcha_token`. Until then [available] is false and the
/// screen explains the situation and points to Google/Facebook.
abstract class CaptchaProvider {
  bool get available;

  /// Null = the user dismissed the challenge (or it is not available).
  Future<String?> solve();
}

class NoCaptchaProvider implements CaptchaProvider {
  const NoCaptchaProvider();
  @override
  bool get available => false;
  @override
  Future<String?> solve() async => null;
}

final appCheckProvider = Provider<AppCheckProvider>((ref) => const NoAppCheckProvider());

final captchaProvider = Provider<CaptchaProvider>((ref) => const NoCaptchaProvider());
