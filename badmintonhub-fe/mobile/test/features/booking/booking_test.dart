// F07 booking: slot selection rules, DTO parsing, and the signed-in screens against a scripted API
// (venue grid → hold sheet → POST /bookings, hold screen confirm, my bookings, reviews, club court holds).
import 'package:badminton_hub/features/booking/data/booking_models.dart';
import 'package:badminton_hub/features/booking/domain/slot_selection.dart';
import 'package:badminton_hub/features/booking/presentation/booking_hold_screen.dart';
import 'package:badminton_hub/features/booking/presentation/court_holds_screen.dart';
import 'package:badminton_hub/features/booking/presentation/my_bookings_screen.dart';
import 'package:badminton_hub/features/booking/presentation/widgets/review_section.dart';
import 'package:badminton_hub/features/explore/presentation/venue_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../sessions/harness.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _d(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 05:00–23:00 in 30' cells; [taken] indexes are booked. Day 0 is tomorrow so nothing is "past".
Map<String, dynamic> availabilityJson({Set<int> taken = const {}}) {
  final first = _today().add(const Duration(days: 1));
  // Only day 0 carries cells: a full week is > 50 KB, which dio decodes in an isolate (never ends under fake async).
  Map<String, dynamic> day(DateTime d, {bool cells = true}) => {
    'date': _d(d),
    'open': '05:00',
    'close': '23:00',
    'free_count': 72 - taken.length,
    'courts': [
      for (var c = 1; c <= (cells ? 2 : 0); c++)
        {
          'court_id': 'ct$c',
          'name': 'Sân $c',
          'slots': [
            for (var i = 0; i < 36; i++)
              {
                'start_at': d.add(Duration(minutes: 300 + 30 * i)).toUtc().toIso8601String(),
                'end_at': d.add(Duration(minutes: 330 + 30 * i)).toUtc().toIso8601String(),
                'status': c == 1 && taken.contains(i) ? 'booked' : 'free',
                'is_peak': i >= 24 && i < 34,
                'price': i >= 24 && i < 34 ? 60000 : 40000,
              },
          ],
        },
    ],
  };
  return {
    'venue_id': 'v1',
    'server_now': DateTime.now().toUtc().toIso8601String(),
    'hold_minutes': 10,
    'days': [for (var k = 0; k < 7; k++) day(first.add(Duration(days: k)), cells: k == 0)],
  };
}

Map<String, dynamic> bookingJson({String id = 'b1', String status = 'held', String? clubId, int total = 120000}) {
  final start = _today().add(const Duration(days: 1, hours: 19));
  return {
    'id': id,
    'group_id': 'g1',
    'venue_id': 'v1',
    'venue_name': 'Sân Cầu Lông Hoà Bình',
    'court_id': 'ct1',
    'court_name': 'Sân 1',
    'start_at': start.toUtc().toIso8601String(),
    'end_at': start.add(const Duration(hours: 1)).toUtc().toIso8601String(),
    'status': status,
    'booked_by': 'u-me',
    'club_id': clubId,
    'club_name': clubId == null ? null : 'Smashers Q7',
    'session_id': null,
    'club_court_hold_id': null,
    'price_base': total,
    'discount_pct': 0,
    'discount_amount': 0,
    'price_total': total,
    'hold_expires_at': status == 'held' ? DateTime.now().add(const Duration(minutes: 9)).toUtc().toIso8601String() : null,
  };
}

Map<String, dynamic> groupJson({String status = 'held', String? clubId}) => {
  'group_id': 'g1',
  'status': status,
  'price_total': 120000,
  'hold_expires_at': status == 'held' ? DateTime.now().add(const Duration(minutes: 9)).toUtc().toIso8601String() : null,
  'server_now': DateTime.now().toUtc().toIso8601String(),
  'items': [bookingJson(status: status, clubId: clubId)],
};

Map<String, dynamic> reviewPageJson({bool canReview = true, bool mine = false}) {
  Map<String, dynamic> r(String id, String name, int stars) => {
    'id': id,
    'author': {'id': 'a-$id', 'display_name': name, 'rating': 1500, 'tier': 'Trung bình'},
    'stars': stars,
    'body': 'Thảm êm, đèn tốt',
    'tags': ['Thảm êm'],
    'checkins_here': 3,
    'created_at': DateTime.now().toUtc().toIso8601String(),
  };
  return {
    'items': [r('r1', 'Minh Hoàng', 5), r('r2', 'Hải Nam', 4)],
    'next_cursor': null,
    'summary': {
      'rating_avg': 4.4,
      'review_count': 21,
      'distribution': {'5': 12, '4': 6, '3': 2, '2': 1, '1': 0},
      'tags': [
        {'tag': 'Thảm êm', 'count': 9},
      ],
    },
    'mine': mine ? r('rm', 'Tuấn Kiệt', 4) : null,
    'can_review': canReview,
  };
}

