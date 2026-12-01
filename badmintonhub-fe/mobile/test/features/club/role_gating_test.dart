// Q-3 / P0-6: screens follow the caller's permissions (F04 §2.2, `GET /clubs/{id}` → `me.permissions`). A role
// without a permission never calls the endpoint that needs it (no 403) and does not see the tab / button.
import 'package:badminton_hub/features/admin/presentation/security_log_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_invite_screen.dart';
import 'package:badminton_hub/features/club/presentation/members_screen.dart';
import 'package:badminton_hub/features/sessions/data/session_api.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'club_test_utils.dart';

// Ban chuyên môn: invite yes; approve / audit / roles no.
const _proCommittee = ['club.view', 'members.view', 'members.invite', 'session.create', 'fund.view'];
// Thành viên: nothing administrative.
const _member = ['club.view', 'members.view', 'session.register', 'fund.view', 'fund.topup'];

Reply Function(RequestOptions) _api(List<String> perms) => (o) {
  if (o.path == '/clubs/$clubId') return (200, clubJson(permissions: perms, role: 'pro_committee'));
  if (o.path == '/clubs/$clubId/members') {
    return (
      200,
      {
        'items': [memberJson('m1', 'Minh Hoàng', role: 'chairman', rating: 1612), memberJson('m2', 'Tuấn Kiệt', me: true)],
        'next_cursor': null,
      },
    );
  }
  if (o.path == '/clubs/$clubId/members/stats') {
    return (
      200,
      {
        'total': 2,
        'by_role': {'chairman': 1, 'member': 1},
        'restricted': 0,
        'pending_join_requests': null,
        'member_limit': {'plan': 'free', 'limit': 20, 'count': 2, 'exceeded': false},
      },
    );
  }
  return err(403, 'PERMISSION_DENIED', 'Bạn không có quyền thực hiện thao tác này.');
};

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Thành viên as Ban chuyên môn: no join-requests call, no "Chờ duyệt" tab, no security-log link', (t) async {
    phone(t);
    final a = ScriptedAdapter(_api(_proCommittee));
    await t.pumpWidget(host(const MembersScreen(id: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Minh Hoàng'), findsOneWidget);
    expect(a.to('GET', '/clubs/$clubId/join-requests'), isEmpty);
    expect(find.text('Chờ duyệt'), findsNothing);
    expect(find.text('Nhật ký bảo mật', findRichText: true), findsNothing);
    expect(find.byTooltip('Mời thành viên'), findsOneWidget); // members.invite is held
    expect(a.calls.where((o) => o.path.contains('audit')), isEmpty);
    await unmount(t);
  });

  testWidgets('Thành viên as a plain member: no invite button either', (t) async {
    phone(t);
    final a = ScriptedAdapter(_api(_member));
    await t.pumpWidget(host(const MembersScreen(id: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.byTooltip('Mời thành viên'), findsNothing);
    expect(a.to('GET', '/clubs/$clubId/join-requests'), isEmpty);
    await unmount(t);
  });

  testWidgets('Nhật ký bảo mật without audit.view → "no access", no audit-logs call, no export bar', (t) async {
    phone(t);
    final a = ScriptedAdapter(_api(_proCommittee));
    await t.pumpWidget(host(const SecurityLogScreen(id: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Bạn chưa có quyền xem mục này'), findsOneWidget);
    expect(find.text('Thử lại'), findsNothing);
    expect(find.text('Xuất báo cáo kiểm toán (PDF)'), findsNothing);
    expect(a.calls.where((o) => o.path.contains('audit-logs')), isEmpty);
    await unmount(t);
  });

  testWidgets('Mời vào CLB without members.invite → "no access", no GET /invite', (t) async {
    phone(t);
    final a = ScriptedAdapter(_api(_member));
    await t.pumpWidget(host(const ClubInviteScreen(id: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Bạn chưa có quyền xem mục này'), findsOneWidget);
    expect(a.to('GET', '/clubs/$clubId/invite'), isEmpty);
    await unmount(t);
  });

  test('Tạo buổi host picker keeps only clubs with can_create_session (treasurer excluded)', () async {
    final a = ScriptedAdapter(
      (o) => (
        200,
        {
          'items': [
            {...myClubJson(id: 'c1', name: 'Smashers'), 'role': 'treasurer', 'can_create_session': false},
            {...myClubJson(id: 'c2', name: 'Phú Mỹ Hưng'), 'can_create_session': true},
          ],
        },
      ),
    );
    final c = ProviderContainer(overrides: signedIn(a).cast());
    addTearDown(c.dispose);
    final clubs = await c.read(sessionRepositoryProvider).managedClubs();
    expect(clubs.map((x) => x.name), ['Phú Mỹ Hưng']);
  });
}
