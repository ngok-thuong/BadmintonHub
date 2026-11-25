// Repository for F06: pairing, matches, live scoring events, confirmations, leaderboard (F06 §7.1).
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/auth_providers.dart' show dioProvider, authControllerProvider;
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show sessionRepositoryProvider;
import '../../sessions/data/session_models.dart' show SessionDto;
import '../../sessions/data/sessions_providers.dart' show noRetry;
import 'match_models.dart';

class MatchRepository {
  MatchRepository(this._dio, {this.meId, String Function()? newKey}) : _newKey = newKey ?? (() => const Uuid().v4());
  final Dio _dio;
  final String? meId;
  final String Function() _newKey;

  Map<String, dynamic> _map(Object? data) => Map<String, dynamic>.from(data as Map);
  List<Map<String, dynamic>> _items(Object? data) => [for (final x in data as List) Map<String, dynamic>.from(x as Map)];

  // ── Setup (UC-06-01) ──
  /// GET /sessions/{id}/bench — checked in, not in a live/paused match; `fits` against [eventType].
  Future<List<BenchPlayer>> bench(String sessionId, {EventType? eventType}) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$sessionId/bench', queryParameters: {'event_type': ?eventType?.code});
    return [for (final j in _items(r.data)) BenchPlayer.fromJson(j, meId: meId)];
  });

  /// POST /sessions/{id}/pairing/suggest — balanced (§3.1) or random draw; [locked] players stay in the line-up.
  Future<PairingSuggestion> suggest(String sessionId, EventType eventType, {List<String> locked = const [], bool random = false, int? seed}) =>
      guardApi(() async {
        final r = await _dio.post<Object>(
          '/sessions/$sessionId/pairing/suggest',
          data: {'event_type': eventType.code, 'locked': locked, 'mode': random ? 'random' : 'balanced', 'seed': ?seed},
        );
        return PairingSuggestion.fromJson(_map(r.data), meId: meId);
      });

  /// POST /ratings/preview — E_A and Δ either way for a line-up.
  Future<EloPreview> preview(List<String> teamA, List<String> teamB) => guardApi(() async {
    final r = await _dio.post<Object>('/ratings/preview', data: {'team_a': teamA, 'team_b': teamB});
    return EloPreview.fromJson(_map(r.data));
  });

  /// POST /sessions/{id}/matches (one Idempotency-Key per tap).
  Future<MatchDto> create(String sessionId, MatchCreateInput input, {String? idempotencyKey}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/sessions/$sessionId/matches',
      data: input.toJson(),
      options: Options(headers: {'Idempotency-Key': idempotencyKey ?? _newKey()}),
    );
    return MatchDto.fromJson(_map(r.data), meId: meId);
  });

  Future<List<MatchDto>> sessionMatches(String sessionId) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$sessionId/matches');
    return [for (final j in _items(r.data)) MatchDto.fromJson(j, meId: meId)];
  });

  // ── Match / live (UC-06-02) ──
  Future<MatchDto> get(String matchId) => guardApi(() async {
    final r = await _dio.get<Object>('/matches/$matchId');
    return MatchDto.fromJson(_map(r.data), meId: meId);
  });

  /// `scheduled → live`; this device takes the scoring lock (BR-06-14).
  Future<MatchDto> start(String matchId) => guardApi(() async {
    final r = await _dio.post<Object>('/matches/$matchId/start');
    return MatchDto.fromJson(_map(r.data), meId: meId);
  });

  Future<List<ScoreEventDto>> events(String matchId, {int afterSeq = 0}) => guardApi(() async {
    final r = await _dio.get<Object>('/matches/$matchId/events', queryParameters: {'after_seq': afterSeq, 'limit': 1000});
    return [for (final j in _items(r.data)) ScoreEventDto.fromJson(j)];
  });

  /// POST /matches/{id}/events — 1..200 events in `seq` order. A batch where nothing was accepted throws the first
  /// rejection as [ApiError] (`details.last_seq`, `details.state`).
  Future<EventsAck> postEvents(String matchId, List<Map<String, dynamic>> events) => guardApi(() async {
    final r = await _dio.post<Object>('/matches/$matchId/events', data: {'events': events});
    return EventsAck.fromJson(_map(r.data));
  });

  // ── Confirmation (UC-06-04) ──
  Future<MatchDto> confirm(String matchId, String team, {String decision = 'confirm', String? note}) => guardApi(() async {
    final r = await _dio.post<Object>('/matches/$matchId/confirmations', data: {'team': team, 'decision': decision, 'method': 'tap', 'note': ?note});
    return MatchDto.fromJson(_map(r.data), meId: meId);
  });

  /// Token the other team scans (5 minutes).
  Future<String> confirmQr(String matchId) => guardApi(() async {
    final r = await _dio.get<Object>('/matches/$matchId/confirm-qr');
    return _map(r.data)['token'] as String;
  });

  Future<MatchDto> voidMatch(String matchId, String reason) => guardApi(() async {
    final r = await _dio.post<Object>('/matches/$matchId/void', data: {'reason': reason});
    return MatchDto.fromJson(_map(r.data), meId: meId);
  });

  // ── Leaderboard (UC-06-08) ──
  Future<LeaderboardDto> leaderboard(String clubId, {LeaderboardPeriodCode period = LeaderboardPeriodCode.month, int limit = 100}) => guardApi(() async {
    final r = await _dio.get<Object>('/clubs/$clubId/leaderboard', queryParameters: {'period': period.name, 'limit': limit});
    return LeaderboardDto.fromJson(_map(r.data), meId: meId);
  });
}

final matchRepositoryProvider = Provider<MatchRepository>(
  (ref) => MatchRepository(ref.watch(dioProvider), meId: ref.watch(authControllerProvider.select((s) => s.user?.id))),
);

/// Bench of a session (setup screen); eligibility per event type is derived from `gender` on the client.
final benchProvider = FutureProvider.autoDispose.family<List<BenchPlayer>, String>(
  (ref, sessionId) => ref.watch(matchRepositoryProvider).bench(sessionId),
  retry: noRetry,
);

/// The session a match is set up for (title, courts, time).
final setupSessionProvider = FutureProvider.autoDispose.family<SessionDto, String>((ref, id) => ref.watch(sessionRepositoryProvider).get(id), retry: noRetry);

/// GET /matches/{id}.
final matchProvider = FutureProvider.autoDispose.family<MatchDto, String>((ref, id) => ref.watch(matchRepositoryProvider).get(id), retry: noRetry);

/// Club leaderboard for a period.
final leaderboardProvider = FutureProvider.autoDispose.family<LeaderboardDto, ({String clubId, LeaderboardPeriodCode period})>(
  (ref, k) => ref.watch(matchRepositoryProvider).leaderboard(k.clubId, period: k.period),
  retry: noRetry,
);
