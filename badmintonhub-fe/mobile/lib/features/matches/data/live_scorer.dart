// Offline-first live scoring (UC-06-02 §5.2, BR-06-13…16): the local engine answers every tap at once, each action
// becomes a `score_events` row (`client_event_id` + contiguous `seq`) in a persistent outbox, and the outbox is
// flushed to `POST /matches/{id}/events` in batches. Lost network → events wait ("Đang offline · N điểm chờ đồng
// bộ") and are resent in `seq` order with backoff; a resend after a timeout is acknowledged as a duplicate.
// A rejection the client cannot repair (state mismatch, conflict) → the server log wins: the engine is rebuilt from
// `GET /matches/{id}/events`.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../sessions/data/api_error.dart';
import '../domain/scoring_engine.dart';
import 'match_api.dart';
import 'match_models.dart';

/// One queued client event (`ScoreEventIn`).
class PendingEvent {
  const PendingEvent({
    required this.cid,
    required this.seq,
    required this.kind,
    this.team,
    this.revertsSeq,
    this.scoreA,
    this.scoreB,
    this.serverTeam,
    this.serverSide,
    required this.at,
  });
  final String cid;
  final int seq;
  final String kind; // point | undo | serve_change | pause | resume
  final String? team, serverTeam, serverSide;
  final int? revertsSeq, scoreA, scoreB;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'client_event_id': cid,
    'seq': seq,
    'kind': kind,
    'team': ?team,
    'reverts_seq': ?revertsSeq,
    'score_a_after': ?scoreA,
    'score_b_after': ?scoreB,
    'server_team': ?serverTeam,
    'server_side': ?serverSide,
    'occurred_at': at.toUtc().toIso8601String(),
  };

  factory PendingEvent.fromJson(Map<String, dynamic> j) => PendingEvent(
    cid: j['client_event_id'] as String,
    seq: (j['seq'] as num).toInt(),
    kind: j['kind'] as String,
    team: j['team'] as String?,
    revertsSeq: (j['reverts_seq'] as num?)?.toInt(),
    scoreA: (j['score_a_after'] as num?)?.toInt(),
    scoreB: (j['score_b_after'] as num?)?.toInt(),
    serverTeam: j['server_team'] as String?,
    serverSide: j['server_side'] as String?,
    at: DateTime.parse(j['occurred_at'] as String),
  );
}

/// Durable outbox per match (survives an app restart, §9 "Mất mạng giữa trận").
abstract class OutboxStore {
  Future<List<PendingEvent>> load(String matchId);
  Future<void> save(String matchId, List<PendingEvent> events);
}

