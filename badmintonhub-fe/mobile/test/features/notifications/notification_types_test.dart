// T-7 (Vietnamese kicker + icon per type), the F05 notification types (session_reminder,
// guest_registration_pending with approve / reject, guest_registration_approved / rejected) and the
// BR-11-04 collapse frame (`notification.updated` with `collapsed: true`).
import 'dart:async';

import 'package:badminton_hub/features/notifications/data/notification_providers.dart';
import 'package:badminton_hub/features/notifications/domain/notification_kinds.dart';
import 'package:badminton_hub/features/notifications/presentation/notification_center_screen.dart';
import 'package:badminton_hub/l10n/app_localizations_vi.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/realtime/fake_ws.dart';
import '../sessions/harness.dart';
import 'notif_fixtures.dart';

/// Every type in badmintonhub-be/app/services/notifications/templates.py (CATALOG).
const backendTypes = [
  'security_new_login',
  'security_logout_all',
  'join_request',
  'join_request_approved',
  'join_request_rejected',
  'club_invitation',
  'club_invitation_accepted',
  'member_left',
  'member_removed',
  'role_granted',
  'session_created',
  'session_last_slot',
  'session_updated',
  'session_cancelled',
  'session_reminder',
  'guest_registration_pending',
  'guest_registration_approved',
  'guest_registration_rejected',
  'waitlist_promoted',
  'registration_via_invite',
  'match_scheduled',
  'match_confirm_request',
  'match_disputed',
  'match_voided',
  'match_rating_updated',
  'tier_promoted',
  'tier_demoted',
  'elo_adjusted',
  'dues_charged',
  'dues_reminder',
  'session_fee_charged',
  'topup_received',
  'topup_mismatch',
  'bank_txn_unmatched',
  'expense_approval_request',
  'expense_approved',
  'expense_rejected',
  'expense_paid',
  'member_restricted',
  'grace_granted',
  'charge_waived',
  'refund_issued',
];

List<Map<String, dynamic>> guestActions() => [
  {'id': 'reject', 'label': 'Từ chối', 'style': 'ghost'},
  {'id': 'approve', 'label': 'Duyệt', 'style': 'primary'},
];

Map<String, dynamic> guestPending({String id = 'g1'}) => notifJson(
  id: id,
  category: 'session',
  type: 'guest_registration_pending',
  title: 'Khách chờ duyệt',
  body: 'Phúc An xin đánh vãng lai buổi "Giao lưu tối Thứ 5" (18:00 28/11).',
  route: '/sessions/s1',
  actions: guestActions(),
  extra: {
    'query': {'tab': 'roster', 'focus': 'r9'},
    'entity': {'type': 'session_registration', 'id': 'r9'},
  },
);

Map<String, dynamic> reminder({String id = 'm1', String when = '19:30 27/11'}) => notifJson(
  id: id,
  category: 'session',
  type: 'session_reminder',
  title: 'Sắp tới giờ chơi',
  body: '"Giao lưu tối Thứ 5" bắt đầu lúc $when tại Sân Hoà Bình.',
  route: '/sessions/s1',
);

