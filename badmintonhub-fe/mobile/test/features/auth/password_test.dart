// Email + password sign-in: login form, sign-up → set password, forgot / reset, settings set / change
// (incl. step-up), redirects for the new routes, WEAK_PASSWORD reasons, layout at 360–430 px.
import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/core/router/app_router.dart';
import 'package:badminton_hub/core/ui/ui.dart';
import 'package:badminton_hub/features/auth/data/auth_api.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/login_methods.dart';
import 'package:badminton_hub/features/auth/data/password_policy.dart';
import 'package:badminton_hub/features/auth/data/social_sign_in.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:badminton_hub/features/auth/presentation/forgot_password_screen.dart';
import 'package:badminton_hub/features/auth/presentation/login_screen.dart';
import 'package:badminton_hub/features/auth/presentation/otp_screen.dart';
import 'package:badminton_hub/features/auth/presentation/set_password_screen.dart';
import 'package:badminton_hub/features/auth/presentation/sign_in_methods_screen.dart';
import 'package:badminton_hub/features/auth/presentation/widgets/mail_app_launcher.dart';
import 'package:badminton_hub/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../club/club_test_utils.dart';

const _dev = {'installation_id': 'inst-1', 'platform': 'android', 'app_version': '1.0.0', 'timezone': 'Asia/Ho_Chi_Minh', 'locale': 'vi'};
Future<DeviceIdentity> _device() async => DeviceIdentity(installationId: 'inst-1', platform: 'android');
const _methods = 'email,password,google,facebook';
const _pw = 'CauLong-2026!';

Map<String, dynamic> _userJson({bool hasPassword = false, List<String> providers = const ['email']}) => {
  'id': 'u1',
  'email': 'kiet@gmail.com',
  'email_verified': true,
  'full_name': null,
  'avatar_url': null,
  'providers': providers,
  'has_password': hasPassword,
};

Map<String, dynamic> _auth({bool isNew = false, bool hasPassword = true}) => {
  'access_token': 'a1',
  'refresh_token': 'r1',
  'expires_in': 900,
  'user': _userJson(hasPassword: hasPassword),
  'is_new_user': isNew,
  'onboarding_step': isNew ? 'profile' : 'done',
};

Map<String, dynamic> _challenge({String id = 'rc1', int resendAfter = 60, String? debug}) => {
  'challenge_id': id,
  'masked_email': 'ki•••@gmail.com',
  'expires_at': DateTime.now().add(const Duration(minutes: 5)).toUtc().toIso8601String(),
  'resend_after_s': resendAfter,
  'debug_code': ?debug,
};

class _FakeSocial implements SocialSignIn {
  @override
  Future<String?> googleIdToken() async => 'g-id';
  @override
  Future<SocialCredential?> facebook() async => const SocialCredential(token: 'fb');
}

class _FakeMail implements MailAppLauncher {
  @override
  Future<bool> open() async => true;
}

AuthApi _api(ScriptedAdapter a, Ref ref) {
  final dio = scriptedDio(a);
  final api = AuthApi(bare: dio, authed: dio, device: _device);
  ref.watch(sessionManagerProvider).refreshCall = api.refresh;
  return api;
}

/// Real AuthController, signed out, over scripted HTTP.
List<Object> _guest(ScriptedAdapter a, {String methods = _methods}) => [
  tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
  authApiProvider.overrideWith((ref) => _api(a, ref)),
  dioProvider.overrideWithValue(scriptedDio(a)),
  socialSignInProvider.overrideWithValue(_FakeSocial()),
  loginMethodsProvider.overrideWithValue(LoginMethods.parse(methods)),
  mailAppLauncherProvider.overrideWithValue(_FakeMail()),
];

/// Signed-in fake session ([user]); /me/password and step-up go to [a].
List<Object> _member(ScriptedAdapter a, {AuthUser user = testUser, String methods = _methods}) => [
  authControllerProvider.overrideWith(() => FakeAuth(AuthState(AuthStatus.signedIn, user))),
  dioProvider.overrideWithValue(scriptedDio(a)),
  tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
  authApiProvider.overrideWith((ref) => _api(a, ref)),
  socialSignInProvider.overrideWithValue(_FakeSocial()),
  loginMethodsProvider.overrideWithValue(LoginMethods.parse(methods)),
];

const _newUser = AuthUser(
  id: 'u1',
  email: 'kiet@gmail.com',
  emailVerified: true,
  fullName: null,
  avatarUrl: null,
  providers: ['email'],
  onboardingStep: 'profile',
);

