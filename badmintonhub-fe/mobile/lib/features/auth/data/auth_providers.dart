import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/device_info.dart';
import '../../../core/network/dio_client.dart';
import 'auth_api.dart';
import 'auth_models.dart';
import 'client_attestation.dart';
import 'login_methods.dart' show normalizeEmail;
import 'session_manager.dart';
import 'social_sign_in.dart';
import 'token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());

final installationStoreProvider = Provider<InstallationStore>((ref) => SecureInstallationStore());

/// Installation id + platform, loaded once per app run.
final deviceIdentityProvider = FutureProvider<DeviceIdentity>((ref) => loadDeviceIdentity(ref.watch(installationStoreProvider)));

final sessionManagerProvider = Provider<SessionManager>((ref) {
  return SessionManager(ref.watch(tokenStorageProvider));
});

final socialSignInProvider = Provider<SocialSignIn>((ref) => SdkSocialSignIn());

Dio _withDevice(Dio dio, Ref ref) {
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) async {
        try {
          o.headers.addAll((await ref.read(deviceIdentityProvider.future)).headers);
        } catch (_) {}
        h.next(o);
      },
    ),
  );
  return dio;
}

/// Authed client: device headers + Bearer header + single 401 → refresh → retry.
final dioProvider = Provider<Dio>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final dio = _withDevice(buildBaseDio(), ref);
  dio.interceptors.add(AuthInterceptor(dio: dio, session: session));
  return dio;
});

