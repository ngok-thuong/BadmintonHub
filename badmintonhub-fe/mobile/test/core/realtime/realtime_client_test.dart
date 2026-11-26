import 'package:badminton_hub/core/realtime/realtime_client.dart';
import 'package:badminton_hub/core/realtime/realtime_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_ws.dart';

RealtimeClient make(FakeWsServer s, {String? Function()? token, Future<void> Function()? refresh, Duration ping = const Duration(seconds: 25), Duration throttled = const Duration(seconds: 60)}) => RealtimeClient(
  uri: Uri.parse('ws://h/api/v1/ws'),
  token: token ?? () => 'tok1',
  refreshToken: refresh,
  connector: s.connect,
  backoff: (_) => const Duration(milliseconds: 10),
  pingEvery: ping,
  throttledDelay: throttled,
);

void main() {
  test('realtimeUri maps http(s) base to ws(s) …/ws', () {
    expect(realtimeUri('http://10.0.2.2:8011/api/v1').toString(), 'ws://10.0.2.2:8011/api/v1/ws');
    expect(realtimeUri('https://api.x.vn/api/v1/').toString(), 'wss://api.x.vn/api/v1/ws');
  });

  test('first frame is auth with the token (never in the URL), then channel subs', () async {
    final s = FakeWsServer();
    final c = make(s);
    c.subscribe('user:u1', (_) {});
    c.connect();
    await pause();
    expect(s.last.sent.first, {'type': 'auth', 'token': 'tok1'});
    expect(s.last.sent[1], {'type': 'sub', 'channel': 'user:u1'});
    expect(s.uris.single.query, isEmpty);
    expect(c.isOpen, isTrue);
    await c.dispose();
  });

  test('subscribe while open sends sub once per channel; unsub only when the last listener leaves', () async {
    final s = FakeWsServer();
    final c = make(s)..connect();
    await pause();
    final a = c.subscribe('club:c1:fund', (_) {});
    final b = c.subscribe('club:c1:fund', (_) {});
    expect(s.last.framesOf('sub'), hasLength(1));
    a();
    expect(s.last.framesOf('unsub'), isEmpty);
    b();
    b(); // idempotent
    expect(s.last.framesOf('unsub'), hasLength(1));
    expect(c.channels, isEmpty);
    await c.dispose();
  });

  test('events are routed by channel and normalised (event | type, data | payload); control frames are dropped', () async {
    final s = FakeWsServer();
    final c = make(s)..connect();
    await pause();
    final got = <RealtimeEvent>[];
    c.subscribe('user:u1', got.add);
    s.last.push({'channel': 'user:u1', 'event': 'notification.created', 'data': {'id': 'n1'}});
    s.last.push({'channel': 'user:u1', 'type': 'unread_count', 'payload': {'total': 3}});
    s.last.push({'channel': 'other', 'event': 'x', 'data': {}});
    s.last.push({'type': 'pong'});
    s.last.push('not json');
    await pause();
    expect(got.map((e) => e.event), ['notification.created', 'unread_count']);
    expect(got[1].data['total'], 3);
    await c.dispose();
  });

  test('server drop → reconnect with backoff, token re-read, subs replayed, reconnected fires once', () async {
    final s = FakeWsServer();
    var tok = 'old';
    final c = make(s, token: () => tok)..connect();
    c.subscribe('user:u1', (_) {});
    await pause();
    var reconnects = 0;
    c.reconnected.listen((_) => reconnects++);
    tok = 'new';
    s.last.drop();
    await pause(80);
    expect(s.conns, hasLength(2));
    expect(s.conns[1].sent.first, {'type': 'auth', 'token': 'new'});
    expect(s.conns[1].framesOf('sub').single['channel'], 'user:u1');
    expect(reconnects, 1);
    await c.dispose();
  });

  test('failed connects back off and keep trying; backoff attempts grow', () async {
    final s = FakeWsServer()..failNext = 2;
    final attempts = <int>[];
    final c = RealtimeClient(
      uri: Uri.parse('ws://h/ws'),
      token: () => 't',
      connector: s.connect,
      backoff: (a) {
        attempts.add(a);
        return const Duration(milliseconds: 5);
      },
    )..connect();
    await pause(100);
    expect(s.uris.length, 3);
    expect(attempts, [0, 1]);
    expect(c.isOpen, isTrue);
    await c.dispose();
  });

  test('defaultBackoff doubles to a 30 s cap', () {
    int secs(int a) => defaultBackoff(a).inSeconds;
    expect([for (var i = 0; i < 8; i++) secs(i)], [1, 2, 4, 8, 16, 30, 30, 30]);
  });

  test('unauthorised close refreshes the token before reconnecting', () async {
    final s = FakeWsServer();
    var tok = 'stale';
    var refreshed = 0;
    final c = make(s, token: () => tok, refresh: () async {
      refreshed++;
      tok = 'fresh';
    })..connect();
    await pause();
    s.last.drop(code: 4401);
    await pause(80);
    expect(refreshed, 1);
    expect(s.conns[1].sent.first['token'], 'fresh');
    await c.dispose();
  });

  test('4429 (too many sockets / frames) waits throttledDelay before reconnecting', () async {
    final s = FakeWsServer();
    final c = make(s, throttled: const Duration(milliseconds: 300))..connect();
    await pause();
    s.last.drop(code: 4429);
    await pause(100);
    expect(s.conns, hasLength(1), reason: 'no immediate reconnect after a throttle close');
    expect(c.status.value, RealtimeStatus.backoff);
    await pause(350);
    expect(s.conns, hasLength(2));
    await c.dispose();
  });

  test('ping goes out every interval while open and stops after disconnect', () async {
    final s = FakeWsServer();
    final c = make(s, ping: const Duration(milliseconds: 20))..connect();
    await pause(110);
    final n = s.last.framesOf('ping').length;
    expect(n, greaterThanOrEqualTo(3));
    await c.disconnect();
    await pause(60);
    expect(s.last.framesOf('ping').length, n);
    expect(s.last.closed, isTrue);
    expect(c.status.value, RealtimeStatus.idle);
  });

  test('server-denied channel is surfaced on `denied`', () async {
    final s = FakeWsServer();
    final c = make(s)..connect();
    await pause();
    final denied = <String>[];
    c.denied.listen(denied.add);
    s.last.push({'type': 'sub_error', 'channel': 'club:c1:fund', 'code': 'PERMISSION_DENIED'});
    await pause();
    expect(denied, ['club:c1:fund']);
    await c.dispose();
  });

  test('no token (signed out) → never connects', () async {
    final s = FakeWsServer();
    final c = make(s, token: () => null)..connect();
    await pause();
    expect(s.uris, isEmpty);
    expect(c.status.value, RealtimeStatus.idle);
    await c.dispose();
  });
}
