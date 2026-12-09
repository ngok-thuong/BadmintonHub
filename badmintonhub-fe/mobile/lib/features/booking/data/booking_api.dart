// F07 booking API (docs/spec/features/F07 §7.1): availability, quote, hold / confirm / cancel, my bookings, reviews,
// bookmarks, club fixed holds, open sessions at a venue.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart' show authControllerProvider, dioProvider;
import '../../explore/data/venue_api.dart' show VenueDto;
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_models.dart' show SessionCreateInput;
import 'booking_models.dart';

Map<String, dynamic> _map(Object? d) => Map<String, dynamic>.from(d as Map);
String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

/// One court range of a hold.
class BookingItem {
  const BookingItem({required this.courtId, required this.start, required this.end});
  final String courtId;
  final DateTime start, end;
  Map<String, dynamic> toJson() => {'court_id': courtId, 'start_at': start.toUtc().toIso8601String(), 'end_at': end.toUtc().toIso8601String()};
}

class BookingRepository {
  BookingRepository(this._dio, {this.meId});
  final Dio _dio;
  final String? meId;

  Future<AvailabilityDto> availability(String venueId, DateTime date, {int days = 1}) => guardApi(() async {
    final r = await _dio.get<Object>('/venues/$venueId/availability', queryParameters: {'date': _day(date), 'days': days});
    return AvailabilityDto.fromJson(_map(r.data));
  });

  Future<int> quote(List<BookingItem> items, {String? clubId}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/bookings/quote',
      data: {
        'items': [for (final i in items) i.toJson()],
        'club_id': ?clubId,
      },
    );
    return (_map(r.data)['price_total'] as num).toInt();
  });

  /// `Idempotency-Key` makes a retried tap on a flaky network land on the same hold (F07 §9).
  Future<BookingGroupDto> hold(List<BookingItem> items, {String? clubId, int? expectedTotal, required String idempotencyKey}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/bookings',
      data: {
        'items': [for (final i in items) i.toJson()],
        'club_id': ?clubId,
        'expected_total': ?expectedTotal,
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    return BookingGroupDto.fromJson(_map(r.data));
  });

  Future<BookingGroupDto> get(String id) => guardApi(() async => BookingGroupDto.fromJson(_map((await _dio.get<Object>('/bookings/$id')).data)));
  Future<BookingGroupDto> confirm(String id) => guardApi(() async => BookingGroupDto.fromJson(_map((await _dio.post<Object>('/bookings/$id/confirm')).data)));
  Future<BookingGroupDto> cancel(String id) => guardApi(() async => BookingGroupDto.fromJson(_map((await _dio.delete<Object>('/bookings/$id')).data)));

  Future<List<BookingDto>> mine({String? status}) => guardApi(() async {
    final r = await _dio.get<Object>('/me/bookings', queryParameters: {'status': ?status});
    return [for (final b in (r.data as List? ?? const [])) BookingDto.fromJson(_map(b))];
  });

  // ── reviews ──
  Future<ReviewPageDto> reviews(String venueId, {String? cursor, int limit = 20}) => guardApi(() async {
    final r = await _dio.get<Object>('/venues/$venueId/reviews', queryParameters: {'cursor': ?cursor, 'limit': limit});
    return ReviewPageDto.fromJson(_map(r.data));
  });

  Future<void> putReview(String venueId, {required int stars, String? body, List<String> tags = const []}) =>
      guardApi(() async => _dio.put<Object>('/venues/$venueId/reviews/me', data: {'stars': stars, 'body': ?body, 'tags': tags}));

  Future<void> deleteReview(String venueId) => guardApi(() async => _dio.delete<Object>('/venues/$venueId/reviews/me'));

  // ── bookmarks ──
  Future<void> bookmark(String venueId, {required bool on}) =>
      guardApi(() async => on ? _dio.post<Object>('/venues/$venueId/bookmark') : _dio.delete<Object>('/venues/$venueId/bookmark'));

  Future<List<VenueDto>> bookmarks() => guardApi(() async {
    final r = await _dio.get<Object>('/me/venue-bookmarks', queryParameters: {'limit': 100});
    return [for (final v in (_map(r.data)['items'] as List? ?? const [])) VenueDto.fromJson(_map(v))];
  });

  // ── club fixed holds (UC-07-05) ──
  Future<List<CourtHoldDto>> courtHolds(String clubId) => guardApi(() async {
    final r = await _dio.get<Object>('/clubs/$clubId/court-holds');
    return [for (final h in (r.data as List? ?? const [])) CourtHoldDto.fromJson(_map(h))];
  });

  /// 409 COURT_UNAVAILABLE carries `details.conflicts` (dates); resend with [skipConflicts].
  Future<({List<CourtHoldDto> holds, int created, int skipped})> createCourtHold(
    String clubId, {
    required List<String> courtIds,
    required int weekday,
    required String startTime,
    required String endTime,
    required DateTime validFrom,
    required DateTime validTo,
    bool skipConflicts = false,
    String? stepUpToken,
  }) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/clubs/$clubId/court-holds',
      data: {
        'court_ids': courtIds,
        'weekday': weekday,
        'start_time': _hm(startTime),
        'end_time': _hm(endTime),
        'valid_from': _day(validFrom),
        'valid_to': _day(validTo),
        'skip_conflicts': skipConflicts,
      },
      options: Options(headers: {'X-Step-Up-Token': ?stepUpToken}),
    );
    final j = _map(r.data);
    return (
      holds: [for (final h in (j['holds'] as List? ?? const [])) CourtHoldDto.fromJson(_map(h))],
      created: (j['bookings_created'] as num?)?.toInt() ?? 0,
      skipped: (j['skipped'] as List? ?? const []).length,
    );
  });

  Future<CourtHoldDto> endCourtHold(String clubId, String holdId, {DateTime? from, String? stepUpToken}) => guardApi(() async {
    final r = await _dio.delete<Object>(
      '/clubs/$clubId/court-holds/$holdId',
      queryParameters: {if (from != null) 'from': _day(from)},
      options: Options(headers: {'X-Step-Up-Token': ?stepUpToken}),
    );
    return CourtHoldDto.fromJson(_map(r.data));
  });

  // ── open sessions (UC-07-07) ──
  Future<List<OpenSessionDto>> venueOpenSessions(String venueId) => guardApi(() async {
    final r = await _dio.get<Object>('/venues/$venueId/open-sessions', queryParameters: {'limit': 10});
    return [for (final s in (_map(r.data)['items'] as List? ?? const [])) OpenSessionDto.fromJson(_map(s), meId: meId)];
  });

  // ── session from a hold (UC-07-04) ──
  Future<String> createSessionFromHold(String clubId, SessionCreateInput input, List<String> bookingIds) => guardApi(() async {
    final r = await _dio.post<Object>('/clubs/$clubId/sessions', data: {...input.toJson(), 'booking_ids': bookingIds});
    return _map(r.data)['id'] as String;
  });
}

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => BookingRepository(ref.watch(dioProvider), meId: ref.watch(authControllerProvider.select((s) => s.user?.id))),
);
