// End-to-end: the app's real auth data layer (AuthController → AuthApi → Dio → interceptors)
// against a RUNNING backend. Not part of `flutter test` (lives outside test/). Run:
//
//   flutter test test_e2e --dart-define=API_BASE_URL=http://127.0.0.1:8096/api/v1
//
// The server must run in development with OTP_DEBUG_ECHO=true (codes come back as debug_code)
// and LOGIN_METHODS=email,google,facebook. See docs/backend/E2E.md.
import 'dart:math';

import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_auth_service.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_capability.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_providers.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_vault.dart';
import 'package:badminton_hub/core/network/dio_client.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _run = Random().nextInt(1 << 30).toRadixString(36);
String _email(String tag) => 'e2e.app.$tag.$_run@example.com';

/// Only the sensor is simulated (no device here); vault, session manager and refresh are real code
/// talking to the real server.
class _Sensor implements BiometricCapability {
  BiometricPromptResult next = BiometricPromptResult.success;
  @override
  Future<BiometricStatus> status() async => const BiometricStatus(BiometricAvailability.available, BiometricKind.face);
  @override
  Future<BiometricPromptResult> authenticate(BiometricPromptTexts texts) async => next;
}

class _Device {
  final storage = MemoryTokenStorage();
  final vault = MemoryBiometricVault();
  final marker = MemoryInstallMarker();
  final sensor = _Sensor();
}

const _texts = BiometricPromptTexts(reason: 'Mở khoá SmashClub', title: 'SmashClub', cancel: 'Huỷ');

ProviderContainer _app(MemoryTokenStorage storage, [_Device? d]) => ProviderContainer(
  overrides: [
    tokenStorageProvider.overrideWithValue(storage),
    installationStoreProvider.overrideWithValue(MemoryInstallationStore()),
    if (d != null) ...[
      biometricCapabilityProvider.overrideWithValue(d.sensor),
      biometricVaultProvider.overrideWithValue(d.vault),
      installMarkerProvider.overrideWithValue(d.marker),
    ],
  ],
);

