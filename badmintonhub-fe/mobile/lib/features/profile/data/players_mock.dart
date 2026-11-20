// Public player profiles of CLB Smashers Q7 (prototype/pages/profile/player.html). Keys = Canon member ids.
// Hải Nam (HN) is the canon sample profile (CANON.md "Hồ sơ người chơi mẫu").
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecentMatch {
  const RecentMatch(this.win, this.score, this.delta, this.date, this.who, this.sets, this.venue);
  final bool win;
  final String score, date, who, sets, venue;
  final int delta;
}

class PlayerBadge {
  const PlayerBadge(this.icon, this.title, this.sub, this.bg, this.fg);
  final String icon, title, sub;
  final int bg, fg;
}

class PlayerDetail {
  const PlayerDetail({
    required this.rank,
    required this.area,
    required this.tags,
    required this.matches,
    required this.wins,
    required this.peak,
    required this.h2hMe,
    required this.h2hThem,
    required this.last,
    required this.series,
    required this.recent,
    required this.badges,
  });
  final int rank, matches, wins, peak, h2hMe, h2hThem;
  final String area, last;
  final List<String> tags;
  final List<int> series;
  final List<RecentMatch> recent;
  final List<PlayerBadge> badges;
}

/// Tier bands (CANON): name, min, max.
const tierBands = <(String, int, int)>[
  ('Đồng', 0, 1099),
  ('Bạc III', 1100, 1166),
  ('Bạc II', 1167, 1233),
  ('Bạc I', 1234, 1299),
  ('Vàng III', 1300, 1366),
  ('Vàng II', 1367, 1433),
  ('Vàng I', 1434, 1499),
  ('Bạch Kim III', 1500, 1566),
  ('Bạch Kim II', 1567, 1633),
  ('Bạch Kim I', 1634, 1699),
  ('Kim Cương', 1700, 9999),
];

int tierIndex(int elo) => tierBands.indexWhere((b) => elo >= b.$2 && elo <= b.$3);

/// Elo expected score of A against B: 1 / (1 + 10^((Rb − Ra)/400)).
double eloWinProbability(int ra, int rb) => 1 / (1 + math.pow(10, (rb - ra) / 400));

const _gold = (0xFFFFF4D1, 0xFF9A6A00);
const _lime = (0xFFF4FFD1, 0xFF5E7A00);
const _court = (0xFFE6EDFF, 0xFF1E5BFF);
const _coral = (0xFFFFE9E6, 0xFFE0392D);
const _ink = (0xFFEEF0F6, 0xFF232B52);

PlayerBadge _b(String ic, String t, String s, (int, int) c) => PlayerBadge(ic, t, s, c.$1, c.$2);

