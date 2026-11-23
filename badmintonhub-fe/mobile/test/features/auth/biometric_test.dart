// Biometric unlock (F01 UC-01-09): capability matrix, vault/service cases, controller + session sync,
// lock screen and settings toggle. local_auth and secure storage are faked.
import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/core/router/app_router.dart';
import 'package:badminton_hub/core/ui/ui.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_auth_service.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_capability.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_providers.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_toggle.dart';
import 'package:badminton_hub/features/auth/biometric/biometric_vault.dart';
import 'package:badminton_hub/features/auth/biometric/unlock_screen.dart';
import 'package:badminton_hub/features/auth/data/auth_api.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/session_manager.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../club/club_test_utils.dart';

// ───────────────────────────────────────────────────────────── fakes

const _iosFace = BiometricStatus(BiometricAvailability.available, BiometricKind.face);
const _androidStrong = BiometricStatus(BiometricAvailability.available, BiometricKind.generic);

class FakeCapability implements BiometricCapability {
  FakeCapability([this.current = _iosFace]);
  BiometricStatus current;
  final results = <BiometricPromptResult>[];
  int prompts = 0;

  @override
  Future<BiometricStatus> status() async => current;

  @override
  Future<BiometricPromptResult> authenticate(BiometricPromptTexts texts) async {
    prompts++;
    return results.isEmpty ? BiometricPromptResult.success : results.removeAt(0);
  }
}

class _ThrowingVault extends MemoryBiometricVault {
  @override
  Future<void> writeRefresh(String userId, String refreshToken) async => throw Exception('keystore');
}

AuthUser _u(String id, {String name = 'Tuấn Kiệt'}) =>
    AuthUser(id: id, email: '$id@x.vn', emailVerified: true, fullName: name, avatarUrl: null, providers: const ['email']);

Map<String, dynamic> _authJson(String access, String refresh, {String id = 'uA'}) => {
  'access_token': access,
  'refresh_token': refresh,
  'expires_in': 900,
  'user': _u(id).toJson(),
  'is_new_user': false,
  'onboarding_step': 'done',
};

Future<DeviceIdentity> _device() async => DeviceIdentity(installationId: 'inst-1', platform: 'ios');

/// Scripted refresh: rt-1 → rt-2 → rt-3…; [reject] answers with that error code instead.
class _Server {
  String? reject;
  bool offline = false;
  int n = 1;
  final refreshes = <String>[];

  (int, Object?) handle(dynamic o) {
    final path = o.path as String;
    final body = o.data is Map ? o.data as Map : const {};
    if (path == '/auth/refresh') {
      refreshes.add(body['refresh_token'] as String);
      if (offline) return err(503, 'SERVICE_UNAVAILABLE', 'down');
      if (reject != null) return err(401, reject!, 'rejected');
      n++;
      return (200, _authJson('at-$n', 'rt-$n'));
    }
    if (path == '/me') return (200, {'user': _u('uA').toJson(), 'onboarding_step': 'done'});
    if (path == '/auth/logout' || path == '/auth/logout-all') return (204, null);
    if (path == '/auth/otp/verify') return (200, _authJson('b-at', 'b-rt', id: 'uB'));
    return err(404, 'NOT_FOUND', 'x');
  }
}

List<Object> _overrides(ScriptedAdapter a, MemoryTokenStorage storage, MemoryBiometricVault vault, FakeCapability cap, {MemoryInstallMarker? marker}) => [
  tokenStorageProvider.overrideWithValue(storage),
  authApiProvider.overrideWith((ref) {
    final dio = scriptedDio(a);
    final api = AuthApi(bare: dio, authed: dio, device: _device);
    ref.watch(sessionManagerProvider).refreshCall = api.refresh;
    return api;
  }),
  dioProvider.overrideWith((ref) => scriptedDio(a)),
  biometricCapabilityProvider.overrideWithValue(cap),
  biometricVaultProvider.overrideWithValue(vault),
  installMarkerProvider.overrideWithValue(marker ?? MemoryInstallMarker()),
];

