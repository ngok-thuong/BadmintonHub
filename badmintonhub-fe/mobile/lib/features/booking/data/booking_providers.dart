// Riverpod state for F07 booking. Screens never call the repository directly (CLAUDE.md): reads go through these
// providers, writes through [BookingActions] which refreshes every affected view.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../explore/data/venue_api.dart' show VenueDto, venueDetailProvider, venueOriginProvider, venueRepositoryProvider;
import '../../sessions/data/session_models.dart' show SessionCreateInput;
import '../../sessions/data/sessions_providers.dart' show noRetry;
import 'booking_api.dart';
import 'booking_models.dart';

/// (venueId, first day). 7 days at once so the date strip can show the free count per day.
final availabilityProvider = FutureProvider.autoDispose.family<AvailabilityDto, (String, DateTime)>((ref, key) async {
  return ref.watch(bookingRepositoryProvider).availability(key.$1, key.$2, days: 7);
}, retry: noRetry);

/// A hold / booking group, with the local time it arrived (countdown by the server clock).
final bookingGroupProvider = FutureProvider.autoDispose.family<(BookingGroupDto, DateTime), String>((ref, id) async {
  final g = await ref.watch(bookingRepositoryProvider).get(id);
  return (g, DateTime.now());
}, retry: noRetry);

/// `upcoming` | `held` | `past` (tabs of "Đơn đặt sân").
final myBookingsProvider = FutureProvider.autoDispose.family<List<BookingDto>, String>((ref, status) async {
  return ref.watch(bookingRepositoryProvider).mine(status: status);
}, retry: noRetry);

final venueReviewsPageProvider = FutureProvider.autoDispose.family<ReviewPageDto, String>((ref, venueId) async {
  return ref.watch(bookingRepositoryProvider).reviews(venueId);
}, retry: noRetry);

/// Next pages of the "Tất cả đánh giá" list, keyed (venueId, cursor).
final venueReviewsMoreProvider = FutureProvider.autoDispose.family<ReviewPageDto, (String, String)>((ref, key) async {
  return ref.watch(bookingRepositoryProvider).reviews(key.$1, cursor: key.$2);
}, retry: noRetry);

final venueOpenSessionsProvider = FutureProvider.autoDispose.family<List<OpenSessionDto>, String>((ref, venueId) async {
  return ref.watch(bookingRepositoryProvider).venueOpenSessions(venueId);
}, retry: noRetry);

final savedVenuesProvider = FutureProvider.autoDispose<List<VenueDto>>((ref) async {
  return ref.watch(bookingRepositoryProvider).bookmarks();
}, retry: noRetry);

final clubCourtHoldsProvider = FutureProvider.autoDispose.family<List<CourtHoldDto>, String>((ref, clubId) async {
  return ref.watch(bookingRepositoryProvider).courtHolds(clubId);
}, retry: noRetry);

/// Partner venues (bookable in-app), nearest first — the venue picker of "Giữ sân cố định".
final partnerVenuesProvider = FutureProvider.autoDispose<List<VenueDto>>((ref) async {
  final page = await ref.watch(venueRepositoryProvider).search(near: ref.watch(venueOriginProvider), limit: 50);
  return [
    for (final v in page.items)
      if (v.isPartner) v,
  ];
}, retry: noRetry);

class BookingActions {
  BookingActions(this._ref);
  final Ref _ref;
  BookingRepository get _repo => _ref.read(bookingRepositoryProvider);

  void _refreshVenue(String venueId) {
    _ref.invalidate(availabilityProvider);
    _ref.invalidate(myBookingsProvider);
    _ref.invalidate(venueDetailProvider(venueId));
  }

  Future<int> quote(List<BookingItem> items, {String? clubId}) => _repo.quote(items, clubId: clubId);

  Future<BookingGroupDto> hold(String venueId, List<BookingItem> items, {String? clubId, int? expectedTotal, required String idempotencyKey}) async {
    final g = await _repo.hold(items, clubId: clubId, expectedTotal: expectedTotal, idempotencyKey: idempotencyKey);
    _refreshVenue(venueId);
    return g;
  }

  Future<BookingGroupDto> confirm(BookingGroupDto g) async {
    final out = await _repo.confirm(g.first.id);
    _refreshVenue(g.first.venueId);
    _ref.invalidate(bookingGroupProvider(g.first.id));
    return out;
  }

  Future<BookingGroupDto> cancel(BookingDto b) async {
    final out = await _repo.cancel(b.id);
    _refreshVenue(b.venueId);
    _ref.invalidate(bookingGroupProvider(b.id));
    return out;
  }

  Future<void> saveReview(String venueId, {required int stars, String? body, List<String> tags = const []}) async {
    await _repo.putReview(venueId, stars: stars, body: body, tags: tags);
    _ref.invalidate(venueReviewsPageProvider(venueId));
    _ref.invalidate(venueDetailProvider(venueId));
  }

  Future<void> deleteReview(String venueId) async {
    await _repo.deleteReview(venueId);
    _ref.invalidate(venueReviewsPageProvider(venueId));
    _ref.invalidate(venueDetailProvider(venueId));
  }

  Future<void> bookmark(String venueId, {required bool on}) async {
    await _repo.bookmark(venueId, on: on);
    _ref.invalidate(venueDetailProvider(venueId));
    _ref.invalidate(savedVenuesProvider);
  }

  Future<({List<CourtHoldDto> holds, int created, int skipped})> createCourtHold(
    String clubId, {
    required String venueId,
    required List<String> courtIds,
    required int weekday,
    required String startTime,
    required String endTime,
    required DateTime validFrom,
    required DateTime validTo,
    bool skipConflicts = false,
    String? stepUpToken,
  }) async {
    final out = await _repo.createCourtHold(
      clubId,
      courtIds: courtIds,
      weekday: weekday,
      startTime: startTime,
      endTime: endTime,
      validFrom: validFrom,
      validTo: validTo,
      skipConflicts: skipConflicts,
      stepUpToken: stepUpToken,
    );
    _ref.invalidate(clubCourtHoldsProvider(clubId));
    _refreshVenue(venueId);
    return out;
  }

  Future<CourtHoldDto> endCourtHold(String clubId, CourtHoldDto h, {DateTime? from, String? stepUpToken}) async {
    final out = await _repo.endCourtHold(clubId, h.id, from: from, stepUpToken: stepUpToken);
    _ref.invalidate(clubCourtHoldsProvider(clubId));
    _refreshVenue(h.venueId);
    return out;
  }

  Future<String> createSession(String clubId, SessionCreateInput input, BookingGroupDto g) async {
    final id = await _repo.createSessionFromHold(clubId, input, [for (final b in g.items) b.id]);
    _refreshVenue(g.first.venueId);
    _ref.invalidate(bookingGroupProvider(g.first.id));
    return id;
  }
}

final bookingActionsProvider = Provider<BookingActions>(BookingActions.new);
