// Hồ sơ người chơi (/players/:id), F02 UC-02-03 on the real API (T-2).
import 'package:badminton_hub/features/profile/presentation/player_screen.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';
import 'profile_fixtures.dart';

Reply _live(RequestOptions o, {Map<String, dynamic>? player, Map<String, dynamic>? h2h}) {
  final now = DateTime.now();
  return switch (o.path) {
    '/me' => (200, meJson()),
    '/me/sessions' => (200, <Object>[]),
    '/players/u-long' => (200, player ?? playerJson()),
    '/players/u-long/head-to-head' => (200, h2h ?? h2hJson()),
    // Their side of the same match: team A lost 0–2 (15–21, 19–21).
    '/players/u-long/matches' => (
      200,
      page([
        {...matchJson(team: 'A', won: false, delta: (player ?? playerJson())['elo'] == null ? null : -22), 'games_won': 0, 'games_lost': 2},
      ]),
    ),
    '/players/u-long/rating-events' => (
      200,
      {
        'items': [
          eventJson(at: now.subtract(const Duration(days: 3)), before: 1570, delta: -22),
          eventJson(at: now.subtract(const Duration(days: 40)), before: 1541, delta: 29),
        ],
        'next_cursor': null,
      },
    ),
    _ => (404, null),
  };
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await settle(tester);
}

void main() {
  testWidgets('signed in: profile, head-to-head, 90-day Elo and recent matches from the API', (tester) async {
    final a = ScriptedAdapter(_live);
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);

    expect(find.text('Hoàng Long'), findsWidgets);
    expect(find.text('Bạch Kim III'), findsWidgets);
    expect(find.text('#2 CLB'), findsOneWidget);
    expect(find.text('72% đường lên Bạch Kim II (1.567)'), findsOneWidget);
    expect(find.text('CLB Hà Đông · Ban chuyên môn'), findsOneWidget);
    expect(find.text('Tay trái'), findsOneWidget);
    expect(find.text('Đôi nam nữ'), findsOneWidget);
    for (final sample in ['Hải Nam', 'CLB Smashers Q7 · Thành viên · Tân Bình', 'Thích đập']) {
      expect(find.textContaining(sample), findsNothing, reason: sample);
    }

    // Year stats + peak Elo.
    await _scrollTo(tester, find.text('Trận 2026'));
    expect(find.text('26 thắng · 14 thua'), findsOneWidget);
    expect(find.text('65%'), findsOneWidget);
    expect(find.text('1.571'), findsOneWidget);

    // Head-to-head: 3 : 5, my win probability 15%, latest meeting seen from my side (I won 2–0).
    await _scrollTo(tester, find.byKey(const Key('player_h2h')));
    expect(find.text('8 lần chạm trán'), findsOneWidget);
    expect(find.text('Bạn 15%'), findsOneWidget);
    expect(find.text('Hoàng Long 85%'), findsOneWidget);
    expect(find.text('1.250 · bạn'), findsOneWidget);
    expect(find.text('Gần nhất 20/11 (Sân Hoà Bình): bạn thắng 2–0'), findsOneWidget);

    // 90 days: 1.541 → 1.548.
    await _scrollTo(tester, find.byKey(const Key('player_chart')));
    expect(find.text('+7 Elo'), findsOneWidget);
    expect(find.text('Từ 1.541 lên 1.548 · đỉnh 1.571'), findsOneWidget);

    // Recent matches from their side, with their partner and my team as opponents.
    await _scrollTo(tester, find.byKey(const Key('player_recent')));
    expect(find.text('Thua 0–2 · Đôi nam nữ'), findsOneWidget);
    expect(find.text('−22 Elo'), findsOneWidget);
    expect(find.text('Cùng Tường Vy vs Ngọc Mai & Thu Hà'), findsOneWidget);
    expect(find.textContaining('15–21, 19–21 · Sân Hoà Bình'), findsOneWidget);
    expect(find.text('Huy hiệu'), findsNothing);
    expect(a.hits('GET', '/players/u-long/matches').single.queryParameters['limit'], 4);
    await tester.tap(find.text('BXH'));
    await settle(tester);
    expect(find.text('ROUTE /clubs/c2/leaderboard'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('Elo hidden (BR-02-15): no Elo, tier, probability or chart; the win/loss count stays', (tester) async {
    final a = ScriptedAdapter((o) => _live(o, player: playerJson(elo: null), h2h: h2hJson(myPct: null, last: false)));
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('player_elo_hidden')), findsOneWidget);
    expect(find.text('Bạch Kim III'), findsNothing);
    expect(find.text('#2 CLB'), findsNothing);
    // Never asks for the Elo history it would be refused (403 ELO_HIDDEN).
    expect(a.hits('GET', '/players/u-long/rating-events'), isEmpty);
    await _scrollTo(tester, find.byKey(const Key('player_h2h')));
    expect(find.text('8 lần chạm trán'), findsOneWidget);
    expect(find.textContaining('Bạn 15%'), findsNothing);
    expect(find.textContaining('Xác suất thắng', findRichText: true), findsNothing);
    expect(find.byKey(const Key('player_chart')), findsNothing);
    await _scrollTo(tester, find.byKey(const Key('player_recent')));
    expect(find.text('Thua 0–2 · Đôi nam nữ'), findsOneWidget);
    expect(find.text('−22 Elo'), findsNothing);
    // The stranger shares no club with me: no leaderboard link.
    expect(find.text('BXH'), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('never met: "Chưa chạm trán" with the win probability only', (tester) async {
    final a = ScriptedAdapter((o) => _live(o, h2h: h2hJson(mine: 0, theirs: 0, last: false)));
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    await _scrollTo(tester, find.byKey(const Key('player_h2h')));
    expect(find.text('Chưa chạm trán'), findsOneWidget);
    expect(find.text('Bạn 15%'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('blocked / unknown player → the server message, no sample profile', (tester) async {
    final a = ScriptedAdapter((o) => o.path == '/me' ? (200, meJson()) : err(404, 'PLAYER_NOT_FOUND', 'Không tìm thấy người chơi.'));
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('player_error')), findsOneWidget);
    expect(find.text('Không tìm thấy người chơi.'), findsOneWidget);
    expect(find.text('Hải Nam'), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('my own id → "Mở tab Cá nhân"', (tester) async {
    final a = ScriptedAdapter((o) => _live(o, player: playerJson(me: true)));
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    expect(find.text('Đây là hồ sơ của bạn'), findsOneWidget);
    expect(a.hits('GET', '/players/u-long/head-to-head'), isEmpty);
    await tester.tap(find.text('Mở tab Cá nhân'));
    await settle(tester);
    expect(find.text('ROUTE /me'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('"Mời vào kèo" without an upcoming session explains itself', (tester) async {
    final a = ScriptedAdapter(_live);
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    await tester.tap(find.text('Mời vào kèo'));
    await tester.pump();
    expect(find.text('Bạn chưa có buổi sắp tới để mời'), findsOneWidget);
    expect(find.textContaining('ROUTE'), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('signed out: the CANON preview of Hải Nam, no HTTP', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'HN'), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Hải Nam'), findsWidgets);
    expect(find.text('#2 CLB'), findsOneWidget);
    expect(find.text('72% đường lên Bạch Kim II (1.567)'), findsOneWidget);
    expect(find.text('CLB Smashers Q7 · Thành viên · Tân Bình'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const Key('player_h2h')));
    expect(find.text('Bạn 32%'), findsOneWidget);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });
}
