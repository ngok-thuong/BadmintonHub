// Elo + balanced doubles pairing (F06 §3.1, UC-06-06). Pure Dart.
import 'dart:math' as math;

const eloK = 32;

/// E_A = 1 / (1 + 10^((R̄_B − R̄_A) / 400)).
double expectedScore(num ratingA, num ratingB) => 1 / (1 + math.pow(10, (ratingB - ratingA) / 400));

/// Δ for a team with expectation [expected]: round_half_away(K × (S − E)). Same Δ for both teammates.
int eloDelta(double expected, {required bool won, int k = eloK}) => (k * ((won ? 1 : 0) - expected)).round();

/// "Chênh 47 Elo TB · khá cân, B nhỉnh hơn".
String balanceLabel(double avgA, double avgB) {
  final d = (avgA - avgB).abs().round();
  final strong = avgA > avgB ? 'A' : 'B';
  final txt = d <= 25 ? 'rất cân tài cân sức' : d <= 60 ? 'khá cân, $strong nhỉnh hơn' : 'lệch, $strong mạnh hơn rõ';
  return 'Chênh $d Elo TB · $txt';
}

class PairCandidate {
  const PairCandidate({required this.id, required this.elo, this.waited = 0});
  final String id;
  final int elo;
  final int waited;
}

double _avg(List<String> ids, Map<String, int> elo) => ids.map((i) => elo[i]!).reduce((a, b) => a + b) / ids.length;

/// Of the 3 ways to split 4 players into 2 teams, the one with the smallest |TB_A − TB_B|.
/// Result order: [A1, A2, B1, B2]. [keepOnA] (current user) is moved to team A for display.
List<String> bestSplit(List<String> four, Map<String, int> elo, {String? keepOnA}) {
  assert(four.length == 4);
  final p = four.first;
  List<String>? best;
  double? bestD;
  for (final q in four.skip(1)) {
    final others = four.where((x) => x != p && x != q).toList();
    final d = (_avg([p, q], elo) - _avg(others, elo)).abs();
    if (bestD == null || d < bestD) {
      bestD = d;
      best = [p, q, ...others];
    }
  }
  var t = best!;
  if (keepOnA != null && t.sublist(2).contains(keepOnA)) t = [...t.sublist(2), ...t.sublist(0, 2)];
  return t;
}

Iterable<List<T>> _combos<T>(List<T> arr, int k, [int start = 0]) sync* {
  if (k == 0) {
    yield <T>[];
    return;
  }
  for (var i = start; i < arr.length; i++) {
    for (final rest in _combos(arr, k - 1, i + 1)) {
      yield [arr[i], ...rest];
    }
  }
}

/// Auto pairing: keep [locked] players, fill from [pool] (sorted by waited desc, Elo asc),
/// minimising `d − 8 × Σ waited`. Returns null if fewer than 4 players are available.
List<String>? autoPair({required List<String> locked, required List<PairCandidate> pool, String? keepOnA}) {
  final elo = {for (final c in pool) c.id: c.elo};
  final wait = {for (final c in pool) c.id: c.waited};
  final free = pool.where((c) => !locked.contains(c.id)).toList()
    ..sort((a, b) => b.waited != a.waited ? b.waited - a.waited : a.elo - b.elo);
  if (locked.length + free.length < 4) return null;
  if (locked.length >= 4) return bestSplit(locked.take(4).toList(), elo, keepOnA: keepOnA);
  List<String>? best;
  double? bestScore;
  for (final c in _combos(free.map((e) => e.id).toList(), 4 - locked.length)) {
    final t = bestSplit([...locked, ...c], elo, keepOnA: keepOnA);
    final d = (_avg(t.sublist(0, 2), elo) - _avg(t.sublist(2), elo)).abs();
    final s = d - 8 * c.fold<int>(0, (sum, id) => sum + wait[id]!);
    if (bestScore == null || s < bestScore) {
      bestScore = s;
      best = t;
    }
  }
  return best;
}
