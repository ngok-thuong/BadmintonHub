import 'dart:async';

import 'package:badminton_hub/features/sessions/presentation/calendar_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_create_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_detail_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_invite_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_join_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scrollable, TextField;
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  group('signed out → CANON prototype still renders', () {
    for (final (name, screen) in [
      ('calendar', const CalendarScreen()),
      ('detail', const SessionDetailScreen(id: 'tonight')),
      ('invite', const SessionInviteScreen(id: 'tonight')),
      ('join', const SessionJoinScreen(code: '8QXK2M')),
      ('create', const SessionCreateScreen()),
    ]) {
      testWidgets(name, (tester) async {
        final a = ScriptedAdapter((o) => (500, null));
        await pumpHost(tester, hostScreen(screen, apiOverrides(a, signedIn: false)));
        await settle(tester);
        expect(find.byKey(const Key('sessions_error')), findsNothing);
        expect(a.calls, isEmpty, reason: 'no HTTP in the prototype preview');
        expect(find.textContaining('Giao lưu thường kỳ'), findsWidgets);
        await teardownScreen(tester);
      });
    }
  });

  group('calendar (signed in)', () {
    testWidgets('loading → error → retry → data', (tester) async {
      var fail = true;
      final gate = Completer<void>();
      final a = ScriptedAdapter((o) async {
        if (o.path == '/me/sessions') {
          await gate.future;
          if (fail) return err(503, 'SERVICE_UNAVAILABLE', 'Máy chủ đang bảo trì.');
          return (200, [sessionJson(title: 'Kèo tối nay ở Hoà Bình', start: _laterToday(), mine: regJson(slot: 5))]);
        }
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const CalendarScreen(), apiOverrides(a)));
      await tester.pump();
      expect(find.byKey(const Key('sessions_error')), findsNothing);
      gate.complete();
      await settle(tester);
      expect(find.byKey(const Key('sessions_error')), findsOneWidget);
      expect(find.text('Máy chủ đang bảo trì.'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester, frames: 12);
      expect(find.byKey(const Key('sessions_error')), findsNothing);
      expect(find.text('Kèo tối nay ở Hoà Bình'), findsOneWidget);
      expect(find.textContaining('slot #5'), findsOneWidget);
      final q = a.hits('GET', '/me/sessions').last.queryParameters;
      expect(q['from'], isNotNull);
      expect(q['to'], isNotNull);
      await teardownScreen(tester);
    });
  });

  group('session detail (signed in)', () {
    testWidgets('error → retry → data, then register → slot shown in the dock', (tester) async {
      var fail = true;
      var registered = false;
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /sessions/s1') {
          if (fail) return err(404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi.');
          return (200, sessionJson(detail: true, registered: registered ? 3 : 2, mine: registered ? regJson(slot: 3) : null));
        }
        if (p == 'GET /sessions/s1/registrations') {
          return (
            200,
            [
              regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1),
              regJson(id: 'r2', userId: 'u2', name: 'Hải Nam', slot: 2),
              if (registered) regJson(id: 'r3', slot: 3),
            ],
          );
        }
        if (p == 'GET /sessions/s1/settlement/preview') return (200, previewJson());
        if (p == 'POST /sessions/s1/registrations') {
          registered = true;
          return (201, regJson(id: 'r3', slot: 3));
        }
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      expect(find.text('Không tìm thấy buổi.'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      expect(find.text('Giao lưu tối Thứ 5'), findsOneWidget);
      expect(find.text('Chưa đăng ký'), findsOneWidget);

      await tester.tap(find.byKey(const Key('session_register')));
      await settle(tester);
      expect(find.text('Đã giữ slot #3'), findsOneWidget);
      final post = a.hits('POST', '/sessions/s1/registrations').single;
      expect(post.headers['Idempotency-Key'], isNotNull);
      await teardownScreen(tester);
    });

    testWidgets('server error message is shown when registration is refused', (tester) async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /sessions/s1') return (200, sessionJson(detail: true));
        if (p == 'GET /sessions/s1/registrations') return (200, <Object>[]);
        if (p == 'GET /sessions/s1/settlement/preview') return (200, previewJson());
        if (p == 'POST /sessions/s1/registrations') return err(403, 'MEMBER_RESTRICTED', 'Bạn đang bị hạn chế do còn nợ quỹ.');
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      await tester.tap(find.byKey(const Key('session_register')));
      await settle(tester, frames: 3);
      expect(find.text('Bạn đang bị hạn chế do còn nợ quỹ.'), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  group('session invite (signed in)', () {
    testWidgets('error → retry → live code + link', (tester) async {
      var fail = true;
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /sessions/s1') return fail ? (-1, null) : (200, sessionJson(detail: true));
        if (p == 'GET /sessions/s1/invite') return (200, inviteJson(code: 'HJK7M2'));
        if (p == 'GET /sessions/s1/registrations') return (200, [regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionInviteScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      expect(find.byKey(const Key('sessions_error')), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      expect(find.text('smashclub.app/s/HJK7M2'), findsOneWidget);
      expect(find.text('Giao lưu tối Thứ 5'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Minh Hoàng'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Minh Hoàng'), findsOneWidget, reason: 'activity from real registrations');
      await teardownScreen(tester);
    });
  });

  group('join /s/:code (signed in)', () {
    testWidgets('loading → preview → accept holds a slot (Idempotency-Key)', (tester) async {
      final gate = Completer<void>();
      final a = ScriptedAdapter((o) async {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /invites/ABCDEF') {
          await gate.future;
          return (200, invitePreviewJson());
        }
        if (p == 'GET /sessions/s1/registrations') return (200, [regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
        if (p == 'POST /invites/ABCDEF/accept') {
          return (200, {'result': 'registered', 'target_type': 'session', 'session_id': 's1', 'club_id': 'c1', 'registration': regJson(slot: 2)});
        }
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ABCDEF'), apiOverrides(a), initial: '/s/ABCDEF'));
      await tester.pump();
      expect(find.byKey(const Key('join_claim')), findsNothing);
      gate.complete();
      await settle(tester);
      expect(find.text('Giao lưu tối Thứ 5'), findsOneWidget);
      expect(find.textContaining('Minh Chủ'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('join_claim')));
      await tester.tap(find.byKey(const Key('join_claim')));
      await settle(tester);
      final post = a.hits('POST', '/invites/ABCDEF/accept').single;
      expect(post.headers['Idempotency-Key'], isNotNull);
      expect(find.textContaining('slot #2'), findsWidgets);
      await teardownScreen(tester);
    });

    // T-3: the venue's district used to show as the raw code `hcm_q1`.
    testWidgets('invite preview shows the district name, never the raw area code', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/invites/ABCDEF') return (200, invitePreviewJson());
        if (o.path == '/sessions/s1/registrations') return (200, [regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ABCDEF'), apiOverrides(a), initial: '/s/ABCDEF'));
      await settle(tester);
      expect(find.textContaining('Quận 1', findRichText: true), findsWidgets);
      expect(find.textContaining('hcm_q1', findRichText: true), findsNothing);
      await teardownScreen(tester);
    });

    // J10: the inviter line used to say "Chủ nhiệm" for everyone; it shows the inviter's real role.
    testWidgets('invite preview shows the inviter\'s real club role', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/invites/ABCDEF') return (200, {...invitePreviewJson(), 'inviter': {'name': 'Bích Phương', 'role': 'pro_committee'}});
        if (o.path == '/sessions/s1/registrations') return (200, [regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ABCDEF'), apiOverrides(a), initial: '/s/ABCDEF'));
      await settle(tester);
      expect(find.textContaining('Bích Phương · Ban chuyên môn mời bạn đăng ký', findRichText: true), findsOneWidget);
      expect(find.textContaining('Chủ nhiệm mời bạn', findRichText: true), findsNothing);
      await teardownScreen(tester);
    });

    testWidgets('expired code shows the server message', (tester) async {
      final a = ScriptedAdapter((o) => err(410, 'INVITE_EXPIRED', 'Mã đã bị huỷ hoặc đã được thay bằng mã mới.', {'reason': 'revoked'}));
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ZZZZZZ'), apiOverrides(a), initial: '/s/ZZZZZZ'));
      await settle(tester);
      expect(find.text('Mã đã bị huỷ hoặc đã được thay bằng mã mới.'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('signed out + real code → public preview, sign-in CTA', (tester) async {
      final a = ScriptedAdapter((o) => (200, invitePreviewJson(withMe: false)));
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ABCDEF'), apiOverrides(a, signedIn: false), initial: '/s/ABCDEF'));
      await settle(tester);
      expect(find.byKey(const Key('join_sign_in')), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  group('create session (signed in)', () {
    testWidgets('loads managed clubs + venue courts, posts to /clubs/{id}/sessions, opens the invite', (tester) async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /me/clubs') {
          return (
            200,
            {
              'primary_club_id': 'c1',
              'total': 1,
              'managed': 1,
              'joined': 0,
              'items': [
                {
                  'club_id': 'c1',
                  'name': 'CLB Test Q1',
                  'slug': 'test-q1',
                  'monogram': 'TQ1',
                  'color': null,
                  'join_mode': 'approval',
                  'plan': 'free',
                  'member_count': 12,
                  'home_venue': {'id': 'v1', 'name': 'Sân Cầu Lông Hoà Bình'},
                  'schedules': <Object>[],
                  'role': 'chairman',
                  'role_label': 'Chủ nhiệm',
                  'group': 'managed',
                  'standing': 'good',
                  'is_primary': true,
                  'joined_at': iso(DateTime.now()),
                  'can_invite': true,
                },
              ],
            },
          );
        }
        final venues = {
          'items': [venueJson()],
          'next_cursor': null,
        };
        if (p == 'GET /venues') return (200, venues);
        if (p == 'GET /venues/v1') return (200, venueJson(detail: true));
        if (p == 'POST /clubs/c1/sessions') return (201, sessionJson(id: 'new1', detail: true));
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionCreateScreen(), apiOverrides(a)));
      await settle(tester);
      expect(find.text('CLB Test Q1'), findsWidgets);
      expect(find.text('Sân Cầu Lông Hoà Bình'), findsOneWidget);
      expect(a.hits('GET', '/me/clubs').single.queryParameters['group'], 'managed');

      await tester.enterText(find.byType(TextField).first, 'Kèo tối Thứ 6');
      await tester.tap(find.text('Tạo buổi giao lưu').last);
      await settle(tester);
      final body = a.hits('POST', '/clubs/c1/sessions').single.data as Map;
      expect(body['venue_id'], 'v1');
      expect(body['court_ids'], ['ct1', 'ct2']);
      expect(body['audience'], 'members_and_guests');
      expect((body['expenses'] as List).length, 3);
      expect(find.text('ROUTE /sessions/new1/invite'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('no managed club → empty state', (tester) async {
      final a = ScriptedAdapter(
        (o) => o.path == '/me/clubs' ? (200, {'primary_club_id': null, 'total': 0, 'managed': 0, 'joined': 0, 'items': <Object>[]}) : (404, null),
      );
      await pumpHost(tester, hostScreen(const SessionCreateScreen(), apiOverrides(a)));
      await settle(tester);
      expect(find.text('Bạn chưa quản lý CLB nào'), findsOneWidget);
      await teardownScreen(tester);
    });
  });
}

/// A start time later today: the calendar opens on today, so `now + 3h` breaks after 21:00.
DateTime _laterToday() {
  final now = DateTime.now();
  final endOfDay = DateTime(now.year, now.month, now.day, 23, 58);
  final t = now.add(const Duration(hours: 3));
  return t.isBefore(endOfDay) ? t : (now.isBefore(endOfDay) ? endOfDay : now);
}
