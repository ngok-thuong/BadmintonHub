import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/device_info.dart';
import '../../../core/network/dio_client.dart';
import '../biometric/biometric_auth_service.dart';
import '../biometric/biometric_capability.dart';
import '../biometric/biometric_providers.dart';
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

/// `locked`: a stored session exists but biometric unlock is on for that user → /unlock (UC-01-09).
enum AuthStatus { unknown, signedOut, locked, signedIn }

class AuthState {
  const AuthState(this.status, [this.user]);
  final AuthStatus status;
  final AuthUser? user;

  /// Signed in but onboarding step 2 not saved yet → router keeps the user in /onboarding.
  bool get needsOnboarding => status == AuthStatus.signedIn && (user?.needsOnboarding ?? false);

  /// A fresh email sign-up that has not set its password yet (no Google / Facebook identity, onboarding
  /// not done): the router keeps it on /register/password, so leaving the app does not skip the step.
  bool get needsPassword {
    final u = user;
    if (!needsOnboarding || u == null || u.hasPassword) return false;
    return u.providers.contains('email') && !u.providers.any((p) => p == 'google' || p == 'facebook' || p == 'phone');
  }
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _sub;

  @override
  AuthState build() {
    final session = ref.read(sessionManagerProvider);
    ref.read(authApiProvider); // wires session.refreshCall
    session.onTokens = (t, u) => _bio.syncRotation(t, u);
    _sub = session.onSessionExpired.listen((_) async {
      final uid = state.user?.id;
      if (uid != null) await _bio.disable(uid).catchError((_) {});
      state = const AuthState(AuthStatus.signedOut);
    });
    ref.onDispose(() => _sub?.cancel());
    unawaited(_restore());
    return const AuthState(AuthStatus.unknown);
  }

  SessionManager get _session => ref.read(sessionManagerProvider);
  AuthApi get _api => ref.read(authApiProvider);
  BiometricAuthService get _bio => ref.read(biometricServiceProvider);

