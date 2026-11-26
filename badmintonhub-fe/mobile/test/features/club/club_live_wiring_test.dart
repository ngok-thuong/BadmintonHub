// Signed-in users never see prototype data in the club / billing screens: real API data where the backend has it,
// an honest "sắp ra mắt" state where it does not (F09 feed, F12 Pro, club discovery). Signed out keeps the preview.
import 'package:badminton_hub/features/billing/presentation/paywall_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_discover_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_join_screen.dart';
import 'package:badminton_hub/features/club/presentation/club_overview_screen.dart';
import 'package:badminton_hub/features/club/presentation/feed_screen.dart';
import 'package:badminton_hub/features/club/presentation/post_create_screen.dart';
import 'package:badminton_hub/features/club/presentation/post_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'club_test_utils.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String();

Map<String, dynamic> _sessionJson(DateTime start) => {
  'id': 'ses-1',
  'club_id': clubId,
  'club_name': 'CLB Cầu Lông Hà Đông',
  'title': 'Giao lưu tối Thứ 5',
  'venue': {'id': 'v1', 'name': 'Sân Hà Đông', 'address': '1 Quang Trung', 'district_code': 'hcm_q7'},
  'courts': <Object>[],
  'start_at': _iso(start),
  'end_at': _iso(start.add(const Duration(hours: 2))),
  'capacity': 12,
  'slots_left': 4,
  'registered_count': 8,
  'cost_split': 'equal_checked_in',
  'est_fee_per_head': 60000,
  'status': 'open',
};

Map<String, dynamic> _lbRow(int rank, String id, String name, int rating) => {
  'rank': rank,
  'user_id': id,
  'display_name': name,
  'rating': rating,
  'tier_name': 'Vàng',
  'games': 6,
  'wins': 4,
  'losses': 2,
  'win_pct': 66,
  'delta': 12,
};

