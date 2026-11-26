// State of the notification centre and of the bell badge. Both are fed by REST and kept live by the
// `user:{id}` WebSocket channel (BR-11-15); after a reconnect they re-read REST (API-CONVENTIONS §6).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/realtime/realtime_protocol.dart';
import '../../../core/realtime/realtime_providers.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../auth/data/auth_providers.dart';
import 'notification_api.dart';
import 'notification_models.dart';

/// The signed-in user's id, or null (signed out / locked / session still restoring).
final liveUserIdProvider = Provider<String?>((ref) {
  return ref.watch(authControllerProvider.select((s) => s.status == AuthStatus.signedIn ? s.user?.id : null));
});

/// The notification inside a `notification.created|updated` frame: nested under `notification`, or flat.
AppNotification? notificationFromEvent(RealtimeEvent e) {
  final d = e.data;
  final n = d['notification'];
  if (n is Map) return AppNotification.fromJson(Map<String, dynamic>.from(n));
  if (d['id'] != null && d['title'] != null) return AppNotification.fromJson(d);
  return null;
}

/// `user:{id}` events → callbacks. Returns the teardown. Shared by the badge and the list.
void Function() listenUserChannel(
  Ref ref,
  String userId, {
  void Function(AppNotification? n, RealtimeEvent e)? onCreated,
  void Function(AppNotification? n, RealtimeEvent e)? onUpdated,
  void Function(RealtimeEvent e)? onUnreadCount,
  required void Function() onReconnected,
}) {
  final rt = ref.read(realtimeClientProvider);
  final off = rt.subscribe(Rt.user(userId), (e) {
    if (Rt.evNotificationCreated.contains(e.event)) {
      onCreated?.call(notificationFromEvent(e), e);
    } else if (Rt.evNotificationUpdated.contains(e.event)) {
      onUpdated?.call(notificationFromEvent(e), e);
    } else if (Rt.evUnreadCount.contains(e.event)) {
      onUnreadCount?.call(e);
    }
  });
  final re = rt.reconnected.listen((_) => onReconnected());
  return () {
    off();
    unawaited(re.cancel());
  };
}

// ───────────────────────────────────────────────────────────── bell badge

class UnreadCountsController extends Notifier<UnreadCounts> {
  @override
  UnreadCounts build() {
    final uid = ref.watch(liveUserIdProvider);
    if (uid == null) return UnreadCounts.zero;
    final off = listenUserChannel(
      ref,
      uid,
      onCreated: (n, _) {
        if (n != null && n.unread) state = state.adjusted(n.category, 1);
        unawaited(refresh());
      },
      onUpdated: (_, _) => unawaited(refresh()),
      onUnreadCount: (e) {
        if (e.data.containsKey('session_match')) {
          state = UnreadCounts.fromJson(e.data);
        } else {
          unawaited(refresh());
        }
      },
      onReconnected: () => unawaited(refresh()),
    );
    ref.onDispose(off);
    Future.microtask(refresh);
    return UnreadCounts.zero;
  }

  Future<void> refresh() async {
    try {
      final c = await ref.read(notificationRepositoryProvider).unreadCount();
      if (ref.mounted) state = c;
    } catch (_) {
      // The badge is best effort; the next event or screen visit refreshes it.
    }
  }

  void adjust(String category, int delta) => state = state.adjusted(category, delta);
}

final unreadCountsProvider = NotifierProvider<UnreadCountsController, UnreadCounts>(UnreadCountsController.new);

// ───────────────────────────────────────────────────────────── list

class NotifListState {
  const NotifListState({
    this.filter = NotifFilter.all,
    this.items = const [],
    this.nextCursor,
    this.loaded = false,
    this.loadingMore = false,
    this.error,
    this.pendingActions = const {},
    this.actionErrors = const {},
  });
  final NotifFilter filter;
  final List<AppNotification> items;
  final String? nextCursor;
  final bool loaded, loadingMore;
  final ApiException? error;

