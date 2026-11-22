import 'dart:async';

import 'package:badminton_hub/core/network/dio_client.dart';
import 'package:badminton_hub/core/router/app_router.dart';
import 'package:badminton_hub/features/auth/data/auth_api.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/session_manager.dart';
import 'package:badminton_hub/features/auth/data/social_sign_in.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:badminton_hub/features/auth/presentation/email_login_screen.dart';
import 'package:badminton_hub/features/auth/presentation/register_screen.dart';
import 'package:badminton_hub/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

const _user = AuthUser(id: 'u1', email: 'a@b.co', emailVerified: false, fullName: 'A B', avatarUrl: null, providers: []);
Map<String, dynamic> _resp(String access, String refresh) => {
      'access_token': access,
      'refresh_token': refresh,
      'user': _user.toJson(),
      'is_new_user': false,
    };

/// Scripted Dio adapter: handler(options) -> (status, json).
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);
  final (int, Object) Function(RequestOptions) handler;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(_json(body), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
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

class _FakeSocial implements SocialSignIn {
  String? google = 'g-id-token';
  String? facebook = 'fb-access';
  @override
  Future<String?> googleIdToken() async => google;
  @override
  Future<String?> facebookAccessToken() async => facebook;
}

void main() {
  group('authRedirect', () {
    test('waits while session restore is in flight', () {
      expect(authRedirect(AuthStatus.unknown, '/home', requireAuth: true), isNull);
    });
    test('signed-in users skip login/register', () {
      for (final p in ['/login', '/login/email', '/register']) {
        expect(authRedirect(AuthStatus.signedIn, p, requireAuth: true), '/home');
      }
      expect(authRedirect(AuthStatus.signedIn, '/clubs', requireAuth: true), isNull);
    });
    test('signed-out is bounced only when REQUIRE_AUTH and route is private', () {
      expect(authRedirect(AuthStatus.signedOut, '/clubs', requireAuth: true), '/login');
      expect(authRedirect(AuthStatus.signedOut, '/login/email', requireAuth: true), isNull);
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

    test('does not loop on 401 from /auth/login', () async {
      final adapter = _Adapter((_) => (401, {'code': 'INVALID_CREDENTIALS', 'message': 'Sai'}));
      final dio = build(adapter);
      await expectLater(dio.post<dynamic>('/auth/login'), throwsA(isA<DioException>()));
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
        if (p == '/auth/login') {
          return (o.data['password'] == 'good-password') ? (200, _resp('a1', 'r1')) : (401, {'code': 'INVALID_CREDENTIALS', 'message': 'Email hoặc mật khẩu không đúng.'});
        }
        if (p == '/auth/register') return (201, {..._resp('a1', 'r1'), 'is_new_user': true});
        if (p == '/auth/social') return (200, _resp('s-${o.data['provider']}', 'sr'));
        if (p == '/auth/logout') return (204, {});
        if (p == '/auth/me') return (200, _user.toJson());
        return (404, {'code': 'NOT_FOUND', 'message': 'x'});
      });
      c = ProviderContainer(overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        socialSignInProvider.overrideWithValue(social),
        authApiProvider.overrideWith((ref) {
          final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
          final session = ref.watch(sessionManagerProvider);
          final api = AuthApi(bare: dio, authed: dio);
          session.refreshCall = api.refresh;
          return api;
        }),
      ]);
      addTearDown(c.dispose);
    });

    Future<AuthController> boot() async {
      final ctl = c.read(authControllerProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return ctl;
    }

    test('starts signed out with no stored session', () async {
      await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('restores a stored session and revalidates via /auth/me', () async {
      await storage.save(const AuthTokens(accessToken: 'a', refreshToken: 'r'), _user);
      await boot();
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect(adapter.calls.any((o) => o.path == '/auth/me'), isTrue);
    });

    test('login success stores tokens; failure throws ApiException with server message', () async {
      final ctl = await boot();
      await expectLater(ctl.login('a@b.co', 'bad-password'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('không đúng'))));
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      await ctl.login('a@b.co', 'good-password');
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect((await storage.readTokens())!.accessToken, 'a1');
    });

    test('register sends full_name and signs in', () async {
      final ctl = await boot();
      final r = await ctl.register('a@b.co', 'good-password', 'A B');
      expect(r.isNewUser, isTrue);
      final sent = adapter.calls.firstWhere((o) => o.path == '/auth/register').data as Map;
      expect(sent['full_name'], 'A B');
      expect(c.read(authControllerProvider).user!.email, 'a@b.co');
    });

    test('Google / Facebook send the provider token to /auth/social; cancel is a no-op', () async {
      final ctl = await boot();
      await ctl.signInWithGoogle();
      var sent = adapter.calls.lastWhere((o) => o.path == '/auth/social').data as Map;
      expect(sent, {'provider': 'google', 'token': 'g-id-token'});
      await ctl.signOut();
      await ctl.signInWithFacebook();
      sent = adapter.calls.lastWhere((o) => o.path == '/auth/social').data as Map;
      expect(sent, {'provider': 'facebook', 'token': 'fb-access'});
      await ctl.signOut();
      social.google = null;
      expect(await ctl.signInWithGoogle(), isNull);
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('signOut calls /auth/logout and wipes storage', () async {
      final ctl = await boot();
      await ctl.login('a@b.co', 'good-password');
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
      await expectLater(real.facebookAccessToken(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'PROVIDER_NOT_CONFIGURED')));
      expect(ctl, isNotNull);
    });
  });

  group('screens', () {
    setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

    Widget host(Widget screen, _Adapter adapter, MemoryTokenStorage storage) {
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => screen),
        GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('HOME'))),
        GoRoute(path: '/onboarding/profile', builder: (_, _) => const Scaffold(body: Text('ONBOARDING'))),
        GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('LOGIN'))),
      ]);
      return ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiProvider.overrideWith((ref) {
            final dio = Dio(BaseOptions(baseUrl: 'http://t'))..httpClientAdapter = adapter;
            final api = AuthApi(bare: dio, authed: dio);
            ref.watch(sessionManagerProvider).refreshCall = api.refresh;
            return api;
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        ),
      );
    }

    testWidgets('email login: client validation, server error banner, then success -> /home', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.reset);
      final storage = MemoryTokenStorage();
      final adapter = _Adapter((o) => o.data['password'] == 'good-password' ? (200, _resp('a1', 'r1')) : (401, {'code': 'INVALID_CREDENTIALS', 'message': 'Email hoặc mật khẩu không đúng.'}));
      await tester.pumpWidget(host(const EmailLoginScreen(), adapter, storage));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Đăng nhập').last);
      await tester.pump();
      expect(find.text('Email không hợp lệ'), findsOneWidget);
      expect(adapter.calls, isEmpty);

      await tester.enterText(find.byKey(const Key('login_email')), 'a@b.co');
      await tester.enterText(find.byKey(const Key('login_password')), 'bad-password');
      await tester.tap(find.text('Đăng nhập').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('auth_error')), findsOneWidget);
      expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('login_password')), 'good-password');
      await tester.tap(find.text('Đăng nhập').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
      expect((await storage.readTokens())!.refreshToken, 'r1');
    });

    testWidgets('register: validation then success -> onboarding', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.reset);
      final storage = MemoryTokenStorage();
      final adapter = _Adapter((o) => (201, {..._resp('a1', 'r1'), 'is_new_user': true}));
      await tester.pumpWidget(host(const RegisterScreen(), adapter, storage));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(find.byKey(const Key('register_name')), 'A B');
      await tester.enterText(find.byKey(const Key('register_email')), 'a@b.co');
      await tester.enterText(find.byKey(const Key('register_password')), 'short');
      await tester.tap(find.text('Đăng ký').last);
      await tester.pump();
      expect(find.text('Mật khẩu tối thiểu 8 ký tự'), findsOneWidget);
      expect(adapter.calls, isEmpty);

      await tester.enterText(find.byKey(const Key('register_password')), 'long-enough-pw');
      await tester.tap(find.text('Đăng ký').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('ONBOARDING'), findsOneWidget);
      expect(adapter.calls.single.path, '/auth/register');
      // Fonts used by the onboarding stub may still be loading -> flush the system-fonts relayout before teardown.
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
