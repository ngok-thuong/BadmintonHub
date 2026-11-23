// Biometric capability + prompt over local_auth 3.x (F01 UC-01-09). local_auth only answers pass/fail:
// no biometric data ever leaves the OS.
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

/// What the UI calls the sensor. Derived ONLY from the types the OS reports, never from platform/brand.
enum BiometricKind {
  /// "Face ID / khuôn mặt"
  face,

  /// "vân tay"
  fingerprint,

  /// "sinh trắc học" (Android reports classes `strong` / `weak`, not modalities).
  generic,
}

enum BiometricAvailability {
  /// No biometric hardware (or the platform cannot tell).
  unsupported,

  /// Hardware present, nothing enrolled.
  notEnrolled,

  /// Only Class 2 (weak) biometrics enrolled, e.g. camera face unlock on many Android phones: not offered.
  weakOnly,
  available,
}

class BiometricStatus {
  const BiometricStatus(this.availability, [this.kind = BiometricKind.generic]);
  final BiometricAvailability availability;
  final BiometricKind kind;
  bool get available => availability == BiometricAvailability.available;

  static const unsupported = BiometricStatus(BiometricAvailability.unsupported);
}

/// Types that are good enough to unlock a session: Class 3 on Android (`strong`), Face ID / Touch ID on iOS
/// (reported as `face` / `fingerprint`). `weak` alone never qualifies.
const acceptedBiometrics = {BiometricType.strong, BiometricType.face, BiometricType.fingerprint, BiometricType.iris};

BiometricStatus statusFrom({required bool deviceSupported, required bool canCheck, required List<BiometricType> types}) {
  if (!deviceSupported || !canCheck) {
    // Some devices report canCheck=false while biometrics are enrolled; trust the enrolled list then.
    if (!types.any(acceptedBiometrics.contains)) return BiometricStatus.unsupported;
  }
  if (types.isEmpty) return const BiometricStatus(BiometricAvailability.notEnrolled);
  if (!types.any(acceptedBiometrics.contains)) return const BiometricStatus(BiometricAvailability.weakOnly);
  final kind = types.contains(BiometricType.face)
      ? BiometricKind.face
      : types.contains(BiometricType.fingerprint)
      ? BiometricKind.fingerprint
      : BiometricKind.generic;
  return BiometricStatus(BiometricAvailability.available, kind);
}

enum BiometricPromptResult {
  success,

  /// User / system dismissed the prompt: stay where we are, no error.
  cancelled,

  /// Not recognised (the prompt returned false).
  failed,

  /// Too many attempts, retry later → offer Email OTP.
  temporaryLockout,

  /// Biometrics disabled until the device credential is used → Email OTP.
  permanentLockout,

  /// Not enrolled / no hardware / sensor busy right now.
  unavailable,
  error,
}

BiometricPromptResult resultFromException(LocalAuthException e) => switch (e.code) {
  LocalAuthExceptionCode.userCanceled ||
  LocalAuthExceptionCode.systemCanceled ||
  LocalAuthExceptionCode.userRequestedFallback ||
  LocalAuthExceptionCode.timeout ||
  LocalAuthExceptionCode.authInProgress => BiometricPromptResult.cancelled,
  LocalAuthExceptionCode.temporaryLockout => BiometricPromptResult.temporaryLockout,
  LocalAuthExceptionCode.biometricLockout => BiometricPromptResult.permanentLockout,
  LocalAuthExceptionCode.noBiometricsEnrolled ||
  LocalAuthExceptionCode.noBiometricHardware ||
  LocalAuthExceptionCode.noCredentialsSet ||
  LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable => BiometricPromptResult.unavailable,
  LocalAuthExceptionCode.uiUnavailable || LocalAuthExceptionCode.deviceError || LocalAuthExceptionCode.unknownError => BiometricPromptResult.error,
};

/// Texts shown by the OS prompt (Vietnamese, from the UI's l10n).
class BiometricPromptTexts {
  const BiometricPromptTexts({required this.reason, required this.title, required this.cancel});
  final String reason;
  final String title;
  final String cancel;
}

/// Seam over local_auth so every case can be scripted in tests.
abstract class BiometricCapability {
  Future<BiometricStatus> status();
  Future<BiometricPromptResult> authenticate(BiometricPromptTexts texts);
}

class LocalAuthCapability implements BiometricCapability {
  LocalAuthCapability([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();
  final LocalAuthentication _auth;

  @override
  Future<BiometricStatus> status() async {
    try {
      return statusFrom(
        deviceSupported: await _auth.isDeviceSupported(),
        canCheck: await _auth.canCheckBiometrics,
        types: await _auth.getAvailableBiometrics(),
      );
    } catch (_) {
      return BiometricStatus.unsupported; // web / desktop / plugin missing
    }
  }

  @override
  Future<BiometricPromptResult> authenticate(BiometricPromptTexts t) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: t.reason,
        // No device PIN/pattern fallback: Email OTP is the fallback.
        biometricOnly: true,
        // local_auth 3.x name for the old `stickyAuth`.
        persistAcrossBackgrounding: true,
        authMessages: [
          AndroidAuthMessages(signInTitle: t.title, cancelButton: t.cancel, signInHint: t.reason),
          IOSAuthMessages(cancelButton: t.cancel),
        ],
      );
      return ok ? BiometricPromptResult.success : BiometricPromptResult.failed;
    } on LocalAuthException catch (e) {
      return resultFromException(e);
    } catch (_) {
      return BiometricPromptResult.error;
    }
  }
}
