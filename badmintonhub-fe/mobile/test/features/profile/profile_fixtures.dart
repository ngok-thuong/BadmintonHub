// JSON fixtures shaped like badmintonhub-be/openapi.json for GET /me, /me/stats, /me/rating-events, /me/matches,
// /players/{id} and /players/{id}/head-to-head.
import '../sessions/harness.dart' show iso;

Map<String, dynamic> meJson({
  String name = 'Trần Thu Hà',
  int? rating = 1250,
  String tier = 'Bạc I',
  int? progress = 24,
  String? nextTier = 'Vàng III',
  int? toNext = 50,
  int provisionalLeft = 0,
  int gamesPlayed = 9,
  Map<String, dynamic> profile = const {},
  String? email = 'ha@smash.club',
  bool emailVerified = true,
  String? phone,
}) => {
  'user': {
    'id': 'u-me',
    'full_name': name,
    'email': email,
    'email_verified': emailVerified,
    'phone_masked': phone,
    'avatar_url': null,
    'providers': <String>[],
    'has_password': true,
    'created_at': '2025-06-02T03:00:00Z',
  },
  'profile': {'full_name': name, 'display_name': name.split(' ').last, 'onboarded_at': '2025-06-02T03:10:00Z', ...profile},
  'rating': rating == null
      ? null
      : {
          'season_id': 'season-1',
          'rating': rating,
          'peak_rating': rating + 12,
          'games_played': gamesPlayed,
          'wins': 6,
          'provisional': provisionalLeft > 0,
          'provisional_left': provisionalLeft,
          'tier_code': 'silver_1',
          'tier_name': tier,
          'tier_progress_pct': progress,
          'next_tier_name': nextTier,
          'to_next_tier': toNext,
        },
  'settings': settingsJson(),
  'onboarding_step': 'done',
};

/// GET /me/settings (`SettingsOut`).
Map<String, dynamic> settingsJson({
  bool session = true,
  bool match = true,
  bool fund = true,
  bool social = false,
  int remind = 120,
  bool quiet = true,
  String eloVisibility = 'club_members',
  bool searchable = true,
  String invitePolicy = 'anyone',
  String theme = 'light',
  bool phoneVisible = false,
}) => {
  'notify': {
    'session': session,
    'match': match,
    'fund': fund,
    'social': social,
    'club': true,
    'system': true,
    'remind_before_min': remind,
    'quiet_hours': {'enabled': quiet, 'start': '22:00', 'end': '06:00'},
  },
  'elo_visibility': eloVisibility,
  'searchable': searchable,
  'invite_policy': invitePolicy,
  'language': 'vi',
  'theme': theme,
  'phone_visible_to_club': phoneVisible,
};

Map<String, dynamic> statsJson({int matches = 9, int wins = 6, int delta = 27, int streak = 2, bool partner = true, bool venue = true}) => {
  'period': 'month',
  'period_start': '2026-11-01',
  'matches': matches,
  'wins': wins,
  'losses': matches - wins,
  'win_pct': matches == 0 ? null : (wins * 100 / matches).round(),
  'ranked_matches': matches,
  'elo_delta': delta,
  'elo_delta_avg': matches == 0 ? null : double.parse((delta / matches).toStringAsFixed(1)),
  'best_delta': matches == 0 ? null : {'delta': 16, 'match_id': 'm1', 'at': '2026-11-12T13:00:00Z'},
  'win_streak': streak,
  'best_partner': partner && matches > 0 ? {'user_id': 'u-mai', 'display_name': 'Ngọc Mai', 'avatar_key': null, 'matches': 4, 'wins': 3} : null,
  'favourite_venue': venue ? {'venue_id': 'v1', 'name': 'Sân Hoà Bình', 'district_code': 'hcm_q10', 'sessions': 5} : null,
};

