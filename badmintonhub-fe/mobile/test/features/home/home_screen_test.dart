import 'package:badminton_hub/features/home/presentation/home_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../club/club_test_utils.dart' show myClubJson;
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
}
