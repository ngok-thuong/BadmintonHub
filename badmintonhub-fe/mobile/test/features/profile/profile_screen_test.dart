// Cá nhân (/me), F02 UC-02-01 on the real API (T-2): the screen used to show the prototype's Tuấn Kiệt to everyone.
import 'package:badminton_hub/features/profile/presentation/profile_screen.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../club/club_test_utils.dart' show myClubJson;
import '../sessions/harness.dart';
import 'profile_fixtures.dart';

Reply _live(RequestOptions o, {Map<String, dynamic>? me, Map<String, dynamic>? stats, bool played = true, List<Map<String, dynamic>>? clubs}) {
  final items =
      clubs ??
      [
        {...myClubJson(id: 'c2', name: 'CLB Hà Đông', role: 'treasurer', primary: true, pending: 3), 'role_label': 'Thủ quỹ'},
        myClubJson(id: 'c1', name: 'Kèo Trưa Q1', role: 'member', primary: false),
      ];
  return switch (o.path) {
    '/me' => (200, me ?? meJson()),
    '/me/stats' => (200, stats ?? statsJson()),
    '/me/rating-events' => (200, played ? eventsPage(DateTime.now()) : page(const [])),
    '/me/clubs' => (200, {'primary_club_id': items.isEmpty ? null : 'c2', 'total': items.length, 'managed': 1, 'joined': 1, 'items': items}),
    '/me/club-requests' => (200, {'join_requests': <Object>[], 'invitations': <Object>[]}),
    _ => (404, null),
  };
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await settle(tester);
}

void main() {
  testWidgets('signed in: hero, Elo trend, month stats, clubs and admin block are mine', (tester) async {
    final a = ScriptedAdapter(_live);
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a)));
    await settle(tester);

    // Hero: GET /me + my role in the primary club.
    expect(find.text('Trần Thu Hà'), findsOneWidget);
    expect(find.text('Bạc I'), findsOneWidget);
    expect(find.text('Thủ quỹ · Hà Đông'), findsOneWidget);
    expect(find.text('Tham gia 06/2025'), findsOneWidget);
    expect(find.text('Trận T${DateTime.now().month}'), findsOneWidget);
    expect(find.textContaining('50 Elo', findRichText: true), findsOneWidget);
    for (final sample in ['Tuấn Kiệt', 'Vàng II', 'Ban chuyên môn · Smashers Q7', 'Tham gia 03/2024']) {
      expect(find.text(sample), findsNothing, reason: sample);
    }

    // Elo over 30 days: 1.223 → 1.250.
    await _scrollTo(tester, find.byKey(const Key('profile_elo_card')));
    expect(find.text('+27 Elo'), findsOneWidget);
    expect(find.text('từ 1.223'), findsOneWidget);
    expect(a.hits('GET', '/me/rating-events').single.queryParameters.keys, containsAll(['since', 'limit']));

    // Month stats (BR-02-07): 6 / 3, +3,0 per match, partner and venue.
    await _scrollTo(tester, find.text('Đồng đội ăn ý'));
    expect(find.text('Thống kê tháng ${DateTime.now().month}'), findsOneWidget);
    expect(find.text('+3,0'), findsOneWidget);
    expect(find.text('cao nhất +16 (12/11)'), findsOneWidget);
    expect(find.text('Ngọc Mai'), findsOneWidget);
    expect(find.text('thắng 3/4 trận'), findsOneWidget);
    expect(find.text('Sân Hoà Bình'), findsOneWidget);
    expect(find.text('5 buổi'), findsOneWidget);
    expect(find.text('Minh Quân'), findsNothing);

    // The sample badges are not mine: hidden until the API serves badges.
    expect(find.text('Huy hiệu'), findsNothing);

    // Clubs and the admin block point at real club ids.
    await _scrollTo(tester, find.byKey(const Key('profile_admin')));
    expect(find.text('CLB Hà Đông'), findsOneWidget);
    expect(find.text('Kèo Trưa Q1'), findsOneWidget);
    expect(find.text('3 yêu cầu tham gia đang chờ'), findsOneWidget);
    await tester.tap(find.text('Thành viên & phân quyền'));
    await settle(tester);
    expect(find.text('ROUTE /clubs/c2/members'), findsOneWidget);
    expect(a.calls.where((c) => c.path.contains('smashers-q7')), isEmpty);
    await teardownScreen(tester);
  });

  testWidgets('new player: provisional chip, empty stats, "find a club" CTA, no admin block', (tester) async {
    final a = ScriptedAdapter(
      (o) => _live(
        o,
        me: meJson(name: 'Lê An', rating: 1200, tier: 'Bạc II', provisionalLeft: 3),
        stats: statsJson(matches: 0, wins: 0, delta: 0, streak: 0, venue: false),
        played: false,
        clubs: const [],
      ),
    );
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.text('Tạm · còn 3 trận'), findsOneWidget); // UC-02-01 A1
    await _scrollTo(tester, find.byKey(const Key('profile_elo_card')));
    expect(find.text('Chưa đổi'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const Key('profile_stats_empty'))); // A2
    expect(find.text('Chơi trận xếp hạng đầu tiên để có thống kê.'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const Key('profile_no_club'))); // A3
    expect(find.byKey(const Key('profile_admin')), findsNothing);
    await tester.tap(find.text('Tìm CLB'));
    await settle(tester);
    expect(find.text('ROUTE /discover/clubs'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('a plain member has no "Quản trị CLB" block', (tester) async {
    final a = ScriptedAdapter(
      (o) => _live(
        o,
        clubs: [myClubJson(id: 'c1', name: 'Kèo Trưa Q1', role: 'member', primary: true, pending: 0)],
      ),
    );
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a)));
    await settle(tester);
    await _scrollTo(tester, find.text('Kèo Trưa Q1'));
    expect(find.text('Quản trị CLB'), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('GET /me fails → error with retry, never the sample profile', (tester) async {
    var fail = true;
    final a = ScriptedAdapter((o) => fail && o.path == '/me' ? (-1, null) : _live(o));
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('profile_error')), findsOneWidget);
    expect(find.text('1.420'), findsNothing);
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.text('Trần Thu Hà'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('signed out: the CANON preview (Tuấn Kiệt, badges), no HTTP', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Tuấn Kiệt'), findsOneWidget);
    expect(find.text('Vàng II'), findsOneWidget);
    expect(find.text('Ban chuyên môn · Smashers Q7'), findsOneWidget);
    expect(find.text('Trận T11'), findsOneWidget);
    await _scrollTo(tester, find.text('Huy hiệu'));
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });
}