Map<String, dynamic> eventJson({required DateTime at, required int before, required int delta, String reason = 'match'}) => {
  'id': 'e-${at.millisecondsSinceEpoch}',
  'created_at': iso(at),
  'reason': reason,
  'delta': delta,
  'rating_before': before,
  'rating_after': before + delta,
  'match_id': reason == 'match' ? 'm1' : null,
  'note': null,
  'adjusted_by_name': null,
};

/// Newest first, like the API: 1.223 → 1.239 → 1.228 → 1.250.
Map<String, dynamic> eventsPage(DateTime now) => {
  'items': [
    eventJson(at: now.subtract(const Duration(days: 1)), before: 1228, delta: 22),
    eventJson(at: now.subtract(const Duration(days: 6)), before: 1239, delta: -11),
    eventJson(at: now.subtract(const Duration(days: 12)), before: 1223, delta: 16),
  ],
  'next_cursor': null,
};

Map<String, dynamic> personJson(String id, String name) => {'user_id': id, 'display_name': name, 'avatar_key': null};

Map<String, dynamic> matchJson({String id = 'm1', String team = 'B', bool won = true, int? delta = 22, DateTime? at, bool ranked = true}) => {
  'id': id,
  'club_id': 'c2',
  'session_id': 's1',
  'event_type': 'XD',
  'is_ranked': ranked,
  'played_at': iso(at ?? DateTime(2026, 11, 20, 20, 15)),
  'venue_name': 'Sân Hoà Bình',
  'court_label': 'Sân 2',
  'team': team,
  'won': won,
  'games_won': won ? 2 : 0,
  'games_lost': won ? 0 : 2,
  // Stored as A–B: team B (me) won 21–15 and 21–19.
  'games': [
    {'no': 1, 'a': 15, 'b': 21, 'w': 'B'},
    {'no': 2, 'a': 19, 'b': 21, 'w': 'B'},
  ],
  'team_a': [personJson('u-long', 'Hoàng Long'), personJson('u-vy', 'Tường Vy')],
  'team_b': [personJson('u-mai', 'Ngọc Mai'), personJson('u-me', 'Thu Hà')],
  'delta': delta,
};

Map<String, dynamic> page(List<Map<String, dynamic>> items) => {'items': items, 'next_cursor': null};

Map<String, dynamic> playerJson({String id = 'u-long', String name = 'Hoàng Long', int? elo = 1548, bool me = false}) => {
  'id': id,
  'is_me': me,
  'display_name': name,
  'avatar_key': null,
  'bio': null,
  'handedness': 'left',
  'events': ['MD', 'XD'],
  'areas': ['hcm_q10'],
  'joined_at': '2025-01-05T03:00:00Z',
  'elo_hidden': elo == null,
  'elo': elo,
  'peak_elo': elo == null ? null : elo + 23,
  'provisional': false,
  'tier_code': elo == null ? null : 'platinum_3',
  'tier_name': elo == null ? null : 'Bạch Kim III',
  'tier_progress_pct': elo == null ? null : 72,
  'next_tier_name': elo == null ? null : 'Bạch Kim II',
  'to_next_tier': elo == null ? null : 19,
  'clubs': [
    {'id': 'c2', 'name': 'CLB Hà Đông', 'role': 'pro_committee', 'role_label': 'Ban chuyên môn', 'shared': elo != null},
  ],
  'club_rank': elo == null ? null : {'club_id': 'c2', 'club_name': 'CLB Hà Đông', 'rank': 2},
  'stats_year': {'year': 2026, 'matches': 40, 'wins': 26, 'losses': 14, 'win_pct': 65},
};

Map<String, dynamic> h2hJson({int mine = 3, int theirs = 5, int? myPct = 15, bool last = true}) => {
  'player_id': 'u-long',
  'meetings': mine + theirs,
  'my_wins': mine,
  'their_wins': theirs,
  'my_win_pct': myPct,
  'their_win_pct': myPct == null ? null : 100 - myPct,
  'last_match': last ? matchJson(at: DateTime(2026, 11, 20, 20, 15)) : null,
};
