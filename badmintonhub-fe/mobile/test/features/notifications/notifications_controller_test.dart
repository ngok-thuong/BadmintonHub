import 'dart:async';

import 'package:badminton_hub/features/notifications/data/notification_models.dart';
import 'package:badminton_hub/features/notifications/data/notification_providers.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/realtime/fake_ws.dart';
import '../sessions/harness.dart';
import 'notif_fixtures.dart';

class Rig {
  Rig(this.script, {Duration undo = const Duration(milliseconds: 60)}) {
    adapter = ScriptedAdapter(script);
    ws = FakeWsServer();
    c = ProviderContainer(overrides: [
      ...apiOverrides(adapter),
      ...realtimeOverrides(ws),
      undoWindowProvider.overrideWithValue(undo),
    ]);
    addTearDown(c.dispose);
  }
  final FutureOr<Reply> Function(RequestOptions o) script;
  late final ScriptedAdapter adapter;
  late final FakeWsServer ws;
  late final ProviderContainer c;

  NotifListState get list => c.read(notificationsProvider);
  NotificationsController get ctl => c.read(notificationsProvider.notifier);
  UnreadCounts get counts => c.read(unreadCountsProvider);

  /// Reads both providers (starts the socket + first loads) and lets them resolve.
  Future<void> start() async {
    c.listen(notificationsProvider, (_, _) {});
    c.listen(unreadCountsProvider, (_, _) {});
    for (var i = 0; i < 100 && !(list.loaded && counts.total > 0 && ws.conns.isNotEmpty); i++) {
      await pause(10);
    }
    await pause(20);
  }
}

