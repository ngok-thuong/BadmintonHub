// BWF rally-point scoring engine — pure Dart, no Flutter imports (docs/spec/features/F06-matches-ranking.md §3.2).
// Shared logic for the live scorer UI; the server runs the same rules to validate `score_events`.
//
// Rules covered:
//  1. Rally point: the rally winner scores.
//  2. Game won at `pointsToWin` (21) with a 2-point lead, or at `pointCap` (30).
//  3. Deuce from 20–20; at 29–29 the 30th point wins.
//  4. Rally winner serves next.
//  5. Serving side's score even → serve from the right box, odd → left box.
//  6. Serving side wins the rally → the server swaps boxes; receivers stay. Receivers win → they take the serve, nobody moves.
//  8. First to win ⌈bestOf/2⌉ games wins the match.
//  9. Game winner serves first in the next game, score back to 0–0.
// 10. 60s interval when the leader first reaches 11; 120s between games.
// 11. Change ends after each game and in the deciding game when the leader reaches 11.
// 12. No points accepted once the match is decided.
// Undo is a single stack shared by the whole match (BR-06-08): it reverts `point` and `serve_change`, and crossing a game
// boundary re-opens that game (BR-06-09).

enum Team { a, b }

extension TeamX on Team {
  Team get other => this == Team.a ? Team.b : Team.a;
  String get label => this == Team.a ? 'A' : 'B';
}

/// Which service box (from the server's point of view, facing the net).
enum ServeBox { right, left }

class MatchRules {
  const MatchRules({this.pointsToWin = 21, this.pointCap = 30, this.bestOf = 3});
  final int pointsToWin;
  final int pointCap;
  final int bestOf;

  int get gamesToWin => (bestOf + 1) ~/ 2;
  int get intervalAt => (pointsToWin + 1) ~/ 2; // 11 for 21-point games
}

/// A finished game.
class GameResult {
  const GameResult(this.a, this.b, this.winner);
  final int a;
  final int b;
  final Team winner;

  @override
  bool operator ==(Object other) => other is GameResult && other.a == a && other.b == b && other.winner == winner;
  @override
  int get hashCode => Object.hash(a, b, winner);
  @override
  String toString() => 'G($a–$b ${winner.label})';
}

/// One rally in the timeline (score after the rally).
class Rally {
  const Rally(this.winner, this.a, this.b);
  final Team winner;
  final int a;
  final int b;
}

/// Immutable snapshot of the match. Every action produces a new snapshot; the engine keeps the previous ones for undo.
class MatchState {
  const MatchState({
    required this.scoreA,
    required this.scoreB,
    required this.server,
    required this.rightA,
    required this.rightB,
    required this.games,
    required this.rallies,
    this.lastGameRallies = const [],
    this.intervalTaken = false,
    this.aOnLeft = true,
  });

  factory MatchState.initial({Team server = Team.a, int rightA = 0, int rightB = 0, bool aOnLeft = true}) =>
      MatchState(scoreA: 0, scoreB: 0, server: server, rightA: rightA, rightB: rightB, games: const [], rallies: const [], aOnLeft: aOnLeft);

  final int scoreA;
  final int scoreB;
  final Team server;

  /// Index (0/1) of the player standing in the right service court, per team.
  final int rightA;
  final int rightB;
  final List<GameResult> games;
  final List<Rally> rallies;

  /// Rallies of the game that just ended (kept so the timeline still has content once the match is over).
  final List<Rally> lastGameRallies;

  /// The 11-point interval has already happened in the current game.
  final bool intervalTaken;

  /// Ends: true = team A plays from the left half of the court diagram.
  final bool aOnLeft;

  int score(Team t) => t == Team.a ? scoreA : scoreB;
  int right(Team t) => t == Team.a ? rightA : rightB;
  int gamesWon(Team t) => games.where((g) => g.winner == t).length;

