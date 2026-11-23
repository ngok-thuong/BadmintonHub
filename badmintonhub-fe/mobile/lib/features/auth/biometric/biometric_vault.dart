// Where the refresh credential lives while biometric unlock is on (F01 UC-01-09, BR-01-38…).
// Keystore (Android) / Keychain `first_unlock_this_device` (iOS) via flutter_secure_storage 11, in its own
// namespace so wiping it never touches the normal session storage.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The credential could not be read back (key invalidated by a biometric change, Keystore reset…).
class VaultReadException implements Exception {
  const VaultReadException([this.cause]);
  final Object? cause;
  @override
  String toString() => 'VaultReadException($cause)';
}

abstract class BiometricVault {
  /// True when reading the credential shows its own OS biometric prompt (OS-bound mode), so the service must
  /// not prompt a second time.
  bool get promptsOnRead;

  Future<bool> isEnabled(String userId);
  Future<void> setEnabled(String userId, bool enabled);

  Future<void> writeRefresh(String userId, String refreshToken);

  /// Null = nothing stored. Throws [VaultReadException] when the stored item cannot be decrypted.
  Future<String?> readRefresh(String userId);
  Future<void> deleteRefresh(String userId);

  /// Every flag and credential of every user (reinstall).
  Future<void> wipeAll();
}

/// Non-secure "this install already ran" marker. Keychain items survive an iOS reinstall, preferences don't.
abstract class InstallMarker {
  Future<bool> isFreshInstall();
  Future<void> markInstalled();
}

class PrefsInstallMarker implements InstallMarker {
  static const _k = 'biometric.installed';
  @override
  Future<bool> isFreshInstall() async => !((await SharedPreferences.getInstance()).getBool(_k) ?? false);
  @override
  Future<void> markInstalled() async => (await SharedPreferences.getInstance()).setBool(_k, true);
}

/// Opt-in: `--dart-define=BIOMETRIC_VAULT_OS_BOUND=true` binds the credential to the current biometric set
/// at OS level (iOS `biometryCurrentSet`, Android Keystore key with `setInvalidatedByBiometricEnrollment` +
/// strong-biometric-only). Off by default: the OS then shows its own prompt on read, which cannot share the
/// local_auth prompt (two prompts on enable) and reports cancel/invalidation as untyped errors. See
/// docs/BIOMETRIC-TEST-CHECKLIST.md before turning it on.
const biometricVaultOsBound = bool.fromEnvironment('BIOMETRIC_VAULT_OS_BOUND');

class SecureBiometricVault implements BiometricVault {
  SecureBiometricVault({bool osBound = biometricVaultOsBound, String promptTitle = '', String promptCancel = ''})
    : _osBound = osBound,
      _meta = const FlutterSecureStorage(
        aOptions: AndroidOptions(storageNamespace: 'smashclub_biometric_meta'),
        iOptions: IOSOptions(accountName: 'smashclub.biometric.meta', accessibility: KeychainAccessibility.first_unlock_this_device),
      ),
      _cred = osBound
          ? FlutterSecureStorage(
              aOptions: AndroidOptions.biometric(
                enforceBiometrics: true,
                biometricType: AndroidBiometricType.strongBiometricOnly,
                storageNamespace: 'smashclub_biometric_cred',
                biometricPromptTitle: promptTitle,
                biometricPromptNegativeButton: promptCancel,
                resetOnError: false,
              ),
              iOptions: const IOSOptions(
                accountName: 'smashclub.biometric.cred',
                accessibility: KeychainAccessibility.first_unlock_this_device,
                accessControlFlags: [AccessControlFlag.biometryCurrentSet],
              ),
            )
          : const FlutterSecureStorage(
              aOptions: AndroidOptions(storageNamespace: 'smashclub_biometric_cred', resetOnError: false),
              iOptions: IOSOptions(accountName: 'smashclub.biometric.cred', accessibility: KeychainAccessibility.first_unlock_this_device),
            );

  final bool _osBound;
  final FlutterSecureStorage _meta;
  final FlutterSecureStorage _cred;

  static String _flag(String u) => 'enabled.$u';
  static String _rt(String u) => 'refresh.$u';

  @override
  bool get promptsOnRead => _osBound;

  @override
  Future<bool> isEnabled(String userId) async {
    try {
      return await _meta.read(key: _flag(userId)) == '1';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setEnabled(String userId, bool enabled) => enabled ? _meta.write(key: _flag(userId), value: '1') : _meta.delete(key: _flag(userId));

  @override
  Future<void> writeRefresh(String userId, String refreshToken) => _cred.write(key: _rt(userId), value: refreshToken);

  @override
  Future<String?> readRefresh(String userId) async {
    try {
      return await _cred.read(key: _rt(userId));
    } catch (e) {
      throw VaultReadException(e);
    }
  }

  @override
  Future<void> deleteRefresh(String userId) async {
    try {
      await _cred.delete(key: _rt(userId));
    } catch (_) {}
  }

  @override
  Future<void> wipeAll() async {
    for (final s in [_meta, _cred]) {
      try {
        await s.deleteAll();
      } catch (_) {}
    }
  }
}

/// In-memory vault for tests / previews. [failReads] simulates a key invalidated by a biometric change.
class MemoryBiometricVault implements BiometricVault {
  final flags = <String, bool>{};
  final refresh = <String, String>{};
  bool failReads = false;
  @override
  bool promptsOnRead = false;

  @override
  Future<bool> isEnabled(String userId) async => flags[userId] ?? false;
  @override
  Future<void> setEnabled(String userId, bool enabled) async => enabled ? flags[userId] = true : flags.remove(userId);
  @override
  Future<void> writeRefresh(String userId, String refreshToken) async => refresh[userId] = refreshToken;
  @override
  Future<String?> readRefresh(String userId) async {
    if (failReads) throw const VaultReadException('invalidated');
    return refresh[userId];
  }

  @override
  Future<void> deleteRefresh(String userId) async => refresh.remove(userId);
  @override
  Future<void> wipeAll() async {
    flags.clear();
    refresh.clear();
  }
}

class MemoryInstallMarker implements InstallMarker {
  MemoryInstallMarker({this.fresh = false});
  bool fresh;
  @override
  Future<bool> isFreshInstall() async => fresh;
  @override
  Future<void> markInstalled() async => fresh = false;
}
