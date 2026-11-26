import 'package:badminton_hub/features/matches/data/match_models.dart';
import 'package:flutter_test/flutter_test.dart';

(int, String)? _check(List<(int, int)> g, {int bestOf = 3}) =>
    checkGames([for (final (a, b) in g) GameScoreInput(a, b)], bestOf: bestOf, pointsToWin: 21, pointCap: 30);

void main() {
  test('legal final scores (F06 §3.2)', () {
    expect(_check([(21, 18), (19, 21), (21, 15)]), isNull); // CANON 18/11
    expect(_check([(21, 0), (22, 20)]), isNull);
    expect(_check([(30, 28), (30, 29)]), isNull);
    expect(_check([(21, 19)], bestOf: 1), isNull);
  });

  test('illegal game scores name the game', () {
    expect(_check([(21, 20), (21, 18)]), (1, 'score'));
    expect(_check([(21, 18), (23, 20)]), (2, 'score'));
    expect(_check([(21, 18), (31, 29)]), (2, 'score'));
    expect(_check([(21, 18), (18, 18)]), (2, 'score'));
  });

  test('extra or missing games', () {
    expect(_check([(21, 18), (21, 15), (15, 21)]), (3, 'extra'));
    expect(_check([(21, 18)]), (0, 'unfinished'));
    expect(_check([]), (0, 'empty'));
  });
}
