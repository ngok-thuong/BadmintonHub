// JSON fixtures shaped like badmintonhub-be/app/schemas/match.py (F06 §7).
import '../sessions/harness.dart' show iso;

const uTK = 'u-me', uMQ = 'u-mq', uVD = 'u-vd', uHN = 'u-hn', uBP = 'u-bp';

Map<String, dynamic> benchJson(String id, String name, int rating, {String gender = 'male', int waited = 0}) => {
  'user_id': id,
  'display_name': name,
  'avatar_key': null,
  'gender': gender,
  'rating': rating,
  'provisional': false,
  'waited_turns': waited,
  'fits': null,
};

List<Map<String, dynamic>> benchFixture() => [
  benchJson(uTK, 'Tuấn Kiệt', 1420, waited: 3),
  benchJson(uMQ, 'Minh Quân', 1372, waited: 3),
  benchJson(uVD, 'Văn Đức', 1338, waited: 3),
  benchJson(uHN, 'Hải Nam', 1548, waited: 3),
  benchJson(uBP, 'Bích Phương', 1486, gender: 'female', waited: 2),
];

Map<String, dynamic> eloPreviewJson({int dA = 18, int dB = 14}) => {
  'sum_a': 2792,
  'sum_b': 2886,
  'avg_a': 1396.0,
  'avg_b': 1443.0,
  'diff': 47,
  'expected_a': 0.4328,
  'win_pct_a': 43,
  'win_pct_b': 57,
  'delta_if_a_wins': dA,
  'delta_if_b_wins': dB,
  'label': 'Chênh 47 Elo TB · khá cân, B nhỉnh hơn',
};

Map<String, dynamic> partJson(String id, String name, String team, int pos, int before, {int? after, int? delta}) => {
  'user_id': id,
  'display_name': name,
  'avatar_key': null,
  'gender': 'male',
  'rating': before,
  'provisional': false,
  'team': team,
  'position': pos,
  'rating_before': before,
  'rating_after': after,
  'delta': delta,
};

Map<String, dynamic> matchJson({
  String id = 'm1',
  String status = 'live',
  String scorer = uTK,
  int lastSeq = 0,
  String? winner,
  List<Map<String, dynamic>> games = const [],
  bool rated = false,
  List<Map<String, dynamic>> confirmations = const [],
}) => {
  'id': id,
  'session_id': 's1',
  'club_id': 'c1',
  'event_type': 'MD',
  'is_ranked': true,
  'best_of': 3,
  'points_to_win': 21,
  'point_cap': 30,
  'court_label': 'Sân 3',
  'scorer_id': scorer,
  'scorer_locked': true,
  'status': status,
  'winner_team': winner,
  'started_at': iso(DateTime.now().subtract(const Duration(minutes: 5))),
  'ended_at': null,
  'k_factor': 32,
  'expected_a': null,
  'end_reason': null,
  'confirm_deadline_at': null,
  'confirmed_at': null,
  'void_reason': null,
  'last_seq': lastSeq,
  'created_by': uTK,
  'created_at': iso(DateTime.now()),
  'participants': [
    partJson(uTK, 'Tuấn Kiệt', 'A', 1, 1420, after: rated ? 1438 : null, delta: rated ? 18 : null),
    partJson(uMQ, 'Minh Quân', 'A', 2, 1372, after: rated ? 1390 : null, delta: rated ? 18 : null),
    partJson(uVD, 'Văn Đức', 'B', 1, 1338, after: rated ? 1320 : null, delta: rated ? -18 : null),
    partJson(uHN, 'Hải Nam', 'B', 2, 1548, after: rated ? 1530 : null, delta: rated ? -18 : null),
  ],
  'games': games,
  'state': null,
  'confirmations': confirmations,
  'preview': rated ? null : eloPreviewJson(),
};

Map<String, dynamic> ackJson(
  List<int> accepted, {
  List<int> duplicates = const [],
  List<Map<String, dynamic>> rejected = const [],
  int? lastSeq,
  String status = 'live',
}) => {
  'accepted': accepted,
  'duplicates': duplicates,
  'rejected': rejected,
  'last_seq': lastSeq ?? (accepted.isEmpty ? 0 : accepted.last),
  'status': status,
  'state': {
    'game_no': 1,
    'score_a': 0,
    'score_b': 0,
    'server_team': 'A',
    'server_side': 'right',
    'server_position': 1,
    'receiver_position': 1,
    'games': <Object>[],
    'games_won_a': 0,
    'games_won_b': 0,
    'phase': 'normal',
    'paused': false,
    'a_on_left': true,
    'break_seconds': 0,
    'can_undo': false,
    'undo_target_seq': null,
  },
};

Map<String, dynamic> eventJson(int seq, String kind, {String? team, int? reverts, String? cid}) => {
  'seq': seq,
  'game_no': 1,
  'kind': kind,
  'team': team,
  'score_a_after': 0,
  'score_b_after': 0,
  'server_team': 'A',
  'server_side': 'right',
  'client_event_id': cid ?? 'c$seq',
  'reverts_seq': reverts,
  'occurred_at': iso(DateTime.now()),
  'received_at': iso(DateTime.now()),
};

Map<String, dynamic> lbRow(int rank, String id, String name, int rating, {int games = 10, int wins = 6, int delta = 0}) => {
  'rank': rank,
  'user_id': id,
  'display_name': name,
  'avatar_key': null,
  'rating': rating,
  'rating_hidden': false,
  'tier_code': 'x',
  'tier_name': 'Vàng II',
  'games': games,
  'wins': wins,
  'losses': games - wins,
  'win_pct': games == 0 ? 0 : (wins * 100 / games).round(),
  'delta': delta,
  'rank_change': null,
};

Map<String, dynamic> leaderboardJson({int tkRating = 1438}) => {
  'club_id': 'c1',
  'period': 'month',
  'period_key': '2026-11',
  'season_id': 'se1',
  'items': [
    lbRow(1, 'u-mh', 'Minh Hoàng', 1612),
    lbRow(2, uHN, 'Hải Nam', 1530),
    lbRow(3, uBP, 'Bích Phương', 1486),
    lbRow(4, uTK, 'Tuấn Kiệt', tkRating, games: 17, wins: 12, delta: 18),
  ],
  'next_cursor': null,
  'total': 4,
  'me': {
    'rank': 4,
    'provisional': false,
    'provisional_left': 0,
    'row': lbRow(4, uTK, 'Tuấn Kiệt', tkRating, games: 17, wins: 12, delta: 18),
    'rating': tkRating,
    'tier_name': 'Vàng I',
    'next_tier_name': 'Bạch Kim III',
    'to_next_tier': 1500 - tkRating,
  },
  'generated_at': iso(DateTime.now()),
};
