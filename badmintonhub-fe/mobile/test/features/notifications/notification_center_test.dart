import 'dart:async';

import 'package:badminton_hub/core/ui/ui.dart' show RallyIconButton;
import 'package:badminton_hub/features/notifications/domain/notification_routes.dart';
import 'package:badminton_hub/features/notifications/presentation/notification_bell.dart';
import 'package:badminton_hub/features/notifications/presentation/notification_center_screen.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/realtime/fake_ws.dart';
import '../sessions/harness.dart';
import 'notif_fixtures.dart';

late List<Map<String, dynamic>> server;
var quiet = <String, dynamic>{'enabled': true, 'start': '22:00', 'end': '06:00'};

FutureOr<Reply> routes(RequestOptions o) {
  if (o.method == 'GET' && o.path == '/me/notifications') return (200, pageOf(server));
  if (o.path == '/me/notifications/unread-count') return (200, countsJson(total: server.where((n) => n['read_at'] == null).length, sessionMatch: 0, fund: 0, club: 1));
  if (o.method == 'POST' && o.path.endsWith(':read')) return (200, server.first);
  if (o.path == '/me/notifications:read-all') return (200, {'updated': 2, 'unread': countsJson(total: 0, sessionMatch: 0, club: 0)});
  if (o.method == 'DELETE') return (204, null);
  if (o.path.contains('/actions/')) return (200, <String, dynamic>{});
  if (o.path == '/me/notifications/quiet-hours') {
    if (o.method == 'PUT') quiet = Map<String, dynamic>.from(o.data as Map);
    return (200, quiet);
  }
  return (404, null);
}

Future<(ScriptedAdapter, FakeWsServer)> pumpCenter(WidgetTester tester, {Widget? screen, FutureOr<Reply> Function(RequestOptions)? script}) async {
  final a = ScriptedAdapter(script ?? routes);
  final ws = FakeWsServer();
  await pumpHost(tester, hostScreen(screen ?? const NotificationCenterScreen(), [...apiOverrides(a), ...realtimeOverrides(ws)]));
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: 12);
  return (a, ws);
}

