// F07 booking DTOs: availability grid, holds / bookings, reviews, club fixed holds (docs/spec/features/F07 §7).
import '../../sessions/data/session_models.dart' show SessionDto;

DateTime _dt(Object? v) => DateTime.parse(v as String).toLocal();
DateTime? _dtN(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
int _int(Object? v) => v is num ? v.toInt() : 0;
Map<String, dynamic> _m(Object? v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _list(Object? v) => [for (final x in (v as List? ?? const [])) _m(x)];

/// `free | booked | club_hold | past` (+ `mine` for my own live hold, still "booked" for others).
enum SlotStatus { free, booked, clubHold, past }

SlotStatus _status(String? s) => switch (s) {
  'free' => SlotStatus.free,
  'club_hold' => SlotStatus.clubHold,
  'past' => SlotStatus.past,
  _ => SlotStatus.booked,
};

class SlotDto {
  const SlotDto({
    required this.start,
    required this.end,
    required this.status,
    required this.isPeak,
    required this.price,
    this.mine = false,
    this.bookingId,
    this.label,
  });
  final DateTime start, end;
  final SlotStatus status;
  final bool isPeak, mine;
  final int price;
  final String? bookingId, label;
  factory SlotDto.fromJson(Map<String, dynamic> j) => SlotDto(
    start: _dt(j['start_at']),
    end: _dt(j['end_at']),
    status: _status(j['status'] as String?),
    isPeak: j['is_peak'] as bool? ?? false,
    price: _int(j['price']),
    mine: j['mine'] as bool? ?? false,
    bookingId: j['booking_id'] as String?,
    label: j['label'] as String?,
  );
}

class CourtSlots {
  const CourtSlots({required this.courtId, required this.name, required this.slots});
  final String courtId, name;
  final List<SlotDto> slots;
  factory CourtSlots.fromJson(Map<String, dynamic> j) =>
      CourtSlots(courtId: j['court_id'] as String, name: j['name'] as String, slots: [for (final s in _list(j['slots'])) SlotDto.fromJson(s)]);
}

class AvailabilityDay {
  const AvailabilityDay({required this.date, required this.open, required this.close, required this.freeCount, required this.courts});
  final DateTime date;
  final String open, close;
  final int freeCount;
  final List<CourtSlots> courts;
  factory AvailabilityDay.fromJson(Map<String, dynamic> j) => AvailabilityDay(
    date: DateTime.parse(j['date'] as String),
    open: j['open'] as String? ?? '05:00',
    close: j['close'] as String? ?? '23:00',
    freeCount: _int(j['free_count']),
    courts: [for (final c in _list(j['courts'])) CourtSlots.fromJson(c)],
  );
}

class AvailabilityDto {
  const AvailabilityDto({required this.venueId, required this.serverNow, required this.holdMinutes, required this.days});
  final String venueId;
  final DateTime serverNow;
  final int holdMinutes;
  final List<AvailabilityDay> days;
  factory AvailabilityDto.fromJson(Map<String, dynamic> j) => AvailabilityDto(
    venueId: j['venue_id'] as String,
    serverNow: _dt(j['server_now']),
    holdMinutes: _int(j['hold_minutes']),
    days: [for (final d in _list(j['days'])) AvailabilityDay.fromJson(d)],
  );
}

class BookingDto {
  const BookingDto({
    required this.id,
    required this.groupId,
    required this.venueId,
    required this.venueName,
    required this.courtId,
    required this.courtName,
    required this.start,
    required this.end,
    required this.status,
    required this.bookedBy,
    this.clubId,
    this.clubName,
    this.sessionId,
    this.courtHoldId,
    required this.priceBase,
    required this.discountPct,
    required this.discountAmount,
    required this.priceTotal,
    this.holdExpiresAt,
  });
  final String id, groupId, venueId, venueName, courtId, courtName, status, bookedBy;
  final String? clubId, clubName, sessionId, courtHoldId;
  final DateTime start, end;
  final int priceBase, discountPct, discountAmount, priceTotal;
  final DateTime? holdExpiresAt;

  bool get held => status == 'held';
  bool get confirmed => status == 'confirmed';
  bool get live => held || confirmed;

  factory BookingDto.fromJson(Map<String, dynamic> j) => BookingDto(
    id: j['id'] as String,
    groupId: j['group_id'] as String,
    venueId: j['venue_id'] as String,
    venueName: j['venue_name'] as String? ?? '',
    courtId: j['court_id'] as String,
    courtName: j['court_name'] as String? ?? '',
    start: _dt(j['start_at']),
    end: _dt(j['end_at']),
    status: j['status'] as String,
    bookedBy: j['booked_by'] as String? ?? '',
    clubId: j['club_id'] as String?,
    clubName: j['club_name'] as String?,
    sessionId: j['session_id'] as String?,
    courtHoldId: j['club_court_hold_id'] as String?,
    priceBase: _int(j['price_base']),
    discountPct: _int(j['discount_pct']),
    discountAmount: _int(j['discount_amount']),
    priceTotal: _int(j['price_total']),
    holdExpiresAt: _dtN(j['hold_expires_at']),
  );
}

/// One `POST /bookings` (all courts of a hold); confirm / cancel act on the whole group.
class BookingGroupDto {
  const BookingGroupDto({
    required this.groupId,
    required this.status,
    required this.priceTotal,
    this.holdExpiresAt,
    required this.serverNow,
    required this.items,
  });
  final String groupId, status;
  final int priceTotal;
  final DateTime? holdExpiresAt;
  final DateTime serverNow;
  final List<BookingDto> items;

  BookingDto get first => items.first;

  /// Hold time left by the server clock (F07 §9 "lệch đồng hồ"): [receivedAt] is the local time the response came in.
  Duration leftAt(DateTime receivedAt, DateTime now) {
    final exp = holdExpiresAt;
    if (exp == null) return Duration.zero;
    final left = exp.difference(serverNow) - now.difference(receivedAt);
    return left.isNegative ? Duration.zero : left;
  }

  factory BookingGroupDto.fromJson(Map<String, dynamic> j) => BookingGroupDto(
    groupId: j['group_id'] as String,
    status: j['status'] as String,
    priceTotal: _int(j['price_total']),
    holdExpiresAt: _dtN(j['hold_expires_at']),
    serverNow: _dt(j['server_now']),
    items: [for (final b in _list(j['items'])) BookingDto.fromJson(b)],
  );
}

class ReviewDto {
  const ReviewDto({
    required this.id,
    required this.authorId,
    this.authorName,
    this.authorRating,
    this.authorTier,
    required this.stars,
    this.body,
    this.tags = const [],
    required this.checkinsHere,
    required this.createdAt,
  });
  final String id, authorId;
  final String? authorName, authorTier, body;
  final int? authorRating;
  final int stars, checkinsHere;
  final List<String> tags;
  final DateTime createdAt;

  String get initials {
    final parts = (authorName ?? '?').trim().split(RegExp(r'\s+'));
    return parts.length >= 2 ? '${parts.first[0]}${parts.last[0]}'.toUpperCase() : parts.first.characters2;
  }

  factory ReviewDto.fromJson(Map<String, dynamic> j) {
    final a = _m(j['author']);
    return ReviewDto(
      id: j['id'] as String,
      authorId: a['id'] as String,
      authorName: a['display_name'] as String?,
      authorRating: a['rating'] == null ? null : _int(a['rating']),
      authorTier: a['tier'] as String?,
      stars: _int(j['stars']),
      body: j['body'] as String?,
      tags: [for (final t in (j['tags'] as List? ?? const [])) '$t'],
      checkinsHere: _int(j['checkins_here']),
      createdAt: _dt(j['created_at']),
    );
  }
}

extension on String {
  String get characters2 => isEmpty ? '?' : substring(0, length >= 2 ? 2 : 1).toUpperCase();
}

class ReviewSummaryDto {
  const ReviewSummaryDto({this.ratingAvg, required this.reviewCount, required this.distribution, required this.tags});
  final double? ratingAvg;
  final int reviewCount;

  /// 5 → 1.
  final List<(int, int)> distribution;
  final List<(String, int)> tags;
  factory ReviewSummaryDto.fromJson(Map<String, dynamic> j) {
    final d = _m(j['distribution'] ?? const <String, dynamic>{});
    return ReviewSummaryDto(
      ratingAvg: (j['rating_avg'] as num?)?.toDouble(),
      reviewCount: _int(j['review_count']),
      distribution: [for (var s = 5; s >= 1; s--) (s, _int(d['$s']))],
      tags: [for (final t in _list(j['tags'])) (t['tag'] as String, _int(t['count']))],
    );
  }
}

class ReviewPageDto {
  const ReviewPageDto({required this.items, this.nextCursor, required this.summary, this.mine, required this.canReview});
  final List<ReviewDto> items;
  final String? nextCursor;
  final ReviewSummaryDto summary;
  final ReviewDto? mine;
  final bool canReview;
  factory ReviewPageDto.fromJson(Map<String, dynamic> j) => ReviewPageDto(
    items: [for (final r in _list(j['items'])) ReviewDto.fromJson(r)],
    nextCursor: j['next_cursor'] as String?,
    summary: ReviewSummaryDto.fromJson(_m(j['summary'])),
    mine: j['mine'] == null ? null : ReviewDto.fromJson(_m(j['mine'])),
    canReview: j['can_review'] as bool? ?? false,
  );
}

class CourtHoldDto {
  const CourtHoldDto({
    required this.id,
    required this.clubId,
    required this.clubName,
    required this.venueId,
    required this.venueName,
    required this.courtId,
    required this.courtName,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.discountPct,
    required this.validFrom,
    required this.validTo,
    required this.status,
    required this.priceBase,
    required this.pricePerSession,
    required this.upcomingBookings,
    this.nextDate,
  });
  final String id, clubId, clubName, venueId, venueName, courtId, courtName, startTime, endTime, status;
  final int weekday, discountPct, priceBase, pricePerSession, upcomingBookings;
  final DateTime validFrom, validTo;
  final DateTime? nextDate;
  bool get active => status == 'active';
  factory CourtHoldDto.fromJson(Map<String, dynamic> j) => CourtHoldDto(
    id: j['id'] as String,
    clubId: j['club_id'] as String,
    clubName: j['club_name'] as String? ?? '',
    venueId: j['venue_id'] as String,
    venueName: j['venue_name'] as String? ?? '',
    courtId: j['court_id'] as String,
    courtName: j['court_name'] as String? ?? '',
    weekday: _int(j['weekday']),
    startTime: j['start_time'] as String,
    endTime: j['end_time'] as String,
    discountPct: _int(j['discount_pct']),
    validFrom: DateTime.parse(j['valid_from'] as String),
    validTo: DateTime.parse(j['valid_to'] as String),
    status: j['status'] as String,
    priceBase: _int(j['price_base']),
    pricePerSession: _int(j['price_per_session']),
    upcomingBookings: _int(j['upcoming_bookings']),
    nextDate: j['next_date'] == null ? null : DateTime.parse(j['next_date'] as String),
  );
}

/// `GET /venues/{id}/open-sessions`, `/explore/open-sessions`: a session plus distance / Elo fit.
class OpenSessionDto {
  const OpenSessionDto({required this.session, this.distanceM, required this.fitsMyElo});
  final SessionDto session;
  final int? distanceM;
  final bool fitsMyElo;
  factory OpenSessionDto.fromJson(Map<String, dynamic> j, {String? meId}) => OpenSessionDto(
    session: SessionDto.fromJson(j, meId: meId),
    distanceM: j['distance_m'] == null ? null : _int(j['distance_m']),
    fitsMyElo: j['fits_my_elo'] as bool? ?? true,
  );
}