void main() {
  late List<Map<String, dynamic>> server;
  var countsNow = countsJson();

  FutureOr<Reply> routes(RequestOptions o) {
    if (o.method == 'GET' && o.path == '/me/notifications') return (200, pageOf(server));
    if (o.path == '/me/notifications/unread-count') return (200, countsNow);
    if (o.method == 'POST' && o.path.endsWith(':read')) return (204, null);
    if (o.path == '/me/notifications:read-all') return (204, null);
    if (o.method == 'DELETE') return (204, null);
    return (404, null);
  }

  setUp(() {
    server = [
      notifJson(id: 'n1', actions: joinActions()),
      notifJson(id: 'n2', category: 'fund', type: 'dues_reminder', title: 'Nhắc đóng quỹ', route: '/clubs/c1/fund/topup', at: DateTime.now().subtract(const Duration(hours: 1))),
      notifJson(id: 'n3', category: 'match', type: 'match_rating_updated', title: '+18 Elo', read: true, at: DateTime.now().subtract(const Duration(hours: 2))),
    ];
    countsNow = countsJson();
  });

  test('loads the first page (filter + limit sent) and the unread counts; opens one socket on user:{id}', () async {
    final r = Rig(routes);
    await r.start();
    expect(r.list.items.map((n) => n.id), ['n1', 'n2', 'n3']);
    expect(r.list.loaded, isTrue);
    expect(r.counts.total, 2);
    final q = r.adapter.hits('GET', '/me/notifications').single.queryParameters;
    expect(q['filter'], 'all');
    expect(q['limit'], 20);
    expect(r.ws.last.sent.first['type'], 'auth');
    expect(r.ws.last.framesOf('sub').single['channel'], 'user:u-me');
  });

  test('WS notification.created inserts on top and bumps the badge without waiting for REST', () async {
    final r = Rig(routes);
    await r.start();
    countsNow = countsJson(total: 3, sessionMatch: 2);
    r.ws.last.push({
      'channel': 'user:u-me',
      'event': 'notification.created',
      'data': {'notification': notifJson(id: 'n9', category: 'session', type: 'session_last_slot', title: 'Còn 1 slot', at: DateTime.now())},
    });
    await pause(10);
    expect(r.list.items.first.id, 'n9');
    expect(r.counts.total, 3);
    await pause();
    expect(r.counts.sessionMatch, 2, reason: 'REST refresh is the authority');
  });

  test('a live notification of another tab is not inserted into the open tab', () async {
    final r = Rig(routes);
    await r.start();
    await r.ctl.setFilter(NotifFilter.fund);
    r.ws.last.push({'channel': 'user:u-me', 'event': 'notification.created', 'data': notifJson(id: 'n9', category: 'club')});
    await pause(10);
    expect(r.list.items.any((n) => n.id == 'n9'), isFalse);
    expect(r.adapter.hits('GET', '/me/notifications').last.queryParameters['filter'], 'fund');
  });

  test('unread_count frame replaces the counts; notification.updated replaces the row', () async {
    final r = Rig(routes);
    await r.start();
    countsNow = countsJson(total: 7, sessionMatch: 3, fund: 2, club: 2);
    r.ws.last.push({'channel': 'user:u-me', 'event': 'unread_count', 'data': countsJson(total: 7, sessionMatch: 3, fund: 2, club: 2)});
    r.ws.last.push({
      'channel': 'user:u-me',
      'event': 'notification.updated',
      'data': {'notification': notifJson(id: 'n1', actions: joinActions(), actionState: 'approved', read: true)},
    });
    await pause(60);
    expect(r.counts.total, 7);
    expect(r.counts.fund, 2);
    expect(r.list.items.firstWhere((n) => n.id == 'n1').actionState, 'approved');
  });

  test('notification.updated {ids, read:true} (another device read them) marks rows read locally, no list refetch', () async {
    final r = Rig(routes);
    await r.start();
    final before = r.adapter.hits('GET', '/me/notifications').length;
    r.ws.last.push({'type': 'event', 'channel': 'user:u-me', 'event': 'notification.updated', 'data': {'ids': ['n1', 'n2'], 'read': true}});
    await pause(60);
    expect(r.list.items.where((n) => n.unread), isEmpty);
    expect(r.adapter.hits('GET', '/me/notifications').length, before);
  });

  test('reconnect re-reads REST (list + counts)', () async {
    final r = Rig(routes);
    await r.start();
    final before = r.adapter.hits('GET', '/me/notifications').length;
    server = [notifJson(id: 'n7', title: 'Mới sau khi mất mạng')];
    r.ws.last.drop();
    await pause(150);
    expect(r.ws.conns, hasLength(2));
    expect(r.adapter.hits('GET', '/me/notifications').length, before + 1);
    expect(r.list.items.single.id, 'n7');
  });

  test('markRead is optimistic, POSTs :read and lowers only that tab count', () async {
    final r = Rig(routes);
    await r.start();
    final fut = r.ctl.markRead('n2');
    expect(r.list.items.firstWhere((n) => n.id == 'n2').unread, isFalse);
    expect(r.counts.fund, 0);
    await fut;
    expect(r.adapter.hits('POST', '/me/notifications/n2:read'), hasLength(1));
    await r.ctl.markRead('n2'); // already read → no second call
    expect(r.adapter.hits('POST', '/me/notifications/n2:read'), hasLength(1));
  });

  test('markAllRead sends filter + before, returns how many were unread, then refreshes the badge', () async {
    final r = Rig(routes);
    await r.start();
    countsNow = countsJson(total: 0, sessionMatch: 0, club: 0);
    final n = await r.ctl.markAllRead();
    expect(n, 2);
    final body = r.adapter.hits('POST', '/me/notifications:read-all').single.data as Map;
    expect(body['filter'], 'all');
    expect(DateTime.tryParse('${body['before']}'), isNotNull);
    expect(r.list.items.every((x) => !x.unread), isTrue);
    await pause();
    expect(r.counts.total, 0);
    expect(await r.ctl.markAllRead(), 0, reason: 'nothing unread → no request');
    expect(r.adapter.hits('POST', '/me/notifications:read-all'), hasLength(1));
  });

  test('delete removes the row at once and DELETEs it', () async {
    final r = Rig(routes);
    await r.start();
    await r.ctl.delete('n1');
    expect(r.list.items.any((n) => n.id == 'n1'), isFalse);
    expect(r.adapter.hits('DELETE', '/me/notifications/n1'), hasLength(1));
    expect(r.counts.total, 1);
  });

  test('loadMore follows next_cursor and de-duplicates', () async {
    final r = Rig((o) {
      if (o.path == '/me/notifications') {
        return o.queryParameters['cursor'] == null
            ? (200, pageOf([notifJson(id: 'a'), notifJson(id: 'b', at: DateTime.now().subtract(const Duration(days: 1)))], next: 'CUR'))
            : (200, pageOf([notifJson(id: 'b', at: DateTime.now().subtract(const Duration(days: 1))), notifJson(id: 'c', at: DateTime.now().subtract(const Duration(days: 2)))]));
      }
      return routes(o);
    });
    await r.start();
    expect(r.list.hasMore, isTrue);
    await r.ctl.loadMore();
    expect(r.list.items.map((n) => n.id), ['a', 'b', 'c']);
    expect(r.list.hasMore, isFalse);
    expect(r.adapter.hits('GET', '/me/notifications').last.queryParameters['cursor'], 'CUR');
  });

  group('actions (UC-11-03)', () {
    test('approve goes out at once and the card becomes approved + read', () async {
      final r = Rig((o) => o.path == '/me/notifications/n1/actions/approve' ? (200, <String, dynamic>{'ok': true}) : routes(o));
      await r.start();
      expect(await r.ctl.act('n1', 'approve'), isNull);
      final n = r.list.items.firstWhere((x) => x.id == 'n1');
      expect(n.actionState, 'approved');
      expect(n.unread, isFalse);
      expect(r.counts.total, 1);
    });

    test('server returning the updated notification wins over the local guess', () async {
      final r = Rig((o) => o.path == '/me/notifications/n1/actions/approve'
          ? (200, notifJson(id: 'n1', actions: joinActions(), actionState: 'approved', read: true, extra: {'handled_by': {'name': 'Lan Ngọc'}}))
          : routes(o));
      await r.start();
      await r.ctl.act('n1', 'approve');
      expect(r.list.items.firstWhere((x) => x.id == 'n1').handledByName, 'Lan Ngọc');
    });

    test('BE envelope {notification, action_state, result}: updated card + handled_by_name are used', () async {
      final r = Rig((o) => o.path == '/me/notifications/n1/actions/approve'
          ? (200, {
              'notification': notifJson(id: 'n1', actions: joinActions(), actionState: 'approved', read: true, extra: {'handled_by': 'u-me', 'handled_by_name': 'Hoàng'}),
              'action_state': 'approved',
              'result': {'member_count': 25},
            })
          : routes(o));
      await r.start();
      expect(await r.ctl.act('n1', 'approve'), isNull);
      final n = r.list.items.firstWhere((x) => x.id == 'n1');
      expect((n.actionState, n.handledByName, n.unread), ('approved', 'Hoàng', false));
    });

    test('ACTION_EXPIRED (410) keeps the card open for the inline "hết hạn" message', () async {
      final r = Rig((o) => o.path.contains('/actions/') ? err(410, 'ACTION_EXPIRED', 'x') : routes(o));
      await r.start();
      final e = await r.ctl.act('n1', 'approve');
      expect(e?.code, 'ACTION_EXPIRED');
      expect(r.list.actionErrors['n1']?.code, 'ACTION_EXPIRED');
      expect(r.list.items.firstWhere((x) => x.id == 'n1').actionState, isNull);
    });

    test('notification.updated {ids, action_state, handled_by_name}: another approver settled the card (BR-11-28)', () async {
      final r = Rig(routes);
      await r.start();
      r.ws.last.push({
        'type': 'event',
        'channel': 'user:u-me',
        'event': 'notification.updated',
        'data': {'ids': ['n1'], 'action_state': 'approved', 'handled_by_name': 'Lan Ngọc', 'handled_at': '2026-11-25T08:00:00Z'},
      });
      await pause(30);
      final n = r.list.items.firstWhere((x) => x.id == 'n1');
      expect((n.actionState, n.handledByName), ('approved', 'Lan Ngọc'));
      expect(n.unread, isTrue); // not read: the frame has no `read`
    });

    test('reject waits out the undo window, then fires once; undo cancels it', () async {
      final r = Rig((o) => o.path.contains('/actions/') ? (200, <String, dynamic>{}) : routes(o));
      await r.start();
      await r.ctl.act('n1', 'reject');
      expect(r.list.pendingActions, {'n1': 'reject'});
      await pause(20);
      expect(r.adapter.hits('POST', '/me/notifications/n1/actions/reject'), isEmpty);
      r.ctl.undo('n1');
      await pause(120);
      expect(r.adapter.hits('POST', '/me/notifications/n1/actions/reject'), isEmpty);
      expect(r.list.pendingActions, isEmpty);

      await r.ctl.act('n1', 'reject');
      await pause(200);
      expect(r.adapter.hits('POST', '/me/notifications/n1/actions/reject'), hasLength(1));
      expect(r.list.items.firstWhere((x) => x.id == 'n1').actionState, 'rejected');
      expect(r.list.pendingActions, isEmpty);
    });

    test('disposing the notifier flushes a rejection that was still in its undo window', () async {
      final r = Rig((o) => o.path.contains('/actions/') ? (200, <String, dynamic>{}) : routes(o), undo: const Duration(seconds: 30));
      await r.start();
      await r.ctl.act('n1', 'reject');
      r.c.invalidate(notificationsProvider);
      await pause();
      expect(r.adapter.hits('POST', '/me/notifications/n1/actions/reject'), hasLength(1));
    });

    test('ACTION_ALREADY_HANDLED → card shows who handled it', () async {
      final r = Rig((o) => o.path.contains('/actions/')
          ? err(409, 'ACTION_ALREADY_HANDLED', 'Đã xử lý', {'action_state': 'approved', 'handled_by_name': 'Lan Ngọc'})
          : routes(o));
      await r.start();
      final e = await r.ctl.act('n1', 'approve');
      expect(e?.code, 'ACTION_ALREADY_HANDLED');
      final n = r.list.items.firstWhere((x) => x.id == 'n1');
      expect(n.actionState, 'approved');
      expect(n.handledByName, 'Lan Ngọc');
    });

    test('PERMISSION_DENIED / ACTION_EXPIRED / module errors are kept per notification', () async {
      for (final code in ['PERMISSION_DENIED', 'ACTION_EXPIRED', 'PLAN_MEMBER_LIMIT']) {
        final r = Rig((o) => o.path.contains('/actions/') ? err(403, code, 'x') : routes(o));
        await r.start();
        await r.ctl.act('n1', 'approve');
        expect(r.list.actionErrors['n1']?.code, code);
        expect(r.list.items.firstWhere((x) => x.id == 'n1').actionState, isNull);
      }
    });

    test('NOTIFICATION_NOT_FOUND removes the row', () async {
      final r = Rig((o) => o.path.contains('/actions/') ? err(404, 'NOTIFICATION_NOT_FOUND', 'x') : routes(o));
      await r.start();
      await r.ctl.act('n1', 'approve');
      expect(r.list.items.any((n) => n.id == 'n1'), isFalse);
    });
  });

  group('models', () {
    test('route appends query params', () {
      final n = AppNotification.fromJson(notifJson(route: '/clubs/c1/members', extra: {'query': {'tab': 'requests', 'focus': 'r 1'}}));
      expect(n.route, '/clubs/c1/members?tab=requests&focus=r+1');
    });

    test('tab mapping follows BR-11-19 (system only under All)', () {
      expect(NotifFilter.tabOf('session'), NotifFilter.sessionMatch);
      expect(NotifFilter.tabOf('match'), NotifFilter.sessionMatch);
      expect(NotifFilter.tabOf('social'), NotifFilter.club);
      expect(NotifFilter.tabOf('system'), isNull);
      final sys = AppNotification.fromJson(notifJson(category: 'system'));
      expect(NotifFilter.all.accepts(sys), isTrue);
      expect(NotifFilter.club.accepts(sys), isFalse);
    });

    test('QuietHours round trip', () {
      const q = QuietHours(enabled: false, start: '23:00', end: '05:30');
      expect(QuietHours.fromJson(q.toJson()), q);
    });
  });
}
