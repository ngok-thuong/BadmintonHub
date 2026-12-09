// View models for my profile, statistics, Elo history and match history (F02 UC-02-01/03/04).
// Contract: badmintonhub-be/openapi.json (GET /me, /me/stats, /me/rating-events, /me/matches, /players/{id}*).
import '../../club/data/club_models.dart' show initialsOf, tintOf;

Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _l(Object? v) => [for (final e in v as List? ?? const []) _m(e)];
DateTime? _dt(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

/// Rating block shared by GET /me and GET /players/{id}; every field is null while the Elo is hidden.
class RatingInfo {
  const RatingInfo({
    required this.elo,
    required this.tierName,
    this.tierProgress,
    this.nextTierName,
    this.toNextTier,
    this.peakElo,
    this.provisionalLeft = 0,
    this.gamesPlayed = 0,
  });
  final int elo;

  /// Ranked games this season (GET /me only): the self-assessed level can change while it is 0 (BR-02-05).
  final int gamesPlayed;
  final String tierName;

  /// 0..1 towards the next tier; null for Đồng / Kim Cương (BR-02-08).
  final double? tierProgress;
  final String? nextTierName;
  final int? toNextTier, peakElo;
  final int provisionalLeft;
  bool get provisional => provisionalLeft > 0;
}

/// The editable part of GET /me (`profile` + account contact), for Sửa hồ sơ (UC-02-02).
class ProfileDetails {
  const ProfileDetails({
    this.fullName,
    this.displayName,
    this.bio,
    this.birthDate,
    this.gender,
    this.handedness,
    this.racket,
    this.events = const [],
    this.areas = const [],
    this.selfAssessedRating,
    this.email,
    this.emailVerified = false,
    this.phoneMasked,
    this.onboarded = true,
  });
  final String? fullName, displayName, bio, racket;
  final DateTime? birthDate;

  /// `male` | `female` | `other`; `right` | `left`.
  final String? gender, handedness;

  /// `event_type` codes (MS, MD …) and district codes (hcm_q7 …).
  final List<String> events, areas;
  final int? selfAssessedRating;
  final String? email, phoneMasked;
  final bool emailVerified;

  /// `onboarded_at` is set: PATCH /me/profile answers 403 ONBOARDING_REQUIRED before that.
  final bool onboarded;

  factory ProfileDetails.fromJson(Map<String, dynamic> u, Map<String, dynamic> p) => ProfileDetails(
    fullName: p['full_name'] as String?,
    displayName: p['display_name'] as String?,
    bio: p['bio'] as String?,
    birthDate: p['birth_date'] is String ? DateTime.tryParse(p['birth_date'] as String) : null,
    gender: p['gender'] as String?,
    handedness: p['handedness'] as String?,
    racket: p['racket'] as String?,
    events: [for (final e in p['events'] as List? ?? const []) '$e'],
    areas: [for (final e in p['areas'] as List? ?? const []) '$e'],
    selfAssessedRating: (p['self_assessed_rating'] as num?)?.toInt(),
    email: u['email'] as String?,
    emailVerified: u['email_verified'] as bool? ?? false,
    phoneMasked: u['phone_masked'] as String?,
    onboarded: p.containsKey('onboarded_at') ? p['onboarded_at'] != null : true,
  );
}

class MyProfile {
  const MyProfile({required this.id, required this.name, required this.initials, this.rating, this.joinedAt, this.details = const ProfileDetails(), this.avatarKey});
  final String id, name, initials;

  /// `profile.avatar_key` (F02 UC-02-02); the image is served at `/media/public/{key}`.
  final String? avatarKey;
  final RatingInfo? rating;
  final DateTime? joinedAt;
  final ProfileDetails details;

  factory MyProfile.fromJson(Map<String, dynamic> j) {
    final u = _m(j['user']), p = _m(j['profile']), r = j['rating'] == null ? null : _m(j['rating']);
    final name = [
      p['full_name'],
      u['full_name'],
      p['display_name'],
    ].whereType<String>().map((s) => s.trim()).firstWhere((s) => s.isNotEmpty, orElse: () => 'Bạn');
    final pct = r?['tier_progress_pct'] as num?;
    return MyProfile(
      id: u['id'] as String? ?? '',
      name: name,
      initials: initialsOf(name),
      avatarKey: p['avatar_key'] as String?,
      joinedAt: _dt(u['created_at']),
      details: ProfileDetails.fromJson(u, p),
      rating: r == null
          ? null
          : RatingInfo(
              elo: _i(r['rating']),
              tierName: r['tier_name'] as String? ?? '',
              tierProgress: pct == null ? null : pct / 100,
              nextTierName: r['next_tier_name'] as String?,
              toNextTier: (r['to_next_tier'] as num?)?.toInt(),
              peakElo: (r['peak_rating'] as num?)?.toInt(),
              provisionalLeft: _i(r['provisional_left']),
              gamesPlayed: _i(r['games_played']),
            ),
    );
  }
}

class Person {
  const Person({required this.id, required this.name});
  final String id, name;
  String get initials => initialsOf(name);
  int get tint => tintOf(id);
  factory Person.fromJson(Map<String, dynamic> j) => Person(id: j['user_id'] as String? ?? '', name: j['display_name'] as String? ?? 'Người chơi');
}

/// GET /me/stats (BR-02-07).
class PlayerStats {
  const PlayerStats({
    required this.matches,
    required this.wins,
    this.rankedMatches = 0,
    this.eloDelta = 0,
    this.eloDeltaAvg,
    this.bestDelta,
    this.bestDeltaAt,
    this.winStreak = 0,
    this.partner,
    this.partnerMatches = 0,
    this.partnerWins = 0,
    this.venueName,
    this.venueDistrict,
    this.venueSessions = 0,
  });
  final int matches, wins, rankedMatches, eloDelta, winStreak, partnerMatches, partnerWins, venueSessions;
  final double? eloDeltaAvg;
  final int? bestDelta;
  final DateTime? bestDeltaAt;
  final Person? partner;
  final String? venueName, venueDistrict;

  int get losses => matches - wins;
  bool get isEmpty => matches == 0;

  /// 0..1; 0 when nothing was played.
  double get winRate => matches == 0 ? 0 : wins / matches;
  int get winPct => (winRate * 100).round();

  factory PlayerStats.fromJson(Map<String, dynamic> j) {
    final best = j['best_delta'] == null ? null : _m(j['best_delta']);
    final partner = j['best_partner'] == null ? null : _m(j['best_partner']);
    final venue = j['favourite_venue'] == null ? null : _m(j['favourite_venue']);
    return PlayerStats(
      matches: _i(j['matches']),
      wins: _i(j['wins']),
      rankedMatches: _i(j['ranked_matches']),
      eloDelta: _i(j['elo_delta']),
      eloDeltaAvg: (j['elo_delta_avg'] as num?)?.toDouble(),
      bestDelta: (best?['delta'] as num?)?.toInt(),
      bestDeltaAt: _dt(best?['at']),
      winStreak: _i(j['win_streak']),
      partner: partner == null ? null : Person.fromJson(partner),
      partnerMatches: _i(partner?['matches']),
      partnerWins: _i(partner?['wins']),
      venueName: venue?['name'] as String?,
      venueDistrict: venue?['district_code'] as String?,
      venueSessions: _i(venue?['sessions']),
    );
  }
}

/// One row of GET /me/rating-events.
class EloEvent {
  const EloEvent({required this.at, required this.delta, required this.before, required this.after, this.reason = 'match'});
  final DateTime at;
  final int delta, before, after;
  final String reason;
  factory EloEvent.fromJson(Map<String, dynamic> j) => EloEvent(
    at: _dt(j['created_at']) ?? DateTime.now(),
    delta: _i(j['delta']),
    before: _i(j['rating_before']),
    after: _i(j['rating_after']),
    reason: j['reason'] as String? ?? 'match',
  );
}

/// Elo over a window, oldest → newest, ready for a chart.
class EloTrend {
  const EloTrend({required this.from, required this.to, required this.start, required this.series, this.lastDelta, this.lastDeltaAt});

  /// Elo at the start / end of the window.
  final int from, to;
  final DateTime start;

  /// Elo after each change, starting with [from]; a single value when nothing moved.
  final List<int> series;

  /// Latest change caused by a match (the "+18 hôm qua" chip).
  final int? lastDelta;
  final DateTime? lastDeltaAt;

  int get delta => to - from;
  int get peak => series.reduce((a, b) => a > b ? a : b);

  /// [events] newest first (API order), all inside the window; [current] = the Elo right now.
  factory EloTrend.of(List<EloEvent> events, {required int current, required DateTime start}) {
    final asc = events.reversed.toList();
    final last = events.where((e) => e.reason == 'match').firstOrNull;
    return EloTrend(
      from: asc.isEmpty ? current : asc.first.before,
      to: current,
      start: start,
      series: [asc.isEmpty ? current : asc.first.before, for (final e in asc) e.after],
      lastDelta: last?.delta,
      lastDeltaAt: last?.at,
    );
  }
}

class GameScore {
  const GameScore(this.a, this.b);
  final int a, b;
}

/// One confirmed match seen from one player's side (GET /me/matches, /players/{id}/matches).
class MatchHistory {
  const MatchHistory({
    required this.id,
    required this.clubId,
    required this.eventType,
    required this.ranked,
    required this.playedAt,
    required this.team,
    required this.won,
    required this.gamesWon,
    required this.gamesLost,
    required this.games,
    required this.teamA,
    required this.teamB,
    this.venueName,
    this.delta,
  });
  final String id, clubId, eventType, team;
  final bool ranked, won;
  final DateTime playedAt;
  final int gamesWon, gamesLost;
  final List<GameScore> games;
  final List<Person> teamA, teamB;
  final String? venueName;
  final int? delta;

  List<Person> get mine => team == 'A' ? teamA : teamB;
  List<Person> get theirs => team == 'A' ? teamB : teamA;

  /// Game scores from this player's side: "21–18".
  List<(int, int)> get myGames => [for (final g in games) team == 'A' ? (g.a, g.b) : (g.b, g.a)];

  factory MatchHistory.fromJson(Map<String, dynamic> j) => MatchHistory(
    id: j['id'] as String? ?? '',
    clubId: j['club_id'] as String? ?? '',
    eventType: j['event_type'] as String? ?? 'MD',
    ranked: j['is_ranked'] as bool? ?? true,
    playedAt: _dt(j['played_at']) ?? DateTime.now(),
    team: j['team'] as String? ?? 'A',
    won: j['won'] as bool? ?? false,
    gamesWon: _i(j['games_won']),
    gamesLost: _i(j['games_lost']),
    games: [for (final g in _l(j['games'])) GameScore(_i(g['a']), _i(g['b']))],
    teamA: [for (final p in _l(j['team_a'])) Person.fromJson(p)],
    teamB: [for (final p in _l(j['team_b'])) Person.fromJson(p)],
    venueName: j['venue_name'] as String?,
    delta: (j['delta'] as num?)?.toInt(),
  );
}

class PlayerClub {
  const PlayerClub({required this.id, required this.name, required this.roleLabel, this.shared = false});
  final String id, name, roleLabel;
  final bool shared;
}

/// GET /players/{id} after the privacy filter (BR-02-15): [rating] is null when the Elo is hidden.
class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.name,
    required this.isMe,
    required this.eloHidden,
    this.rating,
    this.handedness,
    this.events = const [],
    this.areas = const [],
    this.clubs = const [],
    this.clubRank,
    this.yearMatches = 0,
    this.yearWins = 0,
    this.year = 0,
  });
  final String id, name;
  final bool isMe, eloHidden;
  final RatingInfo? rating;
  final String? handedness;
  final List<String> events, areas;
  final List<PlayerClub> clubs;
  final int? clubRank;
  final int yearMatches, yearWins, year;

  String get initials => initialsOf(name);
  int get tint => tintOf(id);
  int get yearLosses => yearMatches - yearWins;
  int? get yearWinPct => yearMatches == 0 ? null : (yearWins * 100 / yearMatches).round();

  factory PlayerProfile.fromJson(Map<String, dynamic> j) {
    final y = _m(j['stats_year']);
    final pct = j['tier_progress_pct'] as num?;
    final elo = (j['elo'] as num?)?.toInt();
    return PlayerProfile(
      id: j['id'] as String? ?? '',
      name: j['display_name'] as String? ?? 'Người chơi',
      isMe: j['is_me'] as bool? ?? false,
      eloHidden: j['elo_hidden'] as bool? ?? false,
      rating: elo == null
          ? null
          : RatingInfo(
              elo: elo,
              tierName: j['tier_name'] as String? ?? '',
              tierProgress: pct == null ? null : pct / 100,
              nextTierName: j['next_tier_name'] as String?,
              toNextTier: (j['to_next_tier'] as num?)?.toInt(),
              peakElo: (j['peak_elo'] as num?)?.toInt(),
              provisionalLeft: (j['provisional'] as bool? ?? false) ? 1 : 0,
            ),
      handedness: j['handedness'] as String?,
      events: [for (final e in j['events'] as List? ?? const []) '$e'],
      areas: [for (final e in j['areas'] as List? ?? const []) '$e'],
      clubs: [
        for (final c in _l(j['clubs']))
          PlayerClub(
            id: c['id'] as String? ?? '',
            name: c['name'] as String? ?? '',
            roleLabel: c['role_label'] as String? ?? '',
            shared: c['shared'] as bool? ?? false,
          ),
      ],
      clubRank: (_m(j['club_rank'])['rank'] as num?)?.toInt(),
      yearMatches: _i(y['matches']),
      yearWins: _i(y['wins']),
      year: _i(y['year']),
    );
  }
}

/// GET /players/{id}/head-to-head.
class HeadToHead {
  const HeadToHead({required this.meetings, required this.myWins, required this.theirWins, this.myWinPct, this.theirWinPct, this.lastMatch});
  final int meetings, myWins, theirWins;
  final int? myWinPct, theirWinPct;
  final MatchHistory? lastMatch;
  factory HeadToHead.fromJson(Map<String, dynamic> j) => HeadToHead(
    meetings: _i(j['meetings']),
    myWins: _i(j['my_wins']),
    theirWins: _i(j['their_wins']),
    myWinPct: (j['my_win_pct'] as num?)?.toInt(),
    theirWinPct: (j['their_win_pct'] as num?)?.toInt(),
    lastMatch: j['last_match'] == null ? null : MatchHistory.fromJson(_m(j['last_match'])),
  );
}