void main() {
  final l = AppLocalizationsVi();

  group('kicker + icon per type (T-7)', () {
    test('every type the backend emits has its own Vietnamese kicker', () {
      for (final t in backendTypes) {
        expect(notifTypeKnown(l, t), isTrue, reason: t);
        final k = notifLook(l, type: t, category: 'system').kicker;
        expect(k, isNot(contains('_')), reason: t);
        expect(k, isNot(t.replaceAll('_', ' ').toUpperCase()), reason: t);
      }
      expect(notifLook(l, type: 'match_scheduled', category: 'match').kicker, 'Ghép cặp');
      expect(notifLook(l, type: 'match_confirm_request', category: 'match').kicker, 'Xác nhận tỉ số');
      expect(notifLook(l, type: 'session_reminder', category: 'session').kicker, 'Nhắc lịch chơi');
      expect(notifLook(l, type: 'guest_registration_pending', category: 'session').kicker, 'Khách chờ duyệt');
    });

    test('unknown type falls back to its category, then to "Hệ thống"', () {
      expect(notifLook(l, type: 'court_booking_held', category: 'session').kicker, 'Buổi chơi');
      expect(notifLook(l, type: 'post_mention', category: 'social').kicker, 'Cộng đồng');
      expect(notifLook(l, type: 'x', category: 'fund').kicker, 'Quỹ CLB');
      expect(notifLook(l, type: 'x', category: 'weird').kicker, 'Hệ thống');
    });
  });

  group('controller', () {
    late List<Map<String, dynamic>> server;

    FutureOr<Reply> routes(RequestOptions o) {
      if (o.method == 'GET' && o.path == '/me/notifications') return (200, pageOf(server));
      if (o.path == '/me/notifications/unread-count') return (200, countsJson(total: 2, sessionMatch: 2, club: 0));
      if (o.path.contains('/actions/')) return (200, <String, dynamic>{});
      return (404, null);
    }

    Future<(ProviderContainer, ScriptedAdapter, FakeWsServer)> start({Duration undo = const Duration(milliseconds: 60)}) async {
      final a = ScriptedAdapter(routes);
      final ws = FakeWsServer();
      final c = ProviderContainer(overrides: [...apiOverrides(a), ...realtimeOverrides(ws), undoWindowProvider.overrideWithValue(undo)]);
      addTearDown(c.dispose);
      c.listen(notificationsProvider, (_, _) {});
      c.listen(unreadCountsProvider, (_, _) {});
      for (var i = 0; i < 100 && !(c.read(notificationsProvider).loaded && ws.conns.isNotEmpty); i++) {
        await pause(10);
      }
      await pause(20);
      return (c, a, ws);
    }

    setUp(() {
      server = [
        reminder(id: 'm1'),
        guestPending(id: 'g1'),
        notifJson(
          id: 'old',
          category: 'session',
          type: 'session_created',
          title: 'Buổi mới',
          read: true,
          at: DateTime.now().subtract(const Duration(hours: 3)),
        ),
      ];
      server[0]['created_at'] = iso(DateTime.now().subtract(const Duration(hours: 2)));
    });

    test('collapsed notification.updated replaces the row in place, on top and unread — no duplicate', () async {
      final (c, a, ws) = await start();
      expect(c.read(notificationsProvider).items.map((n) => n.id), ['g1', 'm1', 'old']);
      final listCalls = a.hits('GET', '/me/notifications').length;
      final moved = reminder(id: 'm1', when: '20:00 27/11')..['created_at'] = iso(DateTime.now());
      ws.last.push({
        'channel': 'user:u-me',
        'event': 'notification.updated',
        'data': {
          'ids': ['m1'],
          'notification': moved,
          'collapsed': true,
        },
      });
      await pause(20);
      final items = c.read(notificationsProvider).items;
      expect(items.map((n) => n.id), ['m1', 'g1', 'old']);
      expect(items.where((n) => n.id == 'm1'), hasLength(1));
      expect(items.first.unread, isTrue);
      expect(items.first.body, contains('20:00 27/11'));
      expect(a.hits('GET', '/me/notifications').length, listCalls, reason: 'applied from the frame, no refetch');
    });

    test('collapse into a row that was read locally brings it back unread on top', () async {
      server[0]['read_at'] = iso(DateTime.now());
      final (c, _, ws) = await start();
      final moved = reminder(id: 'm1')..['created_at'] = iso(DateTime.now().subtract(const Duration(hours: 5)));
      ws.last.push({
        'channel': 'user:u-me',
        'event': 'notification.updated',
        'data': {
          'ids': ['m1'],
          'notification': moved,
          'collapsed': true,
        },
      });
      await pause(20);
      final items = c.read(notificationsProvider).items;
      expect(items.first.id, 'm1', reason: 'on top even if the clocks disagree');
      expect(items.first.unread, isTrue);
      expect(items.length, 3);
    });

    test('guest_registration_pending: approve goes out at once and settles the card', () async {
      final (c, a, _) = await start();
      expect(await c.read(notificationsProvider.notifier).act('g1', 'approve'), isNull);
      expect(a.hits('POST', '/me/notifications/g1/actions/approve'), hasLength(1));
      final g = c.read(notificationsProvider).items.firstWhere((n) => n.id == 'g1');
      expect(g.actionState, 'approved');
      expect(g.unread, isFalse);
    });

    test('guest_registration_pending: reject waits the undo window and can be undone', () async {
      final (c, a, _) = await start();
      final ctl = c.read(notificationsProvider.notifier);
      await ctl.act('g1', 'reject');
      expect(c.read(notificationsProvider).pendingActions['g1'], 'reject');
      ctl.undo('g1');
      await pause(120);
      expect(a.hits('POST', '/me/notifications/g1/actions/reject'), isEmpty);
      await ctl.act('g1', 'reject');
      await pause(150);
      expect(a.hits('POST', '/me/notifications/g1/actions/reject'), hasLength(1));
      expect(c.read(notificationsProvider).items.firstWhere((n) => n.id == 'g1').actionState, 'rejected');
    });

    test('ACTION_ALREADY_HANDLED from the session screen decision shows who decided', () async {
      final a = ScriptedAdapter(
        (o) => o.path.contains('/actions/')
            ? err(409, 'ACTION_ALREADY_HANDLED', 'Thông báo này đã được xử lý.', {'action_state': 'rejected', 'handled_by_name': 'Minh Chủ'})
            : routes(o),
      );
      final ws = FakeWsServer();
      final c = ProviderContainer(overrides: [...apiOverrides(a), ...realtimeOverrides(ws)]);
      addTearDown(c.dispose);
      c.listen(notificationsProvider, (_, _) {});
      for (var i = 0; i < 100 && !c.read(notificationsProvider).loaded; i++) {
        await pause(10);
      }
      await c.read(notificationsProvider.notifier).act('g1', 'approve');
      final g = c.read(notificationsProvider).items.firstWhere((n) => n.id == 'g1');
      expect(g.actionState, 'rejected');
      expect(g.handledByName, 'Minh Chủ');
    });
  });

  group('centre screen', () {
    late List<Map<String, dynamic>> server;

    FutureOr<Reply> routes(RequestOptions o) {
      if (o.method == 'GET' && o.path == '/me/notifications') return (200, pageOf(server));
      if (o.path == '/me/notifications/unread-count') return (200, countsJson(total: 3, sessionMatch: 3, club: 0));
      if (o.method == 'POST' && o.path.endsWith(':read')) return (204, null);
      if (o.path.contains('/actions/')) return (200, <String, dynamic>{});
      return (404, null);
    }

    Future<(ScriptedAdapter, FakeWsServer)> pumpCenter(WidgetTester tester) async {
      final a = ScriptedAdapter(routes);
      final ws = FakeWsServer();
      await pumpHost(tester, hostScreen(const NotificationCenterScreen(), [...apiOverrides(a), ...realtimeOverrides(ws)]));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 12);
      return (a, ws);
    }

    setUp(() {
      final now = DateTime.now();
      server = [
        reminder(id: 'm1')..['created_at'] = iso(now),
        guestPending(id: 'g1')..['created_at'] = iso(now.subtract(const Duration(milliseconds: 1))),
        notifJson(
          id: 'p1',
          category: 'match',
          type: 'match_scheduled',
          title: 'Bạn được ghép cặp',
          route: '/sessions/s1',
          at: now.subtract(const Duration(milliseconds: 2)),
        ),
        notifJson(
          id: 'p2',
          category: 'match',
          type: 'match_confirm_request',
          title: 'Xác nhận kết quả trận',
          route: '/matches/x1/live',
          at: now.subtract(const Duration(milliseconds: 3)),
        ),
        notifJson(
          id: 'ok',
          category: 'session',
          type: 'guest_registration_approved',
          title: 'Đã được duyệt vào buổi',
          route: '/sessions/s1',
          read: true,
          at: now.subtract(const Duration(milliseconds: 4)),
        ),
      ];
    });

    testWidgets('Vietnamese kickers, never the raw type', (tester) async {
      await pumpCenter(tester);
      expect(find.text('Nhắc lịch chơi'), findsOneWidget);
      expect(find.text('Khách chờ duyệt'), findsWidgets); // kicker + the server title
      expect(find.text('Ghép cặp'), findsOneWidget);
      expect(find.text('Xác nhận tỉ số'), findsOneWidget);
      expect(find.text('Đã được duyệt'), findsOneWidget);
      expect(find.text('MATCH SCHEDULED'), findsNothing);
      expect(find.text('MATCH CONFIRM REQUEST'), findsNothing);
      expect(find.textContaining('_'), findsNothing);
      await teardownScreen(tester);
    });

    testWidgets('session_reminder tap reads it and opens the session', (tester) async {
      final (a, _) = await pumpCenter(tester);
      await tester.tap(find.text('Sắp tới giờ chơi'));
      await settle(tester);
      expect(a.hits('POST', '/me/notifications/m1:read'), hasLength(1));
      expect(find.text('ROUTE /sessions/s1'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('guest_registration_pending: "Duyệt" calls the action and the card shows "Đã duyệt"', (tester) async {
      final (a, _) = await pumpCenter(tester);
      expect(find.byKey(const Key('notif_act_g1_reject')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notif_act_g1_approve')));
      await settle(tester);
      expect(a.hits('POST', '/me/notifications/g1/actions/approve'), hasLength(1));
      expect(find.byKey(const Key('notif_act_g1_approve')), findsNothing);
      expect(find.text('Đã duyệt'), findsWidgets);
      await teardownScreen(tester);
    });

    testWidgets('guest_registration_pending: "Từ chối" can be undone', (tester) async {
      final (a, _) = await pumpCenter(tester);
      await tester.tap(find.byKey(const Key('notif_act_g1_reject')));
      await settle(tester, frames: 3);
      expect(find.byKey(const Key('notif_undo_g1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notif_undo_g1')));
      await tester.pump(const Duration(seconds: 6));
      expect(a.hits('POST', '/me/notifications/g1/actions/reject'), isEmpty);
      expect(find.byKey(const Key('notif_act_g1_reject')), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('a collapsed update over the socket redraws the same card, not a second one', (tester) async {
      final (_, ws) = await pumpCenter(tester);
      ws.last.push({
        'type': 'event',
        'channel': 'user:u-me',
        'event': 'notification.updated',
        'data': {
          'ids': ['m1'],
          'notification': reminder(id: 'm1', when: '20:00 27/11')..['created_at'] = iso(DateTime.now()),
          'collapsed': true,
        },
      });
      await tester.runAsync(() => pause(20));
      await settle(tester, frames: 4);
      expect(find.byKey(const Key('notif_m1')), findsOneWidget);
      expect(find.textContaining('20:00 27/11'), findsOneWidget);
      expect(find.textContaining('19:30 27/11'), findsNothing);
      await teardownScreen(tester);
    });
  });
}
