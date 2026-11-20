// Vietnamese amount in words: 1240000 → "Một triệu hai trăm bốn mươi nghìn đồng".
const _d = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];

String _read3(int n, bool full) {
  final h = n ~/ 100, t = n % 100 ~/ 10, u = n % 10;
  final out = <String>[];
  if (full || h > 0) out.add('${_d[h]} trăm');
  if (t > 1) {
    out.add('${_d[t]} mươi');
  } else if (t == 1) {
    out.add('mười');
  } else if (u > 0 && (full || h > 0)) {
    out.add('lẻ');
  }
  if (u > 0) out.add(u == 1 && t > 1 ? 'mốt' : (u == 5 && t > 0 ? 'lăm' : (u == 4 && t > 1 ? 'tư' : _d[u])));
  return out.join(' ');
}

String moneyInWords(int n) {
  if (n <= 0) return 'Không đồng';
  const units = ['', ' nghìn', ' triệu', ' tỷ'];
  final groups = <int>[];
  while (n > 0) {
    groups.add(n % 1000);
    n ~/= 1000;
  }
  final parts = <String>[];
  var first = true;
  for (var g = groups.length - 1; g >= 0; g--) {
    if (groups[g] > 0) {
      parts.add(_read3(groups[g], !first) + units[g]);
      first = false;
    }
  }
  final s = '${parts.join(' ')} đồng';
  return s[0].toUpperCase() + s.substring(1);
}
