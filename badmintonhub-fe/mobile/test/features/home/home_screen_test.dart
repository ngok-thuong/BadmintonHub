import 'package:badminton_hub/features/home/presentation/home_screen.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../club/club_test_utils.dart' show myClubJson;
import '../profile/profile_fixtures.dart';
import '../sessions/harness.dart';
import '../wallet/fund_fixtures.dart' show overviewJson;

void main() {
  testWidgets('signed out: CANON "tối nay" hero, no HTTP', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Giao lưu thường kỳ Thứ 5'), findsOneWidget);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });

  testWidgets('signed in: error → retry → next registered session', (tester) async {
    var fail = true;
    final a = ScriptedAdapter((o) {
      if (o.path == '/me/sessions') {
        return fail
            ? (-1, null)
            : (200, [sessionJson(title: 'Kèo Thứ 7 Hoà Bình', start: DateTime.now().add(const Duration(days: 2)), mine: regJson(slot: 2))]);
      }
      if (o.path == '/sessions/s1/registrations') return (200, [regJson(slot: 2), regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('sessions_error')), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.text('Kèo Thứ 7 Hoà Bình'), findsOneWidget);
    expect(find.text('BUỔI SẮP TỚI'), findsOneWidget);
    expect(a.hits('GET', '/me/sessions').last.queryParameters['filter'], 'registered');
    await teardownScreen(tester);
  });

  testWidgets('signed in: nothing upcoming → empty state with "Tìm kèo" / "Tạo buổi"', (tester) async {
    final a = ScriptedAdapter((o) => o.path == '/me/sessions' ? (200, <Object>[]) : (404, null));
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('home_no_session')), findsOneWidget);
    expect(find.text('Tìm kèo'), findsOneWidget);
    expect(find.text('Tạo buổi'), findsWidgets);
    await teardownScreen(tester);
  });

  testWidgets('signed out: fund pill shows the CANON preview fund', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.byKey(const Key('home_fund_pill')), findsOneWidget);
    expect(find.text('Quỹ CLB Smashers Q7'), findsOneWidget);
    await teardownScreen(tester);
  });

  // J4 entry point: the pill used to link to the prototype slug `smashers-q7`, which the API rejects (422).
  testWidgets('signed in: fund pill uses my primary club and its real fund; "Nạp" opens that club\'s top-up', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/me/sessions') return (200, <Object>[]);
      if (o.path == '/me/clubs') {
        return (200, {
          'primary_club_id': 'c2',
          'total': 2,
          'managed': 0,
          'joined': 2,
          'items': [myClubJson(id: 'c1', name: 'Kèo Trưa Q1', role: 'member', primary: false), myClubJson(id: 'c2', name: 'CLB Hà Đông', role: 'member', primary: true)],
        });
      }
      if (o.path == '/me/club-requests') return (200, {'join_requests': <Object>[], 'invitations': <Object>[]});
      if (o.path == '/clubs/c2/fund') return (200, overviewJson());
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('home_fund_pill')), findsOneWidget);
    expect(find.text('Quỹ CLB Hà Đông'), findsOneWidget);
    expect(a.hits('GET', '/clubs/c2/fund'), hasLength(1));
    expect(a.calls.where((c) => c.path.contains('smashers-q7')), isEmpty);
    await tester.tap(find.text('Nạp'));
    await settle(tester);
    expect(find.text('ROUTE /clubs/c2/fund/topup'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('signed in without a club: no fund pill', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/me/sessions') return (200, <Object>[]);
      if (o.path == '/me/clubs') return (200, {'primary_club_id': null, 'total': 0, 'managed': 0, 'joined': 0, 'items': <Object>[]});
      if (o.path == '/me/club-requests') return (200, {'join_requests': <Object>[], 'invitations': <Object>[]});
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('home_fund_pill')), findsNothing);
    await teardownScreen(tester);
  });

  // T-2: every block below used to be the prototype's Tuấn Kiệt whoever was signed in.
  group('signed in: my own numbers (T-2)', () {
    Reply live(RequestOptions o, {Map<String, dynamic>? me, Map<String, dynamic>? stats, bool played = true, bool clubs = true}) {
      final now = DateTime.now();
      return switch (o.path) {
        '/me/sessions' => (200, <Object>[]),
        '/me' => (200, me ?? meJson()),
        '/me/stats' => (200, stats ?? statsJson()),
        '/me/rating-events' => (200, played ? eventsPage(now) : page(const [])),
        '/me/matches' => (200, page(played ? [matchJson(at: now.subtract(const Duration(days: 1)))] : const [])),
        '/me/clubs' => (200, {
          'primary_club_id': clubs ? 'c2' : null,
          'total': clubs ? 1 : 0,
          'managed': 0,
          'joined': clubs ? 1 : 0,
          'items': clubs ? [myClubJson(id: 'c2', name: 'CLB Hà Đông', role: 'treasurer', primary: true)] : <Object>[],
        }),
        '/me/club-requests' => (200, {'join_requests': <Object>[], 'invitations': <Object>[]}),
        _ => (404, null),
      };
    }

    testWidgets('Elo card, monthly form, clubs and last match come from the API', (tester) async {
      final a = ScriptedAdapter(live);
      await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
      await settle(tester);

      // Elo card: GET /me + my role in the primary club; no trace of the sample player.
      expect(find.text('Bạc I'), findsOneWidget);
      expect(find.text('TH'), findsWidgets);
      expect(find.text('TK'), findsNothing);
      expect(find.textContaining('Hà Đông'), findsWidgets);
      expect(find.textContaining('Smashers'), findsNothing);
      expect(find.text('+22 hôm qua'), findsOneWidget);
      expect(find.textContaining('50 Elo', findRichText: true), findsOneWidget);

      // Monthly form: GET /me/stats?period=month.
      expect(a.hits('GET', '/me/stats').single.queryParameters['period'], 'month');
      expect(find.byKey(const Key('home_form_card')), findsOneWidget);
      expect(find.text('Phong độ tháng ${DateTime.now().month}'), findsOneWidget);
      expect(find.text('Hôm nay · 1.250'), findsOneWidget);
      expect(find.textContaining('· 1.223'), findsOneWidget);

      // Last match from my side (team B won 2–0: 21–15, 21–19).
      await tester.scrollUntilVisible(find.byKey(const Key('home_last_match')), 300, scrollable: find.byType(Scrollable).first);
      await settle(tester);
      expect(find.text('Đôi nam nữ · Xếp hạng'), findsOneWidget);
      expect(find.text('+22 Elo'), findsOneWidget);
      expect(find.textContaining('21–15', findRichText: true), findsOneWidget);
      expect(find.text('Thu Hà'), findsOneWidget);
      expect(find.text('Tuấn Kiệt'), findsNothing);
      expect(a.calls.where((c) => c.path.contains('smashers-q7')), isEmpty);
      await tester.tap(find.byKey(const Key('home_last_match')));
      await settle(tester);
      expect(find.text('ROUTE /clubs/c2/leaderboard'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('new player: no match yet → empty form, no last match, provisional chip', (tester) async {
      final a = ScriptedAdapter((o) => live(o, me: meJson(rating: 1200, tier: 'Bạc II', provisionalLeft: 5), stats: statsJson(matches: 0, wins: 0, delta: 0, streak: 0), played: false, clubs: false));
      await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
      await settle(tester);
      expect(find.text('Tạm · còn 5 trận'), findsOneWidget);
      expect(find.byKey(const Key('home_form_empty')), findsOneWidget);
      expect(find.byKey(const Key('home_last_match')), findsNothing);
      expect(find.textContaining('hôm qua'), findsNothing);
      // UC-02-01 A3: no club → only the "join" tile; "Ghi điểm" has nothing to open.
      await tester.tap(find.text('Ghi điểm'));
      await tester.pump();
      expect(find.text('Chưa có buổi nào để ghi điểm'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Tất cả (0)'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Gia nhập\nCLB mới'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('the API failing leaves the sample blocks out instead of showing someone else', (tester) async {
      final a = ScriptedAdapter((o) => o.path == '/me/sessions' ? (200, <Object>[]) : (500, null));
      await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a)));
      await settle(tester);
      expect(find.byKey(const Key('home_elo_card')), findsNothing);
      expect(find.byKey(const Key('home_form_card')), findsNothing);
      expect(find.text('1.420'), findsNothing);
      await teardownScreen(tester);
    });
  });

  testWidgets('signed out: the CANON preview still shows Tuấn Kiệt', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const HomeScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Vàng II'), findsOneWidget);
    expect(find.text('+18 hôm qua'), findsOneWidget);
    expect(find.text('Phong độ tháng 11'), findsOneWidget);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });
}
