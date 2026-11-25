// LiveScorer: optimistic scoring + durable outbox → POST /matches/{id}/events (UC-06-02, BR-06-13…16, F06 §5.2).
import 'dart:convert';

import 'package:badminton_hub/features/matches/data/live_scorer.dart';
import 'package:badminton_hub/features/matches/data/match_api.dart';
import 'package:badminton_hub/features/matches/data/match_models.dart';
import 'package:badminton_hub/features/matches/domain/scoring_engine.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';
import 'match_fixtures.dart';

List<Map<String, dynamic>> sentEvents(RequestOptions o) => [for (final e in (o.data as Map)['events'] as List) Map<String, dynamic>.from(e as Map)];

/// Server double: acks contiguous seqs, remembers client_event_ids (duplicates), can go offline.
class FakeServer {
  bool offline = false;
  int last = 0;
  final seen = <String, int>{};
  final log = <Map<String, dynamic>>[];
  late final adapter = ScriptedAdapter(handle);

  Reply handle(RequestOptions o) {
    if (offline) return (-1, null);
    if (o.method == 'POST' && o.path == '/matches/m1/events') {
      final accepted = <int>[], dup = <int>[];
      for (final e in sentEvents(o)) {
        final cid = e['client_event_id'] as String;
        if (seen.containsKey(cid)) {
          dup.add(seen[cid]!);
          continue;
        }
        final seq = e['seq'] as int;
        if (seq != last + 1) return err(409, 'SEQ_GAP', 'gap', {'last_seq': last});
        seen[cid] = seq;
        last = seq;
        accepted.add(seq);
        log.add(eventJson(seq, e['kind'] as String, team: e['team'] as String?, reverts: e['reverts_seq'] as int?, cid: cid));
      }
      return (200, ackJson(accepted, duplicates: dup, lastSeq: last));
    }
    if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson(lastSeq: last));
    if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, log);
    return (404, null);
  }
}