SlotDto _slot(SlotStatus s) => SlotDto(start: DateTime(2026), end: DateTime(2026), status: s, isPeak: false, price: 40000);

void main() {
  group('slot selection', () {
    final row = [for (var i = 0; i < 10; i++) _slot(i == 5 ? SlotStatus.booked : SlotStatus.free)];

    test('tap, extend both ways, shrink from an edge, untap', () {
      var (s, r) = tapSlot(null, 0, 2, row);
      expect((s, r), (const SlotPick(0, 2, 2), PickResult.ok));
      (s, r) = tapSlot(s, 0, 3, row);
      expect(s, const SlotPick(0, 2, 3));
      (s, r) = tapSlot(s, 0, 1, row);
      expect(s, const SlotPick(0, 1, 3));
      (s, r) = tapSlot(s, 0, 3, row);
      expect(s, const SlotPick(0, 1, 2));
      (s, r) = tapSlot(const SlotPick(0, 2, 2), 0, 2, row);
      expect(s, isNull);
    });

    test('a booked cell cannot be picked; another court restarts the pick', () {
      expect(tapSlot(const SlotPick(0, 3, 4), 0, 5, row).$2, PickResult.notFree);
      expect(tapSlot(const SlotPick(0, 3, 4), 1, 7, row).$1, const SlotPick(1, 7, 7));
    });

    test('3 h maximum (6 cells)', () {
      final free = [for (var i = 0; i < 10; i++) _slot(SlotStatus.free)];
      expect(tapSlot(const SlotPick(0, 0, 5), 0, 6, free), (const SlotPick(0, 0, 5), PickResult.capped));
    });
  });

  test('hold countdown follows the server clock, not the device clock', () {
    final g = BookingGroupDto.fromJson({...groupJson(), 'server_now': '2026-12-09T12:00:00Z', 'hold_expires_at': '2026-12-09T12:10:00Z'});
    final got = DateTime(2030);
    expect(g.leftAt(got, got.add(const Duration(minutes: 3))), const Duration(minutes: 7));
    expect(g.leftAt(got, got.add(const Duration(minutes: 12))), Duration.zero);
    expect(g.first.held, isTrue);
  });

  group('venue detail (signed in)', () {
    testWidgets('partner venue: pick a slot → hold sheet → POST /bookings with an Idempotency-Key → hold screen', (tester) async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /venues/v1') return (200, venueJson(detail: true));
        if (p == 'GET /venues/v1/availability') return (200, availabilityJson(taken: {26, 27}));
        if (p == 'GET /venues/v1/reviews') return (200, reviewPageJson());
        if (p == 'GET /venues/v1/open-sessions') return (200, {'items': <Object>[], 'next_cursor': null});
        if (p == 'POST /bookings/quote') {
          return (200, {'price_base': 40000, 'discount_pct': 0, 'discount_amount': 0, 'price_total': 40000, 'items': <Object>[]});
        }
        if (p == 'POST /bookings') return (201, groupJson());
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const VenueDetailScreen(id: 'v1'), apiOverrides(a)));
      await settle(tester);
      expect(find.byKey(const Key('venue_booking_soon')), findsNothing);
      final cell = find.byKey(const Key('slot_1_2'));
      await scrollTo(tester, cell);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(cell);
      await settle(tester, frames: 3);
      expect(find.byKey(const Key('booking_bar_total')), findsOneWidget);
      await tester.tap(find.byKey(const Key('booking_hold')));
      await settle(tester);
      expect(find.byKey(const Key('hold_quote')), findsOneWidget);
      await tester.tap(find.byKey(const Key('hold_submit')));
      await settle(tester);
      final post = a.hits('POST', '/bookings').single;
      expect(post.headers['Idempotency-Key'], isNotNull);
      final body = post.data as Map;
      expect((body['items'] as List).single['court_id'], 'ct2');
      expect(find.text('ROUTE /bookings/b1'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('non-partner venue: "gọi sân" instead of the grid; reviews and bookmark are live', (tester) async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /venues/v1') return (200, {...venueJson(detail: true), 'is_partner': false, 'bookmarked': false});
        if (p == 'GET /venues/v1/reviews') return (200, reviewPageJson());
        if (p == 'GET /venues/v1/open-sessions') return (200, {'items': <Object>[], 'next_cursor': null});
        if (p == 'POST /venues/v1/bookmark') return (204, null);
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const VenueDetailScreen(id: 'v1'), apiOverrides(a)));
      await settle(tester);
      await scrollTo(tester, find.byKey(const Key('venue_not_partner')));
      expect(find.byKey(const Key('venue_booking_grid')), findsNothing);
      await scrollTo(tester, find.byKey(const Key('venue_reviews')));
      expect(find.text('Minh Hoàng'), findsOneWidget);
      await tester.tap(find.byKey(const Key('venue_bookmark')));
      await settle(tester, frames: 4);
      expect(a.hits('POST', '/venues/v1/bookmark'), hasLength(1));
      expect(find.text('ROUTE /new/session'), findsNothing);
      await tester.tap(find.byKey(const Key('venue_create_session')));
      await settle(tester);
      expect(find.text('ROUTE /new/session'), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  testWidgets('hold screen: countdown and confirm → POST /bookings/{id}/confirm', (tester) async {
    var confirmed = false;
    final a = ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /bookings/b1') return (200, groupJson(status: confirmed ? 'confirmed' : 'held'));
      if (p == 'POST /bookings/b1/confirm') {
        confirmed = true;
        return (200, groupJson(status: 'confirmed'));
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const BookingHoldScreen(id: 'b1'), apiOverrides(a)));
    await settle(tester);
    expect(find.byKey(const Key('hold_countdown')), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking_confirm')));
    await settle(tester);
    expect(a.hits('POST', '/bookings/b1/confirm'), hasLength(1));
    expect(find.byKey(const Key('booking_confirm')), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('my bookings: upcoming list, empty "Đang giữ" tab', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path != '/me/bookings') return (404, null);
      final st = o.queryParameters['status'];
      return (200, st == 'upcoming' ? [bookingJson(status: 'confirmed')] : <Object>[]);
    });
    await pumpHost(tester, hostScreen(const MyBookingsScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.textContaining('Hoà Bình'), findsWidgets);
    await tester.tap(find.text('Đang giữ').first);
    await settle(tester);
    expect(find.text('Chưa có đơn nào'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('review sheet: stars + tag → PUT /venues/{id}/reviews/me', (tester) async {
    final a = ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /venues/v1/reviews') return (200, reviewPageJson());
      if (p == 'PUT /venues/v1/reviews/me') return (201, {'review': null, 'summary': null});
      return (404, null);
    });
    await pumpHost(
      tester,
      hostScreen(
        const Scaffold(
          body: SingleChildScrollView(child: VenueReviewSection(venueId: 'v1')),
        ),
        apiOverrides(a),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('review_write')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('review_star_4')));
    await tester.tap(find.text('Sạch sẽ'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('review_submit')));
    await settle(tester);
    final body = a.hits('PUT', '/venues/v1/reviews/me').single.data as Map;
    expect(body['stars'], 4);
    expect(body['tags'], ['Sạch sẽ']);
    await teardownScreen(tester);
  });

  testWidgets('review: no check-in → explains instead of opening the sheet', (tester) async {
    final a = ScriptedAdapter((o) => o.path == '/venues/v1/reviews' ? (200, reviewPageJson(canReview: false)) : (404, null));
    await pumpHost(
      tester,
      hostScreen(
        const Scaffold(
          body: SingleChildScrollView(child: VenueReviewSection(venueId: 'v1')),
        ),
        apiOverrides(a),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('review_write')));
    await settle(tester, frames: 3);
    expect(find.byKey(const Key('review_submit')), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('court hold create: taken weeks → "Bỏ qua các tuần trùng" resends with skip_conflicts', (tester) async {
    final a = ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /venues') {
        return (
          200,
          {
            'items': [venueJson()],
            'next_cursor': null,
          },
        );
      }
      if (p == 'GET /venues/v1') return (200, venueJson(detail: true));
      if (p == 'POST /clubs/c1/court-holds') {
        if ((o.data as Map)['skip_conflicts'] == true) {
          return (
            201,
            {
              'holds': <Object>[],
              'bookings_created': 7,
              'skipped': [{}],
            },
          );
        }
        return (
          409,
          {
            'code': 'COURT_UNAVAILABLE',
            'message': 'Một số tuần đã có người đặt',
            'details': {
              'conflicts': ['2026-12-15'],
            },
          },
        );
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const CourtHoldCreateScreen(clubId: 'c1'), apiOverrides(a)));
    await settle(tester);
    await tester.tap(find.byKey(const Key('court_hold_venue_v1')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('court_hold_court_ct2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('court_hold_submit')));
    await settle(tester);
    expect(find.byKey(const Key('court_hold_skip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('court_hold_skip')));
    await settle(tester);
    final posts = a.hits('POST', '/clubs/c1/court-holds');
    expect(posts, hasLength(2));
    final body = posts.last.data as Map;
    expect(body['court_ids'], ['ct2']);
    expect(body['weekday'], 2);
    expect(body['start_time'], '19:00');
    await teardownScreen(tester);
  });
}

/// Scrolls the page (the vertical scrollable) until [f] is built and on screen.
Future<void> scrollTo(WidgetTester tester, Finder f) async {
  final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  await tester.scrollUntilVisible(f, 300, scrollable: page);
  await tester.pump(const Duration(milliseconds: 300));
}
