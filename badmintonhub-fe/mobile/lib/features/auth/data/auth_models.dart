/// Plain DTOs for the /auth API (hand-written: tiny surface, no codegen needed).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.emailVerified,
    required this.fullName,
    required this.avatarUrl,
    required this.providers,
    this.phoneMasked,
    this.onboardingStep = 'done',
    this.hasPassword = false,
  });

  final String id;
  final String? email;
  final bool emailVerified;
  final String? fullName;
  final String? avatarUrl;
  final List<String> providers;

  /// `+84 912 ••• 386` (never the full number).
  final String? phoneMasked;

  /// `profile` until onboarding step 2 is saved (F01 §6), then `done`. Comes from the top level of the
  /// auth response / GET /me and is cached with the user so a cold start routes correctly offline.
  final String onboardingStep;

  bool get needsOnboarding => onboardingStep != 'done';

  /// `has_password` (false when the server omits it): drives /register/password and the settings row.
  final bool hasPassword;

  factory AuthUser.fromJson(Map<String, dynamic> j, {String? onboardingStep}) => AuthUser(
    id: j['id'] as String,
    email: j['email'] as String?,
    emailVerified: j['email_verified'] as bool? ?? false,
    fullName: j['full_name'] as String?,
    avatarUrl: j['avatar_url'] as String?,
    providers: [for (final p in (j['providers'] as List? ?? const [])) p as String],
    phoneMasked: j['phone_masked'] as String?,
    onboardingStep: onboardingStep ?? j['onboarding_step'] as String? ?? 'done',
    hasPassword: j['has_password'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'email_verified': emailVerified,
    'full_name': fullName,
    'avatar_url': avatarUrl,
    'providers': providers,
    'phone_masked': phoneMasked,
    'onboarding_step': onboardingStep,
    'has_password': hasPassword,
  };

  AuthUser copyWith({String? fullName, String? onboardingStep, bool? hasPassword}) => AuthUser(
    id: id,
    email: email,
    emailVerified: emailVerified,
    fullName: fullName ?? this.fullName,
    avatarUrl: avatarUrl,
    providers: providers,
    phoneMasked: phoneMasked,
    onboardingStep: onboardingStep ?? this.onboardingStep,
    hasPassword: hasPassword ?? this.hasPassword,
  );

  bool get hasName => fullName?.trim().isNotEmpty ?? false;

  String get displayName => hasName ? fullName!.trim() : (phoneMasked ?? email ?? 'Bạn');
}

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});
  final String accessToken;
  final String refreshToken;
}

/// Response of POST /auth/otp/request and /auth/otp/resend (phone: `masked`; email: `masked_email`).
/// Parsing is tolerant: unknown fields are ignored and everything but `challenge_id` is optional.
class OtpChallenge {
  const OtpChallenge({
    required this.challengeId,
    required this.masked,
    required this.resendAfterS,
    required this.channel,
    this.expiresAt,
    this.debugCode,
    this.linkToken,
    this.purpose = 'login',
  });
  final String challengeId;

  /// `+84 912 ••• 386` or `ki•••@gmail.com`.
  final String masked;
  final int resendAfterS;

  /// `sms` | `zalo` | `email`.
  final String channel;
  final DateTime? expiresAt;

  /// Only present when the backend runs with OTP_DEBUG_ECHO in development; drives the demo chip.
  final String? debugCode;

  /// Set client-side when this OTP proves the phone of an existing account before a Google/Facebook
  /// identity is linked to it (`ACCOUNT_LINK_REQUIRED` → `/auth/link/confirm`).
  final String? linkToken;

  /// `login` | `reset_password` | `link_email` | `link_phone` (client-side: what the code will be used for).
  final String purpose;

  bool get isLink => linkToken != null;
  bool get isEmail => channel == 'email';

  factory OtpChallenge.fromJson(Map<String, dynamic> j, {String? linkToken, String? purpose, String? channel}) {
    final maskedEmail = j['masked_email'] as String?;
    return OtpChallenge(
      challengeId: j['challenge_id'] as String,
      masked: maskedEmail ?? j['masked'] as String? ?? '',
      resendAfterS: (j['resend_after_s'] as num?)?.toInt() ?? 60,
      channel: j['channel'] as String? ?? channel ?? (maskedEmail != null ? 'email' : 'sms'),
      expiresAt: DateTime.tryParse(j['expires_at'] as String? ?? ''),
      debugCode: j['debug_code'] as String?,
      linkToken: linkToken,
      purpose: purpose ?? j['purpose'] as String? ?? 'login',
    );
  }

  /// A resend keeps what only the client knows (link token, purpose, email channel, masked address).
  OtpChallenge renewed(OtpChallenge fresh) => OtpChallenge(
    challengeId: fresh.challengeId,
    masked: fresh.masked.isEmpty ? masked : fresh.masked,
    resendAfterS: fresh.resendAfterS,
    channel: isEmail ? 'email' : fresh.channel,
    expiresAt: fresh.expiresAt,
    debugCode: fresh.debugCode,
    linkToken: linkToken,
    purpose: purpose,
  );
}

