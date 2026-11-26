// Member access (signed in): the treasurer limit card uses the club's finance policy, not the CANON threshold,
// and shows no sample expense requests when the API has none.
import 'package:badminton_hub/features/admin/presentation/member_access_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../club/club_test_utils.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('treasurer limit: dual-approval threshold from GET /clubs/{id}/finance-policy', (t) async {
    phone(t, height: 8000);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/members/$memberId/access') return (200, accessJson(role: 'treasurer', scope: {'approval_limit': 1000000}));
      if (o.path == '/clubs/$clubId/finance-policy') return (200, {'dual_approval_threshold': 3500000, 'monthly_dues': 120000});
      if (o.path == '/clubs/$clubId') return (200, clubJson());
      if (o.path == '/clubs/$clubId/members') return (200, {'items': <Object>[], 'next_cursor': null});
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const MemberAccessScreen(id: clubId, mid: memberId), signedIn(a)));
    await settle(t, 1500);
    await t.tap(find.text('Tài chính'));
    await fonts(t);
    await settle(t, 800);
    expect(a.to('GET', '/clubs/$clubId/finance-policy'), isNotEmpty);
    expect(find.textContaining('3.500.000 ₫', findRichText: true), findsWidgets);
    expect(find.text('Không có khoản nợ quỹ quá hạn'), findsOneWidget);
    expect(find.textContaining('tháng 11'), findsNothing);
    expect(find.text('ÁP VÀO YÊU CẦU ĐANG CHỜ'), findsNothing); // no pending expense requests from the API
    await unmount(t);
  });
}
