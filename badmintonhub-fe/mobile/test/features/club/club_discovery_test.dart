// P0-5: a new user without an invite code finds a club (GET /clubs/search, GET /clubs/suggestions) and joins it
// without a code (/discover/clubs/:id → POST /clubs/{id}/join-requests).
import 'package:badminton_hub/features/club/presentation/club_discover_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_join_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'club_test_utils.dart';

Map<String, dynamic> _result(String id, String name, {String mode = 'open', int score = 92, bool member = false}) => {
  'id': id,
  'name': name,
  'slug': id,
  'monogram': 'TĐ',
  'color': null,
  'area_code': 'hcm_thu_duc',
  'member_count': 42,
  'avg_elo': 1430,
  'join_mode': mode,
  'schedules': [scheduleJson(6, '19:30')],
  'home_venue': {'id': 'v1', 'name': 'Sân Thủ Đức', 'address': '1 Võ Văn Ngân'},
  'elo_min': null,
  'elo_max': null,
  'distance_m': null,
  'match_score': score,
  'match_reasons': ['elo', 'slot'],
  'is_member': member,
};

Map<String, dynamic> _public({String mode = 'open'}) => {
  'id': clubId,
  'name': 'Badminton Thủ Đức Club',
  'slug': 'thu-duc',
  'monogram': 'TĐ',
  'color': null,
  'description': 'Giao lưu tối Thứ 6',
  'home_venue': {'id': 'v1', 'name': 'Sân Thủ Đức', 'address': '1 Võ Văn Ngân'},
  'join_mode': mode,
  'join_questions': <String>[],
  'monthly_dues': 0,
  'avg_elo': 1430,
  'elo_min': null,
  'elo_max': null,
  'member_count': 42,
  'sessions_per_week': 1,
  'schedules': [scheduleJson(6, '19:30')],
  'chairman_name': 'Đức Thịnh',
  'is_member': false,
};

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Tìm CLB signed in: results from GET /clubs/search, filters → query, tap → /discover/clubs/:id', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/search') {
        if (o.queryParameters['mode'] == 'open') return (200, {'items': [_result('c1', 'Badminton Thủ Đức Club')], 'next_cursor': null});
        if (o.queryParameters['q'] == 'zzz') return (200, {'items': <Object>[], 'next_cursor': null});
        return (
          200,
          {
            'items': [_result('c1', 'Badminton Thủ Đức Club'), _result('c2', 'Cầu Lông Nữ Q3', mode: 'approval', score: 61), _result('c3', 'Hội IT SG', score: 40, member: true)],
            'next_cursor': null,
          },
        );
      }
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const ClubDiscoverScreen(), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Tìm CLB quanh bạn sắp ra mắt'), findsNothing);
    expect(find.text('Badminton Thủ Đức Club'), findsOneWidget);
    expect(find.text('Cầu Lông Nữ Q3'), findsOneWidget);
    expect(find.text('Đã là thành viên'), findsOneWidget);
    expect(find.text('3 CLB'), findsOneWidget);
    expect(find.text('Gần tôi'), findsNothing); // no location flow yet (UC-03-03 A2)

    await t.ensureVisible(find.text('Mở tự do'));
    await settle(t, 400);
    await t.tap(find.text('Mở tự do'));
    await settle(t, 1200);
    expect(a.calls.where((o) => o.path == '/clubs/search' && o.queryParameters['mode'] == 'open'), isNotEmpty);
    expect(find.text('Cầu Lông Nữ Q3'), findsNothing);
    await t.tap(find.text('Mở tự do'));
    await settle(t, 800);

    await t.enterText(find.byType(TextField).first, 'zzz');
    await settle(t, 1200); // debounce 350 ms
    expect(a.calls.where((o) => o.queryParameters['q'] == 'zzz'), isNotEmpty);
    expect(find.text('Không có CLB phù hợp'), findsOneWidget);
    await t.tap(find.text('Bỏ lọc'));
    await settle(t, 1200);

    await t.tap(find.text('Badminton Thủ Đức Club'));
    await settle(t, 800);
    expect(find.text('ROUTE /discover/clubs/c1'), findsOneWidget);
    await unmount(t);
  });

  testWidgets('/discover/clubs/:id, open club: GET public → "Tham gia ngay" → POST /clubs/{id}/join-requests', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/public') return (200, _public());
      if (o.method == 'POST' && o.path == '/clubs/$clubId/join-requests') return (201, {'result': 'joined', 'member_id': 'm9'});
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const ClubJoinScreen.byId(clubId: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Badminton Thủ Đức Club'), findsWidgets);
    expect(a.calls.where((o) => o.path.startsWith('/invites')), isEmpty);
    await t.tap(find.text('Tham gia ngay'));
    await settle(t, 2500);
    expect(a.to('POST', '/clubs/$clubId/join-requests'), hasLength(1));
    expect(find.text('Bạn đã là thành viên'), findsOneWidget);
    await unmount(t);
  });

  testWidgets('/discover/clubs/:id, approval club: message → POST join-requests → sent', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/public') return (200, _public(mode: 'approval'));
      if (o.method == 'POST' && o.path == '/clubs/$clubId/join-requests') return (201, {'result': 'requested', 'request': joinRequestJson()});
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const ClubJoinScreen.byId(clubId: clubId), signedIn(a)));
    await settle(t, 1500);
    await t.enterText(find.byKey(const ValueKey('join-message')), 'Em chơi đôi nam tối Thứ 6');
    await t.tap(find.text('Gửi yêu cầu tham gia').last);
    await settle(t, 1500);
    expect(a.to('POST', '/clubs/$clubId/join-requests').single.data['message'], 'Em chơi đôi nam tối Thứ 6');
    expect(find.text('Đã gửi yêu cầu'), findsOneWidget);
    await unmount(t);
  });

  testWidgets('/discover/clubs/:id for a club that went invite-only → "không còn hiện" state', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) => err(403, 'CLUB_INVITE_ONLY', 'CLB chỉ nhận thành viên qua lời mời.'));
    await t.pumpWidget(host(const ClubJoinScreen.byId(clubId: clubId), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('CLB không còn hiện trong tìm kiếm'), findsOneWidget);
    await unmount(t);
  });
}
