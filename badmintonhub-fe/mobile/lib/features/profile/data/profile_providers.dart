// Providers for my profile, statistics, Elo trend and match history. Signed in → the API (player_api.dart);
// signed out → the CANON preview (Tuấn Kiệt), like the other feature providers, so screens render without an account.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../club/data/club_providers.dart' show clubLive, clubLiveModeProvider, noRetry;
import 'player_api.dart';
import 'player_models.dart';
import 'players_mock.dart';
import 'profile_mock.dart';

const eloTrendDays = 30;

abstract final class ProfilePreview {
  static final me = MyProfile(
    id: Canon.me.id,
    name: Canon.me.name,
    initials: Canon.me.initials,
    joinedAt: DateTime(2024, 3),
    rating: const RatingInfo(elo: 1420, tierName: 'Vàng II', tierProgress: .79, nextTierName: 'Vàng I', toNextTier: 14, peakElo: 1420, gamesPlayed: 16),
    details: ProfileDetails(
      fullName: Canon.me.name,
      displayName: ProfileMock.displayName,
      bio: 'Đánh đôi nam, thích lên lưới. Tối T3 và T5 ở Sân Tân Phong, Q7.',
      birthDate: DateTime(1996, 4, 12),
      gender: 'male',
      handedness: 'right',
      racket: ProfileMock.racket,
      events: const ['MD', 'XD'],
      areas: const ['hcm_q7'],
      selfAssessedRating: 1350,
      email: ProfileMock.emailMasked,
      emailVerified: false,
      phoneMasked: ProfileMock.phoneMasked,
    ),
  );

  static final stats = PlayerStats(
    matches: 16,
    wins: 11,
    rankedMatches: 16,
    eloDelta: 82,
    eloDeltaAvg: 5.1,
    bestDelta: 18,
    bestDeltaAt: DateTime(2026, 11, 18),
    winStreak: 4,
    partner: const Person(id: 'MQ', name: 'Minh Quân'),
    partnerMatches: 6,
    partnerWins: 5,
    venueName: 'Tân Phong',
    venueDistrict: 'Q7',
    venueSessions: 12,
  );

  static final trend = EloTrend(
    from: 1338,
    to: 1420,
    start: DateTime(2026, 10, 20),
    series: const [1338, 1346, 1334, 1358, 1354, 1370, 1362, 1390, 1382, 1402, 1420],
    lastDelta: 18,
    lastDeltaAt: DateTime(2026, 11, 18, 20, 45),
  );

  static final lastMatch = MatchHistory(
    id: 'canon-1811',
    clubId: Canon.smashers.id,
    eventType: 'MD',
    ranked: true,
    playedAt: DateTime(2026, 11, 18, 20, 45),
    team: 'A',
    won: true,
    gamesWon: 2,
    gamesLost: 1,
    games: const [GameScore(21, 18), GameScore(19, 21), GameScore(21, 15)],
    teamA: const [
      Person(id: 'TK', name: 'Tuấn Kiệt'),
      Person(id: 'MQ', name: 'Minh Quân'),
    ],
    teamB: const [
      Person(id: 'VD', name: 'Văn Đức'),
      Person(id: 'HN', name: 'Hải Nam'),
    ],
    venueName: 'Sân Thần Sơn',
    delta: 18,
  );
}

/// "Hôm nay" for the profile widgets: the CANON day in preview so the sample dates read right.
final profileTodayProvider = FutureProvider<DateTime>((ref) async => await clubLive(ref) ? DateTime.now() : Canon.today);

/// GET /me: name, Elo, tier and progress.
final myProfileProvider = FutureProvider<MyProfile>((ref) async {
  if (!await clubLive(ref)) return ProfilePreview.me;
  return ref.watch(playerRepositoryProvider).me();
}, retry: noRetry);

/// GET /me/stats?period=month.
final myMonthStatsProvider = FutureProvider<PlayerStats>((ref) async {
  if (!await clubLive(ref)) return ProfilePreview.stats;
  return ref.watch(playerRepositoryProvider).myStats();
}, retry: noRetry);

/// My Elo over the last [eloTrendDays] days (GET /me/rating-events?since=).
final myEloTrendProvider = FutureProvider<EloTrend?>((ref) async {
  if (!await clubLive(ref)) return ProfilePreview.trend;
  final me = await ref.watch(myProfileProvider.future);
  final rating = me.rating;
  if (rating == null) return null;
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: eloTrendDays));
  final events = await ref.watch(playerRepositoryProvider).ratingEvents(since: start);
  return EloTrend.of(events, current: rating.elo, start: start);
}, retry: noRetry);

/// Saves Sửa hồ sơ (PATCH /me/profile, UC-02-02) and refreshes everything that reads GET /me.
class ProfileEditController {
  ProfileEditController(this._ref);
  final Ref _ref;

