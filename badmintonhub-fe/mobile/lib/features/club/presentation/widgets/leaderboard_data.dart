// Mock leaderboard for CLB Smashers Q7 (mirrors prototype/pages/club/leaderboard.html + docs/design/CANON.md).
// UI-only until the ranking API lands; swap for a repository-backed provider later.
import '../../../../core/mock/canon.dart';
import '../../../../l10n/l10n.dart';

enum LbPeriod { month, season, all }

extension LbPeriodInfo on LbPeriod {
  String tab(AppLocalizations l) => switch (this) { LbPeriod.month => l.leaderboardPeriodMonth, LbPeriod.season => l.leaderboardPeriodSeason, LbPeriod.all => l.commonAll };
  String get label => switch (this) { LbPeriod.month => 'Tháng 11/2026', LbPeriod.season => 'Mùa Thu 2026 · 09–11', LbPeriod.all => 'Từ 03/2024' };
  String ends(AppLocalizations l) => switch (this) { LbPeriod.month => l.leaderboardDaysLeft(11), LbPeriod.season => l.leaderboardEndsOn('30/11'), LbPeriod.all => l.leaderboardAllTime };
  String head(AppLocalizations l) => switch (this) { LbPeriod.month => l.leaderboardHeadMonth, LbPeriod.season => l.leaderboardHeadSeason, LbPeriod.all => l.leaderboardHeadAll };
}

/// Matches played, wins, Elo delta, rank movement for one period.
typedef LbStat = ({int played, int wins, int delta, int move});

class LbEntry {
  const LbEntry({required this.id, required this.name, required this.initials, required this.elo, required this.tint, required this.month, required this.season, required this.all, this.me = false, this.hasProfile = true});
  final String id, name, initials;
  final int elo, tint;
  final LbStat month, season, all;
  final bool me, hasProfile;

  String get tier => tierOf(elo);
  LbStat stat(LbPeriod p) => switch (p) { LbPeriod.month => month, LbPeriod.season => season, LbPeriod.all => all };
}

const leaderboardMock = <LbEntry>[
  LbEntry(id: 'MH', name: 'Minh Hoàng', initials: 'MH', elo: 1612, tint: 0, month: (played: 18, wins: 14, delta: 24, move: 0), season: (played: 44, wins: 31, delta: 66, move: 0), all: (played: 152, wins: 101, delta: 0, move: 0)),
  LbEntry(id: 'HN', name: 'Hải Nam', initials: 'HN', elo: 1548, tint: 1, month: (played: 15, wins: 10, delta: 31, move: 1), season: (played: 39, wins: 25, delta: 58, move: 1), all: (played: 131, wins: 80, delta: 0, move: 0)),
  LbEntry(id: 'BP', name: 'Bích Phương', initials: 'BP', elo: 1486, tint: 2, month: (played: 14, wins: 9, delta: 40, move: -1), season: (played: 36, wins: 22, delta: 71, move: 2), all: (played: 118, wins: 66, delta: 0, move: 0)),
  LbEntry(id: 'TK', name: 'Tuấn Kiệt', initials: 'TK', elo: 1420, tint: 0, me: true, month: (played: 16, wins: 11, delta: 82, move: 2), season: (played: 41, wins: 26, delta: 104, move: 3), all: (played: 128, wins: 74, delta: 0, move: 0)),
  LbEntry(id: 'LN', name: 'Lan Ngọc', initials: 'LN', elo: 1395, tint: 3, month: (played: 12, wins: 6, delta: -12, move: -1), season: (played: 33, wins: 17, delta: -4, move: -1), all: (played: 110, wins: 57, delta: 0, move: 0)),
  LbEntry(id: 'MQ', name: 'Minh Quân', initials: 'MQ', elo: 1372, tint: 4, month: (played: 13, wins: 7, delta: 15, move: 1), season: (played: 35, wins: 18, delta: 22, move: 0), all: (played: 97, wins: 49, delta: 0, move: 0)),
  LbEntry(id: 'VD', name: 'Văn Đức', initials: 'VĐ', elo: 1338, tint: 5, month: (played: 15, wins: 6, delta: -22, move: -2), season: (played: 38, wins: 17, delta: -31, move: -2), all: (played: 121, wins: 58, delta: 0, move: 0)),
  LbEntry(id: 'HoN', name: 'Hoàng Nam', initials: 'HoN', elo: 1305, tint: 0, month: (played: 10, wins: 5, delta: 8, move: 0), season: (played: 27, wins: 13, delta: 12, move: 1), all: (played: 84, wins: 40, delta: 0, move: 0)),
  LbEntry(id: 'HD', name: 'Hồng Đào', initials: 'HĐ', elo: 1262, tint: 2, month: (played: 9, wins: 4, delta: -5, move: 0), season: (played: 24, wins: 11, delta: -9, move: -1), all: (played: 76, wins: 35, delta: 0, move: 0)),
  LbEntry(id: 'QA', name: 'Lê Quốc Anh', initials: 'QA', elo: 1240, tint: 3, month: (played: 6, wins: 2, delta: -18, move: -1), season: (played: 21, wins: 9, delta: -26, move: -1), all: (played: 69, wins: 30, delta: 0, move: 0)),
  LbEntry(id: 'TH', name: 'Thu Hà', initials: 'TH', elo: 1218, tint: 4, hasProfile: false, month: (played: 8, wins: 4, delta: 6, move: 1), season: (played: 22, wins: 10, delta: 9, move: 0), all: (played: 58, wins: 27, delta: 0, move: 0)),
  LbEntry(id: 'KL', name: 'Khánh Linh', initials: 'KL', elo: 1195, tint: 5, hasProfile: false, month: (played: 7, wins: 3, delta: -3, move: 0), season: (played: 19, wins: 8, delta: 4, move: 0), all: (played: 47, wins: 21, delta: 0, move: 0)),
  LbEntry(id: 'GB', name: 'Gia Bảo', initials: 'GB', elo: 1171, tint: 1, hasProfile: false, month: (played: 9, wins: 4, delta: 11, move: 1), season: (played: 20, wins: 9, delta: 15, move: 1), all: (played: 40, wins: 18, delta: 0, move: 0)),
  LbEntry(id: 'PA', name: 'Phúc An', initials: 'PA', elo: 1150, tint: 0, hasProfile: false, month: (played: 5, wins: 1, delta: -14, move: -1), season: (played: 14, wins: 5, delta: -20, move: -1), all: (played: 33, wins: 12, delta: 0, move: 0)),
];