  /// notification id → action id waiting out its 5 s undo window (BR-11-25).
  final Map<String, String> pendingActions;

  /// notification id → why the action cannot be done (ACTION_ALREADY_HANDLED / PERMISSION_DENIED / ACTION_EXPIRED / module code).
  final Map<String, ApiException> actionErrors;

  bool get hasMore => nextCursor != null;

  NotifListState copyWith({
    NotifFilter? filter,
    List<AppNotification>? items,
    Object? nextCursor = _keep,
    bool? loaded,
    bool? loadingMore,
    Object? error = _keep,
    Map<String, String>? pendingActions,
    Map<String, ApiException>? actionErrors,
  }) => NotifListState(
    filter: filter ?? this.filter,
    items: items ?? this.items,
    nextCursor: identical(nextCursor, _keep) ? this.nextCursor : nextCursor as String?,
    loaded: loaded ?? this.loaded,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as ApiException?,
    pendingActions: pendingActions ?? this.pendingActions,
    actionErrors: actionErrors ?? this.actionErrors,
  );
}

const _keep = Object();

/// Actions that wait the undo window before the call goes out (BR-11-25: "Từ chối" can be undone for 5 s).
const deferredActions = {'reject', 'decline'};
/// Overridable so tests do not wait 5 s.
final undoWindowProvider = Provider<Duration>((ref) => const Duration(seconds: 5));

/// Local `action_state` when the server answers without the updated notification.
String actionStateFor(String action) => switch (action) {
  'approve' => 'approved',
  'reject' => 'rejected',
  'accept' => 'accepted',
  'decline' => 'declined',
  'confirm' => 'confirmed',
  _ => action,
};

class NotificationsController extends Notifier<NotifListState> {
  final _timers = <String, Timer>{};
  final _pending = <String, String>{}; // mirror of state.pendingActions for onDispose (state is off limits there)
  int _loadSeq = 0;

  NotificationRepository get _repo => ref.read(notificationRepositoryProvider);

  @override
  NotifListState build() {
    final uid = ref.watch(liveUserIdProvider);
    final repo = _repo;
    ref.onDispose(() => _flushPending(repo));
    if (uid == null) return const NotifListState();
    final off = listenUserChannel(
      ref,
      uid,
      onCreated: (n, _) {
        if (n == null) {
          unawaited(load());
        } else {
          _upsert(n);
        }
      },
      onUpdated: (n, e) {
        final ids = e.data['ids'];
        if (n != null && e.data['collapsed'] == true) {
          _collapse(n, ids is List ? {for (final i in ids) '$i'} : const {});
        } else if (n != null) {
          _upsert(n);
        } else if (ids is List && (e.data['read'] == true || e.data['action_state'] is String)) {
          // `{ids:[…], read:true}`: another device read them. `{ids, action_state, handled_by_name}`: somebody
          // acted on them (this user on another device, or another approver, BR-11-28).
          final set = {for (final i in ids) '$i'};
          final now = DateTime.now();
          final st = e.data['action_state'];
          final by = e.data['handled_by_name'];
          state = state.copyWith(
            items: [
              for (final x in state.items)
                if (!set.contains(x.id))
                  x
                else
                  x.copyWith(
                    readAt: e.data['read'] == true ? (x.readAt ?? now) : null,
                    actionState: st is String ? st : null,
                    data: st is String ? {...x.data, if (by is String) 'handled_by_name': by} : null,
                  ),
            ],
          );
        } else {
          unawaited(load());
        }
      },
      onReconnected: () => unawaited(load()),
    );
    ref.onDispose(off);
    Future.microtask(load);
    return const NotifListState();
  }

