// Widget tests for the club screens in signed-in mode (faked HTTP) + one preview smoke test.
import 'dart:async';

import 'package:badminton_hub/features/club/presentation/club_create_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_invite_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_join_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_overview_screen.dart';
import 'package:badminton_hub/features/club/presentation/clubs_screen.dart';
import 'package:badminton_hub/features/club/presentation/members_screen.dart';
import 'package:badminton_hub/features/club/presentation/widgets/club_async.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'club_test_utils.dart';

Map<String, dynamic> _previewJson({bool open = false, bool member = false, bool pending = false}) => {
  'code': 'HD7K2Q',
  'target_type': 'club',
  'status': 'active',
  'inviter': {'name': 'Minh Hoàng', 'role': 'chairman'},
  'me': {'is_member': member, 'pending_request': pending, 'rating': 1385},
  'club': {
    'id': clubId,
    'name': 'CLB Cầu Lông Hà Đông',
    'monogram': 'HĐ',
    'color': '#1F4FFF',
    'area_code': null,
    'join_mode': open ? 'open' : 'approval',
    'requires_approval': !open,
    'member_count': 12,
    'elo_avg': 1350,
  },
};

Map<String, dynamic> _publicJson() => {
  'id': clubId,
  'name': 'CLB Cầu Lông Hà Đông',
  'slug': 'ha-dong',
  'monogram': 'HĐ',
  'color': '#1F4FFF',
  'description': 'Đánh đôi buổi tối',
  'home_venue': {'id': 'v1', 'name': 'Sân Hà Đông', 'address': '1 Quang Trung'},
  'join_mode': 'approval',
  'join_questions': ['Bạn chơi được tối nào?'],
  'monthly_dues': 100000,
  'avg_elo': 1350,
  'elo_min': null,
  'elo_max': null,
  'member_count': 12,
  'sessions_per_week': 2,
  'schedules': [scheduleJson(2, '19:30')],
  'chairman_name': 'Minh Hoàng',
  'is_member': false,
};

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('CLB của tôi', () {
    testWidgets('loading skeleton → my clubs from GET /me/clubs; long-press sets the primary club', (t) async {
      phone(t);
      final gate = Completer<void>();
      final a = ScriptedAdapter((o) async {
        if (o.path == '/me/clubs') {
          await gate.future;
          return (
            200,
            {
              'items': [myClubJson(primary: false), myClubJson(id: 'c2', name: 'Kèo Trưa Q1', role: 'member', primary: false)],
              'joined': 1,
              'managed': 1,
              'primary_club_id': null,
              'total': 2,
            },
          );
        }
        if (o.path == '/me/club-requests') return (200, {'join_requests': <Object>[], 'invitations': <Object>[]});
        if (o.path == '/me/primary-club') return (200, {'items': <Object>[], 'joined': 0, 'managed': 0, 'primary_club_id': clubId, 'total': 0});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubsScreen(), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      gate.complete();
      await settle(t);
      expect(find.byType(ClubSkeleton), findsNothing);
      expect(find.text('CLB Cầu Lông Hà Đông'), findsOneWidget);
      expect(find.text('2 yêu cầu'), findsNothing); // count + label are separate texts
      expect(find.text('Bạn đang ở 2 CLB'), findsOneWidget);

      await t.longPress(find.text('CLB Cầu Lông Hà Đông'));
      await settle(t, 600);
      expect(a.to('PUT', '/me/primary-club').single.data, {'club_id': clubId});
      await unmount(t);
    });

    testWidgets('error → message + retry → data', (t) async {
      phone(t);
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/me/clubs') {
          return fail
              ? err(503, 'SERVICE_UNAVAILABLE', 'Máy chủ đang bảo trì.')
              : (
                  200,
                  {
                    'items': [myClubJson()],
                    'joined': 0,
                    'managed': 1,
                    'primary_club_id': clubId,
                    'total': 1,
                  },
                );
        }
        if (o.path == '/me/club-requests') return (200, {'join_requests': <Object>[], 'invitations': <Object>[]});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubsScreen(), signedIn(a)));
      await settle(t);
      expect(find.text('Máy chủ đang bảo trì.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t);
      expect(find.text('CLB Cầu Lông Hà Đông'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('no club yet → empty state with create / enter code', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.path == '/me/clubs') return (200, {'items': <Object>[], 'joined': 0, 'managed': 0, 'primary_club_id': null, 'total': 0});
        return (200, {'join_requests': <Object>[], 'invitations': <Object>[]});
      });
      await t.pumpWidget(host(const ClubsScreen(), signedIn(a)));
      await settle(t);
      expect(find.text('Bạn chưa tham gia CLB nào'), findsOneWidget);
      await t.tap(find.text('Nhập mã mời'));
      await settle(t, 600);
      expect(find.text('ROUTE /scan'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('preview (signed out) still renders the CANON clubs without HTTP', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => err(500, 'X', 'no'));
      await t.pumpWidget(host(const ClubsScreen(), signedOut(a)));
      await settle(t);
      expect(find.text('CLB Smashers Q7'), findsOneWidget);
      expect(a.calls, isEmpty);
      await unmount(t);
    });
  });

  group('Tổng quan CLB', () {
    testWidgets('GET /clubs/{id} → hero with schedule, avg Elo, admin rows from permissions', (t) async {
      phone(t, height: 12000); // the admin section sits below the fold of the lazy list
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.path == '/clubs/$clubId/invite') return (200, inviteJson());
        if (o.path == '/clubs/$clubId/join-requests') return (200, [joinRequestJson()]);
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubOverviewScreen(id: clubId), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 2000);
      expect(find.text('Cầu Lông Hà Đông'), findsOneWidget); // hero strips "CLB "
      expect(find.text('Sân Hà Đông · 1 Quang Trung'), findsOneWidget);
      expect(find.text('HD7K2Q'), findsOneWidget);
      expect(find.text('Lê Mai Trang · 1 yêu cầu đang chờ'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('error → retry', (t) async {
      phone(t);
      var n = 0;
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') {
          return n++ == 0 ? err(403, 'NOT_A_MEMBER', 'Bạn không phải thành viên CLB này.') : (200, clubJson(permissions: const []));
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubOverviewScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Bạn không phải thành viên CLB này.'), findsOneWidget);
      await t.tap(find.text('Thử lại'));
      await settle(t, 2000);
      expect(find.text('Cầu Lông Hà Đông'), findsOneWidget);
      expect(find.text('Quản trị'), findsNothing); // no admin permissions → no admin section rows
      await unmount(t);
    });
  });

  group('Thành viên', () {
    Reply membersApi(RequestOptions o) {
      if (o.path == '/clubs/$clubId') return (200, clubJson());
      if (o.path == '/clubs/$clubId/members') {
        return (
          200,
          {
            'items': [memberJson('m1', 'Minh Hoàng', role: 'chairman', rating: 1612), memberJson('m2', 'Văn Đức', me: true)],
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
            'pending_join_requests': 1,
            'member_limit': {'plan': 'free', 'limit': 20, 'count': 2, 'exceeded': false},
          },
        );
      }
      if (o.path == '/clubs/$clubId/join-requests') return (200, [joinRequestJson()]);
      if (o.path == '/clubs/$clubId/join-requests/jr-1:approve') {
        return (
          200,
          {
            'request': {...joinRequestJson(), 'status': 'approved'},
            'member_id': 'm3',
            'member_count': 3,
          },
        );
      }
      return err(404, 'NOT_FOUND', 'x');
    }

    testWidgets('directory + pending request; approve → POST …:approve → refresh', (t) async {
      phone(t);
      final a = ScriptedAdapter(membersApi);
      await t.pumpWidget(host(const MembersScreen(id: clubId), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 1500);
      expect(find.text('Minh Hoàng'), findsOneWidget);
      expect(find.text('Lê Mai Trang'), findsOneWidget);
      expect(find.text('“Cho em vào với ạ”'), findsOneWidget);
      await t.tap(find.text('Duyệt vào CLB'));
      await settle(t, 2500);
      expect(a.to('POST', '/clubs/$clubId/join-requests/jr-1:approve'), hasLength(1));
      expect(a.to('GET', '/clubs/$clubId/members').length, greaterThanOrEqualTo(2)); // re-read after the animation
      await unmount(t);
    });

    testWidgets('error → retry', (t) async {
      phone(t);
      var fail = true;
      final a = ScriptedAdapter((o) => o.path == '/clubs/$clubId/members' && fail ? err(500, 'INTERNAL', 'Lỗi máy chủ.') : membersApi(o));
      await t.pumpWidget(host(const MembersScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Lỗi máy chủ.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('Minh Hoàng'), findsOneWidget);
      await unmount(t);
    });
  });

  group('Trang đích /c/:code', () {
    testWidgets('approval club: preview → send request (Idempotency-Key + message + answers) → sent', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.path == '/invites/HD7K2Q') return (200, _previewJson());
        if (o.path == '/clubs/$clubId/public') return (200, _publicJson());
        if (o.path == '/invites/HD7K2Q/accept') return (200, {'result': 'requested', 'target_type': 'club', 'club_id': clubId, 'join_request_id': 'jr-1'});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubJoinScreen(code: 'hd7k2q'), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 1500);
      expect(find.text('CLB Cầu Lông Hà Đông'), findsOneWidget);
      expect(find.text('Bạn chơi được tối nào?'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('join-message')), 'Em chơi đôi nam 2 năm');
      await t.tap(find.text('Gửi yêu cầu tham gia').last);
      await settle(t, 1500);
      final call = a.to('POST', '/invites/HD7K2Q/accept').single;
      expect(call.headers['Idempotency-Key'], isNotEmpty);
      expect(call.data, {
        'message': 'Em chơi đôi nam 2 năm',
        'answers': [''],
      });
      expect(find.text('Đã gửi yêu cầu'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('JOIN_REQUEST_EXISTS → sent view; expired code → expired view', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.path == '/invites/HD7K2Q') return (200, _previewJson(open: true));
        if (o.path == '/clubs/$clubId/public') return (200, _publicJson());
        if (o.path == '/invites/HD7K2Q/accept') return err(409, 'JOIN_REQUEST_EXISTS', 'Bạn đã gửi yêu cầu vào CLB này.');
        if (o.path == '/invites/OLD111') return err(410, 'INVITE_EXPIRED', 'Mã đã hết hạn.', {'reason': 'expired'});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubJoinScreen(code: 'HD7K2Q'), signedIn(a)));
      await settle(t, 1500);
      await t.tap(find.text('Tham gia ngay'));
      await settle(t, 1500);
      expect(find.text('Đang chờ duyệt'), findsOneWidget);
      await unmount(t);

      await t.pumpWidget(host(const ClubJoinScreen(code: 'OLD111'), signedIn(a)));
      await settle(t, 1500);
      expect(find.text('Mã mời đã hết hạn'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('preview error → retry', (t) async {
      phone(t);
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/invites/HD7K2Q') return fail ? err(429, 'RATE_LIMITED', 'Bạn thử quá nhiều lần, đợi một chút.') : (200, _previewJson(member: true));
        if (o.path == '/clubs/$clubId/public') return (200, _publicJson());
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubJoinScreen(code: 'HD7K2Q'), signedIn(a)));
      await settle(t);
      expect(find.text('Bạn thử quá nhiều lần, đợi một chút.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('Bạn đã là thành viên'), findsOneWidget);
      await t.tap(find.text('Vào CLB'));
      await settle(t, 600);
      expect(find.text('ROUTE /clubs/$clubId'), findsOneWidget);
      await unmount(t);
    });
  });

  group('Tạo CLB', () {
    testWidgets('3 steps → POST /clubs with Idempotency-Key → invite page of the new club', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs') {
          return (
            201,
            {
              ...clubJson(),
              'invite': {'id': 'inv-1', 'code': 'HD7K2Q', 'expires_at': null, 'requires_approval': true},
            },
          );
        }
        if (o.path == '/venues') {
          return (
            200,
            {
              'items': [
                {
                  'id': '33333333-3333-3333-3333-333333333333',
                  'name': 'Sân Hà Đông',
                  'address': '1 Quang Trung',
                  'district_code': 'hn_ha_dong',
                  'lat': 10.74,
                  'lng': 106.72,
                  'price_regular': 80000,
                  'price_peak': 120000,
                  'court_count': 4,
                  'distance_m': 900,
                },
              ],
              'next_cursor': null,
            },
          );
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubCreateScreen(), signedIn(a)));
      await settle(t);
      await t.enterText(find.byType(TextField).first, 'CLB Cầu Lông Hà Đông');
      await t.pump();
      await t.tap(find.text('Tiếp tục'));
      await settle(t);
      // Step 2: district chips read names (codes are sent), venues come from GET /venues, not the CANON list.
      expect(find.text('Quận 7'), findsOneWidget);
      expect(find.text('Sân Hà Đông'), findsOneWidget);
      expect(find.text('Sân Cầu Lông Tân Phong'), findsNothing);
      await t.tap(find.text('Bình Thạnh'));
      await settle(t, 400);
      await t.tap(find.text('Tiếp tục'));
      await settle(t);
      await t.tap(find.text('Tạo CLB'));
      await settle(t, 2600);
      final call = a.to('POST', '/clubs').single;
      expect(call.headers['Idempotency-Key'], isNotEmpty);
      final body = call.data as Map;
      expect(body['name'], 'CLB Cầu Lông Hà Đông');
      expect(body['join_mode'], 'approval');
      expect(body['area_code'], 'hcm_binh_thanh');
      expect(body['home_venue_id'], '33333333-3333-3333-3333-333333333333');
      expect(body['schedules'], [
        {'weekday': 2, 'start_time': '19:30', 'venue_id': '33333333-3333-3333-3333-333333333333'},
        {'weekday': 4, 'start_time': '19:30', 'venue_id': '33333333-3333-3333-3333-333333333333'},
      ]);
      expect(find.text('ROUTE /clubs/$clubId/invite'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('server rejection keeps the form and shows the message', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => err(422, 'VALIDATION_ERROR', 'Tên CLB đã được dùng.'));
      await t.pumpWidget(host(const ClubCreateScreen(), signedIn(a)));
      await settle(t);
      await t.enterText(find.byType(TextField).first, 'CLB Trùng Tên');
      await t.pump();
      await t.tap(find.text('Tiếp tục'));
      await settle(t);
      await t.tap(find.text('Tiếp tục'));
      await settle(t);
      await t.tap(find.text('Tạo CLB'));
      await settle(t, 1200);
      expect(find.text('Tên CLB đã được dùng.'), findsOneWidget);
      expect(find.text('Tạo CLB'), findsOneWidget);
      await unmount(t);
    });
  });

  group('Mời vào CLB', () {
    testWidgets('real code + link; regenerate → POST /invites/{id}:regenerate', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.path == '/clubs/$clubId/invite') return (200, inviteJson());
        if (o.path == '/invites/inv-1:regenerate') return (200, inviteJson(code: 'NEW234', id: 'inv-2', uses: 0));
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubInviteScreen(id: clubId), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 1500);
      expect(find.text('smashclub.app/c/HD7K2Q'), findsOneWidget);
      await t.tap(find.text('Mã mới'));
      await settle(t, 800);
      await t.tap(find.text('Tạo mã mới'));
      await settle(t, 1500);
      expect(a.to('POST', '/invites/inv-1:regenerate'), hasLength(1));
      expect(find.text('smashclub.app/c/NEW234'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('join mode change → PATCH /clubs/{id} with If-Match', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) {
        if (o.method == 'PATCH' && o.path == '/clubs/$clubId') {
          return o.headers['If-Match'] == '3' ? (200, {...clubJson(version: 4), 'join_mode': 'open'}) : err(412, 'VERSION_CONFLICT', 'stale');
        }
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.path == '/clubs/$clubId/invite') return (200, inviteJson());
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubInviteScreen(id: clubId), signedIn(a)));
      await settle(t, 1500);
      await t.tap(find.text('Mở').last);
      await settle(t, 1000);
      final call = a.to('PATCH', '/clubs/$clubId').single;
      expect(call.headers['If-Match'], '3');
      expect(call.data, {'join_mode': 'open', 'listed': true});
      await unmount(t);
    });

    testWidgets('error → retry', (t) async {
      phone(t);
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.path == '/clubs/$clubId/invite') return fail ? err(403, 'FORBIDDEN', 'Bạn không có quyền mời thành viên.') : (200, inviteJson());
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubInviteScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Bạn không có quyền mời thành viên.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('smashclub.app/c/HD7K2Q'), findsOneWidget);
      await unmount(t);
    });
  });
}