  MatchState copyWith({
    int? scoreA,
    int? scoreB,
    Team? server,
    int? rightA,
    int? rightB,
    List<GameResult>? games,
    List<Rally>? rallies,
    List<Rally>? lastGameRallies,
    bool? intervalTaken,
    bool? aOnLeft,
  }) =>
      MatchState(
        scoreA: scoreA ?? this.scoreA,
        scoreB: scoreB ?? this.scoreB,
        server: server ?? this.server,
        rightA: rightA ?? this.rightA,
        rightB: rightB ?? this.rightB,
        games: games ?? this.games,
        rallies: rallies ?? this.rallies,
        lastGameRallies: lastGameRallies ?? this.lastGameRallies,
        intervalTaken: intervalTaken ?? this.intervalTaken,
        aOnLeft: aOnLeft ?? this.aOnLeft,
      );
}

enum ScoreEventType { point, interval, gameEnd, matchEnd }

/// What happened as a result of a rally (drives toasts, breaks and the result sheet).
class ScoreEvent {
  const ScoreEvent(this.type, {required this.winner, this.switchEnds = false, this.breakSeconds = 0, this.game});
  final ScoreEventType type;
  final Team winner;

  /// Players must change ends now.
  final bool switchEnds;

  /// Suggested break (60s at 11, 120s between games, 0 otherwise).
  final int breakSeconds;

  /// The game that just finished (gameEnd / matchEnd).
  final GameResult? game;
}

/// Live-match status line (scoreboard chip).
enum MatchPhase { normal, deuce, goldenPoint, gamePoint, matchPoint, finished }

class ScoringEngine {
  ScoringEngine({this.rules = const MatchRules(), MatchState? initial}) : _state = initial ?? MatchState.initial();

  /// CANON sample (tonight, Sân 3): game 1 A 21–18; game 2 replayed rally by rally to 14–12,
  /// A serving from the right box (Tuấn Kiệt), Văn Đức receiving. Undo can walk back through the seeded rallies.
  factory ScoringEngine.canonTonight() {
    const seq = 'ABAABBABABBAABABBABAABBAAA';
    final rallies = [for (final c in seq.split('')) c == 'A' ? Team.a : Team.b];
    ScoringEngine build(int rA, int rB) => ScoringEngine(
          initial: MatchState(scoreA: 0, scoreB: 0, server: Team.a, rightA: rA, rightB: rB, games: const [GameResult(21, 18, Team.a)], rallies: const []),
        )..replay(rallies);
    // Pick starting positions so that, after the replay, player 0 of each team (TK / VĐ) stands in the right court.
    final probe = build(0, 0);
    return build(probe.state.rightA, probe.state.rightB);
  }

  final MatchRules rules;
  MatchState _state;
  final List<MatchState> _history = [];

  MatchState get state => _state;
  bool get canUndo => _history.isNotEmpty;
  int get undoDepth => _history.length;

  bool get isFinished => _state.gamesWon(Team.a) >= rules.gamesToWin || _state.gamesWon(Team.b) >= rules.gamesToWin;
  Team? get matchWinner => isFinished ? (_state.gamesWon(Team.a) > _state.gamesWon(Team.b) ? Team.a : Team.b) : null;

  /// 1-based number of the game being played (or the last one once finished).
  int get gameNumber => isFinished ? _state.games.length : _state.games.length + 1;
  bool get isDecidingGame => gameNumber == rules.bestOf;

  /// Box the server serves from: even score → right, odd → left.
  ServeBox get serveBox => _state.score(_state.server).isEven ? ServeBox.right : ServeBox.left;

  /// Index (0/1) within the serving team of the current server.
  int get serverIndex {
    final r = _state.right(_state.server);
    return serveBox == ServeBox.right ? r : 1 - r;
  }

  /// Index (0/1) within the receiving team of the receiver (diagonal box, same parity side).
  int get receiverIndex {
    final o = _state.server.other;
    final r = _state.right(o);
    return serveBox == ServeBox.right ? r : 1 - r;
  }

