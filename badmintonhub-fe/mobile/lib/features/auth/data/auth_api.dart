import 'package:dio/dio.dart';

import '../../../core/network/device_info.dart';
import 'auth_models.dart';

/// Converts any Dio failure into an [ApiException] carrying the backend's `code` + Vietnamese `message`.
ApiException toApiException(Object e) {
  if (e is ApiException) return e;
  if (e is AccountLinkRequired) return ApiException('ACCOUNT_LINK_REQUIRED', e.message);
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['code'] is String) {
      final d = data['details'];
      return ApiException(
        data['code'] as String,
        (data['message'] as String?) ?? 'Đã có lỗi xảy ra.',
        status: e.response?.statusCode,
        details: d is Map ? Map<String, dynamic>.from(d) : const {},
      );
    }
    final status = e.response?.statusCode;
    if (status != null) return ApiException('HTTP_$status', 'Máy chủ lỗi ($status). Thử lại sau.', status: status);
    return const ApiException('NETWORK', 'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.');
  }
  return ApiException('UNKNOWN', e.toString());
}

/// Raw /auth and /me account endpoints. Uses a bare [Dio] (no auth interceptor) for the guest calls and
/// the authed client for everything that needs a session, so refresh itself can never recurse.
class AuthApi {
  AuthApi({required this.bare, required this.authed, required this.device, this.appCheckToken});
  final Dio bare;
  final Dio authed;

  /// Firebase App Check token for `/auth/otp/request` (header only when it returns a value).
  final Future<String?> Function()? appCheckToken;

  /// Resolves the installation id lazily (secure storage read on first use).
  final Future<DeviceIdentity> Function() device;

