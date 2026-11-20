import 'package:badminton_hub/features/matches/domain/elo.dart';
import 'package:badminton_hub/features/matches/domain/scoring_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ScoringEngine _at(int a, int b, {List<GameResult> games = const [], Team server = Team.a}) => ScoringEngine(
      initial: MatchState(scoreA: a, scoreB: b, server: server, rightA: 0, rightB: 0, games: games, rallies: const [], intervalTaken: a >= 11 || b >= 11),
    );

void main() {
  group('CANON seed (game 2, 14–12)', () {
    test('A serves from the right box, Tuấn Kiệt → Văn Đức', () {
      final e = ScoringEngine.canonTonight();
      expect(e.state.scoreA, 14);
      expect(e.state.scoreB, 12);
      expect(e.state.games, const [GameResult(21, 18, Team.a)]);
      expect(e.state.server, Team.a);
      expect(e.serveBox, ServeBox.right);
      expect(e.serverIndex, 0);
      expect(e.receiverIndex, 0);
      expect(e.gameNumber, 2);
      expect(e.state.rallies.length, 26);
    });

    test('+1 A → 15–12, A still serves, server moves to the left box', () {
      final e = ScoringEngine.canonTonight();
      final before = e.state.rightA;
      e.point(Team.a);
      expect((e.state.scoreA, e.state.scoreB), (15, 12));
      expect(e.state.server, Team.a);
      expect(e.serveBox, ServeBox.left);
      expect(e.state.rightA, 1 - before);
      expect(e.serverIndex, 0, reason: 'same player keeps serving, now from the left');
    });

    test('+1 B → 14–13, B takes serve from the left box, nobody moves', () {
      final e = ScoringEngine.canonTonight();
      final (ra, rb) = (e.state.rightA, e.state.rightB);
      e.point(Team.b);
      expect((e.state.scoreA, e.state.scoreB), (14, 13));
      expect(e.state.server, Team.b);
      expect(e.serveBox, ServeBox.left);
      expect((e.state.rightA, e.state.rightB), (ra, rb));
    });
  });

  group('game end rules', () {
    test('reaching 21 with a 2-point lead wins the game', () {
      final e = _at(20, 18);
      final ev = e.point(Team.a)!;
      expect(ev.type, ScoreEventType.gameEnd);
      expect(ev.game, const GameResult(21, 18, Team.a));
      expect(e.state.games.length, 1);
      expect((e.state.scoreA, e.state.scoreB), (0, 0));
      expect(e.state.server, Team.a, reason: 'game winner serves first');
      expect(ev.switchEnds, isTrue);
      expect(ev.breakSeconds, 120);
    });

    test('21–20 is not over (deuce needs 2 clear points)', () {
      final e = _at(20, 20);
      expect(e.phase, MatchPhase.deuce);
      final ev = e.point(Team.a)!;
      expect(ev.type, ScoreEventType.point);
      expect((e.state.scoreA, e.state.scoreB), (21, 20));
      expect(e.phase, MatchPhase.gamePoint);
      e.point(Team.b);
      e.point(Team.b);
      e.point(Team.b);
      expect(e.state.games.single, const GameResult(21, 23, Team.b));
    });

    test('29–29: the 30th point wins (golden point)', () {
      final e = _at(29, 29);
      expect(e.phase, MatchPhase.goldenPoint);
      final ev = e.point(Team.b)!;
      expect(ev.game, const GameResult(29, 30, Team.b));
    });

    test('30–28 is a valid end via 2-point lead and cap', () {
      final e = _at(29, 28);
      expect(e.point(Team.a)!.game, const GameResult(30, 28, Team.a));
    });

    test('winning 2 games ends the match; further points are ignored', () {
      final e = _at(20, 15, games: const [GameResult(21, 18, Team.a)]);
      expect(e.phase, MatchPhase.matchPoint);
      final ev = e.point(Team.a)!;
      expect(ev.type, ScoreEventType.matchEnd);
      expect(e.isFinished, isTrue);
      expect(e.matchWinner, Team.a);
      expect(e.phase, MatchPhase.finished);
      final depth = e.undoDepth;
      expect(e.point(Team.b), isNull);
      expect(e.undoDepth, depth);
      expect(e.switchServer(), isFalse);
    });

    test('a full 3-game match', () {
      final e = ScoringEngine();
      e.replay(List.filled(21, Team.a)); // 21–0
      expect(e.state.games.single, const GameResult(21, 0, Team.a));
      e.replay(List.filled(21, Team.b)); // 0–21
      expect(e.gameNumber, 3);
      expect(e.isDecidingGame, isTrue);
      e.replay(List.filled(21, Team.a));
      expect(e.matchWinner, Team.a);
      expect(e.state.games.map((g) => g.winner), [Team.a, Team.b, Team.a]);
    });
  });

  group('service courts', () {
    test('even score → right box, odd → left box for the serving side', () {
      final e = ScoringEngine();
      expect(e.serveBox, ServeBox.right);
      e.point(Team.a); // 1–0
      expect(e.serveBox, ServeBox.left);
      e.point(Team.b); // 1–1 B serves odd → left
      expect(e.state.server, Team.b);
      expect(e.serveBox, ServeBox.left);
      e.point(Team.b); // 1–2 → right
      expect(e.serveBox, ServeBox.right);
    });

    test('serving side winning swaps the server; receivers never move', () {
      final e = ScoringEngine();
      final rb = e.state.rightB;
      e.point(Team.a);
      e.point(Team.a);
      expect(e.state.rightA, 0); // swapped twice
      expect(e.state.rightB, rb);
      expect(e.serverIndex, 0);
    });
  });

  group('intervals and ends', () {
    test('first to 11 gets a 60s interval; ends change only in the deciding game', () {
      final g1 = _at(10, 5);
      final ev = g1.point(Team.a)!;
      expect(ev.type, ScoreEventType.interval);
      expect(ev.breakSeconds, 60);
      expect(ev.switchEnds, isFalse);
      expect(g1.state.aOnLeft, isTrue);

      final g3 = ScoringEngine(
        initial: const MatchState(
          scoreA: 9, scoreB: 10, server: Team.b, rightA: 0, rightB: 0,
          games: [GameResult(21, 18, Team.a), GameResult(19, 21, Team.b)], rallies: [],
        ),
      );
      final ev3 = g3.point(Team.b)!;
      expect(ev3.type, ScoreEventType.interval);
      expect(ev3.switchEnds, isTrue);
      expect(g3.state.aOnLeft, isFalse);
      // Only once per game.
      g3.point(Team.a);
      g3.point(Team.a);
      expect(g3.point(Team.a)!.type, ScoreEventType.point); // A reaches 12 - no new interval
    });

    test('ends change after every game', () {
      final e = ScoringEngine();
      expect(e.state.aOnLeft, isTrue);
      e.replay(List.filled(21, Team.a));
      expect(e.state.aOnLeft, isFalse);
    });
  });

  group('undo stack', () {
    test('undo walks back step by step, including serve changes', () {
      final e = ScoringEngine.canonTonight();
      e.point(Team.a); // 15–12
      e.switchServer(); // B serves
      e.point(Team.b); // 15–13
      expect(e.undo(), isTrue);
      expect((e.state.scoreA, e.state.scoreB, e.state.server), (15, 12, Team.b));
      expect(e.undo(), isTrue);
      expect(e.state.server, Team.a);
      expect(e.undo(), isTrue);
      expect((e.state.scoreA, e.state.scoreB), (14, 12));
      expect(e.serveBox, ServeBox.right);
    });

    test('undoing a game-winning point re-opens the game (21–19 → 20–19)', () {
      final e = _at(20, 19, games: const [GameResult(21, 18, Team.a)], server: Team.b);
      final ev = e.point(Team.a)!;
      expect(ev.type, ScoreEventType.matchEnd);
      e.undo();
      expect(e.isFinished, isFalse);
      expect(e.state.games.length, 1);
      expect((e.state.scoreA, e.state.scoreB), (20, 19));
      expect(e.state.server, Team.b);
    });

    test('undo on an empty stack returns false', () {
      final e = ScoringEngine();
      expect(e.canUndo, isFalse);
      expect(e.undo(), isFalse);
    });

    test('the seeded rallies can be undone back to 0–0', () {
      final e = ScoringEngine.canonTonight();
      while (e.undo()) {}
      expect((e.state.scoreA, e.state.scoreB), (0, 0));
      expect(e.state.games.length, 1);
    });
  });

  group('Elo (CANON)', () {
    test('A 1.396 vs B 1.443 → 43% / 57%', () {
      final ea = expectedScore((1420 + 1372) / 2, (1338 + 1548) / 2);
      expect((ea * 100).round(), 43);
      expect(((1 - ea) * 100).round(), 57);
      expect(eloDelta(ea, won: true), 18);
      expect(eloDelta(ea, won: false), -14);
    });

    test('balanced split for TK, MQ, VĐ, HN is TK+MQ vs VĐ+HN (d = 47)', () {
      const elo = {'TK': 1420, 'MQ': 1372, 'VD': 1338, 'HN': 1548};
      final t = bestSplit(['TK', 'MQ', 'VD', 'HN'], elo, keepOnA: 'TK');
      expect(t.sublist(0, 2).toSet(), {'TK', 'MQ'});
      expect(t.sublist(2).toSet(), {'VD', 'HN'});
      expect(balanceLabel(1396, 1443), 'Chênh 47 Elo TB · khá cân, B nhỉnh hơn');
    });

    test('autoPair fills from the pool and prefers players who waited longer', () {
      const pool = [
        PairCandidate(id: 'MH', elo: 1612, waited: 1),
        PairCandidate(id: 'HN', elo: 1548, waited: 3),
        PairCandidate(id: 'TK', elo: 1420, waited: 3),
        PairCandidate(id: 'MQ', elo: 1372, waited: 3),
        PairCandidate(id: 'VD', elo: 1338, waited: 3),
      ];
      // Three locked, one to fill: HN (waited 3) beats MH (waited 1).
      final t = autoPair(locked: const ['TK', 'MQ', 'VD'], pool: pool, keepOnA: 'TK')!;
      expect(t.toSet(), {'TK', 'MQ', 'VD', 'HN'});
      expect(t.sublist(0, 2).toSet(), {'TK', 'MQ'});
      // Four locked: just re-split them.
      final full = autoPair(locked: const ['VD', 'TK', 'HN', 'MQ'], pool: pool, keepOnA: 'TK')!;
      expect(full.sublist(0, 2).toSet(), {'TK', 'MQ'});
      // Empty lineup: lowest d − 8·Σwaited wins.
      expect(autoPair(locked: const [], pool: pool)!.length, 4);
      expect(autoPair(locked: const [], pool: pool.take(3).toList()), isNull);
    });
  });
}