  /// Whether `team` would win the game with the next point.
  bool hasGamePoint(Team team) => _gameOver(_state.score(team) + 1, _state.score(team.other));

  MatchPhase get phase {
    if (isFinished) return MatchPhase.finished;
    final a = _state.scoreA, b = _state.scoreB;
    final cap = rules.pointCap;
    if (a == cap - 1 && b == cap - 1) return MatchPhase.goldenPoint;
    for (final t in Team.values) {
      if (hasGamePoint(t)) return _state.gamesWon(t) == rules.gamesToWin - 1 ? MatchPhase.matchPoint : MatchPhase.gamePoint;
    }
    if (a >= rules.pointsToWin - 1 && a == b) return MatchPhase.deuce;
    return MatchPhase.normal;
  }

  /// Team holding game/match point, if any.
  Team? get pointHolder => Team.values.where(hasGamePoint).firstOrNull;

  bool _gameOver(int w, int l) => (w >= rules.pointsToWin && w - l >= 2) || w >= rules.pointCap;

  /// Award a rally. Returns null when the match is already decided (no-op, nothing pushed to undo).
  ScoreEvent? point(Team w) {
    if (isFinished) return null;
    _history.add(_state);
    final s = _state;
    var rightA = s.rightA, rightB = s.rightB;
    if (s.server == w) {
      // Serving side won: the server changes box.
      if (w == Team.a) {
        rightA = 1 - rightA;
      } else {
        rightB = 1 - rightB;
      }
    }
    final scoreA = s.scoreA + (w == Team.a ? 1 : 0);
    final scoreB = s.scoreB + (w == Team.b ? 1 : 0);
    final ws = w == Team.a ? scoreA : scoreB, ls = w == Team.a ? scoreB : scoreA;
    final rallies = [...s.rallies, Rally(w, scoreA, scoreB)];
    var next = s.copyWith(scoreA: scoreA, scoreB: scoreB, server: w, rightA: rightA, rightB: rightB, rallies: rallies);

    if (_gameOver(ws, ls)) {
      final result = GameResult(scoreA, scoreB, w);
      final games = [...s.games, result];
      final matchOver = games.where((g) => g.winner == w).length >= rules.gamesToWin;
      if (matchOver) {
        _state = next.copyWith(games: games, lastGameRallies: rallies);
        return ScoreEvent(ScoreEventType.matchEnd, winner: w, game: result);
      }
      _state = MatchState(
        scoreA: 0,
        scoreB: 0,
        server: w,
        rightA: rightA,
        rightB: rightB,
        games: games,
        rallies: const [],
        lastGameRallies: rallies,
        aOnLeft: !s.aOnLeft,
      );
      return ScoreEvent(ScoreEventType.gameEnd, winner: w, game: result, switchEnds: true, breakSeconds: 120);
    }

    if (!s.intervalTaken && ws == rules.intervalAt && ls < rules.intervalAt) {
      final deciding = s.games.length + 1 == rules.bestOf;
      next = next.copyWith(intervalTaken: true, aOnLeft: deciding ? !s.aOnLeft : s.aOnLeft);
      _state = next;
      return ScoreEvent(ScoreEventType.interval, winner: w, switchEnds: deciding, breakSeconds: 60);
    }

    _state = next; // receiving team keeps its positions
    return ScoreEvent(ScoreEventType.point, winner: w);
  }

  /// `serve_change`: correct which team is serving (score unchanged). Undoable.
  bool switchServer() {
    if (isFinished) return false;
    _history.add(_state);
    _state = _state.copyWith(server: _state.server.other);
    return true;
  }

  /// Revert the latest point or serve change. Returns false when there is nothing to undo.
  bool undo() {
    if (_history.isEmpty) return false;
    _state = _history.removeLast();
    return true;
  }

  /// Apply a sequence of rallies (used for seeding / replaying an event log).
  void replay(Iterable<Team> winners) {
    for (final w in winners) {
      point(w);
    }
  }
}