void _expectWiped(MemoryBiometricVault v) {
  expect(v.flags, isEmpty);
  expect(v.refresh, isEmpty);
}

const _texts = BiometricPromptTexts(reason: 'r', title: 't', cancel: 'c');

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('router: locked → /unlock, only /login* reachable; /unlock leaves once signed in / out', () {
    expect(authRedirect(AuthStatus.locked, '/home'), '/unlock');
    expect(authRedirect(AuthStatus.locked, '/splash'), '/unlock');
    expect(authRedirect(AuthStatus.locked, '/unlock'), isNull);
    expect(authRedirect(AuthStatus.locked, '/login'), isNull);
    expect(authRedirect(AuthStatus.locked, '/login/otp'), isNull);
    expect(authRedirect(AuthStatus.signedIn, '/unlock'), '/home');
    expect(authRedirect(AuthStatus.signedOut, '/unlock'), '/login');
  });

  group('capability matrix (from reported types only)', () {
    test('iOS-like: Face ID → face, Touch ID → fingerprint', () {
      final face = statusFrom(deviceSupported: true, canCheck: true, types: [BiometricType.face]);
      expect((face.available, face.kind), (true, BiometricKind.face));
      final touch = statusFrom(deviceSupported: true, canCheck: true, types: [BiometricType.fingerprint]);
      expect((touch.available, touch.kind), (true, BiometricKind.fingerprint));
    });

    test('Android-like: strong (Class 3) offered as generic; weak only is NOT offered', () {
      final strong = statusFrom(deviceSupported: true, canCheck: true, types: [BiometricType.weak, BiometricType.strong]);
      expect((strong.available, strong.kind), (true, BiometricKind.generic));
      final weak = statusFrom(deviceSupported: true, canCheck: true, types: [BiometricType.weak]);
      expect((weak.available, weak.availability), (false, BiometricAvailability.weakOnly));
    });

    test('unsupported device and not enrolled', () {
      expect(statusFrom(deviceSupported: false, canCheck: false, types: []).availability, BiometricAvailability.unsupported);
      expect(statusFrom(deviceSupported: true, canCheck: false, types: []).availability, BiometricAvailability.unsupported);
      expect(statusFrom(deviceSupported: true, canCheck: true, types: []).availability, BiometricAvailability.notEnrolled);
    });

    test('local_auth exceptions map to cancel / lockout / unavailable / error', () {
      BiometricPromptResult m(LocalAuthExceptionCode c) => resultFromException(LocalAuthException(code: c));
      expect(m(LocalAuthExceptionCode.userCanceled), BiometricPromptResult.cancelled);
      expect(m(LocalAuthExceptionCode.systemCanceled), BiometricPromptResult.cancelled);
      expect(m(LocalAuthExceptionCode.temporaryLockout), BiometricPromptResult.temporaryLockout);
      expect(m(LocalAuthExceptionCode.biometricLockout), BiometricPromptResult.permanentLockout);
      expect(m(LocalAuthExceptionCode.noBiometricsEnrolled), BiometricPromptResult.unavailable);
      expect(m(LocalAuthExceptionCode.noBiometricHardware), BiometricPromptResult.unavailable);
      expect(m(LocalAuthExceptionCode.deviceError), BiometricPromptResult.error);
    });
  });

  group('BiometricAuthService', () {
    late FakeCapability cap;
    late MemoryBiometricVault vault;
    late MemoryInstallMarker marker;
    late _Server server;
    late BiometricAuthService svc;
    const tokens = AuthTokens(accessToken: 'at-1', refreshToken: 'rt-1');

    Future<AuthResult> refresh(String rt) async {
      final (status, body) = server.handle(_Req('/auth/refresh', {'refresh_token': rt}));
      if (status != 200) {
        final m = body as Map;
        throw ApiException(m['code'] as String, m['message'] as String, status: status);
      }
      return AuthResult.fromJson(body as Map<String, dynamic>);
    }

    setUp(() {
      cap = FakeCapability();
      vault = MemoryBiometricVault();
      marker = MemoryInstallMarker();
      server = _Server();
      svc = BiometricAuthService(capability: cap, vault: vault, marker: marker, refresh: refresh);
    });

    test('enable needs one successful prompt; cancel / unsupported / not enrolled leave it off', () async {
      cap.results.add(BiometricPromptResult.cancelled);
      expect(await svc.enable(_u('uA'), tokens, _texts), BiometricPromptResult.cancelled);
      expect(await vault.isEnabled('uA'), isFalse);
      cap.current = BiometricStatus.unsupported;
      expect(await svc.enable(_u('uA'), tokens, _texts), BiometricPromptResult.unavailable);
      cap.current = const BiometricStatus(BiometricAvailability.notEnrolled);
      expect(await svc.enable(_u('uA'), tokens, _texts), BiometricPromptResult.unavailable);
      expect(cap.prompts, 1);
      // Enrolled later in system settings.
      cap.current = _iosFace;
      expect(await svc.enable(_u('uA'), tokens, _texts), BiometricPromptResult.success);
      expect((await vault.isEnabled('uA'), vault.refresh['uA']), (true, 'rt-1'));
    });

    Future<void> enabled() async {
      await vault.setEnabled('uA', true);
      await vault.writeRefresh('uA', 'rt-1');
    }

    test('unlock success → refresh with the vaulted token', () async {
      await enabled();
      final r = await svc.unlock('uA', _texts);
      expect(r.outcome, UnlockOutcome.success);
      expect(r.auth!.tokens.refreshToken, 'rt-2');
      expect(server.refreshes, ['rt-1']);
    });

    test('cancel / failure / temporary + permanent lockout: nothing wiped, no refresh', () async {
      await enabled();
      for (final (res, out) in [
        (BiometricPromptResult.cancelled, UnlockOutcome.cancelled),
        (BiometricPromptResult.failed, UnlockOutcome.failed),
        (BiometricPromptResult.temporaryLockout, UnlockOutcome.temporaryLockout),
        (BiometricPromptResult.permanentLockout, UnlockOutcome.permanentLockout),
      ]) {
        cap.results.add(res);
        expect((await svc.unlock('uA', _texts)).outcome, out);
      }
      expect(server.refreshes, isEmpty);
      expect((await vault.isEnabled('uA'), vault.refresh['uA']), (true, 'rt-1'));
    });

    test('OS biometrics gone (not enrolled any more) → unavailable, flag kept, no prompt', () async {
      await enabled();
      cap.current = const BiometricStatus(BiometricAvailability.notEnrolled);
      expect((await svc.unlock('uA', _texts)).outcome, UnlockOutcome.unavailable);
      expect(cap.prompts, 0);
      expect(await vault.isEnabled('uA'), isTrue);
    });

    for (final code in ['REFRESH_TOKEN_INVALID', 'REFRESH_TOKEN_REUSED', 'SESSION_REVOKED', 'ACCOUNT_DELETED']) {
      test('refresh rejected ($code) → expired, vault wiped, flag off', () async {
        await enabled();
        server.reject = code;
        expect((await svc.unlock('uA', _texts)).outcome, UnlockOutcome.expired);
        expect((await vault.isEnabled('uA'), vault.refresh['uA']), (false, null));
      });
    }

    test('network error → retry without wiping', () async {
      await enabled();
      server.offline = true;
      expect((await svc.unlock('uA', _texts)).outcome, UnlockOutcome.network);
      expect((await vault.isEnabled('uA'), vault.refresh['uA']), (true, 'rt-1'));
      server.offline = false;
      expect((await svc.unlock('uA', _texts)).outcome, UnlockOutcome.success);
    });

    test('vault read failure (key invalidated by a biometric change) → expired', () async {
      await enabled();
      vault.failReads = true;
      expect((await svc.unlock('uA', _texts)).outcome, UnlockOutcome.expired);
      expect(await vault.isEnabled('uA'), isFalse);
      expect(server.refreshes, isEmpty);
    });

    test('reinstall: a fresh install wipes stale Keychain flags and credentials once', () async {
      await enabled();
      marker.fresh = true;
      await svc.init();
      _expectWiped(vault);
      expect(marker.fresh, isFalse);
      await enabled();
      await svc.init(); // only once per run
      expect(await vault.isEnabled('uA'), isTrue);
    });

    test('syncRotation keeps the newest token; flag per user; failed write turns it off', () async {
      await enabled();
      expect(await svc.syncRotation(const AuthTokens(accessToken: 'a', refreshToken: 'rt-9'), _u('uA')), isTrue);
      expect(vault.refresh['uA'], 'rt-9');
      expect(await svc.syncRotation(const AuthTokens(accessToken: 'a', refreshToken: 'b-1'), _u('uB')), isFalse);
      expect(vault.refresh.containsKey('uB'), isFalse);
      final bad = _ThrowingVault();
      await bad.setEnabled('uA', true);
      final svc2 = BiometricAuthService(capability: cap, vault: bad, marker: marker, refresh: refresh);
      expect(await svc2.syncRotation(tokens, _u('uA')), isFalse);
      expect(await bad.isEnabled('uA'), isFalse);
    });
  });

  group('AuthController + SessionManager', () {
    late MemoryTokenStorage storage;
    late MemoryBiometricVault vault;
    late FakeCapability cap;
    late _Server server;
    late ScriptedAdapter adapter;

    setUp(() {
      storage = MemoryTokenStorage();
      vault = MemoryBiometricVault();
      cap = FakeCapability();
      server = _Server();
      adapter = ScriptedAdapter((o) => server.handle(o));
    });

    Future<ProviderContainer> boot({MemoryInstallMarker? marker}) async {
      final c = ProviderContainer(overrides: _overrides(adapter, storage, vault, cap, marker: marker).cast());
      addTearDown(c.dispose);
      c.read(authControllerProvider);
      for (var i = 0; i < 200 && c.read(authControllerProvider).status == AuthStatus.unknown; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return c;
    }

    Future<ProviderContainer> signedInWithBiometric() async {
      await storage.save(const AuthTokens(accessToken: 'at-1', refreshToken: 'rt-1'), _u('uA'));
      final c = await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect(await c.read(authControllerProvider.notifier).enableBiometric(_texts), BiometricPromptResult.success);
      return c;
    }

    test('enable moves the refresh token into the vault (plain storage keeps a marker)', () async {
      await signedInWithBiometric();
      expect(vault.refresh['uA'], 'rt-1');
      expect((await storage.readTokens())!.refreshToken, vaultedRefreshMarker);
    });

    test('every refresh rotation through the session manager updates the vault', () async {
      final c = await signedInWithBiometric();
      final session = c.read(sessionManagerProvider);
      final fresh = await session.refresh();
      expect(fresh!.refreshToken, 'rt-2');
      expect(server.refreshes, ['rt-1']);
      expect(vault.refresh['uA'], 'rt-2');
      expect((await storage.readTokens())!.refreshToken, vaultedRefreshMarker);
      expect((await storage.readTokens())!.accessToken, 'at-2');
    });

    test('app start with biometric on → locked (no /me, no tokens in memory); unlock → refresh → signed in', () async {
      await signedInWithBiometric();
      adapter.calls.clear();
      final c = await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.locked);
      expect(c.read(authControllerProvider).user!.id, 'uA');
      expect(c.read(sessionManagerProvider).tokens, isNull);
      expect(adapter.calls, isEmpty);
      final r = await c.read(authControllerProvider.notifier).unlockWithBiometric(_texts);
      expect(r.outcome, UnlockOutcome.success);
      expect(server.refreshes.last, 'rt-1');
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect(vault.refresh['uA'], 'rt-2');
    });

    test('unlock with a rejected refresh → vault wiped, flag off, signed out', () async {
      await signedInWithBiometric();
      final c = await boot();
      server.reject = 'REFRESH_TOKEN_REUSED';
      final r = await c.read(authControllerProvider.notifier).unlockWithBiometric(_texts);
      expect(r.outcome, UnlockOutcome.expired);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      _expectWiped(vault);
      expect(await storage.readTokens(), isNull);
    });

    test('biometric no longer enrolled → still locked (OTP fallback), flag kept', () async {
      await signedInWithBiometric();
      cap.current = const BiometricStatus(BiometricAvailability.notEnrolled);
      final c = await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.locked);
      expect((await c.read(authControllerProvider.notifier).unlockWithBiometric(_texts)).outcome, UnlockOutcome.unavailable);
      expect(await vault.isEnabled('uA'), isTrue);
    });

    test('logout and logout-all revoke as today + wipe the vault + disable', () async {
      var c = await signedInWithBiometric();
      await c.read(authControllerProvider.notifier).signOut();
      expect(adapter.to('POST', '/auth/logout'), hasLength(1));
      _expectWiped(vault);

      c = await signedInWithBiometric();
      await c.read(authControllerProvider.notifier).signOutEverywhere();
      expect(adapter.to('POST', '/auth/logout-all'), hasLength(1));
      _expectWiped(vault);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('account switch: flag is per user', () async {
      await signedInWithBiometric();
      final c = await boot(); // locked as A
      // "Dùng Email OTP" → signs in as B.
      await c.read(authControllerProvider.notifier).verifyOtp(const OtpChallenge(challengeId: 'c', masked: '', resendAfterS: 60, channel: 'email'), '123456');
      expect(c.read(authControllerProvider).user!.id, 'uB');
      expect((await storage.readTokens())!.refreshToken, 'b-rt'); // B never enabled it
      expect(await vault.isEnabled('uA'), isTrue);
      final c2 = await boot();
      expect(c2.read(authControllerProvider).status, AuthStatus.signedIn); // B is not locked
    });

    test('reinstall: stale flag wiped on first run → marker token cannot be used → signed out', () async {
      await signedInWithBiometric();
      final c = await boot(marker: MemoryInstallMarker(fresh: true));
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      expect(vault.flags, isEmpty);
    });

    test('disable puts the full token pair back into plain storage', () async {
      final c = await signedInWithBiometric();
      await c.read(authControllerProvider.notifier).disableBiometric();
      expect((await storage.readTokens())!.refreshToken, 'rt-1');
      _expectWiped(vault);
    });
  });

  group('lock screen', () {
    late MemoryTokenStorage storage;
    late MemoryBiometricVault vault;
    late FakeCapability cap;
    late _Server server;
    late ScriptedAdapter adapter;

    setUp(() async {
      storage = MemoryTokenStorage();
      vault = MemoryBiometricVault();
      cap = FakeCapability();
      server = _Server();
      adapter = ScriptedAdapter((o) => server.handle(o));
      await storage.save(const AuthTokens(accessToken: 'at-1', refreshToken: vaultedRefreshMarker), _u('uA'));
      await vault.setEnabled('uA', true);
      await vault.writeRefresh('uA', 'rt-1');
    });

    Future<void> pump(WidgetTester t) async {
      phone(t, height: 3000);
      await t.pumpWidget(host(const UnlockScreen(), _overrides(adapter, storage, vault, cap)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await fonts(t);
      await settle(t, 600);
    }

    testWidgets('auto-prompts once and enters the app on success', (t) async {
      await pump(t);
      expect(cap.prompts, 1);
      expect(server.refreshes, ['rt-1']);
      expect(find.text('ROUTE /home'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('cancel stays on the lock screen without an error; button prompts again', (t) async {
      cap.results.add(BiometricPromptResult.cancelled);
      await pump(t);
      expect(find.text('Mở khoá để tiếp tục'), findsOneWidget);
      expect(find.byKey(const Key('auth_error')), findsNothing);
      expect(find.text('Mở khoá bằng Face ID / khuôn mặt'), findsOneWidget);
      expect(find.text('Dùng Email OTP'), findsOneWidget);
      await t.tap(find.byKey(const Key('unlock_biometric')));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await settle(t, 600);
      expect(cap.prompts, 2);
      expect(find.text('ROUTE /home'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('lockout → message, biometric button hidden, Email OTP primary → /login', (t) async {
      cap.results.add(BiometricPromptResult.temporaryLockout);
      await pump(t);
      expect(find.textContaining('Thử sai quá nhiều lần'), findsOneWidget);
      expect(find.byKey(const Key('unlock_biometric')), findsNothing);
      expect(t.widget<RallyButton>(find.byKey(const Key('unlock_email_otp'))).variant, ButtonVariant.primary);
      await t.tap(find.byKey(const Key('unlock_email_otp')));
      await settle(t, 600);
      expect(find.text('ROUTE /login'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('Android-like weak-only sensor → no biometric button, no prompt', (t) async {
      cap.current = const BiometricStatus(BiometricAvailability.weakOnly);
      await pump(t);
      expect(cap.prompts, 0);
      expect(find.byKey(const Key('unlock_biometric')), findsNothing);
      expect(find.textContaining('Sinh trắc học hiện không dùng được'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('session rejected → "Phiên đã hết hạn, đăng nhập lại" → /login', (t) async {
      server.reject = 'SESSION_REVOKED';
      await pump(t);
      await settle(t, 300);
      expect(find.text('Phiên đã hết hạn, đăng nhập lại'), findsOneWidget);
      expect(find.text('ROUTE /login'), findsOneWidget);
      expect(vault.flags, isEmpty);
      await unmount(t);
    });
  });

  group('settings toggle', () {
    late MemoryTokenStorage storage;
    late MemoryBiometricVault vault;
    late FakeCapability cap;
    late ScriptedAdapter adapter;

    setUp(() async {
      storage = MemoryTokenStorage();
      vault = MemoryBiometricVault();
      cap = FakeCapability(_androidStrong);
      final server = _Server();
      adapter = ScriptedAdapter((o) => server.handle(o));
      await storage.save(const AuthTokens(accessToken: 'at-1', refreshToken: 'rt-1'), _u('uA'));
    });

    Future<void> pump(WidgetTester t) async {
      phone(t, height: 2000);
      await t.pumpWidget(host(const Scaffold(body: BiometricToggleRow()), _overrides(adapter, storage, vault, cap)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump();
      await fonts(t);
      await settle(t, 300);
    }

    testWidgets('unsupported → disabled with the reason', (t) async {
      cap.current = BiometricStatus.unsupported;
      await pump(t);
      expect(t.widget<RallyToggle>(find.byKey(const Key('biometric_toggle'))).onChanged, isNull);
      expect(find.text('Thiết bị này không hỗ trợ mở khoá bằng sinh trắc học.'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('not enrolled → hint to enroll; enrolled later (app resumed) → usable; enable → vault', (t) async {
      cap.current = const BiometricStatus(BiometricAvailability.notEnrolled);
      await pump(t);
      expect(find.textContaining('Vào Cài đặt của máy để thêm'), findsOneWidget);
      expect(t.widget<RallyToggle>(find.byKey(const Key('biometric_toggle'))).onChanged, isNull);

      cap.current = _androidStrong;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t, 300);
      expect(find.text('Mở khoá bằng sinh trắc học'), findsOneWidget);
      expect(t.widget<RallyToggle>(find.byKey(const Key('biometric_toggle'))).onChanged, isNotNull);

      await t.tap(find.byKey(const Key('biometric_toggle_row')));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t, 300);
      expect(cap.prompts, 1);
      expect(t.widget<RallyToggle>(find.byKey(const Key('biometric_toggle'))).value, isTrue);
      expect(find.text('Đã bật mở khoá bằng sinh trắc học'), findsOneWidget);
      expect(vault.refresh['uA'], 'rt-1');
      await unmount(t);
    });

    testWidgets('cancelling the enable prompt keeps it off without an error toast', (t) async {
      cap.results.add(BiometricPromptResult.cancelled);
      await pump(t);
      await t.tap(find.byKey(const Key('biometric_toggle_row')));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t, 300);
      expect(t.widget<RallyToggle>(find.byKey(const Key('biometric_toggle'))).value, isFalse);
      expect(find.text('Chưa bật được mở khoá nhanh. Thử lại sau.'), findsNothing);
      expect(vault.flags, isEmpty);
      await unmount(t);
    });
  });
}

/// Minimal request stand-in for calling [_Server.handle] without Dio.
class _Req {
  _Req(this.path, this.data);
  final String path;
  final Object? data;
}
