// Widget tests for member access (step-up + If-Match), the security log and the audit detail in signed-in mode.
import 'dart:async';

import 'package:badminton_hub/features/admin/presentation/audit_detail_screen.dart';
import 'package:badminton_hub/features/admin/presentation/member_access_screen.dart';
import 'package:badminton_hub/features/admin/presentation/security_log_screen.dart';
import 'package:badminton_hub/features/club/presentation/widgets/club_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../club/club_test_utils.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Quyền của thành viên', () {
    testWidgets('pick Thủ quỹ → PUT (If-Match) → STEP_UP_REQUIRED → OTP sheet (debug code) → retry with token → audit', (t) async {
      phone(t, height: 8000);
      final a = ScriptedAdapter((o) {
        final path = '/clubs/$clubId/members/$memberId/access';
        if (o.method == 'GET' && o.path == path) return (200, accessJson());
        if (o.method == 'PUT' && o.path == path) {
          if (o.headers['If-Match'] != '5') return err(412, 'VERSION_CONFLICT', 'stale');
          if (o.headers['X-Step-Up-Token'] != 'tok-9') return err(403, 'STEP_UP_REQUIRED', 'Hành động này cần xác thực lại.', {'purpose': 'roles.assign'});
          return (200, accessJson(role: 'treasurer', version: 6, scope: {'approval_limit': 1000000}));
        }
        if (o.path == '/me/step-up') {
          return (
            201,
            {
              'challenge_id': 'ch-1',
              'masked_phone': '+84 •••• 678',
              'resend_after_s': 60,
              'expires_at': '2026-11-22T10:05:00Z',
              'methods': ['otp'],
              'debug_code': '246810',
            },
          );
        }
        if (o.path == '/me/step-up/ch-1:complete') {
          return (o.data as Map)['otp'] == '246810' ? (200, {'step_up_token': 'tok-9', 'expires_in': 300}) : err(400, 'OTP_INVALID', 'Mã OTP không đúng.');
        }
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.path == '/clubs/$clubId/members') return (200, {'items': <Object>[], 'next_cursor': null});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const MemberAccessScreen(id: clubId, mid: memberId), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 1500);
      expect(find.text('Lan Ngọc'), findsOneWidget);
      // Chairman is locked by the server's lock_reason.
      expect(find.text('Vai trò Chủ nhiệm chỉ đổi qua chuyển giao.'), findsOneWidget);

      await t.tap(find.text('Thủ quỹ').first);
      await fonts(t);
      await settle(t, 600);
      await t.tap(find.text('Lưu thay đổi'));
      await settle(t, 1200);
      expect(a.to('PUT', '/clubs/$clubId/members/$memberId/access'), hasLength(1));
      expect(find.text('Nhập mã 6 số đã gửi tới +84 •••• 678'), findsOneWidget);
      expect((a.to('POST', '/me/step-up').single.data as Map)['purpose'], 'roles.assign');

      // The code field takes focus by itself once the challenge is sent (keyboard opens without a tap).
      bool otpFocused() => t.widget<TextField>(find.byKey(const ValueKey('step-up-otp'))).focusNode!.hasFocus;
      expect(otpFocused(), isTrue);

      // Wrong code first, then the demo code chip.
      await t.enterText(find.byKey(const ValueKey('step-up-otp')), '111111');
      await settle(t, 600);
      expect(find.text('Mã OTP không đúng.'), findsOneWidget);
      expect(otpFocused(), isTrue);
      await t.tap(find.text('Mã demo: 246810'));
      await settle(t, 1500);

      final puts = a.to('PUT', '/clubs/$clubId/members/$memberId/access').toList();
      expect(puts, hasLength(2));
      expect(puts.last.headers['X-Step-Up-Token'], 'tok-9');
      expect(puts.last.headers['If-Match'], '5');
      expect(puts.last.data, {
        'role': 'treasurer',
        'scope': {'approval_limit': 1000000},
      });
      expect(find.text('ROUTE /clubs/$clubId/audit'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('VERSION_CONFLICT → message + reload the latest version', (t) async {
      phone(t, height: 8000);
      var gets = 0;
      final a = ScriptedAdapter((o) {
        final path = '/clubs/$clubId/members/$memberId/access';
        if (o.method == 'GET' && o.path == path) return (200, accessJson(version: 5 + gets++));
        if (o.method == 'PUT') return err(412, 'VERSION_CONFLICT', 'Dữ liệu vừa được người khác cập nhật. Vui lòng tải lại.', {'current_version': 6});
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        return (200, {'items': <Object>[], 'next_cursor': null});
      });
      await t.pumpWidget(host(const MemberAccessScreen(id: clubId, mid: memberId), signedIn(a)));
      await settle(t, 1500);
      await t.tap(find.text('Ban chuyên môn').first);
      await fonts(t);
      await settle(t, 600);
      await t.tap(find.text('Lưu thay đổi'));
      await settle(t, 1500);
      expect(find.text('Dữ liệu vừa được người khác cập nhật. Vui lòng tải lại.'), findsOneWidget);
      expect(gets, 2);
      await unmount(t);
    });

    testWidgets('load error → retry', (t) async {
      phone(t, height: 8000);
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/members/$memberId/access') return fail ? err(403, 'FORBIDDEN', 'Chỉ Chủ nhiệm được gán vai trò.') : (200, accessJson());
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        return (200, {'items': <Object>[], 'next_cursor': null});
      });
      await t.pumpWidget(host(const MemberAccessScreen(id: clubId, mid: memberId), signedIn(a)));
      await settle(t);
      expect(find.text('Chỉ Chủ nhiệm được gán vai trò.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('Lan Ngọc'), findsOneWidget);
      await unmount(t);
    });
  });

  testWidgets('preview (signed out): CANON member, role pick, no HTTP', (t) async {
    phone(t, height: 8000);
    final a = ScriptedAdapter((o) => (500, null));
    await t.pumpWidget(host(const MemberAccessScreen(id: 'smashers-q7', mid: 'mq'), signedOut(a)));
    await settle(t, 1500);
    expect(find.text('Minh Quân'), findsOneWidget);
    await t.tap(find.text('Thủ quỹ').first);
    await fonts(t);
    await settle(t, 600);
    expect(find.text('Hạn mức duyệt chi'), findsWidgets);
    expect(a.calls, isEmpty);
    await unmount(t);
  });

  group('Nhật ký bảo mật', () {
    testWidgets('loading → timeline grouped by day; load more uses the cursor', (t) async {
      phone(t, height: 8000);
      final gate = Completer<void>();
      final a = ScriptedAdapter((o) async {
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        if (o.queryParameters['cursor'] == 'c2') {
          return (
            200,
            {
              'items': [auditJson(10, action: 'member.join', actor: 'Lê Mai Trang', at: DateTime.now().subtract(const Duration(days: 3)))],
              'next_cursor': null,
            },
          );
        }
        await gate.future;
        return (
          200,
          {
            'items': [auditJson(12), auditJson(11, action: 'role.grant')],
            'next_cursor': 'c2',
          },
        );
      });
      await t.pumpWidget(host(const SecurityLogScreen(id: clubId), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      gate.complete();
      await settle(t, 1500);
      expect(find.text('Minh Hoàng: đổi hạn mức'), findsOneWidget);
      expect(find.text('Minh Hoàng: cấp vai trò'), findsOneWidget);
      expect(find.text('Tăng hạn mức mùa giải'), findsNWidgets(2));
      await t.tap(find.text('Xem bản ghi cũ hơn'));
      await settle(t, 1500);
      expect(a.calls.last.queryParameters['cursor'], 'c2');
      expect(find.text('Lê Mai Trang: vào clb'), findsOneWidget);
      expect(find.text('Xem bản ghi cũ hơn'), findsNothing);
      await t.tap(find.text('Minh Hoàng: đổi hạn mức'));
      await settle(t, 600);
      expect(find.text('ROUTE /clubs/$clubId/audit/aud-12'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('error → retry', (t) async {
      phone(t, height: 8000);
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson());
        return fail
            ? err(402, 'PLAN_FEATURE_REQUIRED', 'Gói Miễn phí chỉ xem được nhật ký 30 ngày gần nhất.')
            : (
                200,
                {
                  'items': [auditJson(12)],
                  'next_cursor': null,
                },
              );
      });
      await t.pumpWidget(host(const SecurityLogScreen(id: clubId), signedIn(a)));
      await settle(t);
      expect(find.text('Gói Miễn phí chỉ xem được nhật ký 30 ngày gần nhất.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('Minh Hoàng: đổi hạn mức'), findsOneWidget);
      await unmount(t);
    });
  });

  group('Chi tiết bản ghi', () {
    testWidgets('GET detail → diff + chain; verify → POST …/verify {to_seq}', (t) async {
      phone(t, height: 8000);
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId') return (200, clubJson()); // permissions (audit.view)
        if (o.path == '/clubs/$clubId/audit-logs/aud-12') {
          return (
            200,
            {
              ...auditJson(12),
              'hash': 'ab12ffffffffffffffffffffffffffffffffffffffffffffffffffffffffcd34',
              'prev_hash': '9f2c000000000000000000000000000000000000000000000000000000a71e',
              'previous': {'id': 'aud-11', 'seq': 11, 'hash_short': '9f2c…a71e'},
              'next': null,
            },
          );
        }
        if (o.path == '/clubs/$clubId/audit-logs/verify') return (200, {'valid': true, 'checked': 12, 'broken_at_seq': null});
        return err(404, 'NOT_FOUND', 'x');
      });
      await t.pumpWidget(host(const AuditDetailScreen(id: clubId, aid: 'aud-12'), signedIn(a)));
      await t.pump();
      expect(find.byType(ClubSkeleton), findsOneWidget);
      await settle(t, 1500);
      expect(find.text('Bản ghi #AUD-12'), findsOneWidget);
      expect(find.text('1.000.000 ₫'), findsWidgets);
      expect(find.text('2.000.000 ₫'), findsWidgets);
      expect(find.text('Mã OTP xác thực lại'), findsOneWidget);
      expect(find.text('9f2c…a71e'), findsWidgets);
      await t.tap(find.text('Xác minh toàn vẹn'));
      await settle(t, 3500);
      expect(a.to('POST', '/clubs/$clubId/audit-logs/verify').single.data, {'to_seq': 12});
      expect(find.text('Đã xác minh'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('error → retry', (t) async {
      phone(t, height: 8000);
      var fail = true;
      final a = ScriptedAdapter(
        (o) => o.path == '/clubs/$clubId'
            ? (200, clubJson())
            : fail
            ? err(404, 'AUDIT_NOT_FOUND', 'Không tìm thấy bản ghi kiểm toán.')
            : (200, {...auditJson(12), 'hash': null, 'prev_hash': null, 'previous': null, 'next': null}),
      );
      await t.pumpWidget(host(const AuditDetailScreen(id: clubId, aid: 'aud-12'), signedIn(a)));
      await settle(t);
      expect(find.text('Không tìm thấy bản ghi kiểm toán.'), findsOneWidget);
      fail = false;
      await t.tap(find.text('Thử lại'));
      await settle(t, 1500);
      expect(find.text('Bản ghi #AUD-12'), findsOneWidget);
      await unmount(t);
    });
  });
}
