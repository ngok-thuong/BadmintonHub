import 'package:badminton_hub/features/home/presentation/home_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';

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
}
