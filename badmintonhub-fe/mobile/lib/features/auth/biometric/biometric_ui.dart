import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/l10n.dart';
import 'biometric_auth_service.dart';
import 'biometric_capability.dart';

/// "Face ID / khuôn mặt" · "vân tay" · "sinh trắc học" — from the reported types only.
String biometricLabel(BuildContext context, BiometricKind k) => switch (k) {
  BiometricKind.face => context.l10n.bioKindFace,
  BiometricKind.fingerprint => context.l10n.bioKindFingerprint,
  BiometricKind.generic => context.l10n.bioKindGeneric,
};

IconData biometricIcon(BiometricKind k) => switch (k) {
  BiometricKind.face => Symbols.face_rounded,
  BiometricKind.fingerprint => Symbols.fingerprint_rounded,
  BiometricKind.generic => Symbols.shield_lock_rounded,
};

BiometricPromptTexts unlockTexts(BuildContext context) =>
    BiometricPromptTexts(reason: context.l10n.bioPromptReason, title: context.l10n.bioPromptTitle, cancel: context.l10n.commonCancel);

BiometricPromptTexts enableTexts(BuildContext context) =>
    BiometricPromptTexts(reason: context.l10n.bioPromptEnableReason, title: context.l10n.bioPromptTitle, cancel: context.l10n.commonCancel);

/// Inline message for an unlock outcome; null = nothing to say (success / cancel).
String? unlockMessage(BuildContext context, UnlockOutcome o) => switch (o) {
  UnlockOutcome.success || UnlockOutcome.cancelled => null,
  UnlockOutcome.failed => context.l10n.bioFailed,
  UnlockOutcome.temporaryLockout => context.l10n.bioTempLockout,
  UnlockOutcome.permanentLockout => context.l10n.bioPermLockout,
  UnlockOutcome.unavailable => context.l10n.bioUnavailable,
  UnlockOutcome.expired => context.l10n.bioSessionExpired,
  UnlockOutcome.network => context.l10n.bioNetwork,
  UnlockOutcome.error => context.l10n.bioError,
};

/// Why the settings toggle is disabled.
String? unavailableReason(BuildContext context, BiometricAvailability a) => switch (a) {
  BiometricAvailability.available => null,
  BiometricAvailability.unsupported => context.l10n.bioUnsupported,
  BiometricAvailability.notEnrolled => context.l10n.bioNotEnrolled,
  BiometricAvailability.weakOnly => context.l10n.bioWeakOnly,
};
