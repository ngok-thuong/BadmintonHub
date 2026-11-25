import 'dart:async';

import 'package:badminton_hub/core/network/device_info.dart';
import 'package:badminton_hub/core/push/push_providers.dart';
import 'package:badminton_hub/core/push/push_service.dart';
import 'package:badminton_hub/core/router/app_router.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/sessions/harness.dart';
import '../realtime/fake_ws.dart';

class FakePush implements PushService {
  FakePush({this.available = true, this.tokenValue = 'fcm-1', this.granted = true, this.initial});
  @override
  bool available;
  String? tokenValue;
  bool granted;
  PushMessage? initial;
  int permissionAsks = 0;
  bool inited = false;
  final refresh = StreamController<String>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();

  @override
  Future<void> init() async => inited = true;
  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return granted;
  }

  @override
  Future<String?> token() async => tokenValue;
  @override
  Stream<String> get onTokenRefresh => refresh.stream;
  @override
  Stream<PushMessage> get onOpened => opened.stream;
  @override
  Future<PushMessage?> initialMessage() async => initial;
  @override
  Stream<PushMessage> get onForeground => const Stream.empty();
}

GoRouter testRouter() => GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/home', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/clubs/:id/fund/topup', builder: (_, _) => const SizedBox()),
    GoRoute(path: '/notifications', builder: (_, _) => const SizedBox()),
  ],
);

({ProviderContainer c, ScriptedAdapter a, GoRouter router}) rig(FakePush push, {bool signedIn = true}) {
  final a = ScriptedAdapter((o) => (200, <String, dynamic>{}));
  final router = testRouter();
  final c = ProviderContainer(
    overrides: [
      ...apiOverrides(a, signedIn: signedIn),
      pushServiceProvider.overrideWithValue(push),
      appRouterProvider.overrideWithValue(router),
      deviceIdentityProvider.overrideWith((ref) => DeviceIdentity(installationId: 'inst-1', platform: 'android')),
    ],
  );
  addTearDown(c.dispose);
  c.read(pushControllerProvider);
  return (c: c, a: a, router: router);
}

/// Top of the stack: `currentConfiguration.uri` only reports the base location, not routes pushed on top.
/// Waits (real time) until [cond] holds or [max] passes; fixed sleeps are flaky on a cold, loaded isolate.
Future<void> until(bool Function() cond, {Duration max = const Duration(seconds: 3)}) async {
  final end = DateTime.now().add(max);
  while (!cond() && DateTime.now().isBefore(end)) {
    await pause(10);
  }
}

String loc(GoRouter r) => r.routerDelegate.currentConfiguration.last.matchedLocation;

void main() {
  test('signed in: the push token is registered once via PUT /me/devices/{installation_id}', () async {
    final push = FakePush();
    final r = rig(push);
    await until(() => r.a.hits('PUT', '/me/devices/inst-1').isNotEmpty);
    await pause(60); // a second (duplicate) registration would land here
    final puts = r.a.hits('PUT', '/me/devices/inst-1');
    expect(puts, hasLength(1));
    expect((puts.single.data as Map)['push_token'], 'fcm-1');
    expect((puts.single.data as Map).containsKey('installation_id'), isFalse);
    expect(push.permissionAsks, 0, reason: 'no permission prompt at launch (UC-11-01 A4)');
  });

  test('token rotation re-registers the new token', () async {
    final push = FakePush();
    final r = rig(push);
    await until(() => r.a.hits('PUT', '/me/devices/inst-1').isNotEmpty);
    push.tokenValue = 'fcm-2';
    push.refresh.add('fcm-2');
    await until(() => r.a.hits('PUT', '/me/devices/inst-1').length >= 2);
    final tokens = r.a.hits('PUT', '/me/devices/inst-1').map((o) => (o.data as Map)['push_token']).toList();
    expect(tokens, ['fcm-1', 'fcm-2']);
  });

  test('no Firebase config (unavailable) or signed out → nothing is sent, nothing throws', () async {
    final r1 = rig(FakePush(available: false));
    await pause(60);
    expect(r1.a.calls, isEmpty);
    final r2 = rig(FakePush(), signedIn: false);
    await pause(60);
    expect(r2.a.calls, isEmpty);
  });

  test('NoopPushService is inert', () async {
    const n = NoopPushService();
    await n.init();
    expect(n.available, isFalse);
    expect(await n.token(), isNull);
    expect(await n.requestPermission(), isFalse);
    expect(await n.initialMessage(), isNull);
    expect(fcmEnabled, isFalse, reason: 'FCM is opt-in via --dart-define so tests/web never load Firebase');
    expect(buildPushService(), isA<NoopPushService>());
  });

  test('enable() asks permission, then registers', () async {
    final push = FakePush(tokenValue: null);
    final r = rig(push);
    await until(() => push.inited);
    await pause(40);
    expect(r.a.hits('PUT', '/me/devices/inst-1'), isEmpty);
    push.tokenValue = 'fcm-9';
    expect(await r.c.read(pushControllerProvider).enable(), isTrue);
    expect(push.permissionAsks, 1);
    expect((r.a.hits('PUT', '/me/devices/inst-1').single.data as Map)['push_token'], 'fcm-9');
  });

  Future<void> mount(WidgetTester tester, ProviderContainer c, GoRouter router) async {
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp.router(routerConfig: router)));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('tap on a push: marks it read and opens the allow-listed route on top of /home', (tester) async {
    final push = FakePush();
    final r = rig(push);
    await mount(tester, r.c, r.router);
    push.opened.add(const PushMessage(notificationId: 'n1', route: '/clubs/c1/fund/topup'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(loc(r.router), '/clubs/c1/fund/topup');
    expect(r.a.hits('POST', '/me/notifications/n1:read'), hasLength(1));
    r.router.pop();
    await tester.pump(const Duration(milliseconds: 100));
    expect(loc(r.router), '/home', reason: 'back lands on the root tab (BR-11-27)');
  });

  testWidgets('tap with a route outside the allow-list opens /notifications', (tester) async {
    final push = FakePush();
    final r = rig(push);
    await mount(tester, r.c, r.router);
    push.opened.add(const PushMessage(route: 'https://evil.example/x'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(loc(r.router), '/notifications');
  });

  testWidgets('app launched from a push while signed out: the route waits for sign-in (BR-11-27)', (tester) async {
    final push = FakePush(initial: const PushMessage(notificationId: 'n2', route: '/clubs/c1/fund/topup'));
    final a = ScriptedAdapter((o) => (200, <String, dynamic>{}));
    final router = testRouter();
    final c = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_SwitchableAuth.new),
        dioProvider.overrideWithValue(dioWith(a)),
        pushServiceProvider.overrideWithValue(push),
        appRouterProvider.overrideWithValue(router),
        deviceIdentityProvider.overrideWith((ref) => DeviceIdentity(installationId: 'inst-1', platform: 'android')),
      ],
    );
    addTearDown(c.dispose);
    c.read(pushControllerProvider);
    await mount(tester, c, router);
    await tester.pump(const Duration(milliseconds: 100));
    expect(loc(router), '/splash');
    (c.read(authControllerProvider.notifier) as _SwitchableAuth).signIn();
    await tester.pump(const Duration(milliseconds: 100));
    expect(loc(router), '/clubs/c1/fund/topup');
  });
}

class _SwitchableAuth extends FakeAuth {
  _SwitchableAuth() : super(false);
  void signIn() => state = const AuthState(AuthStatus.signedIn, testUser);
}