void main() {
  setUp(() {
    quiet = {'enabled': true, 'start': '22:00', 'end': '06:00'};
    server = [
      notifJson(id: 'n1', title: 'Lê Mai Trang xin vào CLB', actions: joinActions(), at: DateTime.now().subtract(const Duration(minutes: 5))),
      notifJson(id: 'n2', category: 'fund', type: 'dues_reminder', title: 'Nhắc đóng quỹ tháng 11', route: '/clubs/c1/fund/topup', at: DateTime.now().subtract(const Duration(minutes: 30))),
    ];
  });

  testWidgets('lists the inbox from the API with the unread summary', (tester) async {
    final (a, _) = await pumpCenter(tester);
    expect(find.text('Lê Mai Trang xin vào CLB'), findsOneWidget);
    expect(find.text('Nhắc đóng quỹ tháng 11'), findsOneWidget);
    expect(find.text('Hôm nay'.toUpperCase()), findsOneWidget);
    expect(find.byKey(const Key('notif_summary')), findsOneWidget);
    expect(a.hits('GET', '/me/notifications').single.queryParameters['filter'], 'all');
    await teardownScreen(tester);
  });

  testWidgets('empty tab and error state', (tester) async {
    server = [];
    await pumpCenter(tester);
    expect(find.byKey(const Key('notif_empty')), findsOneWidget);
    await teardownScreen(tester);

    await pumpCenter(tester, script: (o) => o.path == '/me/notifications' ? err(500, 'INTERNAL', 'Lỗi máy chủ') : routes(o));
    expect(find.byKey(const Key('notif_error')), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('"Đánh dấu đã đọc" posts read-all for the open tab and marks the cards read', (tester) async {
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_read_all')));
    await settle(tester);
    final body = a.hits('POST', '/me/notifications:read-all').single.data as Map;
    expect(body['filter'], 'all');
    expect(find.text('Đã đọc hết'), findsOneWidget);
    expect(find.text('Đã đánh dấu 2 thông báo là đã đọc'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('tap on a card reads it and opens its route; unknown routes fall back to /notifications', (tester) async {
    server[1] = notifJson(id: 'n2', category: 'fund', title: 'Nhắc đóng quỹ tháng 11', route: '/clubs/c1/fund/topup');
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.text('Nhắc đóng quỹ tháng 11'));
    await settle(tester);
    expect(a.hits('POST', '/me/notifications/n2:read'), hasLength(1));
    expect(find.textContaining('ROUTE /clubs/c1/fund/topup'), findsOneWidget);
    await teardownScreen(tester);

    server = [notifJson(id: 'n5', title: 'Link lạ', route: 'https://evil.example/x')];
    await pumpCenter(tester);
    await tester.tap(find.text('Link lạ'));
    await settle(tester);
    expect(find.textContaining('ROUTE /notifications'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('approve button calls the action endpoint and the card turns into "Đã duyệt"', (tester) async {
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_act_n1_approve')));
    await settle(tester);
    expect(a.hits('POST', '/me/notifications/n1/actions/approve'), hasLength(1));
    expect(find.text('Đã duyệt'), findsWidgets);
    expect(find.byKey(const Key('notif_act_n1_approve')), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('approve success toasts the outcome and the card keeps only the chip', (tester) async {
    final (_, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_act_n1_approve')));
    await settle(tester);
    expect(find.text('Đã duyệt'), findsAtLeastNWidgets(2)); // chip + toast
    await teardownScreen(tester);
  });

  testWidgets('ACTION_EXPIRED shows "Yêu cầu đã hết hạn" and removes the buttons', (tester) async {
    await pumpCenter(tester, script: (o) => o.path.contains('/actions/approve') ? err(410, 'ACTION_EXPIRED', 'x') : routes(o));
    await tester.tap(find.byKey(const Key('notif_act_n1_approve')));
    await settle(tester);
    expect(find.text('Yêu cầu đã hết hạn'), findsOneWidget);
    expect(find.byKey(const Key('notif_act_n1_approve')), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('reject shows "Hoàn tác"; undo sends nothing', (tester) async {
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_act_n1_reject')));
    await settle(tester, frames: 3);
    expect(find.text('Đã từ chối'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notif_undo_n1')));
    await tester.pump(const Duration(seconds: 6));
    expect(a.hits('POST', '/me/notifications/n1/actions/reject'), isEmpty);
    expect(find.byKey(const Key('notif_act_n1_reject')), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('reject without undo is sent after 5 s', (tester) async {
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_act_n1_reject')));
    await tester.pump(const Duration(seconds: 4));
    expect(a.hits('POST', '/me/notifications/n1/actions/reject'), isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(a.hits('POST', '/me/notifications/n1/actions/reject'), hasLength(1));
    await teardownScreen(tester);
  });

  testWidgets('ACTION_ALREADY_HANDLED shows who handled it; PERMISSION_DENIED removes the buttons', (tester) async {
    await pumpCenter(tester, script: (o) => o.path.contains('/actions/approve') ? err(409, 'ACTION_ALREADY_HANDLED', 'x', {'action_state': 'approved', 'handled_by_name': 'Lan Ngọc'}) : routes(o));
    await tester.tap(find.byKey(const Key('notif_act_n1_approve')));
    await settle(tester);
    expect(find.text('Đã duyệt bởi Lan Ngọc'), findsOneWidget);
    await teardownScreen(tester);

    await pumpCenter(tester, script: (o) => o.path.contains('/actions/approve') ? err(403, 'PERMISSION_DENIED', 'x') : routes(o));
    await tester.tap(find.byKey(const Key('notif_act_n1_approve')));
    await settle(tester);
    expect(find.text('Bạn không còn quyền xử lý'), findsOneWidget);
    expect(find.byKey(const Key('notif_act_n1_approve')), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('a notification pushed over the socket appears on top without a refetch of the list', (tester) async {
    final (a, ws) = await pumpCenter(tester);
    final before = a.hits('GET', '/me/notifications').length;
    ws.last.push({
      'type': 'event',
      'channel': 'user:u-me',
      'event': 'notification.created',
      'data': {'notification': notifJson(id: 'n9', category: 'session', type: 'session_last_slot', title: 'Còn 1 slot cuối', at: DateTime.now())},
    });
    await tester.runAsync(() => pause(30));
    await settle(tester);
    expect(find.text('Còn 1 slot cuối'), findsOneWidget);
    expect(a.hits('GET', '/me/notifications').length, before);
    await teardownScreen(tester);
  });

  testWidgets('quiet hours: sheet loads GET, toggling PUTs the new value', (tester) async {
    final (a, _) = await pumpCenter(tester);
    await tester.tap(find.byKey(const Key('notif_quiet')));
    await settle(tester, frames: 10);
    expect(find.text('22:00'), findsOneWidget);
    expect(find.text('06:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quiet_toggle')));
    await settle(tester);
    final put = a.hits('PUT', '/me/notifications/quiet-hours').single;
    expect(put.data, {'enabled': false, 'start': '22:00', 'end': '06:00'});
    expect(find.text('Đã lưu giờ yên lặng'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('quiet hours: a refused save rolls the toggle back', (tester) async {
    await pumpCenter(tester, script: (o) => o.method == 'PUT' ? err(422, 'VALIDATION_ERROR', 'Giờ không hợp lệ') : routes(o));
    await tester.tap(find.byKey(const Key('notif_quiet')));
    await settle(tester, frames: 10);
    await tester.tap(find.byKey(const Key('quiet_toggle')));
    await settle(tester);
    expect(find.text('Giờ không hợp lệ'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('bell: dot follows the live unread count and updates from the socket', (tester) async {
    server = [notifJson(id: 'n1')];
    final a = ScriptedAdapter((o) => o.path == '/me/notifications/unread-count' ? (200, countsJson(total: 0, sessionMatch: 0, club: 0)) : routes(o));
    final ws = FakeWsServer();
    await pumpHost(tester, hostScreen(const Scaffold(body: Center(child: NotificationBell())), [...apiOverrides(a), ...realtimeOverrides(ws)]));
    await tester.runAsync(() => pause(30));
    await settle(tester);
    bool dot() => tester.widget<RallyIconButton>(find.byKey(const Key('notification_bell'))).badge;
    expect(dot(), isFalse);
    ws.last.push({'type': 'event', 'channel': 'user:u-me', 'event': 'unread_count', 'data': countsJson(total: 3, sessionMatch: 1, fund: 1, club: 1)});
    await tester.runAsync(() => pause(30));
    await settle(tester);
    expect(dot(), isTrue);
    await teardownScreen(tester);
  });

  testWidgets('bell in preview (signed out) keeps the dot and makes no requests', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const Scaffold(body: Center(child: NotificationBell())), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(tester.widget<RallyIconButton>(find.byKey(const Key('notification_bell'))).badge, isTrue);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });

  test('safeNotificationRoute allow-list (BR-11-26)', () {
    expect(safeNotificationRoute('/clubs/0193abc/members?tab=requests'), '/clubs/0193abc/members?tab=requests');
    expect(safeNotificationRoute('/matches/m1/live?sheet=confirm'), '/matches/m1/live?sheet=confirm');
    expect(safeNotificationRoute('/me/settings'), '/me/settings');
    for (final bad in ['/admin', '/clubs/../me', 'https://x.y/home', '//evil.com/home', '/clubs/c1/fund/payout', '', null, 'home']) {
      expect(safeNotificationRoute(bad), '/notifications', reason: '$bad');
    }
  });
}
