// Email OTP login (F01 UC-01-08), sign-in methods (UC-01-07) and the email step-up copy.
import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/core/ui/ui.dart';
import 'package:badminton_hub/features/auth/data/auth_api.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/client_attestation.dart';
import 'package:badminton_hub/features/auth/data/login_methods.dart';
import 'package:badminton_hub/features/auth/data/social_sign_in.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:badminton_hub/features/auth/presentation/login_screen.dart';
import 'package:badminton_hub/features/auth/presentation/otp_screen.dart';
import 'package:badminton_hub/features/auth/presentation/sign_in_methods_screen.dart';
import 'package:badminton_hub/features/auth/presentation/widgets/mail_app_launcher.dart';
import 'package:badminton_hub/features/club/presentation/widgets/step_up_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../club/club_test_utils.dart';

const _dev = {'installation_id': 'inst-1', 'platform': 'android', 'app_version': '1.0.0', 'timezone': 'Asia/Ho_Chi_Minh', 'locale': 'vi'};
Future<DeviceIdentity> _device() async => DeviceIdentity(installationId: 'inst-1', platform: 'android');

Map<String, dynamic> _userJson({String? email = 'kiet@gmail.com'}) => {
  'id': 'u1',
  'email': email,
  'email_verified': true,
  'full_name': null,
  'avatar_url': null,
  'providers': ['email'],
};

Map<String, dynamic> _auth({bool isNew = true}) => {
  'access_token': 'a1',
  'refresh_token': 'r1',
  'expires_in': 900,
  'user': _userJson(),
  'is_new_user': isNew,
  'onboarding_step': isNew ? 'profile' : 'done',
};

Map<String, dynamic> _emailChallenge({String id = 'ec1', int resendAfter = 60, String? debug, Duration ttl = const Duration(minutes: 5)}) => {
  'challenge_id': id,
  'masked_email': 'ki•••@gmail.com',
  'expires_at': DateTime.now().add(ttl).toUtc().toIso8601String(),
  'resend_after_s': resendAfter,
  'debug_code': ?debug,
  'some_future_field': {'ignored': true},
};

Map<String, dynamic> _identity(String id, String provider, String display) => {
  'id': id,
  'provider': provider,
  'display': display,
  'linked_at': '2026-11-01T03:00:00Z',
};

class _FakeSocial implements SocialSignIn {
  String? google = 'g-id';
  SocialCredential? fb = const SocialCredential(token: 'fb-access');
  @override
  Future<String?> googleIdToken() async => google;
  @override
  Future<SocialCredential?> facebook() async => fb;
}

class _FixedAppCheck implements AppCheckProvider {
  @override
  Future<String?> token() async => 'ac-token';
}

class _FakeMail implements MailAppLauncher {
  int opened = 0;
  @override
  Future<bool> open() async {
    opened++;
    return true;
  }
}

AuthApi _api(ScriptedAdapter a, Ref ref, {AppCheckProvider? appCheck}) {
  final dio = scriptedDio(a);
  final api = AuthApi(bare: dio, authed: dio, device: _device, appCheckToken: appCheck?.token);
  ref.watch(sessionManagerProvider).refreshCall = api.refresh;
  return api;
}

/// Real AuthController (signed out → signs in through the API) over scripted HTTP.
List<Object> _guest(ScriptedAdapter a, MemoryTokenStorage storage, {String methods = 'email,google,facebook', _FakeMail? mail}) => [
  tokenStorageProvider.overrideWithValue(storage),
  authApiProvider.overrideWith((ref) => _api(a, ref)),
  dioProvider.overrideWithValue(scriptedDio(a)),
  socialSignInProvider.overrideWithValue(_FakeSocial()),
  loginMethodsProvider.overrideWithValue(LoginMethods.parse(methods)),
  mailAppLauncherProvider.overrideWithValue(mail ?? _FakeMail()),
];

/// Signed-in fake session; identities / link / unlink / step-up go to [a].
List<Object> _member(ScriptedAdapter a, {String methods = 'email,google,facebook', _FakeSocial? social}) => [
  ...signedIn(a),
  authApiProvider.overrideWith((ref) => _api(a, ref)),
  socialSignInProvider.overrideWithValue(social ?? _FakeSocial()),
  loginMethodsProvider.overrideWithValue(LoginMethods.parse(methods)),
];

Future<void> _land(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pump();
}

