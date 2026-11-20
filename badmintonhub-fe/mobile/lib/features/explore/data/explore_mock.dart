// Explore-only mock data (map pins, open sessions, venue extras, slot timeline).
// Venue base facts (name, price, peak, rating…) come from Canon.venues via venuesProvider.
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Per-venue extras shown on the map + carousel.
class VenueExtra {
  const VenueExtra({required this.mapX, required this.mapY, required this.freeTonight, required this.gradient, this.badge, this.badgeIcon});

  /// Pin position in the 400×320 map viewBox, as fractions (0–1).
  final double mapX, mapY;
  final int freeTonight;
  final List<Color> gradient;
  final String? badge;
  final String? badgeIcon; // 'groups' | 'history'
}

const venueExtras = <String, VenueExtra>{
  'tan-phong': VenueExtra(mapX: .60, mapY: .815, freeTonight: 2, gradient: [Color(0xFF1E5BFF), Color(0xFF0B1026)], badge: 'Sân quen Smashers Q7', badgeIcon: 'groups'),
  'ky-hoa': VenueExtra(mapX: .30, mapY: .50, freeTonight: 0, gradient: [Color(0xFF3A4370), Color(0xFF0B1026)]),
  'rach-mieu': VenueExtra(mapX: .52, mapY: .27, freeTonight: 4, gradient: [Color(0xFF0E8C6B), Color(0xFF0B1026)]),
  'than-son': VenueExtra(mapX: .22, mapY: .25, freeTonight: 1, gradient: [Color(0xFF5B3FD1), Color(0xFF0B1026)], badge: 'Bạn chơi ở đây hôm qua', badgeIcon: 'history'),
};

/// "Me" marker on the map (gần Nguyễn Thị Thập, Q7).
const mapMe = Offset(.5375, .875);

class OpenSession {
  const OpenSession({
    required this.id,
    required this.dateLabel,
    required this.format,
    required this.distance,
    required this.title,
    required this.meta,
    required this.avatars,
    required this.more,
    required this.filled,
    required this.capacity,
    required this.eloRange,
    required this.fee,
  });
  final String id, dateLabel, format, distance, title, meta, eloRange;
  final List<String> avatars;
  final int more, filled, capacity, fee;
}

const openSessionsLater = <OpenSession>[
  OpenSession(
    id: 'tonight',
    dateLabel: 'Thứ Sáu 20/11',
    format: 'Đôi nam nữ',
    distance: '7,1 km',
    title: 'Giao lưu tối Thứ Sáu · Rạch Miễu',
    meta: '19:00 – 21:00 · 3 sân · tổ chức bởi Khánh Linh',
    avatars: ['KL', 'PA', 'GB'],
    more: 7,
    filled: 10,
    capacity: 12,
    eloRange: 'Elo 1.350 – 1.700',
    fee: 90000,
  ),
  OpenSession(
    id: 'tonight',
    dateLabel: 'Thứ Bảy 21/11',
    format: 'Đôi nam',
    distance: '9,8 km',
    title: 'Hội Cầu Lông IT SG · sáng Thứ Bảy',
    meta: '08:00 – 10:00 · Sân Thần Sơn · Chủ nhiệm Đức Thịnh',
    avatars: ['ĐT', 'TH'],
    more: 4,
    filled: 6,
    capacity: 8,
    eloRange: 'Elo 1.200 – 1.500',
    fee: 65000,
  ),
];

class VenueReview {
  const VenueReview({required this.initials, required this.name, required this.tier, required this.when, required this.stars, required this.text, required this.checkins, required this.tint, this.goldTier = false});
  final String initials, name, tier, when, text;
  final int stars, checkins, tint;
  final bool goldTier;
}

const venueReviews = <VenueReview>[
  VenueReview(
    initials: 'BP', name: 'Bích Phương', tier: 'Vàng I', when: '2 ngày trước', stars: 5, checkins: 46, tint: 2, goldTier: true,
    text: 'Thảm êm, bám tốt, bật nhảy đập cầu không đau gót. Đèn chiếu gián tiếp nên ngửa đầu đón cầu cao không bị chói.',
  ),
  VenueReview(
    initials: 'TH', name: 'Thu Hà', tier: 'Bạc II', when: '1 tuần trước', stars: 4, checkins: 8, tint: 5,
    text: 'Bãi xe rộng, có chỗ cho ô tô. Giờ cao điểm hơi đông, nên giữ sân cố định theo tuần cho chắc.',
  ),
];