final playerDetails = <String, PlayerDetail>{
  'HN': PlayerDetail(
    rank: 2, area: 'Tân Bình', tags: const ['Tay phải', 'Đôi nam', 'Thích đập'], matches: 142, wins: 87, peak: 1571, h2hMe: 3, h2hThem: 5,
    last: 'Gần nhất 18/11 (Sân Thần Sơn): Hải Nam cặp Văn Đức thua 1–2 trước Tuấn Kiệt & Minh Quân (18–21, 21–19, 15–21).',
    series: const [1480, 1486, 1479, 1494, 1502, 1497, 1511, 1520, 1514, 1533, 1541, 1571, 1556, 1566, 1548],
    recent: const [
      RecentMatch(false, '1–2', -18, '18/11', 'Cùng Văn Đức vs Tuấn Kiệt & Minh Quân', '18–21, 21–19, 15–21', 'Sân Thần Sơn'),
      RecentMatch(true, '2–0', 9, '15/11', 'Cùng Minh Quân vs Hoàng Nam & Hồng Đào', '21–15, 21–17', 'Sân Tân Phong'),
      RecentMatch(true, '2–1', 20, '12/11', 'Cùng Bích Phương vs Minh Hoàng & Lan Ngọc', '18–21, 21–16, 21–14', 'Sân Tân Phong'),
      RecentMatch(false, '0–2', -11, '08/11', 'Cùng Hồng Đào vs Minh Hoàng & Bích Phương', '17–21, 19–21', 'Sân Tân Phong'),
    ],
    badges: [_b('fire', 'Chuỗi 7 trận', 'kỷ lục 2026', _coral), _b('premium', 'Bạch Kim', '09/2026', _court), _b('calendar', '100 trận', 'năm 2026', _lime), _b('shield', 'Cột trụ CLB', 'từ 03/2024', _gold)],
  ),
  'MH': PlayerDetail(
    rank: 1, area: 'Q7', tags: const ['Tay phải', 'Đôi nam', 'Điều cầu'], matches: 128, wins: 84, peak: 1630, h2hMe: 2, h2hThem: 6,
    last: 'Gần nhất 12/11 (Sân Tân Phong): Minh Hoàng cặp Lan Ngọc thua 1–2 trước Hải Nam & Bích Phương.',
    series: const [1560, 1566, 1574, 1570, 1581, 1589, 1585, 1596, 1602, 1598, 1607, 1630, 1618, 1624, 1612],
    recent: const [
      RecentMatch(false, '1–2', -14, '12/11', 'Cùng Lan Ngọc vs Hải Nam & Bích Phương', '21–18, 16–21, 14–21', 'Sân Tân Phong'),
      RecentMatch(true, '2–0', 11, '08/11', 'Cùng Bích Phương vs Hải Nam & Hồng Đào', '21–17, 21–19', 'Sân Tân Phong'),
      RecentMatch(true, '2–0', 8, '05/11', 'Cùng Minh Quân vs Văn Đức & Hoàng Nam', '21–12, 21–16', 'Sân Tân Phong'),
    ],
    badges: [_b('premium', 'Bạch Kim', '04/2026', _court), _b('groups', 'Sáng lập', 'CLB 03/2024', _gold), _b('calendar', '100 trận', 'năm 2026', _lime)],
  ),
  'BP': PlayerDetail(
    rank: 3, area: 'Q7', tags: const ['Tay phải', 'Đôi nam nữ', 'Lên lưới'], matches: 118, wins: 68, peak: 1502, h2hMe: 4, h2hThem: 4,
    last: 'Gần nhất 12/11 (Sân Tân Phong): Bích Phương cặp Hải Nam thắng 2–1 trước Minh Hoàng & Lan Ngọc.',
    series: const [1452, 1458, 1449, 1463, 1470, 1466, 1478, 1502, 1490, 1481, 1489, 1494, 1479, 1483, 1486],
    recent: const [
      RecentMatch(true, '2–1', 14, '12/11', 'Cùng Hải Nam vs Minh Hoàng & Lan Ngọc', '18–21, 21–16, 21–14', 'Sân Tân Phong'),
      RecentMatch(false, '0–2', -9, '08/11', 'Cùng Minh Hoàng vs Hải Nam & Hồng Đào', '17–21, 19–21', 'Sân Tân Phong'),
      RecentMatch(true, '2–0', 10, '05/11', 'Cùng Lan Ngọc vs Văn Đức & Lê Quốc Anh', '21–14, 21–18', 'Sân Tân Phong'),
    ],
    badges: [_b('video', 'Khoảnh khắc', '24 lượt thích', _coral), _b('whistle', 'Trọng tài CLB', 'Ban chuyên môn', _ink), _b('premium', 'Vàng I', '10/2026', _gold)],
  ),
  'LN': PlayerDetail(
    rank: 5, area: 'Q7', tags: const ['Tay phải', 'Đôi nam nữ'], matches: 96, wins: 50, peak: 1412, h2hMe: 5, h2hThem: 3,
    last: 'Gần nhất 12/11 (Sân Tân Phong): Lan Ngọc cặp Minh Hoàng thua 1–2 trước Hải Nam & Bích Phương.',
    series: const [1370, 1376, 1368, 1381, 1388, 1379, 1392, 1412, 1401, 1394, 1386, 1399, 1404, 1390, 1395],
    recent: const [
      RecentMatch(false, '1–2', -12, '12/11', 'Cùng Minh Hoàng vs Hải Nam & Bích Phương', '21–18, 16–21, 14–21', 'Sân Tân Phong'),
      RecentMatch(true, '2–0', 13, '10/11', 'Cùng Minh Quân vs Hoàng Nam & Hồng Đào', '21–16, 21–19', 'Sân Tân Phong'),
    ],
    badges: [_b('wallet', 'Thủ quỹ', 'Smashers Q7', _gold), _b('premium', 'Vàng II', '09/2026', _gold)],
  ),
  'MQ': PlayerDetail(
    rank: 6, area: 'Q7', tags: const ['Tay trái', 'Đôi nam', 'Phòng thủ'], matches: 88, wins: 47, peak: 1390, h2hMe: 3, h2hThem: 2,
    last: 'Gần nhất 18/11 (Sân Thần Sơn): Minh Quân đánh cặp với bạn, thắng 2–1 trước Văn Đức & Hải Nam.',
    series: const [1330, 1338, 1333, 1345, 1352, 1347, 1360, 1356, 1368, 1390, 1376, 1363, 1358, 1361, 1372],
    recent: const [
      RecentMatch(true, '2–1', 18, '18/11', 'Cùng Tuấn Kiệt vs Văn Đức & Hải Nam', '21–18, 19–21, 21–15', 'Sân Thần Sơn'),
      RecentMatch(false, '0–2', -9, '15/11', 'Cùng Hải Nam vs Hoàng Nam & Hồng Đào', '15–21, 17–21', 'Sân Tân Phong'),
    ],
    badges: [_b('handshake', 'Đồng đội ăn ý', 'cùng Tuấn Kiệt 5/6', _court), _b('premium', 'Vàng II', '11/2026', _gold)],
  ),
  'VD': PlayerDetail(
    rank: 7, area: 'Q7', tags: const ['Tay phải', 'Đôi nam', 'Thích đập'], matches: 74, wins: 36, peak: 1356, h2hMe: 6, h2hThem: 2,
    last: 'Gần nhất 18/11 (Sân Thần Sơn): Văn Đức cặp Hải Nam thua 1–2 trước bạn & Minh Quân.',
    series: const [1318, 1322, 1315, 1326, 1331, 1325, 1338, 1344, 1339, 1356, 1349, 1352, 1344, 1356, 1338],
    recent: const [
      RecentMatch(false, '1–2', -18, '18/11', 'Cùng Hải Nam vs Tuấn Kiệt & Minh Quân', '18–21, 21–19, 15–21', 'Sân Thần Sơn'),
      RecentMatch(true, '2–1', 15, '13/11', 'Cùng Lê Quốc Anh vs Hoàng Nam & Hồng Đào', '21–19, 18–21, 21–17', 'Sân Tân Phong'),
    ],
    badges: [_b('qr', 'Đăng ký nhanh', 'slot #7 tối nay', _court), _b('premium', 'Vàng III', '10/2026', _gold)],
  ),
  'HoN': PlayerDetail(
    rank: 8, area: 'Q7', tags: const ['Tay phải', 'Đôi nam'], matches: 64, wins: 31, peak: 1322, h2hMe: 3, h2hThem: 1,
    last: 'Gần nhất 15/11 (Sân Tân Phong): Hoàng Nam cặp Hồng Đào thua 0–2 trước Hải Nam & Minh Quân.',
    series: const [1290, 1296, 1288, 1301, 1309, 1302, 1314, 1322, 1311, 1304, 1298, 1309, 1313, 1300, 1305],
    recent: const [
      RecentMatch(false, '0–2', -9, '15/11', 'Cùng Hồng Đào vs Hải Nam & Minh Quân', '15–21, 17–21', 'Sân Tân Phong'),
      RecentMatch(false, '1–2', -15, '13/11', 'Cùng Hồng Đào vs Văn Đức & Lê Quốc Anh', '19–21, 21–18, 17–21', 'Sân Tân Phong'),
    ],
    badges: [_b('premium', 'Vàng III', '10/2026', _gold), _b('calendar', '50 trận', 'năm 2026', _lime)],
  ),
  'HD': PlayerDetail(
    rank: 9, area: 'Q7', tags: const ['Tay phải', 'Đôi nam nữ'], matches: 58, wins: 27, peak: 1284, h2hMe: 3, h2hThem: 2,
    last: 'Gần nhất 15/11 (Sân Tân Phong): Hồng Đào cặp Hoàng Nam thua 0–2 trước Hải Nam & Minh Quân.',
    series: const [1250, 1256, 1249, 1262, 1270, 1263, 1276, 1284, 1271, 1266, 1259, 1268, 1272, 1258, 1262],
    recent: const [
      RecentMatch(false, '0–2', -9, '15/11', 'Cùng Hoàng Nam vs Hải Nam & Minh Quân', '15–21, 17–21', 'Sân Tân Phong'),
      RecentMatch(true, '2–0', 12, '08/11', 'Cùng Hải Nam vs Minh Hoàng & Bích Phương', '21–17, 21–19', 'Sân Tân Phong'),
    ],
    badges: [_b('premium', 'Bạc I', '09/2026', _ink), _b('heart', 'Fair-play', 'tháng 10', _coral)],
  ),
  'QA': PlayerDetail(
    rank: 10, area: 'Q7', tags: const ['Tay phải', 'Đơn nam'], matches: 52, wins: 23, peak: 1268, h2hMe: 4, h2hThem: 1,
    last: 'Gần nhất 05/11 (Sân Tân Phong): Lê Quốc Anh cặp Văn Đức thua 0–2 trước Bích Phương & Lan Ngọc.',
    series: const [1236, 1244, 1252, 1248, 1261, 1268, 1259, 1253, 1262, 1250, 1246, 1255, 1243, 1238, 1240],
    recent: const [
      RecentMatch(false, '0–2', -10, '05/11', 'Cùng Văn Đức vs Bích Phương & Lan Ngọc', '14–21, 18–21', 'Sân Tân Phong'),
      RecentMatch(true, '2–1', 16, '01/11', 'Cùng Hồng Đào vs Hoàng Nam & Minh Quân', '21–18, 17–21, 21–19', 'Sân Tân Phong'),
    ],
    badges: [_b('premium', 'Bạc I', '08/2026', _ink), _b('calendar', '50 trận', 'năm 2026', _lime)],
  ),
};

final playerDetailProvider = Provider.family<PlayerDetail?, String>((_, id) => playerDetails[id]);

const reportReasons = ['Gian lận tỉ số', 'Hành vi thiếu fair-play', 'Ngôn từ xúc phạm', 'Bỏ kèo không báo', 'Tài khoản giả', 'Khác'];