Future<void> _seconds(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(seconds: 1));
    await _land(t);
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('DTO parsing', () {
    test('email challenge: masked_email, channel=email, expires_at, debug_code; unknown fields ignored', () {
      final ch = OtpChallenge.fromJson(_emailChallenge(debug: '482916'), purpose: 'login');
      expect(ch.challengeId, 'ec1');
      expect(ch.masked, 'ki•••@gmail.com');
      expect(ch.isEmail, isTrue);
      expect(ch.resendAfterS, 60);
      expect(ch.debugCode, '482916');
      expect(ch.expiresAt!.isAfter(DateTime.now()), isTrue);
      // A resend answer without the masked address keeps it (and the email channel).
      final next = ch.renewed(OtpChallenge.fromJson({'challenge_id': 'ec1', 'resend_after_s': 60}));
      expect(next.isEmail, isTrue);
      expect(next.masked, 'ki•••@gmail.com');
      // Minimal body: only challenge_id.
      final bare = OtpChallenge.fromJson({'challenge_id': 'x'});
      expect((bare.masked, bare.channel, bare.resendAfterS, bare.expiresAt), ('', 'sms', 60, null));
    });

    test('step-up channel email → destination is the masked email', () {
      final su = StepUpChallenge.fromJson({'challenge_id': 's1', 'channel': 'email', 'masked_email': 'ki•••@gmail.com', 'resend_after_s': 60});
      expect(su.isEmail, isTrue);
      expect(su.destination, 'ki•••@gmail.com');
      final sms = StepUpChallenge.fromJson({'challenge_id': 's2', 'masked_phone': '+84 912 ••• 386'});
      expect((sms.isEmail, sms.destination), (false, '+84 912 ••• 386'));
    });

    test('identity / delivery status / lockedUntil are tolerant', () {
      final id = AuthIdentity.fromJson({'id': 7, 'provider': 'email', 'masked_email': 'ki•••@gmail.com'});
      expect((id.id, id.provider, id.display, id.linkedAt), ('7', 'email', 'ki•••@gmail.com', null));
      expect(OtpDeliveryStatus.parse('delivery_failed'), OtpDeliveryStatus.deliveryFailed);
      expect(OtpDeliveryStatus.parse('sent'), OtpDeliveryStatus.sent);
      expect(OtpDeliveryStatus.parse('weird'), OtpDeliveryStatus.unknown);
      final e = const ApiException('EMAIL_LOCKED', 'x', details: {'locked_until': '2026-11-23T03:30:00Z'});
      expect(e.lockedUntil!.toUtc(), DateTime.utc(2026, 11, 23, 3, 30));
      expect(const ApiException('X', 'y').lockedUntil, isNull);
    });

    test('LOGIN_METHODS parsing and email normalisation (BR-01-31: no Gmail alias folding)', () {
      final d = LoginMethods.parse(loginMethodsDefine);
      expect((d.email, d.password, d.google, d.facebook, d.phone), (true, true, true, true, false));
      final p = LoginMethods.parse(' Phone , google ');
      expect((p.email, p.phone, p.google, p.facebook), (false, true, true, false));
      expect((LoginMethods.parse('').email, LoginMethods.parse('').password), (true, true));
      expect(normalizeEmail('  Kiet@Gmail.COM '), 'kiet@gmail.com');
      expect(normalizeEmail('K.iet+abc@gmail.com'), 'k.iet+abc@gmail.com');
      expect(isPlausibleEmail('kiet@gmail.com'), isTrue);
      for (final bad in ['kiet', 'kiet@', '@gmail.com', 'kiet@gmail', 'a b@c.vn']) {
        expect(isPlausibleEmail(bad), isFalse, reason: bad);
      }
      expect(isPlausibleEmail('${'a' * 250}@b.vn'), isFalse);
      expect(isGmail('kiet@gmail.com'), isTrue);
      expect(isGmail('kiet@outlook.com'), isFalse);
    });
  });

  group('AuthController email OTP', () {
    late ScriptedAdapter a;
    late MemoryTokenStorage storage;
    late ProviderContainer c;
    var status = 'queued';

    ProviderContainer container({AppCheckProvider? appCheck}) {
      final c = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiProvider.overrideWith((ref) => _api(a, ref, appCheck: appCheck)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      storage = MemoryTokenStorage();
      status = 'queued';
      a = ScriptedAdapter((o) {
        final body = o.data is Map ? o.data as Map : const {};
        switch (o.path) {
          case '/auth/otp/request':
            if (body['email'] == 'spam@x.vn') return err(429, 'OTP_RATE_LIMITED', 'Quá nhiều', {'retry_after_s': 120});
            if (body['email'] == 'lock@x.vn') return err(423, 'EMAIL_LOCKED', 'Khoá', {'locked_until': '2026-11-23T03:30:00Z'});
            return (200, _emailChallenge());
          case '/auth/otp/resend':
            return (200, {'challenge_id': 'ec1', 'expires_at': DateTime.now().add(const Duration(minutes: 5)).toIso8601String(), 'resend_after_s': 60});
          case '/auth/otp/ec1/status':
            return (200, {'delivery_status': status});
          case '/auth/otp/verify':
            return body['code'] == '482916' ? (200, _auth()) : err(400, 'OTP_INVALID', 'Mã không đúng.', {'attempts_left': 4});
          case '/me/identities':
            return (201, [_identity('i1', 'google', 'kiet@gmail.com'), _identity('i2', 'email', 'ki•••@gmail.com')]);
          case '/me':
            return (200, {'user': _userJson(), 'onboarding_step': 'done'});
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      c = container();
    });

    Future<AuthController> boot(ProviderContainer c) async {
      final ctl = c.read(authControllerProvider.notifier);
      for (var i = 0; i < 200 && c.read(authControllerProvider).status == AuthStatus.unknown; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return ctl;
    }

    test('request → resend → status → verify signs in (new user → onboarding)', () async {
      final ctl = await boot(c);
      final ch = await ctl.requestEmailOtp('  Kiet@Gmail.com ');
      final req = a.to('POST', '/auth/otp/request').single;
      expect(req.data, {'email': 'kiet@gmail.com', 'purpose': 'login', 'device': _dev});
      expect(req.headers.containsKey('X-Firebase-AppCheck'), isFalse); // no App Check provider configured
      expect((ch.isEmail, ch.masked, ch.purpose), (true, 'ki•••@gmail.com', 'login'));

      final again = await ctl.resendOtp(ch);
      expect(a.to('POST', '/auth/otp/resend').single.data, {'challenge_id': 'ec1'}); // no channel for email
      expect((again.isEmail, again.masked), (true, 'ki•••@gmail.com'));

      expect(await ctl.otpStatus(again), OtpDeliveryStatus.queued);
      status = 'delivery_failed';
      expect(await ctl.otpStatus(again), OtpDeliveryStatus.deliveryFailed);

      await expectLater(ctl.verifyOtp(again, '000000'), throwsA(isA<ApiException>().having((e) => e.details['attempts_left'], 'left', 4)));
      expect(c.read(authControllerProvider).status, AuthStatus.signedOut);
      final res = await ctl.verifyOtp(again, '482916');
      expect(a.to('POST', '/auth/otp/verify').last.data, {'challenge_id': 'ec1', 'code': '482916', 'device': _dev});
      expect(AuthController.landingFor(res), '/onboarding/profile');
      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
      expect((await storage.readTokens())!.refreshToken, 'r1');
    });

    test('App Check token goes in X-Firebase-AppCheck when a provider is configured', () async {
      final c2 = container(appCheck: _FixedAppCheck());
      final ctl = await boot(c2);
      await ctl.requestEmailOtp('kiet@gmail.com', captchaToken: 'cap-1');
      final req = a.to('POST', '/auth/otp/request').single;
      expect(req.headers['X-Firebase-AppCheck'], 'ac-token');
      expect((req.data as Map)['captcha_token'], 'cap-1');
    });

    test('errors expose retry_after_s and locked_until', () async {
      final ctl = await boot(c);
      await expectLater(
        ctl.requestEmailOtp('spam@x.vn'),
        throwsA(isA<ApiException>().having((e) => (e.code, e.status, e.retryAfterS), 'rate', ('OTP_RATE_LIMITED', 429, 120))),
      );
      await expectLater(
        ctl.requestEmailOtp('lock@x.vn'),
        throwsA(isA<ApiException>().having((e) => (e.code, e.lockedUntil?.toUtc()), 'lock', ('EMAIL_LOCKED', DateTime.utc(2026, 11, 23, 3, 30)))),
      );
    });

    test('link email: OTP purpose link_email → POST /me/identities {provider:"email", challenge_id, code}', () async {
      final ctl = await boot(c);
      final ch = await ctl.requestLinkEmailOtp('Kiet@gmail.com');
      expect((a.to('POST', '/auth/otp/request').single.data as Map)['purpose'], 'link_email');
      expect(ch.purpose, 'link_email');
      final list = await ctl.linkWithOtp(ch, '482916');
      expect(a.to('POST', '/me/identities').single.data, {'provider': 'email', 'challenge_id': 'ec1', 'code': '482916'});
      expect(list.map((i) => i.provider), ['google', 'email']);
    });
  });

  group('login screen', () {
    Future<void> pumpLogin(WidgetTester t, ScriptedAdapter a, {String methods = 'email,google,facebook'}) async {
      phone(t, height: 3200);
      await t.pumpWidget(host(const LoginScreen(), _guest(a, MemoryTokenStorage(), methods: methods)));
      await fonts(t);
      await settle(t, 1500);
    }

    testWidgets('default methods: email field + Google + Facebook, no phone, no Apple; Gmail hint; submit → OTP screen', (t) async {
      final a = ScriptedAdapter((o) => o.path == '/auth/otp/request' ? (200, _emailChallenge()) : err(404, 'NOT_FOUND', 'x'));
      await pumpLogin(t, a);
      expect(find.byKey(const Key('login_email')), findsOneWidget);
      expect(find.text('Nhận mã qua email'), findsOneWidget);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Tiếp tục với Facebook'), findsOneWidget);
      expect(find.textContaining('Apple'), findsNothing);
      expect(find.text('912 345 386'), findsNothing);
      expect(find.byKey(const Key('login_toggle_mode')), findsNothing);
      final field = t.widget<TextField>(find.byKey(const Key('login_email')));
      expect(field.keyboardType, TextInputType.emailAddress);
      expect(field.autofillHints, contains(AutofillHints.email));

      // Disabled until the address looks like an email.
      await t.enterText(find.byKey(const Key('login_email')), 'kiet@');
      await settle(t, 300);
      expect(t.widget<RallyButton>(find.byKey(const Key('login_email_submit'))).onPressed, isNull);
      expect(find.byKey(const Key('login_gmail_hint')), findsNothing);

      await t.enterText(find.byKey(const Key('login_email')), 'Kiet@Gmail.com');
      await settle(t, 600);
      expect(find.byKey(const Key('login_gmail_hint')), findsOneWidget);
      expect(find.text('Tiếp tục với Google'), findsNWidgets(2));

      await t.tap(find.byKey(const Key('login_email_submit')));
      await _land(t);
      await settle(t, 1200);
      expect(a.to('POST', '/auth/otp/request').single.data, {'email': 'kiet@gmail.com', 'purpose': 'login', 'device': _dev});
      expect(find.text('ROUTE /login/otp'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('LOGIN_METHODS=phone,google: phone form only, no email, no Facebook', (t) async {
      await pumpLogin(t, ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x')), methods: 'phone,google');
      expect(find.text('912 345 386'), findsOneWidget);
      expect(find.text('Nhận mã OTP'), findsOneWidget);
      expect(find.byKey(const Key('login_email')), findsNothing);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Tiếp tục với Facebook'), findsNothing);
      await unmount(t);
    });

    testWidgets('email + phone: toggle between the two forms', (t) async {
      await pumpLogin(t, ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x')), methods: 'email,phone,google,facebook');
      expect(find.byKey(const Key('login_email')), findsOneWidget);
      await t.tap(find.text('Dùng số điện thoại'));
      await settle(t, 600);
      expect(find.byKey(const Key('login_email')), findsNothing);
      expect(find.text('912 345 386'), findsOneWidget);
      await t.tap(find.text('Dùng email'));
      await settle(t, 600);
      expect(find.byKey(const Key('login_email')), findsOneWidget);
      await unmount(t);
    });

    testWidgets('OTP_RATE_LIMITED counts retry_after_s down; CAPTCHA_REQUIRED explains the fallback', (t) async {
      var captcha = false;
      final a = ScriptedAdapter((o) => captcha ? err(428, 'CAPTCHA_REQUIRED', 'captcha') : err(429, 'OTP_RATE_LIMITED', 'Too many', {'retry_after_s': 65}));
      await pumpLogin(t, a);
      await t.enterText(find.byKey(const Key('login_email')), 'kiet@outlook.com');
      await settle(t, 300);
      await t.tap(find.byKey(const Key('login_email_submit')));
      await _land(t);
      await settle(t, 300);
      expect(find.text('Bạn đã xin mã quá nhiều lần. Thử lại sau 01:05.'), findsOneWidget);
      expect(find.text('Thử lại sau 01:05'), findsOneWidget);
      expect(t.widget<RallyButton>(find.byKey(const Key('login_email_submit'))).onPressed, isNull);
      await t.pump(const Duration(seconds: 6));
      expect(find.text('Thử lại sau 00:59'), findsOneWidget);
      await t.pump(const Duration(seconds: 60));
      await settle(t, 300);
      expect(find.text('Nhận mã qua email'), findsOneWidget);
      expect(find.byKey(const Key('auth_error')), findsNothing);

      captcha = true;
      await t.tap(find.byKey(const Key('login_email_submit')));
      await _land(t);
      await settle(t, 300);
      expect(find.textContaining('Cần xác minh thêm bạn không phải máy'), findsOneWidget);
      await unmount(t);
    });
  });

  group('register screen', () {
    Future<void> pumpRegister(WidgetTester t, ScriptedAdapter a) async {
      phone(t, height: 3400);
      await t.pumpWidget(host(const LoginScreen(register: true), _guest(a, MemoryTokenStorage())));
      await fonts(t);
      await settle(t, 1500);
    }

    testWidgets('steps, "Đăng ký với …", consent required before email code or Google; then OTP in register flow', (t) async {
      final a = ScriptedAdapter((o) => o.path == '/auth/otp/request' ? (200, _emailChallenge()) : err(404, 'NOT_FOUND', 'x'));
      await pumpRegister(t, a);
      expect(find.text('Tạo tài khoản'), findsNWidgets(2)); // heading + submit
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Hồ sơ'), findsOneWidget);
      expect(find.text('Đăng ký với Google'), findsOneWidget);
      expect(find.text('Đăng ký với Facebook'), findsOneWidget);
      expect(find.text('Chào mừng trở lại'), findsNothing);

      await t.enterText(find.byKey(const Key('login_email')), 'kiet@gmail.com');
      await settle(t, 400);
      expect(t.widget<RallyButton>(find.byKey(const Key('login_email_submit'))).onPressed, isNull); // not agreed yet

      await t.tap(find.text('Đăng ký với Google'));
      await _land(t);
      await settle(t, 300);
      expect(find.textContaining('Hãy đồng ý Điều khoản'), findsOneWidget);
      expect(a.to('POST', '/auth/social'), isEmpty);

      await t.tap(find.descendant(of: find.byKey(const Key('register_consent')), matching: find.byType(Checkbox)));
      await settle(t, 300);
      expect(find.textContaining('Hãy đồng ý Điều khoản'), findsNothing);
      await t.tap(find.byKey(const Key('login_email_submit')));
      await _land(t);
      await settle(t, 1200);
      expect(a.to('POST', '/auth/otp/request').single.data, {'email': 'kiet@gmail.com', 'purpose': 'login', 'device': _dev});
      expect(find.text('ROUTE /login/otp'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('login ⇄ register links', (t) async {
      final a = ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x'));
      await pumpRegister(t, a);
      await t.tap(find.byKey(const Key('auth_go_login')));
      await settle(t, 600);
      expect(find.text('ROUTE /login'), findsOneWidget);
      await unmount(t);

      phone(t, height: 3200);
      await t.pumpWidget(host(const LoginScreen(), _guest(a, MemoryTokenStorage())));
      await fonts(t);
      await settle(t, 1500);
      expect(find.text('Chưa có tài khoản?'), findsOneWidget);
      await t.tap(find.byKey(const Key('auth_go_register')));
      await settle(t, 600);
      expect(find.text('ROUTE /register'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('register flow OTP: own kicker/title; an existing account is signed in with a note', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/auth/otp/ec1/status') return (200, {'status': 'sent'});
        if (o.path == '/auth/otp/verify') return (200, _auth(isNew: false));
        return err(404, 'NOT_FOUND', 'x');
      });
      final ch = OtpChallenge.fromJson(_emailChallenge(debug: '482916'));
      phone(t, height: 4400);
      await t.pumpWidget(host(OtpScreen(challenge: ch, register: true), _guest(a, MemoryTokenStorage())));
      await fonts(t);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('BƯỚC 1/3 · TẠO TÀI KHOẢN'), findsOneWidget);
      expect(find.text('Xác nhận email'), findsOneWidget);
      await settle(t, 2600);
      await t.tap(find.byKey(const Key('otp_demo_chip')));
      await t.pump(const Duration(seconds: 1));
      await _land(t);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Email này đã có tài khoản, bạn đã được đăng nhập.'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('ROUTE /home'), findsOneWidget);
      await unmount(t);
    });
  });

  group('otp screen (email)', () {
    Future<void> pumpOtp(WidgetTester t, ScriptedAdapter a, OtpChallenge ch, {_FakeMail? mail}) async {
      phone(t, height: 4400);
      await t.pumpWidget(host(OtpScreen(challenge: ch), _guest(a, MemoryTokenStorage(), mail: mail)));
      await fonts(t);
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('masked email, 5:00 expiry, resend after resend_after_s, open mail, Đổi email; demo code signs in', (t) async {
      final mail = _FakeMail();
      final a = ScriptedAdapter((o) {
        if (o.path == '/auth/otp/ec1/status') return (200, {'status': 'sent'});
        if (o.path == '/auth/otp/resend') return (200, _emailChallenge(resendAfter: 60, debug: '482916', ttl: const Duration(minutes: 5, milliseconds: 900)));
        if (o.path == '/auth/otp/verify') return (200, _auth());
        return err(404, 'NOT_FOUND', 'x');
      });
      final ch = OtpChallenge.fromJson(_emailChallenge(resendAfter: 5, debug: '482916', ttl: const Duration(minutes: 5, milliseconds: 600)));
      await pumpOtp(t, a, ch, mail: mail);
      expect(find.text('ki•••@gmail.com'), findsOneWidget);
      expect(find.text('Đổi email'), findsOneWidget);
      expect(find.text('Mã 6 số qua email'), findsOneWidget);
      expect(find.text('Gửi lại qua Zalo'), findsNothing);
      expect(find.text('05:00'), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('otp_autofill'))).autofillHints, contains(AutofillHints.oneTimeCode));
      expect(t.widget<RallyButton>(find.byKey(const Key('otp_resend'))).onPressed, isNull);

      await _seconds(t, 3);
      expect(find.text('04:57'), findsOneWidget);
      expect(a.to('GET', '/auth/otp/ec1/status'), hasLength(1));
      expect(find.text('Thư đã gửi, thường tới trong vài giây'), findsOneWidget);
      await _seconds(t, 3);
      expect(a.to('GET', '/auth/otp/ec1/status'), hasLength(1)); // `sent` is final: polling stops
      expect(t.widget<RallyButton>(find.byKey(const Key('otp_resend'))).onPressed, isNotNull);

      await t.tap(find.byKey(const Key('otp_open_mail')));
      await t.pump();
      expect(mail.opened, 1);

      await t.tap(find.byKey(const Key('otp_resend')));
      await _land(t);
      await settle(t, 300);
      expect(a.to('POST', '/auth/otp/resend').single.data, {'challenge_id': 'ec1'});
      expect(find.text('Đã gửi lại mã qua email'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget); // expiry restarts with the new code
      expect(t.widget<RallyButton>(find.byKey(const Key('otp_resend'))).onPressed, isNull);

      await settle(t, 2600);
      await t.tap(find.byKey(const Key('otp_demo_chip')));
      await t.pump(const Duration(seconds: 1));
      await _land(t);
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 1));
      expect(a.to('POST', '/auth/otp/verify').single.data, {'challenge_id': 'ec1', 'code': '482916', 'device': _dev});
      expect(find.text('ROUTE /onboarding/profile'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('spam hint after 30 s; delivery_failed suggests Google / Facebook; polling stops after 60 s', (t) async {
      var status = 'queued';
      final a = ScriptedAdapter((o) => o.path == '/auth/otp/ec1/status' ? (200, {'delivery_status': status}) : err(404, 'NOT_FOUND', 'x'));
      await pumpOtp(t, a, OtpChallenge.fromJson(_emailChallenge()));
      expect(find.text('Đang gửi thư…'), findsOneWidget);
      await _seconds(t, 29);
      expect(find.byKey(const Key('otp_spam_hint')), findsNothing);
      await _seconds(t, 1);
      expect(find.text('Chưa thấy thư? Kiểm tra mục Spam / Quảng cáo.'), findsOneWidget);
      expect(a.to('GET', '/auth/otp/ec1/status'), hasLength(10));

      status = 'delivery_failed';
      await _seconds(t, 3);
      expect(find.byKey(const Key('otp_delivery_failed')), findsOneWidget);
      expect(find.text('Không gửi được email'), findsOneWidget);
      expect(find.textContaining('Chưa gửi được mã tới ki•••@gmail.com'), findsOneWidget);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Tiếp tục với Facebook'), findsOneWidget);
      expect(find.byKey(const Key('otp_spam_hint')), findsNothing);
      await unmount(t);
    });

    testWidgets('polling gives up after 60 s while still queued', (t) async {
      final a = ScriptedAdapter((o) => o.path == '/auth/otp/ec1/status' ? (200, {'status': 'queued'}) : err(404, 'NOT_FOUND', 'x'));
      await pumpOtp(t, a, OtpChallenge.fromJson(_emailChallenge()));
      await _seconds(t, 75);
      expect(a.to('GET', '/auth/otp/ec1/status'), hasLength(20));
      await unmount(t);
    });
  });

  group('sign-in methods screen', () {
    Future<void> pumpScreen(WidgetTester t, List<Object> overrides) async {
      phone(t, height: 5200);
      await t.pumpWidget(host(const SignInMethodsScreen(), overrides));
      await t.pump();
      await _land(t);
      await fonts(t);
      await settle(t, 1200);
    }

    testWidgets('lists identities, offers the missing ones; phone only when enabled', (t) async {
      final a = ScriptedAdapter(
        (o) => o.path == '/me/identities'
            ? (200, [_identity('i-e', 'email', 'ki•••@gmail.com'), _identity('i-g', 'google', 'kiet@gmail.com')])
            : err(404, 'NOT_FOUND', 'x'),
      );
      await pumpScreen(t, _member(a));
      expect(find.byKey(const Key('identity_email')), findsOneWidget);
      expect(find.byKey(const Key('identity_google')), findsOneWidget);
      expect(find.textContaining('Liên kết 01/11/2026'), findsNWidgets(2));
      expect(find.byKey(const Key('link_facebook')), findsOneWidget);
      expect(find.byKey(const Key('link_google')), findsNothing);
      expect(find.byKey(const Key('link_email')), findsNothing);
      expect(find.byKey(const Key('link_phone')), findsNothing);
      await unmount(t);

      await pumpScreen(t, _member(a, methods: 'email,google,facebook,phone'));
      expect(find.byKey(const Key('link_phone')), findsOneWidget);
      await unmount(t);
    });

    testWidgets('link Facebook → POST /me/identities; IDENTITY_IN_USE on Google shows the reason', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/me/identities') return (200, [_identity('i-e', 'email', 'ki•••@gmail.com')]);
        if (o.method == 'POST' && o.path == '/me/identities') {
          final p = (o.data as Map)['provider'];
          if (p == 'google') return err(409, 'IDENTITY_IN_USE', 'in use');
          return (201, [_identity('i-e', 'email', 'ki•••@gmail.com'), _identity('i-f', 'facebook', 'Kiệt')]);
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await pumpScreen(t, _member(a));
      await t.tap(find.byKey(const Key('link_facebook')));
      await _land(t);
      await settle(t, 600);
      expect(a.to('POST', '/me/identities').single.data, {'provider': 'facebook', 'token': 'fb-access'});
      expect(find.byKey(const Key('identity_facebook')), findsOneWidget);
      expect(find.text('Đã liên kết Facebook'), findsOneWidget);

      await settle(t, 3000);
      await t.tap(find.byKey(const Key('link_google')));
      await _land(t);
      await settle(t, 600);
      expect(find.text('Cách đăng nhập này đã gắn với một tài khoản SmashClub khác. Đăng nhập tài khoản đó và gỡ trước.'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('link email: email → OTP (link_email) → demo code → POST /me/identities {provider:"email"}', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/me/identities') return (200, [_identity('i-g', 'google', 'kiet@gmail.com')]);
        if (o.path == '/auth/otp/request') return (200, _emailChallenge(id: 'le1', debug: '135790'));
        if (o.method == 'POST' && o.path == '/me/identities') {
          return (201, [_identity('i-g', 'google', 'kiet@gmail.com'), _identity('i-e', 'email', 'ki•••@gmail.com')]);
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await pumpScreen(t, _member(a));
      await t.tap(find.byKey(const Key('link_email')));
      await settle(t, 800);
      expect(find.text('Liên kết email'), findsOneWidget);
      await t.enterText(find.byKey(const Key('link_input')), 'Kiet@Gmail.com');
      await settle(t, 200);
      await t.tap(find.byKey(const Key('link_send')));
      await _land(t);
      await settle(t, 400);
      final req = a.to('POST', '/auth/otp/request').single.data as Map;
      expect((req['email'], req['purpose']), ('kiet@gmail.com', 'link_email'));
      expect(find.text('Nhập mã 6 số đã gửi tới ki•••@gmail.com'), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('link_code'))).autofillHints, contains(AutofillHints.oneTimeCode));
      await t.tap(find.byKey(const Key('link_demo_code')));
      await _land(t);
      await settle(t, 800);
      expect(a.to('POST', '/me/identities').single.data, {'provider': 'email', 'challenge_id': 'le1', 'code': '135790'});
      expect(find.byKey(const Key('identity_email')), findsOneWidget);
      expect(find.text('Đã liên kết Email'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('unlink: confirm → STEP_UP_REQUIRED → email step-up ("Mã đã gửi tới ki•••@gmail.com") → DELETE with token', (t) async {
      var gets = 0;
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/me/identities') {
          return (200, [_identity('i-e', 'email', 'ki•••@gmail.com'), if (gets++ == 0) _identity('i-g', 'google', 'kiet@gmail.com')]);
        }
        if (o.method == 'DELETE' && o.path == '/me/identities/i-g') {
          return o.headers['X-Step-Up-Token'] == 'tok-1' ? (204, null) : err(403, 'STEP_UP_REQUIRED', 'Cần xác thực lại', {'purpose': 'identity.unlink'});
        }
        if (o.path == '/me/step-up') {
          return (201, {'challenge_id': 'su1', 'channel': 'email', 'masked_email': 'ki•••@gmail.com', 'resend_after_s': 60, 'debug_code': '246810'});
        }
        if (o.path == '/me/step-up/su1:complete') return (200, {'step_up_token': 'tok-1'});
        return err(404, 'NOT_FOUND', 'x');
      });
      await pumpScreen(t, _member(a));
      await t.tap(find.byKey(const Key('unlink_google')));
      await settle(t, 800);
      expect(find.text('Gỡ Google?'), findsOneWidget);
      await t.tap(find.byKey(const Key('unlink_confirm')));
      await _land(t);
      await settle(t, 800);
      await _land(t);
      await settle(t, 400);
      expect((a.to('POST', '/me/step-up').single.data as Map)['purpose'], 'identity.unlink');
      expect(find.text('Mã đã gửi tới ki•••@gmail.com'), findsOneWidget);
      await t.tap(find.text('Mã demo: 246810'));
      await _land(t);
      await settle(t, 600);
      await _land(t);
      await settle(t, 600);
      final dels = a.to('DELETE', '/me/identities/i-g').toList();
      expect(dels, hasLength(2));
      expect(dels.last.headers['X-Step-Up-Token'], 'tok-1');
      expect(find.byKey(const Key('identity_google')), findsNothing);
      expect(find.text('Đã gỡ Google'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('LAST_IDENTITY is explained; STEP_UP_CHANNEL_REQUIRED points to this screen', (t) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/me/identities') return (200, [_identity('i-e', 'email', 'ki•••@gmail.com'), _identity('i-f', 'facebook', 'Kiệt')]);
        if (o.method == 'DELETE' && o.path == '/me/identities/i-e') return err(409, 'LAST_IDENTITY', 'last');
        if (o.method == 'DELETE' && o.path == '/me/identities/i-f') return err(403, 'STEP_UP_REQUIRED', 'step', {'purpose': 'identity.unlink'});
        if (o.path == '/me/step-up') return err(409, 'STEP_UP_CHANNEL_REQUIRED', 'no channel');
        return err(404, 'NOT_FOUND', 'x');
      });
      await pumpScreen(t, _member(a));
      await t.tap(find.byKey(const Key('unlink_email')));
      await settle(t, 800);
      await t.tap(find.byKey(const Key('unlink_confirm')));
      await _land(t);
      await settle(t, 600);
      expect(find.text('Không gỡ được cách đăng nhập cuối cùng. Thêm một cách khác trước rồi gỡ.'), findsOneWidget);

      await t.tap(find.byKey(const Key('unlink_facebook')));
      await settle(t, 800);
      await t.tap(find.byKey(const Key('unlink_confirm')));
      await _land(t);
      await settle(t, 800);
      await _land(t);
      await settle(t, 400);
      expect(find.text('Tài khoản chưa có email hay số điện thoại để nhận mã xác thực. Thêm phương thức đăng nhập rồi thử lại.'), findsOneWidget);
      await t.tap(find.byKey(const Key('step-up-add-method')));
      await settle(t, 800);
      expect(find.text('ROUTE $signInMethodsRoute'), findsOneWidget);
      await unmount(t);
    });
  });
}
