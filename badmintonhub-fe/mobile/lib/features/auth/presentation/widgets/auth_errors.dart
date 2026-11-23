import 'package:flutter/widgets.dart';

import '../../../../core/format.dart';
import '../../../../l10n/l10n.dart';
import '../../data/auth_models.dart';

/// `mm:ss` for a rate-limit / resend countdown.
String fmtCountdown(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Vietnamese, actionable text for the auth error codes added with email OTP (UC-01-08), the
/// sign-in-methods screen (UC-01-07) and email + password (login, set / change, reset). Codes the server already words well (OTP_INVALID, OTP_EXPIRED…)
/// keep the server `message`.
///
/// [retryLeftS] overrides `retry_after_s` with a live countdown value.
String authErrorText(BuildContext context, ApiException e, {int? retryLeftS}) {
  final l = context.l10n;
  final wait = retryLeftS ?? e.retryAfterS;
  return switch (e.code) {
    'EMAIL_INVALID' => l.loginEmailInvalid,
    'EMAIL_DISPOSABLE' => l.authErrEmailDisposable,
    'EMAIL_LOCKED' => e.lockedUntil != null ? l.authErrEmailLocked(fmtTime(e.lockedUntil!)) : l.authErrEmailLockedNoTime,
    'EMAIL_UNDELIVERABLE' => l.authErrEmailUndeliverable,
    'OTP_RATE_LIMITED' => wait != null && wait > 0 ? l.authErrRateLimited(fmtCountdown(wait)) : l.authErrRateLimitedNoTime,
    'OTP_RESEND_TOO_SOON' when wait != null && wait > 0 => l.authErrResendTooSoon(wait),
    'CAPTCHA_REQUIRED' => l.authErrCaptchaRequired,
    'CLIENT_ATTESTATION_FAILED' => l.authErrAttestation,
    'LOGIN_METHOD_DISABLED' || 'METHOD_DISABLED' => l.authErrMethodDisabled,
    'INVALID_CREDENTIALS' => l.authErrInvalidCredentials,
    'PASSWORD_LOCKED' => wait != null && wait > 0 ? l.authErrPasswordLocked(fmtCountdown(wait)) : l.authErrPasswordLockedNoTime,
    'RATE_LIMITED' => wait != null && wait > 0 ? l.authErrTooManyTries(fmtCountdown(wait)) : l.authErrTooManyTriesNoTime,
    'INVALID_PASSWORD' => l.authErrInvalidPassword,
    'EMAIL_REQUIRED' => l.authErrEmailRequired,
    'WEAK_PASSWORD' => weakPasswordText(context, e.reason),
    'STEP_UP_CHANNEL_REQUIRED' => l.authErrStepUpChannel,
    'LAST_IDENTITY' => l.authErrLastIdentity,
    'IDENTITY_IN_USE' => l.authErrIdentityInUse,
    _ => e.message,
  };
}

/// 422 `WEAK_PASSWORD` `details.reason` → Vietnamese (unknown reasons get a generic line).
String weakPasswordText(BuildContext context, String? reason) {
  final l = context.l10n;
  return switch (reason) {
    'too_short' => l.authErrPasswordTooShort,
    'too_long' => l.authErrPasswordTooLong,
    'common' => l.authErrPasswordCommon,
    'contains_email' => l.authErrPasswordContainsEmail,
    _ => l.authErrPasswordWeak,
  };
}