final authApiProvider = Provider<AuthApi>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final api = AuthApi(
    bare: _withDevice(buildBaseDio(), ref),
    authed: ref.watch(dioProvider),
    device: () => ref.read(deviceIdentityProvider.future),
    appCheckToken: () => ref.read(appCheckProvider).token(),
  );
  session.refreshCall = api.refresh;
  return api;
});

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState(this.status, [this.user]);
  final AuthStatus status;
  final AuthUser? user;

  /// Signed in but onboarding step 2 not saved yet → router keeps the user in /onboarding.
  bool get needsOnboarding => status == AuthStatus.signedIn && (user?.needsOnboarding ?? false);
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _sub;

  @override
  AuthState build() {
    final session = ref.read(sessionManagerProvider);
    ref.read(authApiProvider); // wires session.refreshCall
    _sub = session.onSessionExpired.listen((_) => state = const AuthState(AuthStatus.signedOut));
    ref.onDispose(() => _sub?.cancel());
    unawaited(_restore());
    return const AuthState(AuthStatus.unknown);
  }

  SessionManager get _session => ref.read(sessionManagerProvider);
  AuthApi get _api => ref.read(authApiProvider);

  Future<void> _restore() async {
    AuthTokens? tokens;
    try {
      tokens = await _session.load();
    } catch (_) {
      tokens = null; // secure storage unavailable (e.g. blocked in a private tab) -> behave as signed out
    }
    if (tokens == null) {
      state = const AuthState(AuthStatus.signedOut);
      return;
    }
    final cached = await _session.storage.readUser().catchError((_) => null);
    if (cached != null) state = AuthState(AuthStatus.signedIn, cached);
    try {
      final user = await _api.account(); // interceptor refreshes the access token if needed
      await _session.storage.save(_session.tokens!, user);
      state = AuthState(AuthStatus.signedIn, user);
    } on ApiException catch (e) {
      // Offline at launch keeps the cached session; a real rejection signs out.
      if (e.status == 401 || e.status == 403) {
        await _session.clear();
        state = const AuthState(AuthStatus.signedOut);
      } else if (cached == null) {
        state = const AuthState(AuthStatus.signedOut);
      }
    }
  }

  Future<AuthResult> _finish(AuthResult r) async {
    await _session.set(r.tokens, r.user);
    state = AuthState(AuthStatus.signedIn, r.user);
    return r;
  }

  /// Where to go right after a successful sign-in (F01 UC-01-01 step 9).
  static String landingFor(AuthResult r) => r.needsOnboarding ? '/onboarding/profile' : '/home';

  Future<OtpChallenge> requestOtp(String phoneE164, {String channel = 'sms'}) => _api.otpRequest(phoneE164: phoneE164, channel: channel);

  Future<OtpChallenge> requestLinkOtp(String linkToken, {String channel = 'sms'}) => _api.otpRequestForLink(linkToken: linkToken, channel: channel);

  /// Email challenges resend with `{challenge_id}` only (a new code in the same challenge, UC-01-08 A1).
  Future<OtpChallenge> resendOtp(OtpChallenge ch, {String channel = 'sms'}) async =>
      ch.renewed(await _api.otpResend(challengeId: ch.challengeId, channel: ch.isEmail ? null : channel));

  /// UC-01-08: [email] is normalised here (BR-01-31). [captchaToken] after `CAPTCHA_REQUIRED`.
  Future<OtpChallenge> requestEmailOtp(String email, {String? captchaToken}) => _api.emailOtpRequest(email: normalizeEmail(email), captchaToken: captchaToken);

  Future<OtpDeliveryStatus> otpStatus(OtpChallenge ch) => _api.otpStatus(ch.challengeId);

  /// Verifies the code: plain phone login, or the link confirmation when [ch] came from a link token.
  Future<AuthResult> verifyOtp(OtpChallenge ch, String code) async => _finish(
    ch.isLink
        ? await _api.linkConfirm(linkToken: ch.linkToken!, challengeId: ch.challengeId, code: code)
        : await _api.otpVerify(challengeId: ch.challengeId, code: code),
  );

  /// Returns null when the user cancelled the provider dialog. Throws [AccountLinkRequired].
  Future<AuthResult?> signInWithGoogle() async {
    final token = await ref.read(socialSignInProvider).googleIdToken();
    if (token == null) return null;
    return _finish(await _api.social(provider: 'google', token: token));
  }

  /// iOS sends the Limited Login JWT + raw nonce; Android the classic access token (see [SdkSocialSignIn.facebook]).
  Future<AuthResult?> signInWithFacebook() async {
    final c = await ref.read(socialSignInProvider).facebook();
    if (c == null) return null;
    return _finish(await _api.social(provider: 'facebook', token: c.token, nonce: c.nonce));
  }

  /// UC-01-07 (settings → "Phương thức đăng nhập"). Null = user cancelled the provider dialog.
  Future<List<AuthIdentity>?> linkGoogle() async {
    final token = await ref.read(socialSignInProvider).googleIdToken();
    if (token == null) return null;
    return _api.linkIdentity(provider: 'google', token: token);
  }

  Future<List<AuthIdentity>?> linkFacebook() async {
    final c = await ref.read(socialSignInProvider).facebook();
    if (c == null) return null;
    return _api.linkIdentity(provider: 'facebook', token: c.token, nonce: c.nonce);
  }

  Future<List<AuthIdentity>> identities() => _api.identities();

  /// Settings → link email: OTP (`purpose:"link_email"`) then `POST /me/identities {provider:"email"}`.
  Future<OtpChallenge> requestLinkEmailOtp(String email) => _api.emailOtpRequest(email: normalizeEmail(email), purpose: 'link_email');

  /// Settings → link phone (only when LOGIN_METHODS has `phone`).
  Future<OtpChallenge> requestLinkPhoneOtp(String phoneE164) => _api.phoneOtpRequestForLink(phoneE164: phoneE164);

  Future<List<AuthIdentity>> linkWithOtp(OtpChallenge ch, String code) =>
      _api.linkWithOtp(provider: ch.purpose == 'link_phone' ? 'phone' : 'email', challengeId: ch.challengeId, code: code);

  /// Needs a step-up token (`identity.unlink`): 403 STEP_UP_REQUIRED without one.
  Future<List<AuthIdentity>> unlinkIdentity(String id, {String? stepUpToken}) => _api.unlinkIdentity(id, stepUpToken: stepUpToken);

  /// Onboarding step 2 saved on the server → stop forcing /onboarding.
  Future<void> markOnboarded({String? fullName}) async {
    final u = state.user;
    if (u == null) return;
    final next = u.copyWith(onboardingStep: 'done', fullName: fullName);
    state = AuthState(AuthStatus.signedIn, next);
    final t = _session.tokens;
    if (t != null) await _session.storage.save(t, next).catchError((_) {});
  }

  Future<void> _signedOut() async {
    await _session.clear();
    state = const AuthState(AuthStatus.signedOut);
  }

  Future<void> signOut() async {
    try {
      await _api.logout(); // best effort: revoke server-side
    } on ApiException {
      // already invalid / offline -> still drop local session
    }
    await _signedOut();
  }

  /// UC-01-06 (c): revokes every session of this account, including this one.
  Future<void> signOutEverywhere() async {
    await _api.logoutAll();
    await _signedOut();
  }

  Future<List<AuthSessionInfo>> sessions() => _api.sessions();

  /// F02 UC-02-08: step-up OTP (to the phone, or the verified email when there is no phone) then DELETE /me.
  Future<StepUpChallenge> startDeletionStepUp() => _api.startStepUp('account.delete');

  Future<void> deleteAccount({required String confirm, StepUpChallenge? stepUp, String? otp}) async {
    String? token;
    if (stepUp != null && otp != null) token = await _api.completeStepUp(stepUp.challengeId, otp);
    await _api.deleteAccount(confirm: confirm, stepUpToken: token);
    await _signedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
