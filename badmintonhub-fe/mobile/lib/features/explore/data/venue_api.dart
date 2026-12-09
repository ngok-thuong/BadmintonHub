// Venue catalogue (F07): GET /venues?near&q, GET /venues/{id}. Booking lives in features/booking.
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../auth/data/auth_providers.dart' show dioProvider;
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import '../../sessions/data/sessions_providers.dart' show noRetry;
import 'explore_mock.dart';

int? _int(Object? v) => v is num ? v.toInt() : null;

/// Great-circle distance in km.
double kmBetween(({double lat, double lng}) a, ({double lat, double lng}) b) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 6371 * 2 * math.asin(math.sqrt(h));
}

class VenueCourt {
  const VenueCourt({required this.id, required this.name, this.surface = '', this.active = true});
  final String id, name, surface;
  final bool active;
  factory VenueCourt.fromJson(Map<String, dynamic> j) =>
      VenueCourt(id: j['id'] as String, name: j['name'] as String, surface: (j['surface'] as String?) ?? '', active: j['active'] as bool? ?? true);

  /// "Sân 3" → 3 (0 when the name has no number).
  int get number => int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '') ?? 0;
}

class VenueClubHold {
  const VenueClubHold({
    required this.clubId,
    required this.clubName,
    required this.weekdays,
    required this.startTime,
    required this.endTime,
    this.courts = const [],
  });
  final String clubId, clubName, startTime, endTime;
  final List<String> courts;

  /// ISO 1 (Mon)–7 (Sun).
  final List<int> weekdays;
  factory VenueClubHold.fromJson(Map<String, dynamic> j) {
    String hm(Object? v) => ('${v ?? ''}').length >= 5 ? '$v'.substring(0, 5) : '${v ?? ''}';
    return VenueClubHold(
      clubId: j['club_id'] as String,
      clubName: (j['club_name'] as String?) ?? '',
      weekdays: [for (final w in (j['weekdays'] as List? ?? const [])) (w as num).toInt()],
      startTime: hm(j['start_time']),
      endTime: hm(j['end_time']),
      courts: [for (final c in (j['courts'] as List? ?? const [])) '$c'],
    );
  }
}

class VenueDto {
  const VenueDto({
    required this.id,
    required this.name,
    required this.address,
    this.districtCode,
    required this.lat,
    required this.lng,
    this.peak,
    this.amenities = const [],
    this.phone,
    this.ratingAvg,
    this.reviewCount = 0,
    this.isPartner = false,
    this.priceRegular,
    this.pricePeak,
    this.courtCount = 0,
    this.distanceM,
    this.courts = const [],
    this.freeCourtsTonight,
    this.bookmarked = false,
    this.clubHolds = const [],
  });
  final String id, name, address;
  final String? districtCode, phone;
  final double lat, lng;

  /// `open_hours.peak` = ["17:00", "22:00"].
  final List<String>? peak;
  final List<String> amenities;
  final double? ratingAvg;
  final int reviewCount, courtCount;
  final bool isPartner;
  final int? priceRegular, pricePeak, distanceM;
  final List<VenueCourt> courts;

  /// Partner venues: number of 30' slots still free from now to closing (null = unknown / non-partner).
  final int? freeCourtsTonight;
  final bool bookmarked;

  /// Fixed club holds at this venue ("CLB X giữ T3 19:00–21:00").
  final List<VenueClubHold> clubHolds;

  factory VenueDto.fromJson(Map<String, dynamic> j) {
    final oh = j['open_hours'];
    final peak = oh is Map && oh['peak'] is List ? [for (final p in oh['peak'] as List) '$p'] : null;
    return VenueDto(
      id: j['id'] as String,
      name: (j['name'] as String?) ?? '',
      address: (j['address'] as String?) ?? '',
      districtCode: j['district_code'] as String?,
      lat: (j['lat'] as num?)?.toDouble() ?? 0,
      lng: (j['lng'] as num?)?.toDouble() ?? 0,
      peak: peak,
      amenities: [for (final a in (j['amenities'] as List? ?? const [])) '$a'],
      phone: j['phone'] as String?,
      ratingAvg: (j['rating_avg'] as num?)?.toDouble(),
      reviewCount: _int(j['review_count']) ?? 0,
      isPartner: j['is_partner'] as bool? ?? false,
      priceRegular: _int(j['price_regular']),
      pricePeak: _int(j['price_peak']),
      courtCount: _int(j['court_count']) ?? 0,
      distanceM: _int(j['distance_m']),
      courts: [for (final c in (j['courts'] as List? ?? const [])) VenueCourt.fromJson(Map<String, dynamic>.from(c as Map))],
      freeCourtsTonight: _int(j['free_courts_tonight']),
      bookmarked: j['bookmarked'] as bool? ?? false,
      clubHolds: [for (final h in (j['club_holds'] as List? ?? const [])) VenueClubHold.fromJson(Map<String, dynamic>.from(h as Map))],
    );
  }

  /// "17–22h" (the format [SlotGrid.forVenue] and the price boxes expect).
  String get peakLabel {
    final p = peak;
    if (p == null || p.length < 2) return '17–22h';
    int h(String t) => int.tryParse(t.split(':').first) ?? 0;
    return '${h(p[0])}–${h(p[1])}h';
  }

