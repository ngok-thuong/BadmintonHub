// DTOs for the F06 matches / live scoring / Elo / leaderboard API (docs/spec/features/F06-matches-ranking.md §7).
// Hand-written fromJson like the other features; badmintonhub-be/app/schemas/match.py is the source of truth.
import '../../../core/mock/canon.dart' show Player, tierOf;
import '../../sessions/data/session_models.dart' show initialsOf, tintOf;
import '../domain/scoring_engine.dart';

DateTime? _dt(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
int? _int(Object? v) => v is num ? v.toInt() : null;
double? _dbl(Object? v) => v is num ? v.toDouble() : null;
String? _str(Object? v) => v is String ? v : null;
List<Map<String, dynamic>> _list(Object? v) => [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

Team teamOf(String? s) => s == 'B' ? Team.b : Team.a;
String teamCode(Team t) => t == Team.a ? 'A' : 'B';

/// Nội dung thi đấu (BR-06-02).
enum EventType { md, xd, wd, ms, ws }

extension EventTypeX on EventType {
  String get code => name.toUpperCase();
  bool get doubles => this == EventType.md || this == EventType.xd || this == EventType.wd;
  int get perTeam => doubles ? 2 : 1;
  static EventType parse(String? s) => EventType.values.firstWhere((e) => e.code == s, orElse: () => EventType.md);
}

/// UC-06-01 step 5: team sums / averages, E_A and the Δ either way (`EloPreviewOut`).
class EloPreview {
  const EloPreview({
    required this.sumA,
    required this.sumB,
    required this.avgA,
    required this.avgB,
    required this.diff,
    required this.expectedA,
    required this.winPctA,
    required this.winPctB,
    required this.deltaIfAWins,
    required this.deltaIfBWins,
    required this.label,
  });
  final int sumA, sumB, diff, winPctA, winPctB, deltaIfAWins, deltaIfBWins;
  final double avgA, avgB, expectedA;
  final String label;

  factory EloPreview.fromJson(Map<String, dynamic> j) => EloPreview(
    sumA: _int(j['sum_a']) ?? 0,
    sumB: _int(j['sum_b']) ?? 0,
    avgA: _dbl(j['avg_a']) ?? 0,
    avgB: _dbl(j['avg_b']) ?? 0,
    diff: _int(j['diff']) ?? 0,
    expectedA: _dbl(j['expected_a']) ?? .5,
    winPctA: _int(j['win_pct_a']) ?? 50,
    winPctB: _int(j['win_pct_b']) ?? 50,
    deltaIfAWins: _int(j['delta_if_a_wins']) ?? 0,
    deltaIfBWins: _int(j['delta_if_b_wins']) ?? 0,
    label: _str(j['label']) ?? '',
  );

  /// Δ for the winning team (the losers get −Δ, BR-06-23).
  int deltaFor(Team winner) => winner == Team.a ? deltaIfAWins : deltaIfBWins;
}

/// `PlayerBrief` / `BenchPlayerOut`: someone checked in tonight.
class BenchPlayer {
  const BenchPlayer({
    required this.userId,
    required this.name,
    this.gender,
    this.rating,
    this.provisional = false,
    this.waitedTurns = 0,
    this.fits,
    this.me = false,
  });
  final String userId, name;
  final String? gender;
  final int? rating;
  final bool provisional;
  final int waitedTurns;
  final bool? fits;
  final bool me;

  bool get male => gender != 'female';

  factory BenchPlayer.fromJson(Map<String, dynamic> j, {String? meId}) => BenchPlayer(
    userId: j['user_id'] as String,
    name: _str(j['display_name']) ?? '—',
    gender: _str(j['gender']),
    rating: _int(j['rating']),
    provisional: j['provisional'] == true,
    waitedTurns: _int(j['waited_turns']) ?? 0,
    fits: j['fits'] as bool?,
    me: meId != null && j['user_id'] == meId,
  );

  /// The shared avatar / name model of the match widgets.
  Player toPlayer() => Player(id: userId, name: name, initials: initialsOf(name), elo: rating, tint: tintOf(userId), isMe: me);
}

class Participant {
  const Participant({
    required this.userId,
    required this.name,
    required this.team,
    required this.position,
    required this.ratingBefore,
    this.ratingAfter,
    this.delta,
    this.me = false,
  });
  final String userId, name;
  final Team team;
  final int position, ratingBefore;
  final int? ratingAfter, delta;
  final bool me;

  factory Participant.fromJson(Map<String, dynamic> j, {String? meId}) => Participant(
    userId: j['user_id'] as String,
    name: _str(j['display_name']) ?? '—',
    team: teamOf(_str(j['team'])),
    position: _int(j['position']) ?? 1,
    ratingBefore: _int(j['rating_before']) ?? _int(j['rating']) ?? 0,
    ratingAfter: _int(j['rating_after']),
    delta: _int(j['delta']),
    me: meId != null && j['user_id'] == meId,
  );

  Player toPlayer() => Player(id: userId, name: name, initials: initialsOf(name), elo: ratingBefore, tint: tintOf(userId), isMe: me);
}

class Confirmation {
  const Confirmation({required this.team, required this.userId, this.name, required this.decision, this.note});
  final Team team;
  final String userId;
  final String? name, note;
  final String decision; // confirm | dispute
  factory Confirmation.fromJson(Map<String, dynamic> j) => Confirmation(
    team: teamOf(_str(j['team'])),
    userId: j['user_id'] as String,
    name: _str(j['display_name']),
    decision: _str(j['decision']) ?? 'confirm',
    note: _str(j['note']),
  );
}

/// One game typed in by hand (UC-06-09 entered result, UC-06-05 corrected score).
class GameScoreInput {
  const GameScoreInput(this.a, this.b);
  final int a, b;
  Map<String, dynamic> toJson() => {'a': a, 'b': b};
}

/// `POST /matches/{id}/resolve` actions (UC-06-05).
enum ResolveAction { keep, edit, void_ }

extension ResolveActionName on ResolveAction {
  String get name => this == ResolveAction.void_ ? 'void' : (this == ResolveAction.keep ? 'keep' : 'edit');
}

/// Client check of hand-typed games against §3.2 (the server checks again): each game must end at a legal score
/// and the match must stop as soon as a team has won `⌈best_of/2⌉` games. Returns null when valid, else
/// (1-based game number or 0 for the whole match, reason code).
(int, String)? checkGames(List<GameScoreInput> games, {required int bestOf, required int pointsToWin, required int pointCap}) {
  if (games.isEmpty) return (0, 'empty');
  final need = (bestOf + 1) ~/ 2;
  var wa = 0, wb = 0;
  for (final (i, g) in games.indexed) {
    if (wa == need || wb == need || i >= bestOf) return (i + 1, 'extra');
    // Same rule as the server (`valid_game_score`): the game is over at this score and not one rally earlier.
    bool over(int w, int l) => (w >= pointsToWin && w - l >= 2) || w >= pointCap;
    final w = g.a > g.b ? g.a : g.b, lo = g.a > g.b ? g.b : g.a;
    if (g.a < 0 || g.b < 0 || g.a == g.b || !over(w, lo) || over(w - 1, lo)) return (i + 1, 'score');
    g.a > g.b ? wa++ : wb++;
  }
  return wa == need || wb == need ? null : (0, 'unfinished');
}

/// `LiveStateOut`: the server engine's snapshot.
class LiveStateDto {
  const LiveStateDto({required this.gameNo, required this.scoreA, required this.scoreB, required this.serverTeam, required this.paused, required this.games});
  final int gameNo, scoreA, scoreB;
  final Team serverTeam;
  final bool paused;
  final List<GameResult> games;
  factory LiveStateDto.fromJson(Map<String, dynamic> j) => LiveStateDto(
    gameNo: _int(j['game_no']) ?? 1,
    scoreA: _int(j['score_a']) ?? 0,
    scoreB: _int(j['score_b']) ?? 0,
    serverTeam: teamOf(_str(j['server_team'])),
    paused: j['paused'] == true,
    games: [for (final g in _list(j['games'])) gameOf(g)],
  );
}

GameResult gameOf(Map<String, dynamic> g) => GameResult(_int(g['a']) ?? 0, _int(g['b']) ?? 0, teamOf(_str(g['w'])));

enum MatchStatus { scheduled, live, paused, finished, confirmed, disputed, voided }

MatchStatus _status(String? s) => switch (s) {
  'live' => MatchStatus.live,
  'paused' => MatchStatus.paused,
  'finished' => MatchStatus.finished,
  'confirmed' => MatchStatus.confirmed,
  'disputed' => MatchStatus.disputed,
  'void' => MatchStatus.voided,
  _ => MatchStatus.scheduled,
};

class MatchDto {
  const MatchDto({
    required this.id,
    this.sessionId,
    required this.clubId,
    required this.eventType,
    required this.isRanked,
    required this.bestOf,
    required this.pointsToWin,
    required this.pointCap,
    this.courtLabel,
    required this.scorerId,
    required this.status,
    this.winner,
    this.startedAt,
    this.endedAt,
    required this.kFactor,
    required this.lastSeq,
    required this.participants,
    required this.games,
    this.state,
    this.confirmations = const [],
    this.preview,
    this.meId,
    this.confirmDeadlineAt,
    this.confirmedAt,
    this.voidReason,
  });

  final String id, clubId, scorerId;
  final String? sessionId, courtLabel, meId;
  final EventType eventType;
  final bool isRanked;
  final int bestOf, pointsToWin, pointCap, kFactor, lastSeq;
  final MatchStatus status;
  final Team? winner;
  final DateTime? startedAt, endedAt;
  final List<Participant> participants;
  final List<GameResult> games;
  final LiveStateDto? state;
  final List<Confirmation> confirmations;
  final EloPreview? preview;

  /// End of the 24 h confirm / dispute window (BR-06-19).
  final DateTime? confirmDeadlineAt;

  /// Start of the 7-day window for voiding a confirmed match (UC-06-05 A1).
  final DateTime? confirmedAt;
  final String? voidReason;

  factory MatchDto.fromJson(Map<String, dynamic> j, {String? meId}) {
    final parts = [for (final p in _list(j['participants'])) Participant.fromJson(p, meId: meId)]
      ..sort((x, y) => x.team == y.team ? x.position.compareTo(y.position) : x.team.index.compareTo(y.team.index));
    return MatchDto(
      id: j['id'] as String,
      sessionId: _str(j['session_id']),
      clubId: j['club_id'] as String,
      eventType: EventTypeX.parse(_str(j['event_type'])),
      isRanked: j['is_ranked'] != false,
      bestOf: _int(j['best_of']) ?? 3,
      pointsToWin: _int(j['points_to_win']) ?? 21,
      pointCap: _int(j['point_cap']) ?? 30,
      courtLabel: _str(j['court_label']),
      scorerId: _str(j['scorer_id']) ?? '',
      status: _status(_str(j['status'])),
      winner: j['winner_team'] == null ? null : teamOf(_str(j['winner_team'])),
      startedAt: _dt(j['started_at']),
      endedAt: _dt(j['ended_at']),
      kFactor: _int(j['k_factor']) ?? 32,
      lastSeq: _int(j['last_seq']) ?? 0,
      participants: parts,
      games: [for (final g in _list(j['games'])) gameOf(g)],
      state: j['state'] is Map ? LiveStateDto.fromJson(Map<String, dynamic>.from(j['state'] as Map)) : null,
      confirmations: [for (final c in _list(j['confirmations'])) Confirmation.fromJson(c)],
      preview: j['preview'] is Map ? EloPreview.fromJson(Map<String, dynamic>.from(j['preview'] as Map)) : null,
      meId: meId,
      confirmDeadlineAt: _dt(j['confirm_deadline_at']),
      confirmedAt: _dt(j['confirmed_at']),
      voidReason: _str(j['void_reason']),
    );
  }

  MatchRules get rules => MatchRules(pointsToWin: pointsToWin, pointCap: pointCap, bestOf: bestOf);
  List<Participant> team(Team t) => [
    for (final p in participants)
      if (p.team == t) p,
  ];
  Participant? get mine => participants.where((p) => p.me).firstOrNull;
  bool get iAmScorer => meId != null && scorerId == meId;
  bool get isOver => status == MatchStatus.finished || status == MatchStatus.confirmed || status == MatchStatus.disputed;
  bool get rated => participants.isNotEmpty && participants.every((p) => p.ratingAfter != null);
  /// The open dispute (UC-06-05), if any.
  Confirmation? get dispute => confirmations.where((c) => c.decision == 'dispute').firstOrNull;

  /// I played and my team has not answered yet, inside the 24 h window.
  bool canDispute(DateTime now) {
    final t = mine?.team;
    if (t == null || status != MatchStatus.finished || confirmations.any((c) => c.team == t)) return false;
    final end = confirmDeadlineAt;
    return end == null || now.isBefore(end);
  }

  /// A confirmed match can be voided for 7 days (UC-06-05 A1); the role check is the caller's.
  bool voidableAfterConfirm(DateTime now) {
    final at = confirmedAt;
    return status == MatchStatus.confirmed && (at == null || now.isBefore(at.add(const Duration(days: 7))));
  }

  Confirmation? confirmationOf(Team t) => confirmations.where((c) => c.team == t && c.decision == 'confirm').firstOrNull;

  /// "Đôi nam · Xếp hạng · K = 32".
  String kindLine(String kind, String ranked, String friendly) => isRanked ? '$kind · $ranked · K = $kFactor' : '$kind · $friendly';
}

/// `ScoreEventOut`: one row of the stored event log (client kinds plus derived game_end / switch_ends / match_end).
class ScoreEventDto {
  const ScoreEventDto({required this.seq, required this.kind, this.team, this.revertsSeq, this.clientEventId});
  final int seq;
  final String kind;
  final Team? team;
  final int? revertsSeq;
  final String? clientEventId;
  factory ScoreEventDto.fromJson(Map<String, dynamic> j) => ScoreEventDto(
    seq: _int(j['seq']) ?? 0,
    kind: _str(j['kind']) ?? 'point',
    team: j['team'] == null ? null : teamOf(_str(j['team'])),
    revertsSeq: _int(j['reverts_seq']),
    clientEventId: _str(j['client_event_id']),
  );
  bool get isClientKind => const {'point', 'undo', 'serve_change', 'pause', 'resume'}.contains(kind);
}

class RejectedEvent {
  const RejectedEvent(this.seq, this.code, this.message);
  final int seq;
  final String code, message;
}

/// `EventsAckOut`.
class EventsAck {
  const EventsAck({required this.accepted, required this.duplicates, required this.rejected, required this.lastSeq, required this.status});
  final List<int> accepted, duplicates;
  final List<RejectedEvent> rejected;
  final int lastSeq;
  final MatchStatus status;
  factory EventsAck.fromJson(Map<String, dynamic> j) => EventsAck(
    accepted: [for (final x in (j['accepted'] as List? ?? const [])) (x as num).toInt()],
    duplicates: [for (final x in (j['duplicates'] as List? ?? const [])) (x as num).toInt()],
    rejected: [for (final r in _list(j['rejected'])) RejectedEvent(_int(r['seq']) ?? 0, _str(r['code']) ?? '', _str(r['message']) ?? '')],
    lastSeq: _int(j['last_seq']) ?? 0,
    status: _status(_str(j['status'])),
  );
}

/// `SuggestOut`.
class PairingSuggestion {
  const PairingSuggestion({required this.teamA, required this.teamB, required this.preview});
  final List<BenchPlayer> teamA, teamB;
  final EloPreview preview;
  factory PairingSuggestion.fromJson(Map<String, dynamic> j, {String? meId}) => PairingSuggestion(
    teamA: [for (final p in _list(j['team_a'])) BenchPlayer.fromJson(p, meId: meId)],
    teamB: [for (final p in _list(j['team_b'])) BenchPlayer.fromJson(p, meId: meId)],
    preview: EloPreview.fromJson(Map<String, dynamic>.from(j['preview'] as Map)),
  );
  List<String> get lineup => [
    for (final p in [...teamA, ...teamB]) p.userId,
  ];
}

class MatchCreateInput {
  const MatchCreateInput({
    required this.eventType,
    required this.teamA,
    required this.teamB,
    this.courtLabel,
    required this.isRanked,
    this.bestOf = 3,
    this.pointsToWin = 21,
    this.queue = false,
  });
  final EventType eventType;
  final List<String> teamA, teamB;
  final String? courtLabel;
  final bool isRanked;
  final int bestOf, pointsToWin;

  /// UC-06-01 A3 "Lưu đội hình chờ": a scheduled line-up for the next turn of a busy court (COURT_BUSY is checked
  /// when it starts, not now).
  final bool queue;
  Map<String, dynamic> toJson() => {
    'event_type': eventType.code,
    'team_a': teamA,
    'team_b': teamB,
    'court_label': ?courtLabel,
    'is_ranked': isRanked,
    'best_of': bestOf,
    'points_to_win': pointsToWin,
    if (queue) 'queue': true,
  };
}

/// Home "Ghi điểm" (T-8): the match of [matches] I should open now — live / paused before scheduled, the ones I
/// score before the ones I only play. Null when none of them is open for me.
MatchDto? pickMyScoringMatch(List<MatchDto> matches) {
  int? rank(MatchDto m) {
    final playing = m.status == MatchStatus.live || m.status == MatchStatus.paused;
    if (!playing && m.status != MatchStatus.scheduled) return null;
    final mine = m.iAmScorer ? 0 : (m.mine != null ? 1 : null);
    if (mine == null) return null;
    return (playing ? 0 : 2) + mine;
  }

  MatchDto? best;
  int? bestRank;
  for (final m in matches) {
    final r = rank(m);
    if (r != null && (bestRank == null || r < bestRank)) {
      best = m;
      bestRank = r;
    }
  }
  return best;
}

/// Open for scoring (`OPEN_FOR_SCORING` on the server): the lock can be moved and the match voided by its scorer.
extension MatchOpenX on MatchDto {
  bool get openForScoring => status == MatchStatus.scheduled || status == MatchStatus.live || status == MatchStatus.paused;
}

// ───────────────────────── leaderboard ─────────────────────────

enum LeaderboardPeriodCode { month, season, all }

class LeaderboardRowDto {
  const LeaderboardRowDto({
    required this.rank,
    required this.userId,
    required this.name,
    this.rating,
    this.ratingHidden = false,
    required this.tierName,
    required this.games,
    required this.wins,
    required this.losses,
    required this.winPct,
    required this.delta,
    this.rankChange,
    this.me = false,
  });
  final int rank, games, wins, losses, winPct, delta;
  final String userId, name, tierName;
  final int? rating, rankChange;
  final bool ratingHidden, me;
  factory LeaderboardRowDto.fromJson(Map<String, dynamic> j, {String? meId}) => LeaderboardRowDto(
    rank: _int(j['rank']) ?? 0,
    userId: j['user_id'] as String,
    name: _str(j['display_name']) ?? '—',
    rating: _int(j['rating']),
    ratingHidden: j['rating_hidden'] == true,
    tierName: _str(j['tier_name']) ?? tierOf(_int(j['rating'])),
    games: _int(j['games']) ?? 0,
    wins: _int(j['wins']) ?? 0,
    losses: _int(j['losses']) ?? 0,
    winPct: _int(j['win_pct']) ?? 0,
    delta: _int(j['delta']) ?? 0,
    rankChange: _int(j['rank_change']),
    me: meId != null && j['user_id'] == meId,
  );
}

class LeaderboardMeDto {
  const LeaderboardMeDto({
    this.rank,
    required this.provisional,
    required this.provisionalLeft,
    this.row,
    required this.rating,
    required this.tierName,
    this.nextTierName,
    this.toNextTier,
  });
  final int? rank, toNextTier;
  final bool provisional;
  final int provisionalLeft, rating;
  final LeaderboardRowDto? row;
  final String tierName;
  final String? nextTierName;
  factory LeaderboardMeDto.fromJson(Map<String, dynamic> j, {String? meId}) => LeaderboardMeDto(
    rank: _int(j['rank']),
    provisional: j['provisional'] == true,
    provisionalLeft: _int(j['provisional_left']) ?? 0,
    row: j['row'] is Map ? LeaderboardRowDto.fromJson(Map<String, dynamic>.from(j['row'] as Map), meId: meId) : null,
    rating: _int(j['rating']) ?? 0,
    tierName: _str(j['tier_name']) ?? '',
    nextTierName: _str(j['next_tier_name']),
    toNextTier: _int(j['to_next_tier']),
  );
}

class LeaderboardDto {
  const LeaderboardDto({
    required this.clubId,
    required this.period,
    required this.periodKey,
    required this.items,
    this.nextCursor,
    required this.total,
    this.me,
    this.generatedAt,
  });
  final String clubId, period, periodKey;
  final List<LeaderboardRowDto> items;
  final String? nextCursor;
  final int total;
  final LeaderboardMeDto? me;
  final DateTime? generatedAt;
  factory LeaderboardDto.fromJson(Map<String, dynamic> j, {String? meId}) => LeaderboardDto(
    clubId: j['club_id'] as String,
    period: _str(j['period']) ?? 'month',
    periodKey: _str(j['period_key']) ?? '',
    items: [for (final r in _list(j['items'])) LeaderboardRowDto.fromJson(r, meId: meId)],
    nextCursor: _str(j['next_cursor']),
    total: _int(j['total']) ?? 0,
    me: j['me'] is Map ? LeaderboardMeDto.fromJson(Map<String, dynamic>.from(j['me'] as Map), meId: meId) : null,
    generatedAt: _dt(j['generated_at']),
  );
}
