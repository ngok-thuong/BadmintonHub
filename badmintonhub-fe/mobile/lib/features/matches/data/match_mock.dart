// Mock data for match setup / live scoring (CANON: tonight's checked-in players, sample match TK+MQ vs VĐ+HN).
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';

class MatchPlayer {
  const MatchPlayer({required this.player, required this.male, required this.waited});
  final Player player;
  final bool male;

  /// Turns waited since this player's last match tonight.
  final int waited;

  String get id => player.id;
  String get name => player.name;
  String get initials => player.initials;
  int get elo => player.elo ?? 0;
  bool get isMe => player.isMe;
  int get tint => player.tint;
}

const _gender = {'MH': true, 'HN': true, 'BP': false, 'TK': true, 'LN': false, 'MQ': true, 'VD': true};
const _waited = {'MH': 1, 'HN': 3, 'BP': 2, 'TK': 3, 'LN': 2, 'MQ': 3, 'VD': 3};

/// The 7 players registered tonight (all treated as checked in on the setup screen).
final checkedInPlayersProvider = Provider<List<MatchPlayer>>((ref) {
  final session = ref.watch(tonightSessionProvider);
  return [
    for (final id in session.registered) MatchPlayer(player: Canon.byId(id), male: _gender[id] ?? true, waited: _waited[id] ?? 0),
  ];
});

/// Default lineup [A1, A2, B1, B2].
const defaultLineup = <String?>['TK', 'MQ', 'VD', 'HN'];

/// Live match header data.
class LiveMatchInfo {
  const LiveMatchInfo({required this.teamA, required this.teamB, required this.court, required this.kind, required this.elapsedSeconds});
  final List<Player> teamA;
  final List<Player> teamB;
  final String court;
  final String kind;
  final int elapsedSeconds;
}

final liveMatchProvider = Provider<LiveMatchInfo>((ref) => LiveMatchInfo(
      teamA: [for (final id in Canon.matchTeamA) Canon.byId(id)],
      teamB: [for (final id in Canon.matchTeamB) Canon.byId(id)],
      court: 'Sân 3',
      kind: 'Đôi nam · Xếp hạng · K = 32',
      elapsedSeconds: 32 * 60 + 15,
    ));