  /// View model shared with the CANON mock cards.
  VenueSummary toSummary({({double lat, double lng})? from}) => VenueSummary(
    id: id,
    name: name,
    address: address,
    courts: courtCount > 0 ? courtCount : courts.length,
    priceNormal: priceRegular ?? 0,
    pricePeak: pricePeak ?? priceRegular ?? 0,
    peak: peakLabel,
    rating: ratingAvg ?? 0,
    reviews: reviewCount,
    distanceKm: distanceM != null ? distanceM! / 1000 : (from != null ? kmBetween(from, (lat: lat, lng: lng)) : 0),
  );
}

class VenueRepository {
  VenueRepository(this._dio);
  final Dio _dio;

  /// Nearest first when [near] is given. Cursor page `{items, next_cursor}`.
  Future<({List<VenueDto> items, String? nextCursor})> search({({double lat, double lng})? near, String? q, int? radiusM, int limit = 20, String? cursor}) =>
      guardApi(() async {
        final r = await _dio.get<Object>(
          '/venues',
          queryParameters: {if (near != null) 'near': '${near.lat},${near.lng}', 'q': ?q, 'radius_m': ?radiusM, 'limit': limit, 'cursor': ?cursor},
        );
        final j = Map<String, dynamic>.from(r.data as Map);
        return (
          items: [for (final v in (j['items'] as List? ?? const [])) VenueDto.fromJson(Map<String, dynamic>.from(v as Map))],
          nextCursor: j['next_cursor'] as String?,
        );
      });

  Future<VenueDto> get(String id) => guardApi(() async {
    final r = await _dio.get<Object>('/venues/$id');
    return VenueDto.fromJson(Map<String, dynamic>.from(r.data as Map));
  });
}

final venueRepositoryProvider = Provider<VenueRepository>((ref) => VenueRepository(ref.watch(dioProvider)));

/// Search origin. TODO(api): use the device location once a geolocation plugin is added; until then the
/// CANON "me" spot (Nguyễn Thị Thập, Q7).
final venueOriginProvider = Provider<({double lat, double lng})>((_) => (lat: 10.7385, lng: 106.7190));

/// A venue card: catalogue facts + map/carousel extras.
class VenueCardData {
  const VenueCardData(this.venue, this.extra);
  final VenueSummary venue;
  final VenueExtra extra;
}

const _gradients = <List<Color>>[
  [Color(0xFF1E5BFF), Color(0xFF0B1026)],
  [Color(0xFF3A4370), Color(0xFF0B1026)],
  [Color(0xFF0E8C6B), Color(0xFF0B1026)],
  [Color(0xFF5B3FD1), Color(0xFF0B1026)],
];

/// Projects lat/lng into the stylised 0–1 map box (origin = "me" marker at [mapMe]).
List<VenueCardData> cardsFor(List<VenueDto> venues, ({double lat, double lng}) origin) {
  if (venues.isEmpty) return const [];
  var span = 0.0;
  for (final v in venues) {
    span = [span, (v.lat - origin.lat).abs(), (v.lng - origin.lng).abs()].reduce((a, b) => a > b ? a : b);
  }
  if (span == 0) span = .01;
  return [
    for (final (i, v) in venues.indexed)
      VenueCardData(
        v.toSummary(from: origin),
        VenueExtra(
          mapX: (mapMe.dx + (v.lng - origin.lng) / span * .45).clamp(.06, .94),
          mapY: (mapMe.dy - (v.lat - origin.lat) / span * .75).clamp(.08, .92),
          freeTonight: v.freeCourtsTonight ?? -1,
          gradient: _gradients[i % _gradients.length],
        ),
      ),
  ];
}

/// Explore → Sân. Signed out: CANON venues.
final exploreVenuesProvider = FutureProvider<List<VenueCardData>>((ref) async {
  if (!ref.watch(signedInProvider)) {
    final list = [...Canon.venues]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return [for (final v in list) VenueCardData(v, venueExtras[v.id]!)];
  }
  final origin = ref.watch(venueOriginProvider);
  final page = await ref.watch(venueRepositoryProvider).search(near: origin);
  return cardsFor(page.items, origin);
}, retry: noRetry);

class VenueDetailData {
  const VenueDetailData({required this.venue, this.dto});
  final VenueSummary venue;

  /// Null in the prototype preview.
  final VenueDto? dto;
  bool get mock => dto == null;
}

final venueDetailProvider = FutureProvider.family<VenueDetailData, String>((ref, id) async {
  if (!ref.watch(signedInProvider)) {
    return VenueDetailData(venue: Canon.venues.firstWhere((v) => v.id == id, orElse: () => Canon.venues.first));
  }
  final dto = await ref.watch(venueRepositoryProvider).get(id);
  return VenueDetailData(
    venue: dto.toSummary(from: ref.watch(venueOriginProvider)),
    dto: dto,
  );
}, retry: noRetry);

/// Venue search by name / address (`GET /venues?q=`, nearest first) for the signed-in search screen.
/// The only searchable catalogue with an API today; players, clubs and sessions have no search endpoint (F11).
final venueSearchProvider = FutureProvider.family<List<VenueSummary>, String>((ref, q) async {
  final query = q.trim();
  if (query.isEmpty) return const [];
  final origin = ref.watch(venueOriginProvider);
  final page = await ref.watch(venueRepositoryProvider).search(near: origin, q: query);
  return [for (final v in page.items) v.toSummary(from: origin)];
}, retry: noRetry);