/// Lets real async work (scripted HTTP, storage) finish; a few rounds for chained awaits.
Future<void> _land(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

/// Short version (< 1 s of fake time): for countdown assertions right after a call.
Future<void> _settleIo(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget app, {double height = 3600}) async {
  phone(t, height: height);
  await t.pumpWidget(app);
  await t.pump();
  await fonts(t);
  await settle(t, 1500);
}

Finder _inField(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(EditableText));

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('data', () {
    test('LOGIN_METHODS default has password; has_password defaults to false; policy counts code points', () {
      final d = LoginMethods.parse(loginMethodsDefine);
      expect((d.email, d.password, d.google, d.facebook, d.phone), (true, true, true, true, false));
      expect(LoginMethods.parse('email,google').password, isFalse);
      expect(AuthUser.fromJson({'id': 'x', 'providers': []}).hasPassword, isFalse);
      final u = AuthUser.fromJson(_userJson(hasPassword: true));
      expect(u.hasPassword, isTrue);
      expect(AuthUser.fromJson(u.toJson()).hasPassword, isTrue); // cached user keeps it
      expect(passwordLengthOk('1234567'), isFalse);
      expect(passwordLengthOk('12345678'), isTrue);
      expect(passwordLengthOk('😀' * 8), isTrue); // 16 UTF-16 units, 8 code points
      expect(passwordLengthOk('😀' * 129), isFalse);
      expect(passwordLengthOk('a' * 128), isTrue);
      expect(passwordStrength('abcdefgh'), PasswordStrength.weak);
      expect(passwordStrength('Abcdefgh12'), PasswordStrength.fair);
      expect(passwordStrength(_pw), PasswordStrength.strong);
    });

    test('needsPasswordSetup: email sign-ups without a password only', () {
      AuthResult r({bool isNew = true, bool has = false}) => AuthResult.fromJson(_auth(isNew: isNew, hasPassword: has));
      expect(AuthController.needsPasswordSetup(r(), register: true, passwordEnabled: true), isTrue);
      expect(AuthController.needsPasswordSetup(r(isNew: false), register: true, passwordEnabled: true), isTrue); // existed, never set one
      expect(AuthController.needsPasswordSetup(r(isNew: false, has: true), register: true, passwordEnabled: true), isFalse);
      expect(AuthController.needsPasswordSetup(r(), register: false, passwordEnabled: true), isTrue); // new account from the code login
      expect(AuthController.needsPasswordSetup(r(isNew: false), register: false, passwordEnabled: true), isFalse);
      expect(AuthController.needsPasswordSetup(r(), register: true, passwordEnabled: false), isFalse);
      expect(AuthController.needsPasswordSetup(r(), register: true, passwordEnabled: true, emailCode: false), isFalse);
    });

    test('AuthController: password login, reset (purpose reset_password), set password', () async {
      final a = ScriptedAdapter((o) {
        switch (o.path) {
          case '/auth/password/login':
            return (o.data as Map)['password'] == _pw ? (200, _auth()) : err(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu không đúng.');
          case '/auth/otp/request':
            return (200, _challenge());
          case '/auth/password/reset':
            return (200, _auth());
          case '/me/password':
            return (204, null);
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      final storage = MemoryTokenStorage();
      final c = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(storage), authApiProvider.overrideWith((ref) => _api(a, ref))]);
      addTearDown(c.dispose);
      final ctl = c.read(authControllerProvider.notifier);
      for (var i = 0; i < 200 && c.read(authControllerProvider).status == AuthStatus.unknown; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      await expectLater(ctl.signInWithPassword('kiet@gmail.com', 'nope'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_CREDENTIALS')));
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      final res = await ctl.signInWithPassword(' Kiet@Gmail.com ', _pw);
      expect(a.to('POST', '/auth/password/login').last.data, {'email': 'kiet@gmail.com', 'password': _pw, 'device': _dev});
      expect((AuthController.landingFor(res), c.read(authControllerProvider).status), ('/home', AuthStatus.signedIn));
      expect((await storage.readTokens())!.refreshToken, 'r1');

      final ch = await ctl.requestPasswordReset('Kiet@gmail.com');
      expect(a.to('POST', '/auth/otp/request').single.data, {'email': 'kiet@gmail.com', 'purpose': 'reset_password', 'device': _dev});
      expect(ch.purpose, 'reset_password');
      await ctl.resetPassword(ch, '135790', _pw);
      expect(a.to('POST', '/auth/password/reset').single.data, {'challenge_id': 'rc1', 'code': '135790', 'password': _pw, 'device': _dev});

      await ctl.setPassword('Moi-2026-mk', currentPassword: _pw);
      expect(a.to('POST', '/me/password').single.data, {'password': 'Moi-2026-mk', 'current_password': _pw});
      expect(c.read(authControllerProvider).user!.hasPassword, isTrue);
      expect((await storage.readUser())!.hasPassword, isTrue);
    });
  });

  group('authRedirect (password routes)', () {
    test('/register/password needs a session; /forgot-password is public', () {
      expect(authRedirect(AuthStatus.signedOut, '/register/password', requireAuth: false), '/register');
      expect(authRedirect(AuthStatus.signedOut, '/register/password', requireAuth: true), '/register');
      expect(authRedirect(AuthStatus.signedOut, '/forgot-password', requireAuth: true), isNull);
      expect(authRedirect(AuthStatus.signedIn, '/register/password', needsOnboarding: true), isNull);
      expect(authRedirect(AuthStatus.signedIn, '/register/password'), isNull);
      expect(authRedirect(AuthStatus.signedIn, '/forgot-password'), '/home');
      expect(authRedirect(AuthStatus.signedIn, '/forgot-password', needsOnboarding: true), '/onboarding/profile');
      expect(authRedirect(AuthStatus.locked, '/forgot-password'), isNull);
    });

    test('a fresh email sign-up without a password is held on /register/password', () {
      for (final p in ['/home', '/onboarding/profile', '/register', '/login']) {
        expect(authRedirect(AuthStatus.signedIn, p, needsOnboarding: true, needsPassword: true), '/register/password', reason: p);
      }
      expect(authRedirect(AuthStatus.signedIn, '/login/otp', needsOnboarding: true, needsPassword: true), isNull); // success overlay
      expect(authRedirect(AuthStatus.signedIn, '/register/password', needsOnboarding: true, needsPassword: true), isNull);
      expect(const AuthState(AuthStatus.signedIn, _newUser).needsPassword, isTrue);
      expect(AuthState(AuthStatus.signedIn, _newUser.copyWith(hasPassword: true)).needsPassword, isFalse);
      expect(AuthState(AuthStatus.signedIn, _newUser.copyWith(onboardingStep: 'done')).needsPassword, isFalse);
      const social = AuthUser(
        id: 'u',
        email: 'k@gmail.com',
        emailVerified: true,
        fullName: null,
        avatarUrl: null,
        providers: ['email', 'google'],
        onboardingStep: 'profile',
      );
      expect(const AuthState(AuthStatus.signedIn, social).needsPassword, isFalse);
    });
  });

  group('login screen (password)', () {
    Future<void> pumpLogin(WidgetTester t, ScriptedAdapter a, {String methods = _methods}) =>
        _pump(t, host(const LoginScreen(), _guest(a, methods: methods)), height: 3200);

    Future<void> fill(WidgetTester t, {String email = 'Kiet@Gmail.com', String password = _pw}) async {
      await t.enterText(find.byKey(const Key('login_email')), email);
      await t.enterText(_inField('login_password'), password);
      await settle(t, 300);
    }

    testWidgets('email + password + "Quên mật khẩu?" + one "Đăng nhập"; autofill; eye; success → POST + landing', (t) async {
      final a = ScriptedAdapter((o) => o.path == '/auth/password/login' ? (200, _auth()) : err(404, 'NOT_FOUND', 'x'));
      await pumpLogin(t, a);
      expect(find.byKey(const Key('login_email')), findsOneWidget);
      expect(find.byKey(const Key('login_password')), findsOneWidget);
      expect(find.text('Quên mật khẩu?'), findsOneWidget);
      expect(find.text('Đăng nhập bằng mã email'), findsOneWidget);
      expect(find.text('Nhận mã qua email'), findsNothing);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Tiếp tục với Facebook'), findsOneWidget);
      expect(find.text('Chưa có tài khoản?'), findsOneWidget);
      expect(find.textContaining('Điều khoản sử dụng'), findsOneWidget);
      expect(find.byType(AutofillGroup), findsOneWidget);
      final email = t.widget<TextField>(find.byKey(const Key('login_email')));
      final pw = t.widget<TextField>(find.byKey(const Key('login_password')));
      expect(email.autofillHints, [AutofillHints.email]);
      expect(email.textInputAction, TextInputAction.next);
      expect(pw.autofillHints, [AutofillHints.password]);
      expect((pw.textInputAction, pw.obscureText), (TextInputAction.done, true));
      final submit = find.byKey(const Key('login_password_submit'));
      expect(t.widget<RallyButton>(submit).label, 'Đăng nhập');
      expect(t.widget<RallyButton>(submit).onPressed, isNull);

      await t.tap(find.byTooltip('Hiện mật khẩu'));
      await t.pump();
      expect(t.widget<TextField>(find.byKey(const Key('login_password'))).obscureText, isFalse);
      await t.tap(find.byTooltip('Ẩn mật khẩu'));
      await t.pump();
      expect(t.widget<TextField>(find.byKey(const Key('login_password'))).obscureText, isTrue);

      await fill(t);
      expect(find.byKey(const Key('login_gmail_hint')), findsOneWidget); // Gmail → Google hint kept
      await t.tap(submit);
      await _land(t);
      await settle(t, 600);
      expect(a.to('POST', '/auth/password/login').single.data, {'email': 'kiet@gmail.com', 'password': _pw, 'device': _dev});
      expect(find.text('ROUTE /home'), findsOneWidget);
      expect(find.text('Đăng nhập thành công'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('INVALID_CREDENTIALS → inline banner, cleared on edit; new user → onboarding', (t) async {
      var ok = false;
      final a = ScriptedAdapter((o) => ok ? (200, _auth(isNew: true, hasPassword: true)) : err(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu không đúng.'));
      await pumpLogin(t, a);
      await fill(t, password: 'sai-mat-khau');
      await t.tap(find.byKey(const Key('login_password_submit')));
      await _land(t);
      await settle(t, 600);
      expect(find.byKey(const Key('auth_error')), findsOneWidget);
      expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
      expect(find.text('ROUTE /home'), findsNothing);

      await t.enterText(_inField('login_password'), _pw);
      await settle(t, 300);
      expect(find.byKey(const Key('auth_error')), findsNothing);
      ok = true;
      await t.tap(find.byKey(const Key('login_password_submit')));
      await _land(t);
      await settle(t, 600);
      expect(find.text('ROUTE /onboarding/profile'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('PASSWORD_LOCKED counts retry_after_s down on the button; the email-code form is not blocked', (t) async {
      final a = ScriptedAdapter(
        (o) => o.path == '/auth/password/login'
            ? err(429, 'PASSWORD_LOCKED', 'Khoá', {'retry_after_s': 900})
            : (o.path == '/auth/otp/request' ? (200, _challenge(id: 'ec1')) : err(404, 'NOT_FOUND', 'x')),
      );
      await pumpLogin(t, a);
      await fill(t);
      await t.tap(find.byKey(const Key('login_password_submit')));
      await _settleIo(t);
      final submit = find.byKey(const Key('login_password_submit'));
      expect(t.widget<RallyButton>(submit).label, 'Thử lại sau 15:00');
      expect(t.widget<RallyButton>(submit).onPressed, isNull);
      expect(find.text('Sai mật khẩu quá nhiều lần. Thử lại sau 15:00 hoặc đăng nhập bằng mã email.'), findsOneWidget);
      await t.pump(const Duration(seconds: 61));
      expect(t.widget<RallyButton>(submit).label, 'Thử lại sau 13:59');

      await t.tap(find.byKey(const Key('login_toggle_code')));
      await settle(t, 600);
      expect(find.byKey(const Key('auth_error')), findsNothing);
      final code = find.byKey(const Key('login_email_submit'));
      expect(t.widget<RallyButton>(code).label, 'Nhận mã qua email');
      expect(t.widget<RallyButton>(code).onPressed, isNotNull);
      await unmount(t);
    });

    testWidgets('RATE_LIMITED also counts down', (t) async {
      final a = ScriptedAdapter((o) => err(429, 'RATE_LIMITED', 'Nhiều', {'retry_after_s': 30}));
      await pumpLogin(t, a);
      await fill(t);
      await t.tap(find.byKey(const Key('login_password_submit')));
      await _settleIo(t);
      expect(find.text('Bạn thử quá nhiều lần. Thử lại sau 00:30.'), findsOneWidget);
      await t.pump(const Duration(seconds: 31));
      await settle(t, 200);
      expect(t.widget<RallyButton>(find.byKey(const Key('login_password_submit'))).label, 'Đăng nhập');
      await unmount(t);
    });

    testWidgets('switch to the email-code form and back; "Quên mật khẩu?" → /forgot-password', (t) async {
      final a = ScriptedAdapter((o) => o.path == '/auth/otp/request' ? (200, _challenge(id: 'ec1')) : err(404, 'NOT_FOUND', 'x'));
      await pumpLogin(t, a);
      await t.tap(find.text('Đăng nhập bằng mã email'));
      await settle(t, 600);
      expect(find.byKey(const Key('login_password')), findsNothing);
      expect(find.text('Nhận mã qua email'), findsOneWidget);
      expect(find.text('Quên mật khẩu?'), findsNothing);
      await t.tap(find.text('Đăng nhập bằng mật khẩu'));
      await settle(t, 600);
      expect(find.byKey(const Key('login_password')), findsOneWidget);
      expect(find.text('Nhận mã qua email'), findsNothing);

      await t.tap(find.byKey(const Key('login_forgot')));
      await settle(t, 600);
      expect(find.text('ROUTE /forgot-password'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('without `password` in LOGIN_METHODS the login screen is the email-code form', (t) async {
      await pumpLogin(t, ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x')), methods: 'email,google,facebook');
      expect(find.byKey(const Key('login_password')), findsNothing);
      expect(find.byKey(const Key('login_toggle_code')), findsNothing);
      expect(find.text('Nhận mã qua email'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('register keeps the email-code step (no password field) with Email · Mật khẩu · Hồ sơ', (t) async {
      await _pump(t, host(const LoginScreen(register: true), _guest(ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x')))), height: 3400);
      expect(find.byKey(const Key('login_password')), findsNothing);
      expect(find.byKey(const Key('login_toggle_code')), findsNothing);
      expect(find.text('Mật khẩu'), findsOneWidget);
      expect(find.text('Hồ sơ'), findsOneWidget);
      expect(find.bySemanticsLabel('Bước 1 trên 3: Email'), findsOneWidget);
      await unmount(t);
    });
  });

  group('sign-up → set password', () {
    /// OTP (register flow) → /register/password (real screen) → /onboarding/profile, one ProviderScope.
    Widget flow(ScriptedAdapter a, OtpChallenge ch) {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => OtpScreen(challenge: ch, register: true),
          ),
          GoRoute(path: '/register/password', builder: (_, _) => const SetPasswordScreen()),
          GoRoute(
            path: '/:a',
            builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
          ),
          GoRoute(
            path: '/:a/:b',
            builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
          ),
        ],
      );
      return ProviderScope(
        overrides: _guest(a).cast(),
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

    Future<void> verify(WidgetTester t) async {
      await settle(t, 2600);
      await t.tap(find.byKey(const Key('otp_demo_chip')));
      await t.pump(const Duration(seconds: 1));
      await _land(t);
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 1));
      await fonts(t);
      await settle(t, 1200);
    }

    testWidgets('new account: OTP → set password (checklist) → POST /me/password → onboarding', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/auth/otp/ec1/status') return (200, {'status': 'sent'});
        if (o.path == '/auth/otp/verify') return (200, _auth(isNew: true, hasPassword: false));
        if (o.path == '/me/password') return (204, null);
        return err(404, 'NOT_FOUND', 'x');
      });
      phone(t, height: 4400);
      await t.pumpWidget(flow(a, OtpChallenge.fromJson(_challenge(id: 'ec1', debug: '482916'))));
      await fonts(t);
      await verify(t);
      expect(find.text('Đặt mật khẩu'), findsOneWidget);
      expect(find.text('Lần sau bạn đăng nhập bằng kiet@gmail.com và mật khẩu này.'), findsOneWidget);
      expect(find.bySemanticsLabel('Bước 2 trên 3: Mật khẩu'), findsOneWidget);
      final submit = find.byKey(const Key('set_password_submit'));
      expect(t.widget<RallyButton>(submit).onPressed, isNull);
      final newField = t.widget<TextField>(find.byKey(const ValueKey('new_password')));
      expect(newField.autofillHints, [AutofillHints.newPassword]);
      expect(newField.textInputAction, TextInputAction.next);

      await t.enterText(_inField('new_password'), 'ngan');
      await settle(t, 300);
      expect(find.bySemanticsLabel('Chưa đạt: Ít nhất 8 ký tự'), findsOneWidget);
      expect(find.byKey(const Key('password_strength')), findsOneWidget);
      await t.enterText(_inField('new_password'), _pw);
      await t.enterText(_inField('new_password_confirm'), 'CauLong-2026?');
      await settle(t, 300);
      expect(find.bySemanticsLabel('Đạt: Ít nhất 8 ký tự'), findsOneWidget);
      expect(find.text('Hai lần nhập mật khẩu chưa khớp.'), findsOneWidget);
      expect(t.widget<RallyButton>(submit).onPressed, isNull);
      await t.enterText(_inField('new_password_confirm'), _pw);
      await settle(t, 300);
      expect(find.bySemanticsLabel('Đạt: Hai lần nhập khớp nhau'), findsOneWidget);
      expect(find.textContaining('Mạnh', findRichText: true), findsOneWidget);

      await t.tap(submit);
      await _land(t);
      await settle(t, 600);
      expect(a.to('POST', '/me/password').single.data, {'password': _pw});
      expect(find.text('Đã lưu mật khẩu'), findsOneWidget);
      expect(find.text('ROUTE /onboarding/profile'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('existing account that has a password: toast + landing, no password step', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/auth/otp/ec1/status') return (200, {'status': 'sent'});
        if (o.path == '/auth/otp/verify') return (200, _auth(isNew: false, hasPassword: true));
        return err(404, 'NOT_FOUND', 'x');
      });
      phone(t, height: 4400);
      await t.pumpWidget(flow(a, OtpChallenge.fromJson(_challenge(id: 'ec1', debug: '482916'))));
      await fonts(t);
      await verify(t);
      expect(find.text('ROUTE /home'), findsOneWidget);
      expect(find.text('Email này đã có tài khoản, bạn đã được đăng nhập.'), findsOneWidget);
      expect(a.to('POST', '/me/password'), isEmpty);
      await unmount(t);
    });

    testWidgets('WEAK_PASSWORD reasons show in Vietnamese; too long (code points) is caught client-side', (t) async {
      var reason = 'common';
      final a = ScriptedAdapter((o) => o.path == '/me/password' ? err(422, 'WEAK_PASSWORD', 'weak', {'reason': reason}) : err(404, 'NOT_FOUND', 'x'));
      await _pump(t, host(const SetPasswordScreen(), _member(a, user: _newUser)), height: 3600);
      final submit = find.byKey(const Key('set_password_submit'));
      const texts = {
        'common': 'Mật khẩu này quá phổ biến, hãy chọn mật khẩu khác.',
        'contains_email': 'Mật khẩu không được chứa phần tên email.',
        'too_short': 'Mật khẩu cần ít nhất 8 ký tự.',
        'too_long': 'Mật khẩu tối đa 128 ký tự.',
      };
      await t.enterText(_inField('new_password'), 'kietkiet1');
      await t.enterText(_inField('new_password_confirm'), 'kietkiet1');
      await settle(t, 300);
      for (final e in texts.entries) {
        reason = e.key;
        await t.tap(submit);
        await _land(t);
        await settle(t, 300);
        expect(find.text(e.value), findsOneWidget, reason: e.key);
      }
      expect(find.text('ROUTE /onboarding/profile'), findsNothing);

      final long = '😀' * 129;
      await t.enterText(_inField('new_password'), long);
      await t.enterText(_inField('new_password_confirm'), long);
      await settle(t, 300);
      expect(find.bySemanticsLabel('Chưa đạt: Mật khẩu tối đa 128 ký tự.'), findsOneWidget);
      expect(t.widget<RallyButton>(submit).onPressed, isNull);
      final eight = '😀' * 8;
      await t.enterText(_inField('new_password'), eight);
      await t.enterText(_inField('new_password_confirm'), eight);
      await settle(t, 300);
      expect(t.widget<RallyButton>(submit).onPressed, isNotNull); // 8 code points is enough
      await unmount(t);
    });
  });

  group('forgot password', () {
    testWidgets('email → reset_password code → code + new password → POST /auth/password/reset → landing', (t) async {
      final a = ScriptedAdapter((o) {
        switch (o.path) {
          case '/auth/otp/request':
            return (200, _challenge(resendAfter: 2, debug: '135790'));
          case '/auth/otp/resend':
            return (200, _challenge(resendAfter: 60, debug: '135790'));
          case '/auth/password/reset':
            final code = (o.data as Map)['code'];
            return code == '135790' ? (200, _auth()) : err(400, 'OTP_INVALID', 'Mã không đúng.', {'attempts_left': 4});
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await _pump(t, host(const ForgotPasswordScreen(initialEmail: 'kiet@gmail.com'), _guest(a)), height: 4000);
      expect(find.text('Đặt lại mật khẩu'), findsOneWidget); // app bar title
      expect(t.widget<TextField>(find.byKey(const Key('forgot_email'))).controller!.text, 'kiet@gmail.com');
      await t.tap(find.byKey(const Key('forgot_send')));
      await _settleIo(t);
      expect(a.to('POST', '/auth/otp/request').single.data, {'email': 'kiet@gmail.com', 'purpose': 'reset_password', 'device': _dev});
      expect(find.text('Nếu ki•••@gmail.com có tài khoản, mã 6 số đã được gửi tới đó.'), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('forgot_code'))).autofillHints, [AutofillHints.oneTimeCode]);
      expect(find.text('Gửi lại sau 2s'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.byKey(const Key('forgot_resend')));
      await _settleIo(t);
      expect(a.to('POST', '/auth/otp/resend').single.data, {'challenge_id': 'rc1'});
      expect(find.text('Gửi lại sau 60s'), findsOneWidget);

      final submit = find.byKey(const Key('forgot_submit'));
      await t.enterText(find.byKey(const Key('forgot_code')), '000000');
      await t.enterText(_inField('new_password'), _pw);
      await t.enterText(_inField('new_password_confirm'), _pw);
      await settle(t, 300);
      await t.tap(submit);
      await _land(t);
      await settle(t, 600);
      expect(find.text('Mã không đúng. (còn 4 lần)'), findsOneWidget);
      expect(a.to('POST', '/auth/otp/verify'), isEmpty); // the code never goes to otp/verify
      expect(t.widget<RallyButton>(submit).onPressed, isNull); // code cleared

      await t.tap(find.byKey(const Key('forgot_demo_code')));
      await settle(t, 300);
      await t.tap(submit);
      await _land(t);
      await settle(t, 600);
      expect(a.to('POST', '/auth/password/reset').last.data, {'challenge_id': 'rc1', 'code': '135790', 'password': _pw, 'device': _dev});
      expect(find.text('Đã đặt lại mật khẩu'), findsOneWidget);
      expect(find.text('ROUTE /home'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('exhausted challenge asks for a new code; WEAK_PASSWORD reason shown', (t) async {
      var code = 'OTP_TOO_MANY_ATTEMPTS';
      final a = ScriptedAdapter((o) {
        if (o.path == '/auth/otp/request') return (200, _challenge());
        if (o.path == '/auth/password/reset') {
          return code == 'WEAK_PASSWORD' ? err(422, code, 'weak', {'reason': 'contains_email'}) : err(400, code, 'Hết lượt.');
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await _pump(t, host(const ForgotPasswordScreen(), _guest(a)), height: 4000);
      await t.enterText(find.byKey(const Key('forgot_email')), 'Kiet@gmail.com');
      await settle(t, 200);
      await t.tap(find.byKey(const Key('forgot_send')));
      await _land(t);
      await settle(t, 600);
      Future<void> submit() async {
        await t.enterText(find.byKey(const Key('forgot_code')), '111111');
        await t.enterText(_inField('new_password'), 'kietgmail1');
        await t.enterText(_inField('new_password_confirm'), 'kietgmail1');
        await settle(t, 300);
        await t.tap(find.byKey(const Key('forgot_submit')));
        await _land(t);
        await settle(t, 600);
      }

      await submit();
      expect(find.text('Hết lượt.'), findsOneWidget);
      expect(find.byKey(const Key('forgot_new_code')), findsOneWidget);
      await t.tap(find.byKey(const Key('forgot_new_code')));
      await settle(t, 600);
      expect(find.byKey(const Key('forgot_send')), findsOneWidget);
      code = 'WEAK_PASSWORD';
      await t.tap(find.byKey(const Key('forgot_send')));
      await _land(t);
      await settle(t, 600);
      await submit();
      expect(find.text('Mật khẩu không được chứa phần tên email.'), findsOneWidget);
      // Policy is checked before the code: the same code stays for the next try.
      expect(t.widget<TextField>(find.byKey(const Key('forgot_code'))).controller!.text, '111111');
      await unmount(t);
    });
  });

  group('settings → password', () {
    Future<void> pumpSettings(WidgetTester t, List<Object> overrides) async {
      phone(t, height: 5200);
      await t.pumpWidget(host(const SignInMethodsScreen(), overrides));
      await t.pump();
      await _land(t);
      await fonts(t);
      await settle(t, 1200);
    }

    ScriptedAdapter adapter({required bool Function(Map body) stepUp, String? fail}) => ScriptedAdapter((o) {
      final body = o.data is Map ? o.data as Map : const {};
      if (o.method == 'GET' && o.path == '/me/identities') {
        return (
          200,
          [
            {'id': 'i-e', 'provider': 'email', 'display': 'ki•••@gmail.com'},
          ],
        );
      }
      if (o.path == '/me/password') {
        if (stepUp(body) && body['step_up_token'] == null) return err(403, 'STEP_UP_REQUIRED', 'Cần xác thực lại', {'purpose': 'password.change'});
        if (fail != null) return err(400, fail, 'x');
        return (204, null);
      }
      if (o.path == '/me/step-up') {
        return (201, {'challenge_id': 'su1', 'channel': 'email', 'masked_email': 'ki•••@gmail.com', 'resend_after_s': 60, 'debug_code': '246810'});
      }
      if (o.path == '/me/step-up/su1:complete') return (200, {'step_up_token': 'tok-1'});
      return err(404, 'NOT_FOUND', 'x');
    });

    Future<void> fillNew(WidgetTester t) async {
      await t.enterText(_inField('password_new'), _pw);
      await t.enterText(_inField('password_new_confirm'), _pw);
      await settle(t, 300);
      await t.tap(find.byKey(const Key('password_save')));
      await _land(t);
      await settle(t, 800);
    }

    testWidgets('no password → "Đặt mật khẩu" → POST /me/password → row becomes "Đổi mật khẩu"; hidden without `password`', (t) async {
      final a = adapter(stepUp: (_) => false);
      await pumpSettings(t, _member(a));
      expect(find.byKey(const Key('password_row')), findsOneWidget);
      expect(find.text('Chưa đặt · đang đăng nhập bằng mã email'), findsOneWidget);
      await t.tap(find.byKey(const Key('password_edit')));
      await settle(t, 800);
      expect(find.text('Thêm mật khẩu để lần sau đăng nhập nhanh bằng email.'), findsOneWidget);
      expect(find.byKey(const ValueKey('password_current')), findsNothing);
      await fillNew(t);
      expect(a.to('POST', '/me/password').single.data, {'password': _pw});
      expect(find.text('Đã lưu mật khẩu'), findsOneWidget);
      expect(find.text('Đăng nhập bằng email và mật khẩu'), findsOneWidget);
      expect(t.widget<RallyButton>(find.byKey(const Key('password_edit'))).label, 'Đổi mật khẩu');
      await unmount(t);

      await pumpSettings(t, _member(a, methods: 'email,google,facebook'));
      expect(find.byKey(const Key('password_row')), findsNothing);
      await unmount(t);
    });

    testWidgets('change: current + new; STEP_UP_REQUIRED → step-up sheet → retried with step_up_token', (t) async {
      final a = adapter(stepUp: (_) => true);
      await pumpSettings(t, _member(a, user: _newUser.copyWith(onboardingStep: 'done', hasPassword: true)));
      expect(find.text('Đăng nhập bằng email và mật khẩu'), findsOneWidget);
      await t.tap(find.byKey(const Key('password_edit')));
      await settle(t, 800);
      expect(find.text('Đổi xong, các thiết bị khác đang đăng nhập sẽ bị đăng xuất.'), findsOneWidget);
      expect(t.widget<RallyButton>(find.byKey(const Key('password_save'))).onPressed, isNull);
      await t.enterText(_inField('password_current'), 'Cu-2025-mk');
      await fillNew(t);
      await _land(t);
      await settle(t, 400);
      expect((a.to('POST', '/me/step-up').single.data as Map)['purpose'], 'password.change');
      expect(find.text('Mã đã gửi tới ki•••@gmail.com'), findsOneWidget);
      await t.tap(find.text('Mã demo: 246810'));
      await _land(t);
      await settle(t, 600);
      await _land(t);
      await settle(t, 600);
      final calls = a.to('POST', '/me/password').toList();
      expect(calls, hasLength(2));
      expect(calls.first.data, {'password': _pw, 'current_password': 'Cu-2025-mk'});
      expect(calls.last.data, {'password': _pw, 'current_password': 'Cu-2025-mk', 'step_up_token': 'tok-1'});
      expect(find.text('Đã đổi mật khẩu'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('EMAIL_REQUIRED (phone-only account) points to adding an email', (t) async {
      final a = adapter(stepUp: (_) => false, fail: 'EMAIL_REQUIRED');
      await pumpSettings(t, _member(a));
      await t.tap(find.byKey(const Key('password_edit')));
      await settle(t, 800);
      await fillNew(t);
      expect(find.textContaining('Thêm email vào tài khoản trước khi đặt mật khẩu'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('wrong current password → INVALID_PASSWORD text, sheet stays open', (t) async {
      final a = adapter(stepUp: (_) => false, fail: 'INVALID_PASSWORD');
      await pumpSettings(t, _member(a, user: _newUser.copyWith(onboardingStep: 'done', hasPassword: true)));
      await t.tap(find.byKey(const Key('password_edit')));
      await settle(t, 800);
      await t.enterText(_inField('password_current'), 'sai');
      await fillNew(t);
      expect(find.text('Mật khẩu hiện tại không đúng.'), findsOneWidget);
      expect(find.byKey(const Key('password_save')), findsOneWidget);
      await unmount(t);
    });
  });

  group('layout 360–430 px', () {
    for (final width in [360.0, 430.0]) {
      testWidgets('no overflow at $width px (login, set password, forgot, settings sheet)', (t) async {
        void size(double h) {
          t.view.physicalSize = Size(width * 3, h * 3);
          t.view.devicePixelRatio = 3;
          addTearDown(t.view.reset);
        }

        final a = ScriptedAdapter((o) {
          if (o.path == '/auth/otp/request') return (200, _challenge(debug: '135790'));
          if (o.method == 'GET' && o.path == '/me/identities') return (200, <Object>[]);
          return err(404, 'NOT_FOUND', 'x');
        });
        Future<void> show(Widget app, double h) async {
          size(h);
          await t.pumpWidget(app);
          await t.pump();
          await fonts(t);
          await settle(t, 1500);
          expect(t.takeException(), isNull);
        }

        await show(host(const LoginScreen(), _guest(a)), 1400);
        await t.enterText(find.byKey(const Key('login_email')), 'nguyen.tuan.kiet.cau.long@gmail.com');
        await settle(t, 400);
        expect(t.takeException(), isNull);
        await unmount(t);

        await show(host(const SetPasswordScreen(), _member(a, user: _newUser)), 1400);
        await t.enterText(_inField('new_password'), 'abc');
        await settle(t, 300);
        expect(t.takeException(), isNull);
        await unmount(t);

        await show(host(const ForgotPasswordScreen(initialEmail: 'kiet@gmail.com'), _guest(a)), 1600);
        await t.tap(find.byKey(const Key('forgot_send')));
        await _land(t);
        await settle(t, 800);
        expect(t.takeException(), isNull);
        await unmount(t);

        await show(host(const SignInMethodsScreen(), _member(a, user: _newUser.copyWith(onboardingStep: 'done', hasPassword: true))), 1400);
        await t.tap(find.byKey(const Key('password_edit')));
        await settle(t, 800);
        expect(t.takeException(), isNull);
        await unmount(t);
      });
    }
  });
}