void main() {
  late FakeServer server;
  late MemoryOutboxStore store;
  late LiveScorer scorer;
  var n = 0;

  var retry = const Duration(milliseconds: 5);
  LiveScorer make() => LiveScorer(
    matchId: 'm1',
    repo: MatchRepository(dioWith(server.adapter), meId: uTK),
    store: store,
    rules: const MatchRules(),
    newId: () => 'e${++n}',
    retryDelay: (_) => retry,
  );

  Future<void> until(bool Function() cond) async {
    for (var i = 0; i < 200 && !cond(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> idle() => until(() => scorer.pendingCount == 0 && scorer.sync == SyncState.synced);

  setUp(() async {
    n = 0;
    retry = const Duration(milliseconds: 5);
    server = FakeServer();
    store = MemoryOutboxStore();
    scorer = make();
    await scorer.hydrate(const [], serverLastSeq: 0);
  });
  tearDown(() => scorer.dispose());

  test('a point updates the engine at once and is sent with client_event_id, seq and the state after it', () async {
    final ev = scorer.point(Team.a);
    expect(ev?.type, ScoreEventType.point);
    expect(scorer.engine.state.scoreA, 1);
    expect(scorer.pendingCount, 1);
    await idle();
    expect(scorer.pendingCount, 0);
    expect(server.last, 1);
    final sent = sentEvents(server.adapter.hits('POST', '/matches/m1/events').first).single;
    expect(sent['client_event_id'], 'e1');
    expect(sent['seq'], 1);
    expect(sent['kind'], 'point');
    expect(sent['team'], 'A');
    expect(sent['score_a_after'], 1);
    expect(sent['score_b_after'], 0);
    expect(sent['server_team'], 'A');
    expect(sent['server_side'], 'left'); // 1 is odd → left box (rule 5)
    expect(sent['occurred_at'], isA<String>());
  });

  test('offline: events wait in the durable outbox, then go out in seq order when the network is back', () async {
    retry = const Duration(seconds: 30);
    server.offline = true;
    scorer.point(Team.a);
    scorer.point(Team.b);
    scorer.undo();
    await until(() => scorer.sync == SyncState.offline);
    expect(scorer.sync, SyncState.offline);
    expect(scorer.pendingCount, 3);
    expect([for (final e in await store.load('m1')) e.seq], [1, 2, 3]);
    expect(scorer.engine.state.scoreA, 1);
    expect(scorer.engine.state.scoreB, 0);

    server.offline = false;
    await scorer.flush(); // reconnect / manual retry
    await idle();
    expect(scorer.pendingCount, 0);
    expect(server.last, 3);
    expect([for (final e in server.log) e['kind']], ['point', 'point', 'undo']);
    expect(server.log.last['reverts_seq'], 2); // undo points at the latest live point (D-06-01)
    expect(await store.load('m1'), isEmpty);
  });

  test('a resend after a timeout is acknowledged as a duplicate, not stored twice', () async {
    scorer.point(Team.a);
    await idle();
    // Simulate the ack being lost: the same event is still queued and goes again.
    final again = PendingEvent.fromJson(sentEvents(server.adapter.hits('POST', '/matches/m1/events').first).single);
    final r = await MatchRepository(dioWith(server.adapter)).postEvents('m1', [again.toJson()]);
    expect(r.accepted, isEmpty);
    expect(r.duplicates, [1]);
    expect(server.log, hasLength(1));
  });

  test('a game-ending point carries the final game score; the next game starts 0–0 with the winner serving', () async {
    for (var i = 0; i < 21; i++) {
      scorer.point(Team.a);
    }
    await idle();
    final all = [for (final o in server.adapter.hits('POST', '/matches/m1/events')) ...sentEvents(o)];
    final last = all.last;
    expect(last['seq'], 21);
    expect(last['score_a_after'], 21);
    expect(last['score_b_after'], 0);
    expect(last['server_side'], 'left');
    expect(scorer.engine.state.games.single, const GameResult(21, 0, Team.a));
    expect(scorer.engine.state.scoreA, 0);
  });

  test('a point during a manual break sends resume first (the server refuses points while paused)', () async {
    scorer.pause();
    scorer.point(Team.b);
    await idle();
    expect([for (final e in server.log) e['kind']], ['pause', 'resume', 'point']);
  });

  test('hydrate rebuilds the engine from the server log (undo included) and re-queues unsent events', () async {
    server.log.addAll([
      eventJson(1, 'point', team: 'A'),
      eventJson(2, 'point', team: 'A'),
      eventJson(3, 'undo', reverts: 2),
      eventJson(4, 'serve_change', team: 'B'),
      eventJson(5, 'point', team: 'B'),
    ]);
    server.last = 5;
    await store.save('m1', [
      PendingEvent(cid: 'p6', seq: 6, kind: 'point', team: 'A', at: DateTime.now()),
      PendingEvent(cid: 'p8', seq: 8, kind: 'point', team: 'A', at: DateTime.now()), // hole at 7 → dropped
    ]);
    final s2 = make();
    await s2.hydrate([for (final j in server.log) ScoreEventDto.fromJson(j)], serverLastSeq: 5);
    expect(s2.engine.state.scoreA, 2); // 1 + the re-queued seq 6
    expect(s2.engine.state.scoreB, 1);
    expect(s2.pending.map((e) => e.seq), [6]);
    await until(() => s2.pendingCount == 0);
    expect(server.last, 6);
    // Undo walks back through the replayed stack: seq 6 first.
    expect(s2.canUndo, isTrue);
    s2.dispose();
  });

  test('a state mismatch makes the server log win: outbox dropped, engine rebuilt', () async {
    server.log.add(eventJson(1, 'point', team: 'B'));
    server.last = 1;
    server.adapter.handler = (o) {
      if (o.method == 'POST') return err(422, 'SCORE_STATE_MISMATCH', 'Tỉ số trên máy khác với server', {'last_seq': 1});
      return server.handle(o);
    };
    final notices = <String>[];
    scorer.notices.listen((x) => notices.add(x.code));
    scorer.point(Team.a); // local thinks seq 1 = A
    await until(() => notices.isNotEmpty);
    expect(notices, ['SCORE_STATE_MISMATCH']);
    expect(scorer.pendingCount, 0);
    expect(scorer.engine.state.scoreA, 0);
    expect(scorer.engine.state.scoreB, 1);
    expect(scorer.lastSeq, 1);
  });

  test('another device holding the lock → read-only, no further writes', () async {
    server.adapter.handler = (o) => err(409, 'SCORER_CONFLICT', 'Thiết bị khác đang giữ quyền ghi điểm');
    scorer.point(Team.a);
    await until(() => scorer.readOnly);
    expect(scorer.readOnly, isTrue);
    expect(scorer.point(Team.a), isNull);
    expect(scorer.canUndo, isFalse);
  });

  test('outbox JSON round-trips (persisted across app restarts)', () {
    final e = PendingEvent(
      cid: 'x',
      seq: 3,
      kind: 'undo',
      revertsSeq: 2,
      scoreA: 1,
      scoreB: 0,
      serverTeam: 'A',
      serverSide: 'left',
      at: DateTime.utc(2026, 11, 25, 12),
    );
    final back = PendingEvent.fromJson(jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), e.toJson());
  });
}
