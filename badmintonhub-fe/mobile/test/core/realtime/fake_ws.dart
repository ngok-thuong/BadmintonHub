import 'dart:async';
import 'dart:convert';

import 'package:badminton_hub/core/realtime/realtime_client.dart';
import 'package:badminton_hub/core/realtime/realtime_providers.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/auth/data/session_manager.dart';
import 'package:badminton_hub/features/auth/data/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../features/sessions/harness.dart' show testUser;

/// In-memory socket: [sent] are the client frames, [push] plays a server frame, [drop] closes from the server.
class FakeWsConn implements WsConn {
  final _in = StreamController<dynamic>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;
  @override
  int? closeCode;

  @override
  Stream<dynamic> get messages => _in.stream;

  @override
  void send(String frame) => sent.add(jsonDecode(frame) as Map<String, dynamic>);

  void push(Object frame) => _in.add(frame is String ? frame : jsonEncode(frame));

  void drop({int? code}) {
    closeCode = code;
    _in.close();
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!_in.isClosed) await _in.close();
  }

  List<Map<String, dynamic>> framesOf(String type) => [
    for (final f in sent)
      if (f['type'] == type) f,
  ];
}

/// Hands out one [FakeWsConn] per connect; [failNext] makes the next N connects throw.
class FakeWsServer {
  final conns = <FakeWsConn>[];
  final uris = <Uri>[];
  int failNext = 0;

  FakeWsConn get last => conns.last;

  Future<WsConn> connect(Uri uri) async {
    uris.add(uri);
    if (failNext > 0) {
      failNext--;
      throw StateError('connect refused');
    }
    final c = FakeWsConn();
    conns.add(c);
    return c;
  }
}

Future<void> pause([int ms = 40]) => Future<void>.delayed(Duration(milliseconds: ms));

/// Provider overrides that put [server] behind the app's socket, with a signed-in session token and fast backoff.
List<Override> realtimeOverrides(FakeWsServer server) => [
  realtimeConnectorProvider.overrideWithValue(server.connect),
  realtimeBackoffProvider.overrideWithValue((_) => const Duration(milliseconds: 10)),
  sessionManagerProvider.overrideWithValue(SessionManager(MemoryTokenStorage())..set(const AuthTokens(accessToken: 'acc-1', refreshToken: 'ref-1'), testUser)),
];