Map<String, dynamic> _leaderboardJson() => {
  'club_id': clubId,
  'period': 'month',
  'period_key': '2026-11',
  'items': [_lbRow(1, 'u-hy', 'Hải Yến', 1510), _lbRow(2, 'u-me', 'Mai Anh', 1402), _lbRow(3, 'u-qt', 'Quốc Trung', 1388)],
  'total': 3,
  'me': {'rank': 2, 'row': _lbRow(2, 'u-me', 'Mai Anh', 1402), 'rating': 1402, 'tier_name': 'Vàng', 'provisional': false},
};

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Bảng tin (F09 chưa có API)', () {
    testWidgets('signed in → "sắp ra mắt" under the real club name, no sample posts; tabs use the real id', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => o.path == '/clubs/$clubId' ? (200, clubJson()) : err(404, 'NOT_FOUND', 'x'));
      await t.pumpWidget(host(const FeedScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Bảng tin CLB sắp ra mắt'), findsOneWidget);
      expect(find.text('Sắp ra mắt'), findsOneWidget);
      expect(find.text('CLB CẦU LÔNG HÀ ĐÔNG'), findsOneWidget); // kicker from GET /clubs/{id}
      expect(find.textContaining('Giải nội bộ tháng 12', findRichText: true), findsNothing);
      expect(find.text('Viết bài'), findsNothing);
      await t.tap(find.text('Quỹ'));
      await settle(t, 600);
      expect(find.text('ROUTE /clubs/$clubId/fund'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('post detail and composer → "sắp ra mắt"; back leaves the sample slug alone', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x'));
      await t.pumpWidget(host(const PostDetailScreen(id: 'giai-thang-12'), signedIn(a)));
      await settle(t);
      expect(find.text('Bài viết chưa mở'), findsOneWidget);
      expect(find.textContaining('Giải nội bộ tháng 12', findRichText: true), findsNothing);
      await t.tap(find.text('Quay lại').last);
      await settle(t, 600);
      expect(find.text('ROUTE /clubs'), findsOneWidget);
      await unmount(t);

      await t.pumpWidget(host(const PostCreateScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Bảng tin CLB sắp ra mắt'), findsOneWidget);
      expect(find.text('Smashers Q7'), findsNothing);
      await t.tap(find.text('Quay lại').last);
      await settle(t, 600);
      expect(find.text('ROUTE /clubs/$clubId/feed'), findsOneWidget);
      await unmount(t);
    });
  });

  group('CLB Pro (F12 chưa có API)', () {
    testWidgets('signed in → "sắp ra mắt" with the real free-plan usage, no Google Play sheet', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => o.path == '/clubs/$clubId' ? (200, clubJson()) : err(404, 'NOT_FOUND', 'x'));
      await t.pumpWidget(host(const PaywallScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('CLB Pro sắp ra mắt'), findsOneWidget);
      expect(find.textContaining('Gói Miễn phí: 12/20 thành viên'), findsOneWidget);
      expect(find.text('Chủ nhiệm CLB Smashers Q7'), findsNothing);
      await t.tap(find.text('Về CLB'));
      await settle(t, 600);
      expect(find.text('ROUTE /clubs/$clubId'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('signed out → the prototype paywall', (t) async {
      phone(t);
      final a = ScriptedAdapter((o) => err(500, 'X', 'no'));
      await t.pumpWidget(host(const PaywallScreen(id: 'smashers-q7'), signedOut(a)));
      await settle(t);
      expect(find.text('CLB Pro sắp ra mắt'), findsNothing);
      expect(find.text('SMASHCLUB PRO'), findsOneWidget);
      expect(a.calls, isEmpty);
      await unmount(t);
    });
  });

  testWidgets('Tìm CLB signed in → invite-code entry + "sắp ra mắt", no CANON directory', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) => err(404, 'NOT_FOUND', 'x'));
    await t.pumpWidget(host(const ClubDiscoverScreen(), signedIn(a)));
    await settle(t);
    expect(find.text('Tìm CLB quanh bạn sắp ra mắt'), findsOneWidget);
    expect(find.text('CLB Rạch Miễu Weekend'), findsNothing);
    expect(find.byType(TextField), findsOneWidget); // only the 6-char code field
    await unmount(t);
  });

  group('Tổng quan CLB (đã đăng nhập)', () {
    testWidgets('next session, top Elo from the API; pinned post "sắp ra mắt"; district instead of the raw code', (t) async {
      phone(t, height: 12000);
      final start = DateTime.now().add(const Duration(days: 2));
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, {...clubJson(), 'home_venue': null, 'area_code': 'hcm_q7'});
        if (o.path == '/clubs/$clubId/sessions') return (200, [_sessionJson(DateTime(start.year, start.month, start.day, 19, 30))]);
        if (o.path == '/clubs/$clubId/leaderboard') return (200, _leaderboardJson());
        if (o.path == '/clubs/$clubId/invite') return (200, inviteJson());
        if (o.path == '/clubs/$clubId/join-requests') return (200, <Object>[]);
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const ClubOverviewScreen(id: clubId), signedIn(a)));
      await settle(t, 2500);
      expect(find.text('Quận 7'), findsOneWidget); // hero place from area_code
      expect(find.text('hcm_q7'), findsNothing);
      // Next session card.
      expect(find.text('Buổi sắp tới'), findsOneWidget);
      expect(find.text('Giao lưu tối Thứ 5'), findsOneWidget);
      expect(find.text('Sân Hà Đông · Quận 7'), findsOneWidget);
      expect(find.text('8/12'), findsOneWidget);
      expect(find.text('Còn 4 slot'), findsOneWidget);
      expect(find.text('60.000 ₫'), findsOneWidget);
      // Top Elo.
      expect(find.text('Hải Yến'), findsOneWidget);
      expect(find.text('Quốc Trung'), findsOneWidget);
      expect(find.textContaining('Bạn đang hạng 2 · Mai Anh', findRichText: true), findsOneWidget);
      // Feed bits wait for F09.
      expect(find.text('Thông báo ghim của CLB sẽ hiện ở đây khi Bảng tin ra mắt.'), findsOneWidget);
      expect(find.text('Giải nội bộ tháng 12: đăng ký trước 30/11'), findsNothing);
      expect(find.text('Minh Hoàng'), findsNothing);
      await unmount(t);
    });

    testWidgets('no upcoming session → empty card; leaderboard failure hides the podium', (t) async {
      phone(t, height: 12000);
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson(permissions: const []));
        if (o.path == '/clubs/$clubId/sessions') return (200, <Object>[]);
        return err(500, 'INTERNAL', 'x');
      });
      await t.pumpWidget(host(const ClubOverviewScreen(id: clubId), signedIn(a)));
      await settle(t, 2500);
      expect(find.text('CLB chưa có buổi nào trong 2 tuần tới'), findsOneWidget);
      expect(find.text('Top Elo CLB'), findsNothing);
      expect(find.text('Sân Cầu Lông Tân Phong'), findsNothing);
      await unmount(t);
    });
  });

  testWidgets('/c/:code landing: venue without address → the club district, never the raw area code (T-3)', (t) async {
    phone(t);
    final a = ScriptedAdapter((o) {
      if (o.path == '/invites/HD7K2Q') {
        return (
          200,
          {
            'code': 'HD7K2Q',
            'target_type': 'club',
            'status': 'active',
            'inviter': {'name': 'Minh Hoàng', 'role': 'chairman'},
            'me': {'is_member': false, 'pending_request': false, 'rating': 1385},
            'club': {
              'id': clubId,
              'name': 'CLB Cầu Lông Hà Đông',
              'monogram': 'HĐ',
              'color': '#1F4FFF',
              'area_code': 'hcm_q7',
              'join_mode': 'approval',
              'requires_approval': true,
              'member_count': 12,
              'elo_avg': 1350,
            },
          },
        );
      }
      if (o.path == '/clubs/$clubId/public') {
        return (
          200,
          {
            'id': clubId,
            'name': 'CLB Cầu Lông Hà Đông',
            'monogram': 'HĐ',
            'home_venue': {'id': 'v1', 'name': 'Sân Hà Đông', 'address': null},
            'join_mode': 'approval',
            'join_questions': <String>[],
            'monthly_dues': 100000,
            'member_count': 12,
            'schedules': [scheduleJson(2, '19:30')],
            'chairman_name': 'Minh Hoàng',
          },
        );
      }
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const ClubJoinScreen(code: 'HD7K2Q'), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Sân Hà Đông'), findsOneWidget);
    expect(find.text('Quận 7'), findsOneWidget);
    expect(find.text('hcm_q7'), findsNothing);
    await unmount(t);
  });
}
