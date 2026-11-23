// Biometric unlock (F01 UC-01-09): an app-level gate over the Keystore/Keychain-encrypted refresh token.
// enable = one successful prompt + vault write; unlock = prompt → vault read → POST /auth/refresh (rotating);
// every rotation goes through [syncRotation] so the vault always holds the newest refresh token.
import '../data/auth_models.dart';
import 'biometric_capability.dart';
import 'biometric_vault.dart';

enum UnlockOutcome {
  success,
  cancelled,
  failed,
  temporaryLockout,
  permanentLockout,

  /// OS biometrics not available right now (not enrolled any more, sensor busy): Email OTP, flag kept.
  unavailable,

  /// Server rejected the refresh token or the vault could not be read: vault wiped, flag off, sign in again.
  expired,

  /// Offline / server error: nothing wiped, retry.
  network,
  error,
}

class UnlockResult {
  const UnlockResult(this.outcome, [this.auth]);
  final UnlockOutcome outcome;
  final AuthResult? auth;
}

/// Refresh rejections that end the session for good (API-CONVENTIONS / F01 §7).
const refreshRejectedCodes = {'REFRESH_TOKEN_INVALID', 'REFRESH_TOKEN_REUSED', 'SESSION_REVOKED', 'ACCOUNT_DELETED', 'TOKEN_EXPIRED'};

bool isRefreshRejected(ApiException e) => refreshRejectedCodes.contains(e.code) || e.status == 401 || e.status == 403;

class BiometricAuthService {
  BiometricAuthService({required this.capability, required this.vault, required this.marker, required this.refresh});

  final BiometricCapability capability;
  final BiometricVault vault;
  final InstallMarker marker;

  /// `POST /auth/refresh` (AuthApi.refresh).
  final Future<AuthResult> Function(String refreshToken) refresh;

  bool _initDone = false;

  /// First run after (re)install: Keychain items survive an iOS reinstall, so stale flags/credentials go.
  Future<void> init() async {
    if (_initDone) return;
    _initDone = true;
    try {
      if (await marker.isFreshInstall()) {
        await vault.wipeAll();
        await marker.markInstalled();
      }
    } catch (_) {
      // marker unavailable: keep going, worst case the flag is honoured
    }
  }

  Future<BiometricStatus> status() => capability.status();

  Future<bool> isEnabled(String userId) => vault.isEnabled(userId);

  /// Requires one successful prompt. Anything but [BiometricPromptResult.success] leaves it off.
  Future<BiometricPromptResult> enable(AuthUser user, AuthTokens tokens, BiometricPromptTexts texts) async {
    final st = await capability.status();
    if (!st.available) return BiometricPromptResult.unavailable;
    final r = await capability.authenticate(texts);
    if (r != BiometricPromptResult.success) return r;
    try {
      await vault.writeRefresh(user.id, tokens.refreshToken);
      await vault.setEnabled(user.id, true);
    } catch (_) {
      await disable(user.id);
      return BiometricPromptResult.error;
    }
    return BiometricPromptResult.success;
  }

  Future<void> disable(String userId) async {
    try {
      await vault.setEnabled(userId, false);
    } catch (_) {}
    await vault.deleteRefresh(userId);
  }

  /// Session-manager hook, called on every save (login, refresh rotation). True = the vault took the
  /// refresh token (plain storage must not keep it). A failed write turns biometric off rather than leave a
  /// stale token that would trip refresh-reuse detection on the next unlock.
  Future<bool> syncRotation(AuthTokens tokens, AuthUser user) async {
    if (!await vault.isEnabled(user.id)) return false;
    try {
      await vault.writeRefresh(user.id, tokens.refreshToken);
      return true;
    } catch (_) {
      await disable(user.id);
      return false;
    }
  }

  Future<UnlockResult> unlock(String userId, BiometricPromptTexts texts) async {
    final st = await capability.status();
    if (!st.available) return const UnlockResult(UnlockOutcome.unavailable);
    if (!vault.promptsOnRead) {
      final r = await capability.authenticate(texts);
      switch (r) {
        case BiometricPromptResult.success:
          break;
        case BiometricPromptResult.cancelled:
          return const UnlockResult(UnlockOutcome.cancelled);
        case BiometricPromptResult.failed:
          return const UnlockResult(UnlockOutcome.failed);
        case BiometricPromptResult.temporaryLockout:
          return const UnlockResult(UnlockOutcome.temporaryLockout);
        case BiometricPromptResult.permanentLockout:
          return const UnlockResult(UnlockOutcome.permanentLockout);
        case BiometricPromptResult.unavailable:
          return const UnlockResult(UnlockOutcome.unavailable);
        case BiometricPromptResult.error:
          return const UnlockResult(UnlockOutcome.error);
      }
    }
    String? rt;
    try {
      rt = await vault.readRefresh(userId);
    } on VaultReadException {
      rt = null; // invalidated by a biometric change → same as an expired session
    }
    if (rt == null || rt.isEmpty) {
      await disable(userId);
      return const UnlockResult(UnlockOutcome.expired);
    }
    try {
      return UnlockResult(UnlockOutcome.success, await refresh(rt));
    } on ApiException catch (e) {
      if (isRefreshRejected(e)) {
        await disable(userId);
        return const UnlockResult(UnlockOutcome.expired);
      }
      return const UnlockResult(UnlockOutcome.network);
    } catch (_) {
      return const UnlockResult(UnlockOutcome.network);
    }
  }
}