/// The first durable outbox (still used on web / desktop); [SqliteOutboxStore] migrates its keys.
class PrefsOutboxStore implements OutboxStore {
  static const keyPrefix = 'match_outbox_';
  static String _key(String id) => '$keyPrefix$id';
  @override
  Future<List<PendingEvent>> load(String matchId) async {
    final raw = (await SharedPreferences.getInstance()).getString(_key(matchId));
    if (raw == null) return [];
    try {
      return [for (final j in jsonDecode(raw) as List) PendingEvent.fromJson(Map<String, dynamic>.from(j as Map))];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> save(String matchId, List<PendingEvent> events) async {
    final raw = events.isEmpty ? null : jsonEncode([for (final e in events) e.toJson()]);
    final p = await SharedPreferences.getInstance();
    if (raw == null) {
      await p.remove(_key(matchId));
    } else {
      await p.setString(_key(matchId), raw);
    }
  }
}

class MemoryOutboxStore implements OutboxStore {
  final data = <String, List<PendingEvent>>{};
  @override
  Future<List<PendingEvent>> load(String matchId) async => [...?data[matchId]];
  @override
  Future<void> save(String matchId, List<PendingEvent> events) async => data[matchId] = [...events];
}

enum SyncState { synced, syncing, offline, readOnly }

/// What the screen should tell the scorer after a flush that the server refused.
class SyncNotice {
  const SyncNotice(this.code, this.message);
  final String code, message;
}

class LiveScorer extends ChangeNotifier {
  LiveScorer({
    required this.matchId,
    required this.repo,
    required this.store,
    required this.rules,
    String Function()? newId,
    DateTime Function()? now,
    this.retryDelay = _defaultRetry,
  }) : _newId = newId ?? (() => const Uuid().v7()),
       _now = now ?? DateTime.now,
       engine = ScoringEngine(rules: rules);

  final String matchId;
  final MatchRepository repo;
  final OutboxStore store;
  final MatchRules rules;
  final String Function() _newId;
  final DateTime Function() _now;
  final Duration Function(int attempt) retryDelay;

  static Duration _defaultRetry(int attempt) => Duration(seconds: [1, 2, 4, 8, 15][attempt.clamp(0, 4)]);

  ScoringEngine engine;
  int _lastSeq = 0; // local head (server last_seq + pending)
  int _serverSeq = 0;
  final List<int> _undoSeqs = []; // seq of every live point / serve_change, newest last (BR-06-08)
  bool _paused = false;
  List<PendingEvent> _pending = [];
  SyncState _sync = SyncState.synced;
  bool _flushing = false, _again = false, _disposed = false;
  int _attempt = 0;
  Timer? _retry;
  final _notices = StreamController<SyncNotice>.broadcast();

  int get lastSeq => _lastSeq;
  int get serverSeq => _serverSeq;
  int get pendingCount => _pending.length;
  List<PendingEvent> get pending => List.unmodifiable(_pending);
  bool get paused => _paused;
  SyncState get sync => _sync;
  bool get readOnly => _sync == SyncState.readOnly;
  Stream<SyncNotice> get notices => _notices.stream;

  /// Rebuild the engine from the stored log, then re-apply events still waiting in the outbox (seq > server's).
  Future<void> hydrate(List<ScoreEventDto> serverLog, {required int serverLastSeq}) async {
    _reset();
    for (final e in serverLog.where((e) => e.isClientKind)) {
      _applyLogged(e.seq, e.kind, e.team);
    }
    _serverSeq = _lastSeq = serverLastSeq;
    final stored = await store.load(matchId);
    final known = {for (final e in serverLog) e.clientEventId};
    final rest = [
      for (final e in stored)
        if (e.seq > serverLastSeq && !known.contains(e.cid)) e,
    ]..sort((a, b) => a.seq.compareTo(b.seq));
    var expect = serverLastSeq + 1;
    for (final e in rest) {
      if (e.seq != expect) break; // a hole: drop the tail (it can no longer be ordered)
      _applyLogged(e.seq, e.kind, e.team == null ? null : teamOf(e.team));
      _pending.add(e);
      _lastSeq = e.seq;
      expect++;
    }
    await store.save(matchId, _pending);
    if (!_disposed) notifyListeners();
    if (_pending.isNotEmpty) unawaited(flush());
  }

  void _reset() {
    engine = ScoringEngine(rules: rules);
    _undoSeqs.clear();
    _paused = false;
    _pending = [];
    _lastSeq = _serverSeq = 0;
  }

  void _applyLogged(int seq, String kind, Team? team) {
    switch (kind) {
      case 'point':
        engine.point(team ?? Team.a);
        _undoSeqs.add(seq);
      case 'serve_change':
        if (team == null || team != engine.state.server) engine.switchServer();
        _undoSeqs.add(seq);
      case 'undo':
        engine.undo();
        if (_undoSeqs.isNotEmpty) _undoSeqs.removeLast();
        _paused = false;
      case 'pause':
        _paused = true;
      case 'resume':
        _paused = false;
    }
  }

  String _side(int score) => score.isEven ? 'right' : 'left';

  PendingEvent _event(String kind, {String? team, int? reverts, ScoreEvent? outcome}) {
    final s = engine.state;
    // A game-ending point is stored with the final game score (before the 0–0 reset), like the server's Outcome.
    final g = outcome != null && (outcome.type == ScoreEventType.gameEnd || outcome.type == ScoreEventType.matchEnd) ? outcome.game : null;
    final a = g?.a ?? s.scoreA, b = g?.b ?? s.scoreB;
    final srv = g?.winner ?? s.server;
    return PendingEvent(
      cid: _newId(),
      seq: ++_lastSeq,
      kind: kind,
      team: team,
      revertsSeq: reverts,
      scoreA: a,
      scoreB: b,
      serverTeam: teamCode(srv),
      serverSide: _side(srv == Team.a ? a : b),
      at: _now(),
    );
  }

  void _enqueue(PendingEvent e) {
    _pending.add(e);
    unawaited(store.save(matchId, _pending));
    if (!_disposed) notifyListeners();
    unawaited(flush());
  }

  void _resumeIfPaused() {
    if (!_paused) return;
    _paused = false;
    _enqueue(_event('resume'));
  }

  /// +1 for [w]. Null when the match is decided or the scorer lost the lock.
  ScoreEvent? point(Team w) {
    if (readOnly || engine.isFinished) return null;
    _resumeIfPaused();
    final ev = engine.point(w);
    if (ev == null) return null;
    final e = _event('point', team: teamCode(w), outcome: ev);
    _undoSeqs.add(e.seq);
    _enqueue(e);
    return ev;
  }

  bool get canUndo => !readOnly && _undoSeqs.isNotEmpty && engine.canUndo;

  bool undo() {
    if (!canUndo) return false;
    _resumeIfPaused();
    engine.undo();
    final target = _undoSeqs.removeLast();
    _enqueue(_event('undo', reverts: target));
    return true;
  }

  bool serveChange() {
    if (readOnly || engine.isFinished) return false;
    _resumeIfPaused();
    if (!engine.switchServer()) return false;
    final e = _event('serve_change', team: teamCode(engine.state.server));
    _undoSeqs.add(e.seq);
    _enqueue(e);
    return true;
  }

  void pause() {
    if (readOnly || _paused || engine.isFinished) return;
    _paused = true;
    _enqueue(_event('pause'));
  }

  void resume() {
    if (readOnly) return;
    _resumeIfPaused();
  }

  /// Send the outbox (one batch of ≤ 200 at a time). Safe to call repeatedly: overlapping calls are coalesced.
  Future<void> flush() async {
    if (_disposed) return;
    if (_flushing) {
      _again = true;
      return;
    }
    if (_pending.isEmpty) {
      _setSync(SyncState.synced);
      return;
    }
    _retry?.cancel();
    _flushing = true;
    _setSync(SyncState.syncing);
    try {
      final batch = _pending.take(200).toList();
      try {
        final ack = await repo.postEvents(matchId, [for (final e in batch) e.toJson()]);
        _attempt = 0;
        final done = {...ack.accepted, ...ack.duplicates};
        _pending.removeWhere((e) => done.contains(e.seq));
        _serverSeq = ack.lastSeq;
        await store.save(matchId, _pending);
        if (ack.rejected.isNotEmpty) {
          final r = ack.rejected.first;
          await _resync(SyncNotice(r.code, r.message));
        }
      } on ApiError catch (e) {
        if (e.isNetwork || (e.status ?? 0) >= 500 || e.status == null) {
          _scheduleRetry();
          return;
        }
        await _onRejected(e);
      }
    } finally {
      _flushing = false;
    }
    if (_disposed || _sync == SyncState.readOnly || _sync == SyncState.offline) return;
    if (_again || _pending.isNotEmpty) {
      _again = false;
      if (_pending.isNotEmpty) return flush();
    }
    _setSync(SyncState.synced);
  }

  Future<void> _onRejected(ApiError e) async {
    switch (e.code) {
      case 'NOT_SCORER' || 'SCORER_CONFLICT':
        _setSync(SyncState.readOnly);
        _emit(SyncNotice(e.code, e.message));
      case 'MATCH_FINISHED' || 'MATCH_NOT_STARTED':
        // The server moved on (voided while offline, §9): keep nothing, stop writing.
        _pending = [];
        await store.save(matchId, _pending);
        _setSync(SyncState.readOnly);
        _emit(SyncNotice(e.code, e.message));
      default: // SEQ_GAP, SEQ_CONFLICT, SCORE_STATE_MISMATCH, NOTHING_TO_UNDO, MATCH_PAUSED, ALREADY_CONFIRMED…
        await _resync(SyncNotice(e.code, e.message));
    }
  }

  /// The server's log wins: drop the outbox and rebuild from `GET /matches/{id}/events`.
  Future<void> _resync(SyncNotice why) async {
    try {
      final m = await repo.get(matchId);
      final log = await repo.events(matchId);
      await store.save(matchId, const []);
      await hydrate(log, serverLastSeq: m.lastSeq);
    } on ApiError {
      _scheduleRetry();
    }
    _emit(why);
  }

  void _scheduleRetry() {
    _setSync(SyncState.offline);
    _retry?.cancel();
    _retry = Timer(retryDelay(_attempt++), () {
      if (_disposed) return;
      _setSync(SyncState.syncing);
      unawaited(flush());
    });
  }

  void _emit(SyncNotice n) {
    if (!_notices.isClosed) _notices.add(n);
  }

  void _setSync(SyncState s) {
    if (_sync == s || _disposed) return;
    if (_sync == SyncState.readOnly) return; // sticky
    _sync = s;
    notifyListeners();
  }

  /// The lock is moving to this device (BR-06-14): taps queued without it are dropped, nothing more is sent from
  /// this instance (the screen rebuilds a new scorer from the server's log).
  void discardPending() {
    _retry?.cancel();
    _pending = [];
    _sync = SyncState.readOnly;
    if (!_disposed) notifyListeners();
  }

  /// Marks the scorer as a viewer (someone else holds the lock).
  void markReadOnly() {
    _sync = SyncState.readOnly;
    if (!_disposed) notifyListeners();
  }

  /// Resolves when the outbox is empty (or the scorer went offline / read-only).
  Future<void> drained({Duration timeout = const Duration(seconds: 10)}) async {
    final t0 = _now();
    while (!_disposed && _pending.isNotEmpty && _sync != SyncState.readOnly && _now().difference(t0) < timeout) {
      if (_sync == SyncState.offline) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _notices.close();
    super.dispose();
  }
}