  Future<void> _restore() async {
    // Read everything up front: the provider can be disposed while restore is still awaiting platform calls.
    final session = _session, bio = _bio, api = _api;
    void emit(AuthState s) {
      if (ref.mounted) state = s;
    }

    AuthTokens? tokens;
    try {
      tokens = await session.load();
    } catch (_) {
      tokens = null; // secure storage unavailable (e.g. blocked in a private tab) -> behave as signed out
    }
    if (tokens == null) {
      emit(const AuthState(AuthStatus.signedOut));
      return;
    }
    final cached = await session.storage.readUser().catchError((_) => null);
    await bio.init().catchError((_) {});
    final locked = cached != null && await bio.isEnabled(cached.id).catchError((_) => false);
    if (locked) {
      // Never enter with the stored tokens: the lock screen unlocks the vaulted refresh token (UC-01-09).
      session.forget();
      emit(AuthState(AuthStatus.locked, cached));
      return;
    }
    if (tokens.refreshToken == vaultedRefreshMarker) {
      // The vault held the refresh token but biometric is off now (reinstall wipe, failed sync): sign in again.
      await session.clear();
      emit(const AuthState(AuthStatus.signedOut));
      return;
    }
    if (cached != null) emit(AuthState(AuthStatus.signedIn, cached));
    try {
      final user = await api.account(); // interceptor refreshes the access token if needed
      await session.persist(session.tokens!, user);
      emit(AuthState(AuthStatus.signedIn, user));
    } on ApiException catch (e) {
      // Offline at launch keeps the cached session; a real rejection signs out.
      if (e.status == 401 || e.status == 403) {
        await session.clear();
        emit(const AuthState(AuthStatus.signedOut));
      } else if (cached == null) {
        emit(const AuthState(AuthStatus.signedOut));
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

  /// Same rule from the current state (after `/register/password`, where only the user is at hand).
  String get landing => state.needsOnboarding ? '/onboarding/profile' : '/home';

  /// After an email code: sign-ups must set a password before onboarding (product rule). True for the
  /// register flow, and for a brand-new account made by "Đăng nhập bằng mã email", as long as the
  /// account has no password yet and this build offers password sign-in. Phone / link codes never do.
  static bool needsPasswordSetup(AuthResult r, {required bool register, required bool passwordEnabled, bool emailCode = true}) =>
      passwordEnabled && emailCode && !r.user.hasPassword && (register || r.isNewUser);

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

  /// Email + password (no OTP). [email] is normalised here (BR-01-31).
  Future<AuthResult> signInWithPassword(String email, String password) async =>
      _finish(await _api.passwordLogin(email: normalizeEmail(email), password: password));

  /// "Quên mật khẩu?": code to the email (`purpose:"reset_password"`), resent with [resendOtp].
  Future<OtpChallenge> requestPasswordReset(String email) => _api.emailOtpRequest(email: normalizeEmail(email), purpose: 'reset_password');

  /// Code + new password in one call; the server revokes every session and signs this device in again.
  Future<AuthResult> resetPassword(OtpChallenge ch, String code, String password) async =>
      _finish(await _api.passwordReset(challengeId: ch.challengeId, code: code, password: password));

  /// `POST /me/password` (set after sign-up, or change from settings). Throws STEP_UP_REQUIRED when the
  /// server wants a re-auth: wrap the call in `runWithStepUp`. Marks the cached user `hasPassword`.
  Future<void> setPassword(String password, {String? currentPassword, String? stepUpToken}) async {
    await _api.setPassword(password: password, currentPassword: currentPassword, stepUpToken: stepUpToken);
    final u = state.user;
    if (u == null || !ref.mounted) return;
    final next = u.copyWith(hasPassword: true);
    state = AuthState(state.status, next);
    final t = _session.tokens;
    if (t != null) await _session.persist(t, next).catchError((_) {});
  }

  /// Returns null when the user cancelled the provider dialog. Throws [AccountLinkRequired].
  Future<AuthResult?> signInWithGoogle() async {
    final token = await ref.read(socialSignInProvider).googleIdToken();
    if (token == null) return null;
    return _finish(await _api.social(provider: 'google', token: token));
  }

  /// Web: the id_token comes from Google's own rendered button (see `GoogleWebButton`), not a dialog.
  Future<AuthResult> signInWithGoogleIdToken(String idToken) async => _finish(await _api.social(provider: 'google', token: idToken));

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
    if (t != null) await _session.persist(t, next).catchError((_) {});
  }

  Future<void> _signedOut() async {
    final uid = state.user?.id;
    if (uid != null) await _bio.disable(uid).catchError((_) {});
    await _session.clear();
    state = const AuthState(AuthStatus.signedOut);
  }

  // ------------------------------------------------------------- biometric (UC-01-09)
  /// Lock screen: prompt → vault → POST /auth/refresh. `expired` already wiped the vault; this signs out.
  Future<UnlockResult> unlockWithBiometric(BiometricPromptTexts texts) async {
    final user = state.user;
    if (state.status != AuthStatus.locked || user == null) return const UnlockResult(UnlockOutcome.error);
    final r = await _bio.unlock(user.id, texts);
    switch (r.outcome) {
      case UnlockOutcome.success:
        await _finish(r.auth!);
      case UnlockOutcome.expired:
        await _session.clear();
        state = const AuthState(AuthStatus.signedOut);
      default:
        break;
    }
    return r;
  }

  Future<bool> biometricEnabled() async {
    final uid = state.user?.id;
    return uid != null && await _bio.isEnabled(uid).catchError((_) => false);
  }

  /// Settings toggle on: one successful prompt, then the refresh token moves into the vault.
  Future<BiometricPromptResult> enableBiometric(BiometricPromptTexts texts) async {
    final user = state.user;
    final tokens = _session.tokens;
    if (state.status != AuthStatus.signedIn || user == null || tokens == null) return BiometricPromptResult.error;
    final r = await _bio.enable(user, tokens, texts);
    if (r == BiometricPromptResult.success) await _session.persist(tokens, user);
    return r;
  }

  /// Settings toggle off: flag + vault gone, plain storage gets the full token pair back.
  Future<void> disableBiometric() async {
    final user = state.user;
    if (user == null) return;
    await _bio.disable(user.id);
    final tokens = _session.tokens;
    if (tokens != null) await _session.persist(tokens, user);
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