/// Email delivery state from GET /auth/otp/{id}/status (`queued` | `sent` | `delivery_failed`).
enum OtpDeliveryStatus {
  queued,
  sent,
  deliveryFailed,
  unknown;

  static OtpDeliveryStatus parse(String? s) => switch (s) {
    'queued' => queued,
    'sent' => sent,
    'delivery_failed' => deliveryFailed,
    _ => unknown,
  };
}

/// Response of login / social / otp verify / link confirm / refresh.
class AuthResult {
  const AuthResult({required this.tokens, required this.user, required this.isNewUser});
  final AuthTokens tokens;
  final AuthUser user;
  final bool isNewUser;

  bool get needsOnboarding => user.needsOnboarding;

  factory AuthResult.fromJson(Map<String, dynamic> j) => AuthResult(
    tokens: AuthTokens(accessToken: j['access_token'] as String, refreshToken: j['refresh_token'] as String),
    user: AuthUser.fromJson(j['user'] as Map<String, dynamic>, onboardingStep: j['onboarding_step'] as String? ?? 'done'),
    isNewUser: j['is_new_user'] as bool? ?? false,
  );
}

/// Error surfaced to the UI: `code` follows docs/backend/API-CONVENTIONS.md §2, `message` is user-facing Vietnamese.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status, this.details = const {}});
  final String code;
  final String message;
  final int? status;
  final Map<String, dynamic> details;

  /// Seconds to wait before retrying (OTP_RATE_LIMITED / OTP_RESEND_TOO_SOON), if the server said so.
  int? get retryAfterS => details['retry_after_s'] is num ? (details['retry_after_s'] as num).toInt() : null;

  /// WEAK_PASSWORD: `too_short` | `too_long` | `common` | `contains_email`.
  String? get reason => details['reason'] as String?;

  /// EMAIL_LOCKED / PHONE_LOCKED: when the lock ends, if the server said so.
  DateTime? get lockedUntil => DateTime.tryParse('${details['locked_until'] ?? ''}')?.toLocal();

  @override
  String toString() => 'ApiException($code): $message';
}

/// Thrown by social sign-in when the provider's verified email belongs to an account that has a phone
/// (BR-01-10 row 4): the user must prove that phone by OTP before the identity is linked.
class AccountLinkRequired implements Exception {
  const AccountLinkRequired({required this.linkToken, required this.maskedPhone, required this.message});
  final String linkToken;
  final String maskedPhone;
  final String message;
}

/// One row of GET /me/auth-sessions.
class AuthSessionInfo {
  const AuthSessionInfo({required this.id, required this.current, required this.platform, required this.lastActiveAt});
  final String id;
  final bool current;
  final String? platform;
  final DateTime? lastActiveAt;

  factory AuthSessionInfo.fromJson(Map<String, dynamic> j) => AuthSessionInfo(
    id: j['id'] as String,
    current: j['current'] as bool? ?? false,
    platform: j['platform'] as String?,
    lastActiveAt: DateTime.tryParse(j['last_active_at'] as String? ?? ''),
  );
}

/// One row of GET/POST /me/identities.
class AuthIdentity {
  const AuthIdentity({required this.id, required this.provider, this.display, this.linkedAt});
  final String id;

  /// `phone` | `email` | `google` | `facebook`.
  final String provider;

  /// Masked phone or (masked) email.
  final String? display;
  final DateTime? linkedAt;

  factory AuthIdentity.fromJson(Map<String, dynamic> j) => AuthIdentity(
    id: '${j['id']}',
    provider: j['provider'] as String? ?? '',
    display: j['display'] as String? ?? j['masked_email'] as String? ?? j['email'] as String? ?? j['phone_masked'] as String?,
    linkedAt: DateTime.tryParse(j['linked_at'] as String? ?? ''),
  );
}

/// POST /me/step-up response. `channel` = `sms` (default) | `email` (account without a phone, UC-01-08).
class StepUpChallenge {
  const StepUpChallenge({
    required this.challengeId,
    required this.maskedPhone,
    required this.resendAfterS,
    this.debugCode,
    this.channel = 'sms',
    this.maskedEmail,
  });
  final String challengeId;
  final String maskedPhone;
  final int resendAfterS;
  final String? debugCode;
  final String channel;
  final String? maskedEmail;

  bool get isEmail => channel == 'email';

  /// Where the code went: `ki•••@gmail.com` or `+84 912 ••• 386`.
  String get destination => isEmail ? (maskedEmail ?? maskedPhone) : maskedPhone;

  factory StepUpChallenge.fromJson(Map<String, dynamic> j) {
    final maskedEmail = j['masked_email'] as String?;
    return StepUpChallenge(
      challengeId: j['challenge_id'] as String,
      maskedPhone: j['masked_phone'] as String? ?? '',
      resendAfterS: (j['resend_after_s'] as num?)?.toInt() ?? 60,
      debugCode: j['debug_code'] as String?,
      channel: j['channel'] as String? ?? (maskedEmail != null && j['masked_phone'] == null ? 'email' : 'sms'),
      maskedEmail: maskedEmail,
    );
  }
}
