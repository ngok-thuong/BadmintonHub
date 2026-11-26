// Wire contract of `/api/v1/ws` (docs/backend/API-CONVENTIONS §6, F11 §7). Every frame key, event name and
// channel format lives here so aligning with the backend is a one-file change.
import 'dart:convert';

abstract final class Rt {
  static const path = '/ws';

  // client → server frames
  static const frameAuth = 'auth';
  static const frameSub = 'sub';
  static const frameUnsub = 'unsub';
  static const framePing = 'ping';

  // control frames from the server (anything else with a `channel` is an event)
  static const controlTypes = {
    'auth_ok',
    'authenticated',
    'ready',
    'sub_ok',
    'subscribed',
    'unsub_ok',
    'unsubscribed',
    'pong',
    'error',
    'sub_error',
    'sub_denied',
  };

  // channels
  static String user(String id) => 'user:$id';
  static String clubFund(String clubId) => 'club:$clubId:fund';
  static String session(String id) => 'session:$id';
  static String match(String id) => 'match:$id';

  // events on `user:{id}` (F11 §7 names, API-CONVENTIONS §6 short form)
  static const evNotificationCreated = {'notification.created', 'notification'};
  static const evNotificationUpdated = {'notification.updated'};
  static const evUnreadCount = {'unread_count'};

  /// `{intent_id, status, fund_id}`: the user's own payment intent changed (paid, mismatch, expired…).
  static const evPaymentIntentUpdated = 'payment_intent.updated';

  // events on `club:{id}:fund` — `topup_received` is `{club_id, fund_id, intent_id, user_id}`, sent to every
  // member of the club (only on a match; mismatch/expiry arrive as `payment_intent.updated` on `user:{id}`)
  static const evTopupReceived = 'topup_received';
  static const evExpenseStatus = 'expense_status';

  /// Close codes that mean "your token is not good": refresh it before reconnecting.
  static const closeUnauthorized = {1008, 4001, 4401, 4403};

  /// Too many connections for this user or too many frames per minute (server O-3 caps): wait before retrying.
  static const closeThrottled = 4429;
}

Object? _decode(Object? raw) {
  if (raw is! String) return raw;
  try {
    return jsonDecode(raw);
  } catch (_) {
    return null;
  }
}

/// One server push, normalised from whatever spelling the frame used.
class RealtimeEvent {
  const RealtimeEvent({required this.channel, required this.event, this.data = const {}});
  final String channel;
  final String event;
  final Map<String, dynamic> data;

  /// Frames are `{"channel":…, "event"|"type":…, "data"|"payload":{…}}`. Returns null for control frames,
  /// heartbeats and anything that is not an event.
  static RealtimeEvent? parse(Object? raw) {
    final j = _decode(raw);
    if (j is! Map) return null;
    final channel = j['channel'];
    if (channel is! String) return null;
    final type = j['type'];
    final event = j['event'] ?? j['name'] ?? (type is String && type != 'event' ? type : null);
    if (event is! String || Rt.controlTypes.contains(event)) return null;
    final d = j['data'] ?? j['payload'];
    return RealtimeEvent(channel: channel, event: event, data: d is Map ? Map<String, dynamic>.from(d) : const {});
  }

  /// `sub` rejected by the server (no permission on the channel): returns that channel.
  static String? deniedChannel(Object? raw) {
    final j = _decode(raw);
    if (j is! Map) return null;
    final t = j['type'] ?? j['event'];
    if ((t == 'sub_error' || t == 'sub_denied' || t == 'error') && j['channel'] is String) return j['channel'] as String;
    return null;
  }
}
