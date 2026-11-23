import 'dart:async';

import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/core/network/dio_client.dart';
import 'package:badminton_hub/core/router/app_router.dart';
import 'package:badminton_hub/features/auth/data/auth_api.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/phone.dart';
import 'package:badminton_hub/features/auth/data/session_manager.dart';
import 'package:badminton_hub/features/auth/data/social_sign_in.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:badminton_hub/features/auth/presentation/otp_screen.dart';
import 'package:badminton_hub/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

const _user = AuthUser(id: 'u1', email: 'a@b.co', emailVerified: false, fullName: 'A B', avatarUrl: null, providers: []);
Map<String, dynamic> _resp(String access, String refresh) => {'access_token': access, 'refresh_token': refresh, 'user': _user.toJson(), 'is_new_user': false};

/// Scripted Dio adapter: handler(options) -> (status, json).
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);
  final (int, Object) Function(RequestOptions) handler;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      _json(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

String _json(Object o) => JsonCodecHelper.encode(o);

class JsonCodecHelper {
  static String encode(Object o) => const JsonEncoderShim().convert(o);
}

class JsonEncoderShim {
  const JsonEncoderShim();
  String convert(Object o) => _enc(o);
  String _enc(Object? o) {
    if (o == null) return 'null';
    if (o is String) return '"${o.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';
    if (o is num || o is bool) return '$o';
    if (o is List) return '[${o.map(_enc).join(',')}]';
    if (o is Map) return '{${o.entries.map((e) => '${_enc(e.key.toString())}:${_enc(e.value)}').join(',')}}';
    return _enc(o.toString());
  }
}

Future<DeviceIdentity> _device() async => DeviceIdentity(installationId: 'inst-1', platform: 'android');

class _FakeSocial implements SocialSignIn {
  String? google = 'g-id-token';
  SocialCredential? fb = const SocialCredential(token: 'fb-access');
  @override
  Future<String?> googleIdToken() async => google;
  @override
  Future<SocialCredential?> facebook() async => fb;
}

/// Records what the Facebook SDK was asked for and returns a scripted result.
class _FbSdk {
  _FbSdk(this.result);
  final LoginResult result;
  LoginTracking? tracking;
  String? nonce;
  List<String>? permissions;

  Future<LoginResult> call({required List<String> permissions, required LoginTracking loginTracking, String? nonce}) async {
    this.permissions = permissions;
    tracking = loginTracking;
    this.nonce = nonce;
    return result;
  }
}

LoginResult _limited(String jwt) => LoginResult(
  status: LoginStatus.success,
  accessToken: LimitedToken(userId: 'fb1', userName: 'A', userEmail: null, nonce: 'n', tokenString: jwt),
);

LoginResult _classic(String token) => LoginResult(
  status: LoginStatus.success,
  accessToken: ClassicToken(
    declinedPermissions: const [],
    grantedPermissions: const ['email'],
    userId: 'fb1',
    expires: DateTime(2030),
    tokenString: token,
    applicationId: '123',
  ),
);

void main() {
  group('authRedirect', () {
    test('waits while session restore is in flight', () {
      expect(authRedirect(AuthStatus.unknown, '/home', requireAuth: true), isNull);
    });
    test('signed-in users skip login', () {
      for (final p in ['/login', '/login/', '/register', '/forgot-password']) {
        expect(authRedirect(AuthStatus.signedIn, p, requireAuth: true), '/home');
      }
      expect(authRedirect(AuthStatus.signedIn, '/clubs', requireAuth: true), isNull);
    });
    test('signed-out is bounced only when REQUIRE_AUTH and route is private', () {
      expect(authRedirect(AuthStatus.signedOut, '/clubs', requireAuth: true), '/login');
      expect(authRedirect(AuthStatus.signedOut, '/login/otp', requireAuth: true), isNull);
      expect(authRedirect(AuthStatus.signedOut, '/register', requireAuth: true), isNull); // sign-up screen is public
      expect(authRedirect(AuthStatus.signedOut, '/c/ABC', requireAuth: true), isNull);
      expect(authRedirect(AuthStatus.signedOut, '/clubs', requireAuth: false), isNull);
    });
  });

  group('SessionManager + AuthInterceptor', () {
    late MemoryTokenStorage storage;
    late SessionManager session;
    var refreshCalls = 0;

    setUp(() async {
      storage = MemoryTokenStorage();
      session = SessionManager(storage);
      refreshCalls = 0;
      await session.set(const AuthTokens(accessToken: 'old', refreshToken: 'r1'), _user);
    });

    Dio build(_Adapter a) {
      final dio = Dio(BaseOptions(baseUrl: 'http://t/api/v1'))..httpClientAdapter = a;
      dio.interceptors.add(AuthInterceptor(dio: dio, session: session));
      return dio;
    }

    test('401 -> single refresh -> retry with new token; parallel calls share one refresh', () async {
      session.refreshCall = (rt) async {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(rt, 'r1');
        return AuthResult.fromJson(_resp('new', 'r2'));
      };
      final adapter = _Adapter((o) => o.headers['Authorization'] == 'Bearer new' ? (200, {'ok': true}) : (401, {'code': 'TOKEN_EXPIRED', 'message': 'x'}));
      final dio = build(adapter);
      final rs = await Future.wait([dio.get<dynamic>('/things'), dio.get<dynamic>('/other')]);
      expect(rs.map((r) => r.statusCode), [200, 200]);
      expect(refreshCalls, 1);
      expect(session.refreshToken, 'r2');
      expect((await storage.readTokens())!.refreshToken, 'r2'); // rotated token persisted
    });

    test('refresh rejected -> request fails, session cleared, onSessionExpired fires', () async {
      session.refreshCall = (_) async => throw const ApiException('TOKEN_REUSED', 'x', status: 401);
      final expired = expectLater(session.onSessionExpired, emits(anything));
      final dio = build(_Adapter((_) => (401, {'code': 'TOKEN_EXPIRED', 'message': 'x'})));
      await expectLater(dio.get<dynamic>('/things'), throwsA(isA<DioException>()));
      await expired;
      expect(session.accessToken, isNull);
      expect(await storage.readTokens(), isNull);
    });

    test('network failure during refresh keeps the session', () async {
      session.refreshCall = (_) async => throw const ApiException('NETWORK', 'x');
      final dio = build(_Adapter((_) => (401, {'code': 'TOKEN_EXPIRED', 'message': 'x'})));
      await expectLater(dio.get<dynamic>('/things'), throwsA(isA<DioException>()));
      expect(session.refreshToken, 'r1');
    });

    test('does not loop on 401 from /auth/otp/verify', () async {
      final adapter = _Adapter((_) => (401, {'code': 'OTP_INVALID', 'message': 'Sai'}));
      final dio = build(adapter);
      await expectLater(dio.post<dynamic>('/auth/otp/verify'), throwsA(isA<DioException>()));
      expect(adapter.calls.length, 1);
    });
  });

  group('AuthController', () {
    late MemoryTokenStorage storage;
    late _Adapter adapter;
    late _FakeSocial social;
    late ProviderContainer c;

    setUp(() {
      storage = MemoryTokenStorage();
      social = _FakeSocial();
      adapter = _Adapter((o) {
        final p = o.path;
        if (p == '/auth/otp/verify') {
          return (o.data['code'] == '123456') ? (200, _resp('a1', 'r1')) : (400, {'code': 'OTP_INVALID', 'message': 'Mã không đúng, vui lòng thử lại.'});
        }
        if (p == '/me/identities') {
          return (
            201,
            [
              {'id': 'i1', 'provider': 'phone', 'display': '+84 901 ••• 567', 'linked_at': '2026-11-01T00:00:00Z'},
              {'id': 'i2', 'provider': o.data['provider'], 'display': 'a@b.co', 'linked_at': '2026-11-23T00:00:00Z'},
            ],
          );
        }
        if (p == '/auth/social') return (200, _resp('s-${o.data['provider']}', 'sr'));
        if (p == '/auth/logout') return (204, {});
        if (p == '/auth/me') return (200, _user.toJson());
        if (p == '/me') return (200, {'user': _user.toJson(), 'onboarding_step': 'done'});
        return (404, {'code': 'NOT_FOUND', 'message': 'x'});
      });
      c = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          socialSignInProvider.overrideWithValue(social),
          authApiProvider.overrideWith((ref) {
            final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
            final session = ref.watch(sessionManagerProvider);
            final api = AuthApi(bare: dio, authed: dio, device: _device);
            session.refreshCall = api.refresh;
            return api;
          }),
        ],
      );
      addTearDown(c.dispose);
    });

    Future<AuthController> boot() async {
      final ctl = c.read(authControllerProvider.notifier);
      // Session restore is async (secure storage + /me): wait for it instead of a fixed delay.
      for (var i = 0; i < 200 && c.read(authControllerProvider).status == AuthStatus.unknown; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return ctl;
    }

    test('starts signed out with no stored session', () async {
      await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('restores a stored session and revalidates via /me', () async {
      await storage.save(const AuthTokens(accessToken: 'a', refreshToken: 'r'), _user);
      await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect(adapter.calls.any((o) => o.path == '/me'), isTrue);
    });

    test('OTP verify success stores tokens; failure throws ApiException with server message', () async {
      final ctl = await boot();
      const ch = OtpChallenge(challengeId: 'c1', masked: 'x', resendAfterS: 60, channel: 'sms');
      await expectLater(ctl.verifyOtp(ch, '000000'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('không đúng'))));
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      await ctl.verifyOtp(ch, '123456');
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect((await storage.readTokens())!.accessToken, 'a1');
    });

    test('Google / Facebook send the provider token to /auth/social; cancel is a no-op', () async {
      final ctl = await boot();
      await ctl.signInWithGoogle();
      var sent = adapter.calls.lastWhere((o) => o.path == '/auth/social').data as Map;
      expect(sent, {
        'provider': 'google',
        'token': 'g-id-token',
        'device': {'installation_id': 'inst-1', 'platform': 'android', 'app_version': '1.0.0', 'timezone': 'Asia/Ho_Chi_Minh', 'locale': 'vi'},
      });
      await ctl.signOut();
      await ctl.signInWithFacebook();
      sent = adapter.calls.lastWhere((o) => o.path == '/auth/social').data as Map;
      expect(sent, {
        'provider': 'facebook',
        'token': 'fb-access',
        'device': {'installation_id': 'inst-1', 'platform': 'android', 'app_version': '1.0.0', 'timezone': 'Asia/Ho_Chi_Minh', 'locale': 'vi'},
      });
      await ctl.signOut();
      social.fb = const SocialCredential(token: 'fb.limited.jwt', nonce: 'raw-nonce');
      await ctl.signInWithFacebook();
      sent = adapter.calls.lastWhere((o) => o.path == '/auth/social').data as Map;
      expect((sent['provider'], sent['token'], sent['nonce']), ('facebook', 'fb.limited.jwt', 'raw-nonce'));
      expect(sent.containsKey('authorization_code'), isFalse);
      await ctl.signOut();
      social.google = null;
      expect(await ctl.signInWithGoogle(), isNull);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('signOut calls /auth/logout and wipes storage', () async {
      final ctl = await boot();
      await ctl.signInWithGoogle();
      await ctl.signOut();
      expect(adapter.calls.any((o) => o.path == '/auth/logout'), isTrue);
      expect(await storage.readTokens(), isNull);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('unconfigured provider surfaces a clear message', () async {
      final ctl = await boot();
      // SdkSocialSignIn is used for real here (no dart-define set in tests).
      final real = SdkSocialSignIn();
      await expectLater(real.googleIdToken(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'PROVIDER_NOT_CONFIGURED')));
      await expectLater(real.facebook(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'PROVIDER_NOT_CONFIGURED')));
      expect(ctl, isNotNull);
    });

    test('linking Google / Facebook from settings posts to /me/identities with the same token rule', () async {
      final ctl = await boot();
      await ctl.signInWithGoogle();
      social.fb = const SocialCredential(token: 'fb.limited.jwt', nonce: 'raw-nonce');
      final ids = await ctl.linkFacebook();
      expect(ids!.map((i) => i.provider), ['phone', 'facebook']);
      var sent = adapter.calls.lastWhere((o) => o.path == '/me/identities');
      expect(sent.method, 'POST');
      expect(sent.data, {'provider': 'facebook', 'token': 'fb.limited.jwt', 'nonce': 'raw-nonce'});
      await ctl.linkGoogle();
      sent = adapter.calls.lastWhere((o) => o.path == '/me/identities');
      expect(sent.data, {'provider': 'google', 'token': 'g-id-token'});
      social.fb = null;
      final callsBefore = adapter.calls.length;
      expect(await ctl.linkFacebook(), isNull); // cancelled: nothing sent
      expect(adapter.calls.length, callsBefore);
    });
  });

  group('Facebook SDK platform rule', () {
    test('iOS: Limited Login with sha256(raw nonce); JWT + raw nonce go to the server', () async {
      final sdk = _FbSdk(_limited('header.payload.sig'));
      final s = SdkSocialSignIn(facebookLogin: sdk.call, isIOS: () => true, fbAppId: '123');
      final cred = await s.facebook();
      expect(sdk.tracking, LoginTracking.limited);
      expect(sdk.permissions, ['public_profile', 'email']);
      expect(cred!.token, 'header.payload.sig');
      expect(cred.nonce, hasLength(32));
      expect(sdk.nonce, sha256Hex(cred.nonce!)); // SDK got the hash, server gets the raw value
      expect(sdk.nonce, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('iOS: a fresh nonce per login', () async {
      final sdk = _FbSdk(_limited('header.payload.sig'));
      final s = SdkSocialSignIn(facebookLogin: sdk.call, isIOS: () => true, fbAppId: '123');
      final a = (await s.facebook())!.nonce;
      final b = (await s.facebook())!.nonce;
      expect(a, isNot(b));
    });

    test('iOS returning a classic token (tracking allowed) sends no nonce', () async {
      final sdk = _FbSdk(_classic('EAAB-classic'));
      final cred = await SdkSocialSignIn(facebookLogin: sdk.call, isIOS: () => true, fbAppId: '123').facebook();
      expect((cred!.token, cred.nonce), ('EAAB-classic', null));
    });

    test('Android: classic access token, no nonce asked or sent', () async {
      final sdk = _FbSdk(_classic('EAAB-classic'));
      final cred = await SdkSocialSignIn(facebookLogin: sdk.call, isIOS: () => false, fbAppId: '123').facebook();
      expect(sdk.tracking, LoginTracking.enabled);
      expect(sdk.nonce, isNull);
      expect((cred!.token, cred.nonce), ('EAAB-classic', null));
    });

    test('cancel -> null; failure -> SOCIAL_SDK_ERROR', () async {
      final cancel = _FbSdk(LoginResult(status: LoginStatus.cancelled));
      expect(await SdkSocialSignIn(facebookLogin: cancel.call, isIOS: () => false, fbAppId: '123').facebook(), isNull);
      final fail = _FbSdk(LoginResult(status: LoginStatus.failed, message: 'boom'));
      await expectLater(
        SdkSocialSignIn(facebookLogin: fail.call, isIOS: () => true, fbAppId: '123').facebook(),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'SOCIAL_SDK_ERROR')),
      );
    });

    test('randomNonce uses the URL-safe alphabet', () {
      expect(randomNonce(), matches(RegExp(r'^[0-9A-Za-z\-._]{32}$')));
    });
  });

  group('screens', () {
    setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

    Widget host(Widget screen, _Adapter adapter, MemoryTokenStorage storage) {
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => screen),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('HOME')),
          ),
          GoRoute(
            path: '/onboarding/profile',
            builder: (_, _) => const Scaffold(body: Text('ONBOARDING')),
          ),
          GoRoute(
            path: '/login',
            builder: (_, _) => const Scaffold(body: Text('LOGIN')),
          ),
        ],
      );
      return ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiProvider.overrideWith((ref) {
            final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
            final api = AuthApi(bare: dio, authed: dio, device: _device);
            ref.watch(sessionManagerProvider).refreshCall = api.refresh;
            return api;
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      );
    }

    Future<void> settleFonts(WidgetTester tester) async {
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump(const Duration(milliseconds: 100));
    }

    const challenge = OtpChallenge(challengeId: 'c1', masked: '+84 901 ••• 567', resendAfterS: 30, channel: 'sms', debugCode: '123456');

    testWidgets('otp: wrong code shows server error (Vietnamese) + attempts left, correct code -> onboarding', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      addTearDown(tester.view.reset);
      final storage = MemoryTokenStorage();
      final adapter = _Adapter(
        (o) => o.data['code'] == '123456'
            ? (200, {..._resp('a1', 'r1'), 'is_new_user': true, 'onboarding_step': 'profile'})
            : (
                400,
                {
                  'code': 'OTP_INVALID',
                  'message': 'Mã không đúng, vui lòng thử lại.',
                  'details': {'attempts_left': 4},
                },
              ),
      );
      await tester.pumpWidget(
        host(
          const OtpScreen(
            challenge: OtpChallenge(challengeId: 'c1', masked: '+84 901 ••• 567', resendAfterS: 30, channel: 'sms', debugCode: '000000'),
          ),
          adapter,
          storage,
        ),
      );
      await settleFonts(tester);
      await tester.pump(const Duration(seconds: 3)); // entrance animations; OtpBoxes caret repeats forever: never pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('+84 901 ••• 567'), findsOneWidget);
      await tester.tap(find.byKey(const Key('otp_demo_chip'))); // fills 000000 (wrong)
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Mã không đúng, vui lòng thử lại. (còn 4 lần)'), findsOneWidget);
      expect(adapter.calls.single.path, '/auth/otp/verify');
      expect(adapter.calls.single.data, {
        'challenge_id': 'c1',
        'code': '000000',
        'device': {'installation_id': 'inst-1', 'platform': 'android', 'app_version': '1.0.0', 'timezone': 'Asia/Ho_Chi_Minh', 'locale': 'vi'},
      });
      expect(await storage.readTokens(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('otp: correct code saves tokens and goes to onboarding for a new user; no demo chip without debug_code', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      addTearDown(tester.view.reset);
      final storage = MemoryTokenStorage();
      final adapter = _Adapter((o) => (200, {..._resp('a1', 'r1'), 'is_new_user': true, 'onboarding_step': 'profile'}));
      await tester.pumpWidget(host(const OtpScreen(challenge: challenge), adapter, storage));
      await settleFonts(tester);
      await tester.pump(const Duration(seconds: 3)); // entrance animations; OtpBoxes caret repeats forever: never pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('otp_demo_chip')));
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100))); // let the fake HTTP response land
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('ONBOARDING'), findsOneWidget);
      expect((await storage.readTokens())!.refreshToken, 'r1');
      await settleFonts(tester);
      await tester.pump(const Duration(seconds: 3)); // entrance animations; OtpBoxes caret repeats forever: never pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));

      final noDebug = OtpChallenge.fromJson({'challenge_id': 'c2', 'masked': 'x', 'resend_after_s': 60, 'channel': 'sms'});
      await tester.pumpWidget(host(OtpScreen(challenge: noDebug), adapter, MemoryTokenStorage()));
      await settleFonts(tester);
      await tester.pump(const Duration(seconds: 3)); // entrance animations; OtpBoxes caret repeats forever: never pumpAndSettle
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('otp_demo_chip')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('otp api', () {
    test('normalizeVnPhone', () {
      for (final raw in ['0901234567', '901 234 567', '84901234567', '+84 901-234-567', '+840901234567']) {
        expect(normalizeVnPhone(raw), '+84901234567', reason: raw);
      }
      for (final raw in ['', '12345', '+15551234567', '0201234567', '090123456', '09012345678']) {
        expect(normalizeVnPhone(raw), isNull, reason: raw);
      }
    });

    Future<(ProviderContainer, _Adapter, MemoryTokenStorage)> boot((int, Object) Function(RequestOptions) h) async {
      final storage = MemoryTokenStorage();
      final adapter = _Adapter(h);
      final c = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiProvider.overrideWith((ref) {
            final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
            final api = AuthApi(bare: dio, authed: dio, device: _device);
            ref.watch(sessionManagerProvider).refreshCall = api.refresh;
            return api;
          }),
        ],
      );
      addTearDown(c.dispose);
      c.read(authControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return (c, adapter, storage);
    }

    test('request -> resend -> verify stores session; errors expose code, message and retry_after_s', () async {
      var step = 0;
      final (c, adapter, storage) = await boot((o) {
        step++;
        switch (o.path) {
          case '/auth/otp/request':
            return (
              200,
              {
                'challenge_id': 'c1',
                'expires_at': '2030-01-01T00:00:00Z',
                'resend_after_s': 45,
                'masked': '+84 901 ••• 567',
                'channel': 'sms',
                'debug_code': '123456',
              },
            );
          case '/auth/otp/resend':
            return (
              429,
              {
                'code': 'OTP_RESEND_TOO_SOON',
                'message': 'Vui lòng đợi 12 giây trước khi gửi lại mã.',
                'details': {'retry_after_s': 12},
              },
            );
          case '/auth/otp/verify':
            return (200, {..._resp('acc', 'ref'), 'is_new_user': true});
          default:
            return (401, {'code': 'X', 'message': 'x'}); // /auth/me during restore
        }
      });
      final ctl = c.read(authControllerProvider.notifier);
      final ch = await ctl.requestOtp('+84901234567');
      expect((ch.challengeId, ch.resendAfterS, ch.debugCode), ('c1', 45, '123456'));
      final req = adapter.calls.firstWhere((o) => o.path == '/auth/otp/request');
      expect(req.data, {'phone_e164': '+84901234567', 'channel': 'sms'});
      await expectLater(
        ctl.resendOtp(ch),
        throwsA(isA<ApiException>().having((e) => e.retryAfterS, 'retryAfterS', 12).having((e) => e.code, 'code', 'OTP_RESEND_TOO_SOON')),
      );
      final r = await ctl.verifyOtp(ch, '123456');
      expect(r.isNewUser, isTrue);
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect((await storage.readTokens())!.accessToken, 'acc');
      expect(step, greaterThan(2));
    });
  });

  group('auth flows (onboarding, link, delete)', () {
    Future<(ProviderContainer, _Adapter, MemoryTokenStorage)> boot((int, Object) Function(RequestOptions) h, {_FakeSocial? social}) async {
      final storage = MemoryTokenStorage();
      final adapter = _Adapter(h);
      final c = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          socialSignInProvider.overrideWithValue(social ?? _FakeSocial()),
          authApiProvider.overrideWith((ref) {
            final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
            final api = AuthApi(bare: dio, authed: dio, device: _device);
            ref.watch(sessionManagerProvider).refreshCall = api.refresh;
            return api;
          }),
        ],
      );
      addTearDown(c.dispose);
      c.read(authControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return (c, adapter, storage);
    }

    test('onboarding_step=profile keeps the user in onboarding until markOnboarded', () async {
      final (c, _, storage) = await boot(
        (o) => switch (o.path) {
          '/auth/otp/verify' => (200, {..._resp('acc', 'ref'), 'is_new_user': true, 'onboarding_step': 'profile'}),
          _ => (401, {'code': 'X', 'message': 'x'}),
        },
      );
      final ctl = c.read(authControllerProvider.notifier);
      const ch = OtpChallenge(challengeId: 'c1', masked: 'x', resendAfterS: 60, channel: 'sms');
      final r = await ctl.verifyOtp(ch, '123456');
      expect(AuthController.landingFor(r), '/onboarding/profile');
      expect(c.read(authControllerProvider).needsOnboarding, isTrue);
      final st = c.read(authControllerProvider);
      expect(authRedirect(st.status, '/home', needsOnboarding: st.needsOnboarding), '/onboarding/profile');
      expect(authRedirect(st.status, '/c/Q7SMSH', needsOnboarding: true), isNull); // BR-01-21
      await ctl.markOnboarded(fullName: 'Tuấn Kiệt');
      expect(c.read(authControllerProvider).needsOnboarding, isFalse);
      expect((await storage.readUser())!.onboardingStep, 'done'); // survives a cold start
    });

    test('ACCOUNT_LINK_REQUIRED -> OTP to the account phone -> /auth/link/confirm', () async {
      final (c, adapter, _) = await boot(
        (o) => switch (o.path) {
          '/auth/social' => (
            409,
            {
              'code': 'ACCOUNT_LINK_REQUIRED',
              'message': 'Email này đã thuộc một tài khoản dùng số điện thoại.',
              'details': {'link_token': 'lt-123456789', 'masked_phone': '+84 912 ••• 386'},
            },
          ),
          '/auth/otp/request' => (200, {'challenge_id': 'c9', 'resend_after_s': 60, 'masked': '+84 912 ••• 386', 'channel': 'sms'}),
          '/auth/link/confirm' => (200, _resp('acc', 'ref')),
          _ => (401, {'code': 'X', 'message': 'x'}),
        },
      );
      final ctl = c.read(authControllerProvider.notifier);
      AccountLinkRequired? link;
      try {
        await ctl.signInWithGoogle();
      } on AccountLinkRequired catch (e) {
        link = e;
      }
      expect(link!.maskedPhone, '+84 912 ••• 386');
      final ch = await ctl.requestLinkOtp(link.linkToken);
      expect(ch.isLink, isTrue);
      expect(adapter.calls.lastWhere((o) => o.path == '/auth/otp/request').data, {'link_token': 'lt-123456789', 'channel': 'sms'});
      await ctl.verifyOtp(ch, '654321');
      final sent = adapter.calls.lastWhere((o) => o.path == '/auth/link/confirm').data as Map;
      expect((sent['link_token'], sent['challenge_id'], sent['code']), ('lt-123456789', 'c9', '654321'));
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
    });

    test('delete account: step-up OTP then DELETE /me with the token; signs out', () async {
      final (c, adapter, storage) = await boot(
        (o) => switch (o.path) {
          '/auth/otp/verify' => (200, _resp('acc', 'ref')),
          '/me/step-up' => (
            201,
            {
              'challenge_id': 's1',
              'masked_phone': '+84 901 ••• 567',
              'methods': ['otp'],
              'resend_after_s': 60,
            },
          ),
          '/me/step-up/s1:complete' => (200, {'step_up_token': 'sut-1', 'expires_in': 300}),
          '/me' => (202, {}),
          '/auth/logout-all' => (204, {}),
          _ => (401, {'code': 'X', 'message': 'x'}),
        },
      );
      final ctl = c.read(authControllerProvider.notifier);
      await ctl.verifyOtp(const OtpChallenge(challengeId: 'c1', masked: 'x', resendAfterS: 60, channel: 'sms'), '123456');
      final su = await ctl.startDeletionStepUp();
      await ctl.deleteAccount(confirm: 'XOÁ', stepUp: su, otp: '111222');
      final del = adapter.calls.lastWhere((o) => o.path == '/me' && o.method == 'DELETE');
      expect(del.headers['X-Step-Up-Token'], 'sut-1');
      expect(del.data, {'confirm': 'XOÁ'});
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      expect(await storage.readTokens(), isNull);
    });

    test('logout-all signs out locally', () async {
      final (c, adapter, _) = await boot(
        (o) => switch (o.path) {
          '/auth/otp/verify' => (200, _resp('acc', 'ref')),
          '/auth/logout-all' => (204, {}),
          _ => (401, {'code': 'X', 'message': 'x'}),
        },
      );
      final ctl = c.read(authControllerProvider.notifier);
      await ctl.verifyOtp(const OtpChallenge(challengeId: 'c1', masked: 'x', resendAfterS: 60, channel: 'sms'), '123456');
      await ctl.signOutEverywhere();
      expect(adapter.calls.any((o) => o.path == '/auth/logout-all'), isTrue);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });
  });
}
