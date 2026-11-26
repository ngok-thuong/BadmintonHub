// T-8: the live scorer's outbox on SQLite (F06 §5.2 step 3, §9) — round trip, survives a restart, migrates the old
// shared_preferences queues, falls back when the database cannot open. Runs on sqflite_common_ffi.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:badminton_hub/features/matches/data/live_scorer.dart';
import 'package:badminton_hub/features/matches/data/match_api.dart';
import 'package:badminton_hub/features/matches/data/match_models.dart';
import 'package:badminton_hub/features/matches/data/sqlite_outbox_store.dart';
import 'package:badminton_hub/features/matches/domain/scoring_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart';

import '../sessions/harness.dart';

PendingEvent ev(int seq, {String kind = 'point', String? team = 'A'}) => PendingEvent(
  cid: 'c$seq',
  seq: seq,
  kind: kind,
  team: team,
  scoreA: seq,
  scoreB: 0,
  serverTeam: 'A',
  serverSide: 'right',
  at: DateTime.utc(2026, 11, 26, 19, 30, seq),
);

/// Linux hosts often ship only the runtime `libsqlite3.so.0` (no -dev symlink).
void _ffiInit() {
  open.overrideFor(OperatingSystem.linux, () {
    try {
      return DynamicLibrary.open('libsqlite3.so');
    } on ArgumentError {
      return DynamicLibrary.open('libsqlite3.so.0');
    }
  });
}

final _factory = createDatabaseFactoryFfi(ffiInit: _ffiInit, noIsolate: true);

void main() {
  late Directory dir;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('outbox_test_');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  SqliteOutboxStore store({OutboxStore? fallback, String? path}) =>
      SqliteOutboxStore(factory: _factory, path: path ?? '${dir.path}/outbox.db', fallback: fallback);

  test('save → load keeps every field in seq order, per match; an empty save clears the match', () async {
    final s = store();
    await s.save('m1', [ev(2), ev(1), ev(3, kind: 'undo', team: null)]);
    await s.save('m2', [ev(1, team: 'B')]);
    final m1 = await s.load('m1');
    expect(m1.map((e) => e.seq), [1, 2, 3]);
    expect(m1.last.kind, 'undo');
    expect(m1.last.team, isNull);
    expect(m1.first.toJson(), ev(1).toJson());
    expect((await s.load('m2')).single.team, 'B');

    await s.save('m1', const []);
    expect(await s.load('m1'), isEmpty);
    expect(await s.load('m2'), hasLength(1));
    await s.close();
  });

  test('the queue survives an app restart (a new store on the same file)', () async {
    final first = store();
    await first.save('m1', [ev(1), ev(2)]);
    await first.close();
    final second = store();
    expect((await second.load('m1')).map((e) => e.cid), ['c1', 'c2']);
    await second.close();
  });

  test('back-to-back saves land in call order (the scorer does not await them)', () async {
    final s = store();
    final list = <PendingEvent>[];
    final writes = <Future<void>>[];
    for (var i = 1; i <= 5; i++) {
      list.add(ev(i));
      writes.add(s.save('m1', list)); // same list instance, mutated after each call
    }
    list.removeRange(0, 2); // acked 1–2
    writes.add(s.save('m1', list));
    await Future.wait(writes);
    expect((await s.load('m1')).map((e) => e.seq), [3, 4, 5]);
    await s.close();
  });

  test('first open moves queues left in shared_preferences into SQLite and removes the old keys', () async {
    SharedPreferences.setMockInitialValues({
      'match_outbox_m9': jsonEncode([ev(1).toJson(), ev(2).toJson()]),
      'match_outbox_m8': jsonEncode([ev(1, team: 'B').toJson()]),
      'other_key': 'kept',
    });
    final s = store();
    expect((await s.load('m9')).map((e) => e.seq), [1, 2]);
    expect((await s.load('m8')).single.team, 'B');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'other_key'});
    await s.close();

    // Nothing is migrated twice: a reopened store reads the same rows.
    final again = store();
    expect(await again.load('m9'), hasLength(2));
    await again.close();
  });

  test('a database that cannot be opened falls back to the other store', () async {
    final memory = MemoryOutboxStore();
    final s = store(fallback: memory, path: dir.path); // a directory, not a file
    await s.save('m1', [ev(1)]);
    expect(memory.data['m1'], hasLength(1));
    expect((await s.load('m1')).single.seq, 1);
  });

  test('LiveScorer on SQLite: points scored offline are restored and resent after a restart', () async {
    var offline = true;
    final posted = <List<Object?>>[];
    final a = ScriptedAdapter((o) {
      if (offline) return (-1, null);
      if (o.method == 'POST' && o.path == '/matches/m1/events') {
        final seqs = [for (final e in (o.data as Map)['events'] as List) (e as Map)['seq']];
        posted.add(seqs);
        return (200, {'accepted': seqs, 'duplicates': <int>[], 'rejected': <Object>[], 'last_seq': seqs.last, 'status': 'live'});
      }
      return (404, null);
    });
    final repo = MatchRepository(dioWith(a), meId: 'u-me');
    const rules = MatchRules(pointsToWin: 21, pointCap: 30, bestOf: 3);

    final first = store();
    final s1 = LiveScorer(matchId: 'm1', repo: repo, store: first, rules: rules, retryDelay: (_) => const Duration(hours: 1));
    await s1.hydrate(const <ScoreEventDto>[], serverLastSeq: 0);
    s1.point(Team.a);
    s1.point(Team.a);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(s1.pendingCount, 2);
    s1.dispose();
    await first.close();

    offline = false;
    final second = store();
    final s2 = LiveScorer(matchId: 'm1', repo: repo, store: second, rules: rules);
    await s2.hydrate(const <ScoreEventDto>[], serverLastSeq: 0);
    expect(s2.engine.state.scoreA, 2);
    await s2.drained();
    expect(posted.last, [1, 2]);
    expect(await second.load('m1'), isEmpty);
    s2.dispose();
    await second.close();
  });

  group('pickMyScoringMatch (home "Ghi điểm")', () {
    MatchDto m(String id, String status, {String scorer = 'u-other', bool playing = true}) => MatchDto.fromJson({
      'id': id,
      'club_id': 'c1',
      'status': status,
      'scorer_id': scorer,
      'participants': [
        {'user_id': playing ? 'u-me' : 'u-x', 'display_name': 'A', 'team': 'A', 'position': 1, 'rating_before': 1400},
        {'user_id': 'u-y', 'display_name': 'B', 'team': 'B', 'position': 1, 'rating_before': 1400},
      ],
    }, meId: 'u-me');

    test('live before scheduled, scorer before player, other people\'s and closed matches ignored', () {
      expect(pickMyScoringMatch([m('s', 'scheduled', scorer: 'u-me'), m('l', 'live')])?.id, 'l');
      expect(pickMyScoringMatch([m('p', 'paused'), m('l', 'live', scorer: 'u-me')])?.id, 'l');
      expect(pickMyScoringMatch([m('x', 'live', playing: false), m('s', 'scheduled')])?.id, 's');
      expect(pickMyScoringMatch([m('f', 'finished', scorer: 'u-me'), m('v', 'void'), m('o', 'live', playing: false)]), isNull);
      expect(pickMyScoringMatch([m('b', 'scheduled', playing: false, scorer: 'u-me')])?.id, 'b');
    });
  });
}
