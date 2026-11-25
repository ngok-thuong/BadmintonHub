// J1 screens on the API (signed in): match setup → match live → result sheet (confirm) → leaderboard.
import 'package:badminton_hub/core/format.dart';
import 'package:badminton_hub/features/club/presentation/leaderboard_screen.dart';
import 'package:badminton_hub/features/matches/data/live_scorer.dart';
import 'package:badminton_hub/features/matches/presentation/match_live_screen.dart';
import 'package:badminton_hub/features/matches/presentation/match_setup_screen.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/realtime/fake_ws.dart';
import '../sessions/harness.dart';
import 'match_fixtures.dart';

Map<String, dynamic> _body(RequestOptions o) => Map<String, dynamic>.from(o.data as Map);

/// The auto-pairing button sits at the end of the page; scroll it clear of the bottom action bar first.
Future<void> tapAuto(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Ghép cặp tự động'), 300);
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Ghép cặp tự động'));
}

void main() {
  group('match setup (signed in)', () {
    Reply routes(RequestOptions o) {
      if (o.method == 'GET' && o.path == '/sessions/s1') return (200, sessionJson(detail: true));
      if (o.method == 'GET' && o.path == '/sessions/s1/bench') return (200, benchFixture());
      if (o.method == 'POST' && o.path == '/sessions/s1/pairing/suggest') {
        return (
          200,
          {
            'event_type': 'MD',
            'mode': 'balanced',
            'seed': 1,
            'team_a': [benchFixture()[0], benchFixture()[1]],
            'team_b': [benchFixture()[2], benchFixture()[3]],
            'preview': eloPreviewJson(),
          },
        );
      }
      if (o.method == 'POST' && o.path == '/sessions/s1/matches') return (201, matchJson(status: 'scheduled'));
      return (404, null);
    }

    testWidgets('bench from the API, auto pairing from the server, Bắt đầu creates the match and opens live', (tester) async {
      final a = ScriptedAdapter(routes);
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 's1'), apiOverrides(a)));
      await settle(tester, frames: 12);
      expect(a.hits('GET', '/sessions/s1/bench'), hasLength(1));
      expect(find.text('SÂN 1 · ĐỘI HÌNH'), findsOneWidget);
      expect(find.text('BUỔI ${fmtWeekdayShort(DateTime.now().add(const Duration(hours: 3))).toUpperCase()}'), findsNothing);
      await tester.scrollUntilVisible(find.text('Bích Phương'), 300);
      expect(find.text('Minh Quân'), findsWidgets);

      await tapAuto(tester);
      await settle(tester, frames: 12);
      final suggest = a.hits('POST', '/sessions/s1/pairing/suggest').single;
      expect(_body(suggest)['event_type'], 'MD');
      expect(_body(suggest)['mode'], 'balanced');

      await tester.tap(find.text('Bắt đầu trận & ghi điểm'));
      await settle(tester, frames: 12);
      final create = a.hits('POST', '/sessions/s1/matches').single;
      expect(create.headers['Idempotency-Key'], isNotEmpty);
      expect(_body(create)['team_a'], [uTK, uMQ]);
      expect(_body(create)['team_b'], [uVD, uHN]);
      expect(_body(create)['event_type'], 'MD');
      expect(_body(create)['is_ranked'], true);
      expect(_body(create)['court_label'], 'Sân 1');
      expect(find.text('ROUTE /matches/m1/live'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('pairing refused by the server → its message in a toast, nothing created', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/sessions/s1/pairing/suggest') return err(422, 'NOT_ENOUGH_PLAYERS', 'Mới có 1 nữ check-in, cần 4 người cho đôi nữ.');
        return routes(o);
      });
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 's1'), apiOverrides(a)));
      await settle(tester, frames: 12);
      await tapAuto(tester);
      await settle(tester);
      expect(find.text('Mới có 1 nữ check-in, cần 4 người cho đôi nữ.'), findsOneWidget);
      expect(a.hits('POST', '/sessions/s1/matches'), isEmpty);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });

    testWidgets('bench load error → retry card', (tester) async {
      final a = ScriptedAdapter((o) => o.path == '/sessions/s1/bench' ? err(403, 'FORBIDDEN', 'Bạn không có quyền tạo trận.') : routes(o));
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      expect(find.byKey(const Key('sessions_error')), findsOneWidget);
      expect(find.text('Bạn không có quyền tạo trận.'), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  group('match live (signed in)', () {
    testWidgets('scheduled → start; +1 Đội A is shown at once and posted as seq 1', (tester) async {
      var status = 'scheduled';
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson(status: status));
        if (o.method == 'POST' && o.path == '/matches/m1/start') {
          status = 'live';
          return (200, matchJson());
        }
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
        if (o.method == 'POST' && o.path == '/matches/m1/events') return (200, ackJson([1]));
        return (404, null);
      });
      final ws = FakeWsServer();
      final store = MemoryOutboxStore();
      await pumpHost(
        tester,
        hostScreen(const MatchLiveScreen(id: 'm1'), [...apiOverrides(a), ...realtimeOverrides(ws), outboxStoreProvider.overrideWithValue(store)]),
      );
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 12);
      expect(a.hits('POST', '/matches/m1/start'), hasLength(1));
      expect(find.text('Sân 3 · Trực tiếp'), findsOneWidget);
      expect(find.text('Văn Đức'), findsWidgets);

      await tester.tap(find.bySemanticsLabel(RegExp(r'^\+1 Đội A')));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 10);
      final post = a.hits('POST', '/matches/m1/events').single;
      final ev = ((post.data as Map)['events'] as List).single as Map;
      expect(ev['seq'], 1);
      expect(ev['kind'], 'point');
      expect(ev['team'], 'A');
      expect(await store.load('m1'), isEmpty);
      expect(ws.last.framesOf('sub').map((f) => f['channel']), contains('match:m1'));
      await teardownScreen(tester);
    });

    testWidgets('offline: the tap still scores and the screen says how many points wait for sync', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson());
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
        if (o.method == 'POST' && o.path == '/matches/m1/events') return (-1, null);
        return (404, null);
      });
      final store = MemoryOutboxStore();
      await pumpHost(
        tester,
        hostScreen(const MatchLiveScreen(id: 'm1'), [...apiOverrides(a), ...realtimeOverrides(FakeWsServer()), outboxStoreProvider.overrideWithValue(store)]),
      );
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 12);
      await tester.tap(find.bySemanticsLabel(RegExp(r'^\+1 Đội A')));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 10);
      expect(find.text('Đang offline · 1 điểm chờ đồng bộ'), findsOneWidget);
      expect((await tester.runAsync(() => store.load('m1')))!.single.seq, 1);
      await teardownScreen(tester);
    });

    testWidgets('finished match: result sheet with expected Elo, "Xác nhận kết quả" confirms my team', (tester) async {
      var confirmed = false;
      final finished = [
        {'no': 1, 'a': 21, 'b': 0, 'w': 'A'},
        {'no': 2, 'a': 21, 'b': 0, 'w': 'A'},
      ];
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') {
          return (
            200,
            matchJson(
              status: 'finished',
              winner: 'A',
              lastSeq: 42,
              games: finished,
              confirmations: [
                if (confirmed)
                  {
                    'team': 'A',
                    'user_id': uTK,
                    'display_name': 'Tuấn Kiệt',
                    'method': 'tap',
                    'decision': 'confirm',
                    'note': null,
                    'created_at': iso(DateTime.now()),
                  },
              ],
            ),
          );
        }
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, [for (var i = 1; i <= 42; i++) eventJson(i, 'point', team: 'A')]);
        if (o.method == 'POST' && o.path == '/matches/m1/confirmations') {
          confirmed = true;
          return (200, matchJson(status: 'finished', winner: 'A', games: finished));
        }
        return (404, null);
      });
      await pumpHost(
        tester,
        hostScreen(const MatchLiveScreen(id: 'm1'), [
          ...apiOverrides(a),
          ...realtimeOverrides(FakeWsServer()),
          outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
        ]),
      );
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 20);
      expect(find.text('Đội A thắng 2–0'), findsWidgets);
      expect(find.text('Elo dự kiến · tính khi hai đội xác nhận'), findsOneWidget);
      expect(find.text('+18'), findsWidgets);
      expect(find.text('−18'), findsWidgets);
      await tester.tap(find.text('Xác nhận kết quả'));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 12);
      final post = a.hits('POST', '/matches/m1/confirmations').single;
      expect(_body(post), {'team': 'A', 'decision': 'confirm', 'method': 'tap'});
      expect(find.textContaining('Tuấn Kiệt đã xác nhận (đội A)'), findsOneWidget);
      expect(find.text('Xem BXH'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });
  });

  testWidgets('leaderboard (signed in): rows, my position and ladder come from GET /clubs/{id}/leaderboard', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/c1/leaderboard') return (200, leaderboardJson());
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const LeaderboardScreen(id: 'c1'), [...apiOverrides(a), ...realtimeOverrides(FakeWsServer())]));
    await tester.runAsync(() => pause(30));
    await settle(tester, frames: 16);
    expect(a.hits('GET', '/clubs/c1/leaderboard').single.queryParameters['period'], 'month');
    expect(find.text('Tháng 11/2026'), findsOneWidget);
    expect(find.text('Tuấn Kiệt'), findsWidgets);
    expect(find.text('1.438'), findsWidgets);
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    await tester.scrollUntilVisible(find.text('Vàng I → Bạch Kim III'), 400, scrollable: page);
    expect(find.text('Vàng I → Bạch Kim III'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Mùa'), -400, scrollable: page);
    await tester.tap(find.text('Mùa'));
    await settle(tester);
    expect(a.hits('GET', '/clubs/c1/leaderboard').map((o) => o.queryParameters['period']), contains('season'));
    await teardownScreen(tester);
  });
}
