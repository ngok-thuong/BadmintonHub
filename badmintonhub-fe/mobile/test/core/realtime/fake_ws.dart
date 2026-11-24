import 'dart:async';
import 'dart:convert';

import 'package:badminton_hub/core/realtime/realtime_client.dart';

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

Future<void> settle([int ms = 40]) => Future<void>.delayed(Duration(milliseconds: ms));