/// (stars, count) distribution — 312 total.
const ratingBreakdown = <(int, int)>[(5, 231), (4, 62), (3, 12), (2, 5), (1, 2)];
const reviewTags = ['Thảm êm · 86', 'Đèn không chói · 64', 'Chủ sân nhiệt tình · 41', 'Hơi nóng giờ trưa · 9'];

// ───────────────────────── Slot timeline (courts × 30-min slots) ─────────────────────────

enum SlotState { free, booked, held }

/// Booking grid for one venue: 6 courts × 14 half-hour slots (16:00 → 23:00), 7 days from Canon.today.
class SlotGrid {
  SlotGrid({required this.peakFrom, required this.peakTo, required int pricePeakHour, required int priceNormalHour})
      : pricePeak = pricePeakHour ~/ 2,
        priceNormal = priceNormalHour ~/ 2;

  /// Builds from a venue's CANON peak label such as "17–22h".
  factory SlotGrid.forVenue(String peak, int pricePeakHour, int priceNormalHour) {
    final m = RegExp(r'(\d+)\D+(\d+)').firstMatch(peak);
    final a = int.tryParse(m?.group(1) ?? '') ?? 17, b = int.tryParse(m?.group(2) ?? '') ?? 22;
    return SlotGrid(peakFrom: a * 60, peakTo: b * 60, pricePeakHour: pricePeakHour, priceNormalHour: priceNormalHour);
  }

  static const courts = 6;
  static const startMin = 16 * 60;
  static const slots = 14;
  static const maxSpan = 6; // 3 giờ
  final int peakFrom, peakTo; // minutes
  final int pricePeak, priceNormal; // per 30 min

  static int minuteOf(int i) => startMin + i * 30;
  bool isPeak(int i) {
    final m = minuteOf(i);
    return m >= peakFrom && m < peakTo;
  }

  int price(int i) => isPeak(i) ? pricePeak : priceNormal;
  static String time(int minute) => '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  static final today = DateTime(2026, 11, 19);
  static final days = [for (var k = 0; k < 7; k++) DateTime(2026, 11, 19 + k)];

  /// CLB Smashers Q7 holds courts 3 & 4, 19:30–21:30 on T3 · T5 · T7 · CN.
  static bool clubDay(DateTime d) => const [DateTime.tuesday, DateTime.thursday, DateTime.saturday, DateTime.sunday].contains(d.weekday);

  /// Deterministic pseudo-random availability (mirrors the prototype's seeded LCG).
  List<List<SlotState>> buildDay(int k, {bool clubHolds = true}) {
    var seed = 17 + k * 31;
    double r() => (seed = (seed * 9301 + 49297) % 233280) / 233280;
    final grid = <List<SlotState>>[];
    for (var c = 0; c < courts; c++) {
      final row = [for (var i = 0; i < slots; i++) r() < (isPeak(i) ? .4 : .18) ? SlotState.booked : SlotState.free];
      for (var i = 0; i < slots - 1; i += 2) {
        if (row[i] == SlotState.booked || row[i + 1] == SlotState.booked) row[i] = row[i + 1] = SlotState.booked;
      }
      grid.add(row);
    }
    if (clubHolds && clubDay(days[k])) {
      for (final c in [2, 3]) {
        for (var i = 7; i <= 10; i++) {
          grid[c][i] = SlotState.held;
        }
      }
    }
    if (k == 0) {
      for (var i = 6; i <= 11; i++) {
        grid[1][i] = SlotState.free;
      }
      for (var i = 8; i <= 11; i++) {
        grid[4][i] = SlotState.free;
      }
    }
    return grid;
  }

  int freeCount(int k, {bool clubHolds = true}) => buildDay(k, clubHolds: clubHolds).expand((r) => r).where((s) => s == SlotState.free).length;
}

final openSessionsProvider = Provider<List<OpenSession>>((_) => openSessionsLater);
final venueReviewsProvider = Provider<List<VenueReview>>((_) => venueReviews);
