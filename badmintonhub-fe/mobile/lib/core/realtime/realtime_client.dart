// WebSocket client for `/api/v1/ws`: first frame `{"type":"auth","token"}`, ref-counted channel subscriptions
// replayed after every reconnect, `ping` every 25 s, exponential backoff with jitter. On every reconnect it fires
// [reconnected] so owners re-read REST state (API-CONVENTIONS §6: the socket never replays missed events).
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'realtime_protocol.dart';

enum RealtimeStatus { idle, connecting, open, backoff }

/// A live socket as the client sees it. Production wraps `web_socket_channel`; tests pass a fake.
abstract class WsConn {
  Stream<dynamic> get messages;
  void send(String frame);
  int? get closeCode;
  Future<void> close();
}

typedef WsConnector = Future<WsConn> Function(Uri uri);

class _ChannelConn implements WsConn {
  _ChannelConn(this._ch);
  final WebSocketChannel _ch;
  @override
  Stream<dynamic> get messages => _ch.stream;
  @override
  void send(String frame) => _ch.sink.add(frame);
  @override
  int? get closeCode => _ch.closeCode;
  @override
  Future<void> close() => _ch.sink.close();
}

Future<WsConn> connectWebSocket(Uri uri) async {
  final ch = WebSocketChannel.connect(uri);
  await ch.ready;
  return _ChannelConn(ch);
}

/// `http://host/api/v1` → `ws://host/api/v1/ws`.
Uri realtimeUri(String apiBase) {
  final u = Uri.parse(apiBase);
  return u.replace(scheme: u.scheme == 'https' ? 'wss' : 'ws', path: '${u.path.replaceAll(RegExp(r'/+$'), '')}${Rt.path}');
}

/// 1, 2, 4, 8, 16, 30, 30… seconds plus up to half a second of jitter.
Duration defaultBackoff(int attempt) {
  final secs = min(30, 1 << min(attempt, 5));
  return Duration(milliseconds: secs * 1000 + Random().nextInt(500));
}

class RealtimeClient {
  RealtimeClient({
    required this.uri,
    required this.token,
    this.refreshToken,
    WsConnector? connector,
    this.backoff = defaultBackoff,
    this.pingEvery = const Duration(seconds: 25),
    this.throttledDelay = const Duration(seconds: 60),
  }) : _connector = connector ?? connectWebSocket;

  final Uri uri;

  /// Read on every (re)connect so a rotated access token is used.
  final String? Function() token;

  /// Called after the server closed the socket as unauthorised; should rotate the access token.
  final Future<void> Function()? refreshToken;
  final WsConnector _connector;
  final Duration Function(int attempt) backoff;
  final Duration pingEvery;

  /// Wait after a 4429 close (rate limited / too many sockets) instead of the normal backoff.
  final Duration throttledDelay;

  final _events = StreamController<RealtimeEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();
  final _denied = StreamController<String>.broadcast();
  final status = ValueNotifier<RealtimeStatus>(RealtimeStatus.idle);
  final _refs = <String, int>{};

  WsConn? _conn;
  Timer? _retry;
  Timer? _ping;
  int _attempt = 0;
  bool _wanted = false;
  bool _everOpened = false;
  int _generation = 0;

  Stream<RealtimeEvent> get events => _events.stream;

  /// Fires after a connection that follows an earlier one (REST state may be stale).
  Stream<void> get reconnected => _reconnected.stream;

  /// Channels the server refused (no permission): subscribers should fall back to REST.
  Stream<String> get denied => _denied.stream;

  bool get isOpen => status.value == RealtimeStatus.open;
  Set<String> get channels => _refs.keys.toSet();

  void connect() {
    if (_wanted) return;
    _wanted = true;
    _attempt = 0;
    unawaited(_open());
  }

  Future<void> disconnect() async {
    _wanted = false;
    _generation++;
    _retry?.cancel();
    _retry = null;
    _stopPing();
    final c = _conn;
    _conn = null;
    status.value = RealtimeStatus.idle;
    try {
      await c?.close();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
    await _reconnected.close();
    await _denied.close();
    status.dispose();
  }

  /// Ref-counted: the server `sub` goes out on the first listener, `unsub` when the last one leaves.
  /// Events of [channel] reach [onEvent]; call the returned function to stop.
  VoidCallback subscribe(String channel, void Function(RealtimeEvent e) onEvent) {
    final sub = events.where((e) => e.channel == channel).listen(onEvent);
    final first = (_refs[channel] = (_refs[channel] ?? 0) + 1) == 1;
    if (first && isOpen) _send({'type': Rt.frameSub, 'channel': channel});
    var done = false;
    return () {
      if (done) return;
      done = true;
      unawaited(sub.cancel());
      final n = (_refs[channel] ?? 1) - 1;
      if (n <= 0) {
        _refs.remove(channel);
        if (isOpen) _send({'type': Rt.frameUnsub, 'channel': channel});
      } else {
        _refs[channel] = n;
      }
    };
  }

  void _send(Map<String, dynamic> frame) {
    try {
      _conn?.send(jsonEncode(frame));
    } catch (_) {}
  }

  Future<void> _open() async {
    if (!_wanted) return;
    final gen = ++_generation;
    final t = token();
    if (t == null) {
      status.value = RealtimeStatus.idle; // signed out between scheduling and now
      return;
    }
    status.value = RealtimeStatus.connecting;
    WsConn conn;
    try {
      conn = await _connector(uri);
    } catch (_) {
      if (gen == _generation) _scheduleRetry();
      return;
    }
    if (gen != _generation || !_wanted) {
      unawaited(conn.close().catchError((_) {}));
      return;
    }
    _conn = conn;
    _send({'type': Rt.frameAuth, 'token': t}); // first frame, never in the URL
    for (final ch in _refs.keys) {
      _send({'type': Rt.frameSub, 'channel': ch});
    }
    status.value = RealtimeStatus.open;
    _attempt = 0;
    if (_everOpened) _reconnected.add(null);
    _everOpened = true;
    _ping = Timer.periodic(pingEvery, (_) => _send({'type': Rt.framePing}));
    conn.messages.listen(
      _onMessage,
      onDone: () => _onClosed(gen, conn),
      onError: (Object _) => _onClosed(gen, conn),
      cancelOnError: true,
    );
  }

  void _onMessage(dynamic raw) {
    final denied = RealtimeEvent.deniedChannel(raw);
    if (denied != null) {
      _denied.add(denied);
      return;
    }
    final e = RealtimeEvent.parse(raw);
    if (e != null) _events.add(e);
  }

  void _onClosed(int gen, WsConn conn) {
    if (gen != _generation || !_wanted) return;
    _stopPing();
    _conn = null;
    final unauthorized = Rt.closeUnauthorized.contains(conn.closeCode);
    final refresh = refreshToken;
    if (unauthorized && refresh != null) {
      unawaited(refresh().catchError((_) {}).whenComplete(_scheduleRetry));
    } else if (conn.closeCode == Rt.closeThrottled) {
      // Reconnecting at once would be refused again: back off for a minute.
      _scheduleRetry(after: throttledDelay);
    } else {
      _scheduleRetry();
    }
  }

  void _scheduleRetry({Duration? after}) {
    if (!_wanted) return;
    status.value = RealtimeStatus.backoff;
    _retry?.cancel();
    final wait = backoff(_attempt++);
    _retry = Timer(after != null && after > wait ? after : wait, () => unawaited(_open()));
  }

  void _stopPing() {
    _ping?.cancel();
    _ping = null;
  }
}