  Future<Map<String, dynamic>> _call(Dio dio, String method, String path, [Object? body, Map<String, String>? headers]) async {
    try {
      final r = await dio.request<dynamic>(
        path,
        data: body,
        options: Options(method: method, headers: headers),
      );
      final d = r.data;
      return d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<AuthResult> _login(String path, Map<String, dynamic> body) async {
    final dev = await device();
    return AuthResult.fromJson(await _call(bare, 'POST', path, {...body, 'device': dev.toJson()}));
  }

  // ------------------------------------------------------------------ phone OTP
  /// [phoneE164] must already be `+84…` (see `normalizeVnPhone`).
  Future<OtpChallenge> otpRequest({required String phoneE164, String channel = 'sms'}) async =>
      OtpChallenge.fromJson(await _call(bare, 'POST', '/auth/otp/request', {'phone_e164': phoneE164, 'channel': channel}));

  /// Sends the code to the phone of the account behind [linkToken] (after `ACCOUNT_LINK_REQUIRED`).
  Future<OtpChallenge> otpRequestForLink({required String linkToken, String channel = 'sms'}) async =>
      OtpChallenge.fromJson(await _call(bare, 'POST', '/auth/otp/request', {'link_token': linkToken, 'channel': channel}), linkToken: linkToken);

  /// [channel] null = email challenge (`{challenge_id}` only).
  Future<OtpChallenge> otpResend({required String challengeId, String? channel = 'sms'}) async => OtpChallenge.fromJson(
    await _call(bare, 'POST', '/auth/otp/resend', {'challenge_id': challengeId, 'channel': ?channel}),
    channel: channel == null ? 'email' : null,
  );

  // ------------------------------------------------------------------ email OTP
  Future<Map<String, String>?> _appCheckHeaders() async {
    String? t;
    try {
      t = await appCheckToken?.call();
    } catch (_) {
      t = null; // attestation unavailable: let the server decide (CLIENT_ATTESTATION_FAILED / CAPTCHA_REQUIRED)
    }
    return t == null || t.isEmpty ? null : {'X-Firebase-AppCheck': t};
  }

  /// UC-01-08 phase 1: [email] must already be normalised (see `normalizeEmail`).
  /// [purpose] `login` / `reset_password` (guest) or `link_email` (signed in, settings → "Phương thức đăng nhập").
  /// `reset_password` always succeeds (enumeration-safe): the code only arrives when the account exists.
  Future<OtpChallenge> emailOtpRequest({required String email, String purpose = 'login', String? captchaToken}) async {
    final dev = await device();
    final body = {'email': email, 'purpose': purpose, 'device': dev.toJson(), 'captcha_token': ?captchaToken};
    final guest = purpose == 'login' || purpose == 'reset_password';
    final j = await _call(guest ? bare : authed, 'POST', '/auth/otp/request', body, await _appCheckHeaders());
    return OtpChallenge.fromJson(j, purpose: purpose, channel: 'email');
  }

  /// Delivery state of an email challenge (`queued` → `sent` | `delivery_failed`).
  Future<OtpDeliveryStatus> otpStatus(String challengeId) async => _status(await _call(bare, 'GET', '/auth/otp/$challengeId/status'));

  /// UC-01-07 step 3: OTP to a new phone before `POST /me/identities {provider:"phone"}`.
  Future<OtpChallenge> phoneOtpRequestForLink({required String phoneE164, String channel = 'sms'}) async => OtpChallenge.fromJson(
    await _call(authed, 'POST', '/auth/otp/request', {'phone_e164': phoneE164, 'channel': channel, 'purpose': 'link_phone'}),
    purpose: 'link_phone',
  );

  Future<AuthResult> otpVerify({required String challengeId, required String code}) => _login('/auth/otp/verify', {'challenge_id': challengeId, 'code': code});

  /// Finishes an `ACCOUNT_LINK_REQUIRED` flow.
  Future<AuthResult> linkConfirm({required String linkToken, required String challengeId, required String code}) =>
      _login('/auth/link/confirm', {'link_token': linkToken, 'challenge_id': challengeId, 'code': code});

  // ------------------------------------------------------------------- password
  /// `POST /auth/password/login`: 401 INVALID_CREDENTIALS, 429 PASSWORD_LOCKED / RATE_LIMITED (`retry_after_s`).
  Future<AuthResult> passwordLogin({required String email, required String password}) => _login('/auth/password/login', {'email': email, 'password': password});

  /// `POST /auth/password/reset` with the `reset_password` challenge: every session is revoked, a new one issued.
  Future<AuthResult> passwordReset({required String challengeId, required String code, required String password}) =>
      _login('/auth/password/reset', {'challenge_id': challengeId, 'code': code, 'password': password});

  /// `POST /me/password` → 204. First set right after sign-up needs nothing else; later [currentPassword]
  /// (account has one) or [stepUpToken] (403 STEP_UP_REQUIRED). 400 INVALID_PASSWORD, 422 WEAK_PASSWORD.
  Future<void> setPassword({required String password, String? currentPassword, String? stepUpToken}) async {
    await _call(authed, 'POST', '/me/password', {'password': password, 'current_password': ?currentPassword, 'step_up_token': ?stepUpToken});
  }

  // --------------------------------------------------------------------- social
  /// [provider] = `google` (token = id_token) | `facebook` (token = access token, or the Limited Login
  /// JWT on iOS together with the raw [nonce]).
  /// Throws [AccountLinkRequired] when the email matches an account that has a phone.
  Future<AuthResult> social({required String provider, required String token, String? nonce, String? fullName}) async {
    try {
      return await _login('/auth/social', {'provider': provider, 'token': token, 'nonce': ?nonce, 'full_name': ?fullName});
    } on ApiException catch (e) {
      if (e.code == 'ACCOUNT_LINK_REQUIRED' && e.details['link_token'] is String) {
        throw AccountLinkRequired(linkToken: e.details['link_token'] as String, maskedPhone: e.details['masked_phone'] as String? ?? '', message: e.message);
      }
      rethrow;
    }
  }

  // ----------------------------------------------------------------- identities
  Future<List<AuthIdentity>> identities() async => _identities(() => authed.get<dynamic>('/me/identities'), reread: false);

  /// UC-01-07: links a Google/Facebook identity to the signed-in account (same token/nonce rule as [social]).
  Future<List<AuthIdentity>> linkIdentity({required String provider, required String token, String? nonce}) async =>
      _identities(() => authed.post<dynamic>('/me/identities', data: {'provider': provider, 'token': token, 'nonce': ?nonce}));

  /// Links an email / phone proven by an OTP challenge (`purpose` `link_email` / `link_phone`).
  Future<List<AuthIdentity>> linkWithOtp({required String provider, required String challengeId, required String code}) async =>
      _identities(() => authed.post<dynamic>('/me/identities', data: {'provider': provider, 'challenge_id': challengeId, 'code': code}));

  /// `DELETE /me/identities/{id}` with the single-use step-up token (`identity.unlink`).
  /// Returns the remaining identities when the server sends them, otherwise re-reads the list.
  Future<List<AuthIdentity>> unlinkIdentity(String id, {String? stepUpToken}) async {
    try {
      final r = await authed.delete<dynamic>('/me/identities/$id', options: Options(headers: {'X-Step-Up-Token': ?stepUpToken}));
      final list = _identityList(r.data);
      if (list != null) return list;
    } catch (e) {
      throw toApiException(e);
    }
    return identities();
  }

  /// Accepts a bare list or `{items: [...]}`; null when the body carries no list.
  static List<AuthIdentity>? _identityList(Object? d) {
    final raw = d is List ? d : (d is Map && d['items'] is List ? d['items'] as List : null);
    return raw == null ? null : [for (final i in raw.whereType<Map>()) AuthIdentity.fromJson(Map<String, dynamic>.from(i))];
  }

  /// A link call may answer with the new identity only: then the list is re-read.
  Future<List<AuthIdentity>> _identities(Future<Response<dynamic>> Function() call, {bool reread = true}) async {
    List<AuthIdentity>? list;
    try {
      list = _identityList((await call()).data);
    } catch (e) {
      throw toApiException(e);
    }
    return list ?? (reread ? identities() : const <AuthIdentity>[]);
  }

  // ------------------------------------------------------------------- session
  Future<AuthResult> refresh(String refreshToken) async => AuthResult.fromJson(await _call(bare, 'POST', '/auth/refresh', {'refresh_token': refreshToken}));

  Future<AuthUser> me() async => AuthUser.fromJson(await _call(authed, 'GET', '/auth/me'));

  /// GET /me: user + onboarding step (profile/settings/rating are read by the profile feature).
  Future<AuthUser> account() async {
    final j = await _call(authed, 'GET', '/me');
    return AuthUser.fromJson(j['user'] as Map<String, dynamic>, onboardingStep: j['onboarding_step'] as String? ?? 'done');
  }

  Future<void> logout() async => _call(authed, 'POST', '/auth/logout');

  Future<void> logoutAll() async => _call(authed, 'POST', '/auth/logout-all');

  Future<List<AuthSessionInfo>> sessions() async {
    try {
      final r = await authed.get<List<dynamic>>('/me/auth-sessions');
      return [for (final s in r.data ?? const []) AuthSessionInfo.fromJson(s as Map<String, dynamic>)];
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> putDevice(DeviceIdentity d) async {
    final body = d.toJson()..remove('installation_id');
    await _call(authed, 'PUT', '/me/devices/${d.installationId}', body);
  }

  // ------------------------------------------------------------ step-up/delete
  Future<StepUpChallenge> startStepUp(String purpose) async => StepUpChallenge.fromJson(await _call(authed, 'POST', '/me/step-up', {'purpose': purpose}));

  Future<String> completeStepUp(String challengeId, String otp) async =>
      (await _call(authed, 'POST', '/me/step-up/$challengeId:complete', {'otp': otp}))['step_up_token'] as String;

  Future<void> deleteAccount({required String confirm, String? stepUpToken}) async {
    try {
      await authed.delete<void>(
        '/me',
        data: {'confirm': confirm},
        options: Options(headers: {'X-Step-Up-Token': ?stepUpToken}),
      );
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// `GET /auth/otp/{id}/status`: the backend names the field `delivery_status` (older drafts: `status`).
  static OtpDeliveryStatus _status(Map<String, dynamic> j) => OtpDeliveryStatus.parse((j['delivery_status'] ?? j['status']) as String?);
}