  /// [changes]: only the fields that differ from GET /me. Preview (signed out): nothing is sent.
  Future<void> save(Map<String, dynamic> changes) async {
    if (changes.isEmpty || _ref.read(clubLiveModeProvider) != true) return;
    await _ref.read(playerRepositoryProvider).patchProfile(changes);
    _ref.invalidate(myProfileProvider);
  }
}

final profileEditControllerProvider = Provider<ProfileEditController>(ProfileEditController.new);

/// My latest confirmed match; null when I have not played one.
final myLastMatchProvider = FutureProvider<MatchHistory?>((ref) async {
  if (!await clubLive(ref)) return ProfilePreview.lastMatch;
  return (await ref.watch(playerRepositoryProvider).matches(limit: 1)).firstOrNull;
}, retry: noRetry);

// ───────────────────────────────────────────────────────────── other players (UC-02-03)

const playerTrendDays = 90;

/// Everything /players/:id shows. [mock] carries the prototype-only extras of the preview (badges, play-style tags,
/// ready-made sentences); it is null on the API path.
class PlayerView {
  const PlayerView({
    required this.profile,
    required this.me,
    required this.h2h,
    required this.trend,
    required this.recent,
    this.mock,
    this.pending = false,
    this.area,
  });
  final PlayerProfile profile;
  final MyProfile me;
  final HeadToHead h2h;

  /// Elo over [playerTrendDays] days; null when the Elo is hidden (BR-02-15).
  final EloTrend? trend;
  final List<MatchHistory> recent;
  final PlayerDetail? mock;

  /// Preview only: a member still waiting for approval has no playing profile yet.
  final bool pending;
  final String? area;
}

PlayerView _previewPlayer(String id) {
  final p = Canon.byId(id);
  final d = playerDetails[p.id] ?? playerDetails['HN']!;
  final elo = p.elo;
  RatingInfo? rating;
  if (elo != null) {
    final i = tierIndex(elo);
    final band = tierBands[i];
    final next = i + 1 < tierBands.length ? tierBands[i + 1] : null;
    rating = RatingInfo(
      elo: elo,
      tierName: band.$1,
      tierProgress: (elo - band.$2) / (band.$3 + 1 - band.$2),
      nextTierName: next?.$1,
      toNextTier: next == null ? null : next.$2 - elo,
      peakElo: d.peak,
    );
  }
  final mine = (eloWinProbability(Canon.me.elo!, elo ?? Canon.me.elo!) * 100).round();
  return PlayerView(
    profile: PlayerProfile(
      id: p.id,
      name: p.name,
      isMe: p.isMe,
      eloHidden: false,
      rating: rating,
      clubs: [PlayerClub(id: Canon.smashers.id, name: Canon.smashers.name, roleLabel: p.role.label, shared: true)],
      clubRank: d.rank,
      yearMatches: d.matches,
      yearWins: d.wins,
      year: Canon.today.year,
    ),
    me: ProfilePreview.me,
    h2h: HeadToHead(meetings: d.h2hMe + d.h2hThem, myWins: d.h2hMe, theirWins: d.h2hThem, myWinPct: mine, theirWinPct: 100 - mine),
    trend: EloTrend(
      from: d.series.first,
      to: d.series.last,
      start: Canon.today.subtract(const Duration(days: playerTrendDays)),
      series: d.series,
    ),
    recent: const [],
    mock: d,
    pending: !p.isMe && elo == null,
    area: d.area,
  );
}

/// GET /players/{id} + head-to-head + their Elo trend and recent matches (skipped for my own id: the screen
/// sends me to the Cá nhân tab).
final playerViewProvider = FutureProvider.family<PlayerView, String>((ref, id) async {
  if (!await clubLive(ref)) return _previewPlayer(id);
  final repo = ref.watch(playerRepositoryProvider);
  // Future.wait (not record `.wait`) so a failure surfaces as the original ApiException (PLAYER_NOT_FOUND …).
  final head = await Future.wait<Object>([repo.player(id), ref.watch(myProfileProvider.future)], eagerError: true);
  final profile = head[0] as PlayerProfile, me = head[1] as MyProfile;
  if (profile.isMe) return PlayerView(profile: profile, me: me, h2h: const HeadToHead(meetings: 0, myWins: 0, theirWins: 0), trend: null, recent: const []);
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: playerTrendDays));
  final rating = profile.rating;
  final rest = await Future.wait<Object>([
    repo.headToHead(id),
    repo.matches(playerId: id, limit: 4),
    // 403 ELO_HIDDEN otherwise: only ask when the profile shows the Elo.
    rating == null ? Future.value(const <EloEvent>[]) : repo.ratingEvents(playerId: id, since: start),
  ], eagerError: true);
  return PlayerView(
    profile: profile,
    me: me,
    h2h: rest[0] as HeadToHead,
    trend: rating == null ? null : EloTrend.of(rest[2] as List<EloEvent>, current: rating.elo, start: start),
    recent: rest[1] as List<MatchHistory>,
  );
}, retry: noRetry);
