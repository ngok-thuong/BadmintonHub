import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_providers.dart' show authApiProvider;
import 'biometric_auth_service.dart';
import 'biometric_capability.dart';
import 'biometric_vault.dart';

final biometricCapabilityProvider = Provider<BiometricCapability>((ref) => LocalAuthCapability());

final biometricVaultProvider = Provider<BiometricVault>((ref) => SecureBiometricVault());

final installMarkerProvider = Provider<InstallMarker>((ref) => PrefsInstallMarker());

final biometricServiceProvider = Provider<BiometricAuthService>(
  (ref) => BiometricAuthService(
    capability: ref.watch(biometricCapabilityProvider),
    vault: ref.watch(biometricVaultProvider),
    marker: ref.watch(installMarkerProvider),
    refresh: (rt) => ref.read(authApiProvider).refresh(rt),
  ),
);

/// Re-read on app resume (the user may have enrolled a finger / face in system settings meanwhile).
final biometricStatusProvider = FutureProvider<BiometricStatus>((ref) => ref.watch(biometricServiceProvider).status());
