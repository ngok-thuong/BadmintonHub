// Q-4: the week calendar kicker names the right month. Q-5: "Quỹ CLB" on the club overview reads the real fund
// (GET /clubs/{id}/fund, same source as the Home card) instead of "—".
import 'package:badminton_hub/features/club/presentation/club_overview_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/calendar_screen.dart' show weekMonthOf;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'club_test_utils.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('weekMonthOf: today in the week → its month; otherwise the Thursday month', () {
    final mon = DateTime(2026, 11, 30); // week 30/11 – 06/12
    expect(weekMonthOf(mon, DateTime(2026, 12, 1)), DateTime(2026, 12));
    expect(weekMonthOf(mon, DateTime(2026, 11, 30, 21)), DateTime(2026, 11)); // still Monday 30/11
    expect(weekMonthOf(mon, DateTime(2026, 11, 20)), DateTime(2026, 12)); // browsing ahead: Thu 03/12
    expect(weekMonthOf(DateTime(2026, 10, 26), DateTime(2026, 12, 1)), DateTime(2026, 10)); // Thu 29/10
    expect(weekMonthOf(DateTime(2026, 12, 28), DateTime(2026, 12, 1)), DateTime(2026, 12)); // Thu 31/12
    expect(weekMonthOf(DateTime(2027, 1, 25), DateTime(2026, 12, 1)), DateTime(2027, 1)); // Thu 28/01
  });

  testWidgets('club overview (Ban chuyên môn): Quỹ CLB = balance from GET /clubs/{id}/fund', (t) async {
    phone(t, height: 12000);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId') return (200, clubJson(permissions: const ['club.view', 'fund.view', 'members.invite'], role: 'pro_committee'));
      if (o.path == '/clubs/$clubId/fund') {
        return (200, {'id': 'f1', 'club_id': clubId, 'balance': 3600000, 'available': 3200000, 'held': 400000, 'caps': <String, dynamic>{}, 'me': <String, dynamic>{}});
      }
      if (o.path == '/clubs/$clubId/sessions') return (200, <Object>[]);
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const ClubOverviewScreen(id: clubId), signedIn(a)));
    await settle(t, 3000);
    expect(a.to('GET', '/clubs/$clubId/fund'), isNotEmpty);
    expect(find.textContaining('3.600.000'), findsOneWidget);
    await unmount(t);
  });
}