  /// First page of [filter] (default: the current one). Keeps what is on screen while it loads.
  Future<void> load({NotifFilter? filter}) async {
    final f = filter ?? state.filter;
    final seq = ++_loadSeq;
    if (f != state.filter) state = state.copyWith(filter: f, items: const [], nextCursor: null, loaded: false, error: null);
    try {
      final page = await _repo.list(filter: f);
      if (!ref.mounted || seq != _loadSeq) return;
      state = state.copyWith(items: _sorted(page.items), nextCursor: page.nextCursor, loaded: true, error: null, loadingMore: false);
    } catch (e) {
      if (!ref.mounted || seq != _loadSeq) return;
      state = state.copyWith(loaded: true, error: e is ApiException ? e : ApiException('UNKNOWN', '$e'));
    }
  }

  Future<void> setFilter(NotifFilter f) => f == state.filter ? Future.value() : load(filter: f);

  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    if (cursor == null || state.loadingMore) return;
    final f = state.filter;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await _repo.list(filter: f, cursor: cursor);
      if (!ref.mounted || f != state.filter) return;
      final known = {for (final n in state.items) n.id};
      state = state.copyWith(items: _sorted([...state.items, ...page.items.where((n) => !known.contains(n.id))]), nextCursor: page.nextCursor, loadingMore: false);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loadingMore: false);
    }
  }

  static List<AppNotification> _sorted(List<AppNotification> l) => [...l]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// A live `created` / `updated` frame: replaces the same id (collapse, action_state sync) or inserts on top.
  void _upsert(AppNotification n) {
    if (!state.filter.accepts(n)) return;
    final i = state.items.indexWhere((x) => x.id == n.id);
    final items = [...state.items];
    if (i >= 0) {
      items[i] = n;
    } else {
      items.add(n);
    }
    state = state.copyWith(items: _sorted(items));
  }

  /// BR-11-04 collapse (`notification.updated` with `collapsed: true`): the server rewrote an unread row in
  /// place (new text, type, `created_at`). The old card goes away and the new one sits on top, unread — never a
  /// second card for the same thing.
  void _collapse(AppNotification n, Set<String> ids) {
    final gone = {...ids, n.id};
    final rest = [for (final x in state.items) if (!gone.contains(x.id)) x];
    final fresh = n.unread ? n : n.copyWith(clearRead: true);
    state = state.copyWith(
      items: state.filter.accepts(fresh) ? [fresh, ...rest] : rest,
      actionErrors: {...state.actionErrors}..removeWhere((k, _) => gone.contains(k)),
    );
  }

  void _replace(String id, AppNotification Function(AppNotification) f) {
    state = state.copyWith(items: [for (final n in state.items) n.id == id ? f(n) : n]);
  }

  AppNotification? _find(String id) {
    for (final n in state.items) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Tap on a card: read locally at once, then tell the server. A 404 means it was deleted elsewhere.
  Future<void> markRead(String id) async {
    final n = _find(id);
    if (n == null || !n.unread) return;
    _replace(id, (x) => x.copyWith(readAt: DateTime.now()));
    ref.read(unreadCountsProvider.notifier).adjust(n.category, -1);
    try {
      await _repo.markRead(id);
    } on ApiException catch (e) {
      if (e.code == 'NOTIFICATION_NOT_FOUND' && ref.mounted) state = state.copyWith(items: [for (final x in state.items) if (x.id != id) x]);
    }
  }

  /// "Đánh dấu đã đọc" for the open tab. Returns how many were unread on screen (0 → nothing was sent).
  Future<int> markAllRead() async {
    final unread = state.items.where((n) => n.unread).toList();
    if (unread.isEmpty) return 0;
    final now = DateTime.now();
    final ids = {for (final n in unread) n.id};
    state = state.copyWith(items: [for (final n in state.items) ids.contains(n.id) ? n.copyWith(readAt: now) : n]);
    try {
      await _repo.readAll(filter: state.filter, before: now);
    } catch (_) {
      // Revert: the server did not take it.
      if (ref.mounted) state = state.copyWith(items: [for (final n in state.items) ids.contains(n.id) ? n.copyWith(clearRead: true) : n]);
      rethrow;
    } finally {
      if (ref.mounted) unawaited(ref.read(unreadCountsProvider.notifier).refresh());
    }
    return unread.length;
  }

  /// Swipe-to-delete (hard delete, BR-11-21). The row is gone at once; NOTIFICATION_NOT_FOUND is fine.
  Future<void> delete(String id) async {
    final n = _find(id);
    if (n == null) return;
    state = state.copyWith(items: [for (final x in state.items) if (x.id != id) x]);
    if (n.unread) ref.read(unreadCountsProvider.notifier).adjust(n.category, -1);
    try {
      await _repo.delete(id);
    } on ApiException catch (e) {
      if (e.code != 'NOTIFICATION_NOT_FOUND') unawaited(load());
    }
  }

  // ─────────────────────────────────────────── in-notification actions (UC-11-03)

  /// "Duyệt / Chấp nhận / Xác nhận" go out now; "Từ chối / Bỏ qua" wait the undo window and can be [undo]ne.
  Future<ApiException?> act(String id, String action) async {
    if (state.pendingActions.containsKey(id)) return null;
    if (deferredActions.contains(action)) {
      _pending[id] = action;
      state = state.copyWith(pendingActions: {...state.pendingActions, id: action});
      _timers[id] = Timer(ref.read(undoWindowProvider), () => unawaited(_fire(id, action)));
      return null;
    }
    return _run(id, action);
  }

  void undo(String id) {
    _timers.remove(id)?.cancel();
    _pending.remove(id);
    final p = {...state.pendingActions}..remove(id);
    state = state.copyWith(pendingActions: p);
  }

  Future<void> _fire(String id, String action) async {
    _timers.remove(id);
    await _run(id, action);
    _pending.remove(id);
    if (ref.mounted) state = state.copyWith(pendingActions: {...state.pendingActions}..remove(id));
  }

  /// Leaving the screen / signing out must not swallow a "Từ chối" that was waiting out its undo window.
  void _flushPending(NotificationRepository repo) {
    final pending = {..._pending};
    _pending.clear();
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    pending.forEach((id, action) => unawaited(repo.runAction(id, action).then<void>((_) {}, onError: (Object _) {})));
  }

  Future<ApiException?> _run(String id, String action) async {
    try {
      final updated = await _repo.runAction(id, action);
      if (!ref.mounted) return null;
      final was = _find(id);
      if (updated != null) {
        _replace(id, (_) => updated.readAt == null ? updated.copyWith(readAt: DateTime.now()) : updated);
      } else {
        _replace(id, (n) => n.copyWith(readAt: n.readAt ?? DateTime.now(), actionState: actionStateFor(action)));
      }
      if (was != null && was.unread) ref.read(unreadCountsProvider.notifier).adjust(was.category, -1);
      return null;
    } on ApiException catch (e) {
      if (!ref.mounted) return e;
      switch (e.code) {
        case 'ACTION_ALREADY_HANDLED':
          final st = e.details['action_state'];
          final by = e.details['handled_by_name'];
          _replace(
            id,
            (n) => n.copyWith(
              actionState: st is String ? st : 'handled',
              data: {...n.data, if (by is String) 'handled_by_name': by},
            ),
          );
        case 'PERMISSION_DENIED' || 'ACTION_EXPIRED' || 'ACTION_NOT_ALLOWED':
          state = state.copyWith(actionErrors: {...state.actionErrors, id: e});
        case 'NOTIFICATION_NOT_FOUND':
          state = state.copyWith(items: [for (final x in state.items) if (x.id != id) x]);
        default:
          state = state.copyWith(actionErrors: {...state.actionErrors, id: e});
      }
      return e;
    }
  }
}

final notificationsProvider = NotifierProvider<NotificationsController, NotifListState>(NotificationsController.new);

// ───────────────────────────────────────────────────────────── quiet hours

final quietHoursProvider = FutureProvider<QuietHours>((ref) async {
  if (ref.watch(liveUserIdProvider) == null) return const QuietHours();
  return ref.watch(notificationRepositoryProvider).quietHours();
});