Future<void> _settled(ProviderContainer c) async {
  for (var i = 0; i < 100 && c.read(authControllerProvider).status == AuthStatus.unknown; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<AuthResult> _login(ProviderContainer c, String email) async {
  final ctl = c.read(authControllerProvider.notifier);
  final ch = await ctl.requestEmailOtp(email);
  expect(ch.isEmail, isTrue);
  expect(ch.masked, contains('•••'));
  expect(ch.debugCode, isNotNull, reason: 'server must run with OTP_DEBUG_ECHO=true');
  // The real ARQ worker delivers the mail: queued → sent.
  var st = await ctl.otpStatus(ch);
  for (var i = 0; i < 40 && st == OtpDeliveryStatus.queued; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    st = await ctl.otpStatus(ch);
  }
  expect(st, OtpDeliveryStatus.sent);
  return ctl.verifyOtp(ch, ch.debugCode!);
}

void main() {
  setUpAll(() {
    expect(apiBaseUrl, contains('://'), reason: 'pass --dart-define=API_BASE_URL=...');
  });

  test('email OTP sign-up → signed in → onboarding → restore on next launch → sign out', () async {
    final storage = MemoryTokenStorage();
    final c = _app(storage);
    addTearDown(c.dispose);
    await _settled(c);
    expect(c.read(authControllerProvider).status, AuthStatus.signedOut);

    final email = _email('flow');
    final r = await _login(c, email);
    expect(r.isNewUser, isTrue);
    final s = c.read(authControllerProvider);
    expect(s.status, AuthStatus.signedIn);
    expect(s.needsOnboarding, isTrue);
    expect(s.user!.email, email);
    expect((await storage.readTokens())?.refreshToken, isNotEmpty);

    // A second "launch" with the same storage restores the session via /auth/me.
    final c2 = _app(storage);
    addTearDown(c2.dispose);
    await _settled(c2);
    expect(c2.read(authControllerProvider).status, AuthStatus.signedIn);
    expect(c2.read(authControllerProvider).user!.email, email);

    final ids = await c2.read(authControllerProvider.notifier).identities();
    expect(ids.map((i) => i.provider), ['email']);

    await c2.read(authControllerProvider.notifier).signOut();
    expect(c2.read(authControllerProvider).status, AuthStatus.signedOut);
    expect(await storage.readTokens(), isNull);
  });

  test('wrong code surfaces the server error, right code still works', () async {
    final c = _app(MemoryTokenStorage());
    addTearDown(c.dispose);
    await _settled(c);
    final ctl = c.read(authControllerProvider.notifier);
    final ch = await ctl.requestEmailOtp(_email('wrong'));
    final wrong = ch.debugCode == '000000' ? '111111' : '000000';
    await expectLater(ctl.verifyOtp(ch, wrong), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'OTP_INVALID')));
    final ok = await ctl.verifyOtp(ch, ch.debugCode!);
    expect(ok.user.email, isNotNull);
  });

  test('expired / revoked session: the interceptor refresh fails and the app signs out', () async {
    final storage = MemoryTokenStorage();
    final c = _app(storage);
    addTearDown(c.dispose);
    await _settled(c);
    await _login(c, _email('revoke'));
    // Revoke every session server-side (as another device would), then force a refresh.
    final tokens = (await storage.readTokens())!;
    await c.read(authControllerProvider.notifier).signOutEverywhere();
    final c2 = _app(storage..saveTokens(tokens));
    addTearDown(c2.dispose);
    await _settled(c2);
    expect(c2.read(authControllerProvider).status, AuthStatus.signedOut);
  });

  test('biometric: enable → next launch locked → unlock refreshes on the server → revoked session wipes it', () async {
    final d = _Device();
    final c = _app(d.storage, d);
    addTearDown(c.dispose);
    await _settled(c);
    await _login(c, _email('bio'));
    final ctl = c.read(authControllerProvider.notifier);
    expect(await ctl.enableBiometric(_texts), BiometricPromptResult.success);
    final userId = c.read(authControllerProvider).user!.id;

    // Next launch: locked, nothing sent until the sensor passes.
    final c2 = _app(d.storage, d);
    addTearDown(c2.dispose);
    await _settled(c2);
    expect(c2.read(authControllerProvider).status, AuthStatus.locked);
    d.sensor.next = BiometricPromptResult.cancelled;
    expect((await c2.read(authControllerProvider.notifier).unlockWithBiometric(_texts)).outcome, UnlockOutcome.cancelled);
    expect(c2.read(authControllerProvider).status, AuthStatus.locked);
    d.sensor.next = BiometricPromptResult.success;
    final ok = await c2.read(authControllerProvider.notifier).unlockWithBiometric(_texts);
    expect(ok.outcome, UnlockOutcome.success);
    expect(c2.read(authControllerProvider).status, AuthStatus.signedIn);
    expect(c2.read(authControllerProvider).user!.id, userId);

    // Rotation kept the vault in sync: the refresh token lives in the vault, not in plain storage.
    final vaultRt = await d.vault.readRefresh(userId);
    expect(vaultRt, isNotNull);
    expect((await d.storage.readTokens())?.refreshToken, isNot(vaultRt));

    // A second phone signs in to the same account and taps "Đăng xuất mọi thiết bị".
    final other = _app(MemoryTokenStorage());
    addTearDown(other.dispose);
    await _settled(other);
    await _login(other, c.read(authControllerProvider).user!.email!);
    await other.read(authControllerProvider.notifier).signOutEverywhere();

    // This phone: next launch is locked; the sensor passes but the server rejects the refresh →
    // vault wiped, biometric off, back to the login screen.
    final c3 = _app(d.storage, d);
    addTearDown(c3.dispose);
    await _settled(c3);
    expect(c3.read(authControllerProvider).status, AuthStatus.locked);
    final r = await c3.read(authControllerProvider.notifier).unlockWithBiometric(_texts);
    expect(r.outcome, UnlockOutcome.expired);
    expect(c3.read(authControllerProvider).status, AuthStatus.signedOut);
    expect(await d.vault.readRefresh(userId), isNull);
  });

  test('account deletion over email step-up', () async {
    final c = _app(MemoryTokenStorage());
    addTearDown(c.dispose);
    await _settled(c);
    final email = _email('delete');
    await _login(c, email);
    final ctl = c.read(authControllerProvider.notifier);
    final su = await ctl.startDeletionStepUp();
    expect(su.channel, 'email');
    expect(su.debugCode, isNotNull);
    await ctl.deleteAccount(confirm: 'XOÁ', stepUp: su, otp: su.debugCode);
    expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    // Same email afterwards = a brand-new account.
    final again = await _login(c, email);
    expect(again.isNewUser, isTrue);
  });
}
