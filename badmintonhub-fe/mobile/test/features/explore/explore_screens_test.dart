import 'dart:async';

import 'package:badminton_hub/features/explore/presentation/explore_screen.dart';
import 'package:badminton_hub/features/explore/presentation/venue_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';

void main() {
  testWidgets('signed out: CANON venues, no HTTP', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const ExploreScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Sân Cầu Lông Tân Phong'), findsWidgets);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });

  testWidgets('signed in: venues near me — error → retry → cards', (tester) async {
    var fail = true;
    final a = ScriptedAdapter((o) {
      if (o.path == '/venues') {
        if (fail) return err(500, 'INTERNAL', 'Lỗi máy chủ, thử lại sau.');
        return (
          200,
          {
            'items': [venueJson(), venueJson(id: 'v2', name: 'Sân Cầu Lông Phú Thọ')],
            'next_cursor': null,
          },
        );
      }
      if (o.path == '/me/sessions') return (200, <Object>[]);
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const ExploreScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.text('Lỗi máy chủ, thử lại sau.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.text('Sân Cầu Lông Hoà Bình'), findsOneWidget);
    expect(a.hits('GET', '/venues').last.queryParameters['near'], contains(','));
    await teardownScreen(tester);
  });

  testWidgets('venue detail (signed in): loading → data from GET /venues/{id}', (tester) async {
    final gate = Completer<void>();
    final a = ScriptedAdapter((o) async {
      await gate.future;
      return o.path == '/venues/v1' ? (200, venueJson(detail: true, distance: null)) : (404, null);
    });
    await pumpHost(tester, hostScreen(const VenueDetailScreen(id: 'v1'), apiOverrides(a)));
    expect(find.text('Sân Cầu Lông Hoà Bình'), findsNothing);
    gate.complete();
    await settle(tester);
    expect(find.text('Sân Cầu Lông Hoà Bình'), findsWidgets);
    expect(find.text('Bãi đỗ xe'), findsOneWidget, reason: 'amenities from the API');
    await teardownScreen(tester);
  });

  testWidgets('venue detail (signed in): error → retry', (tester) async {
    var fail = true;
    final a = ScriptedAdapter((o) => fail ? err(404, 'VENUE_NOT_FOUND', 'Không tìm thấy sân.') : (200, venueJson(detail: true)));
    await pumpHost(tester, hostScreen(const VenueDetailScreen(id: 'v1'), apiOverrides(a)));
    await settle(tester);
    expect(find.text('Không tìm thấy sân.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.text('Sân Cầu Lông Hoà Bình'), findsWidgets);
    await teardownScreen(tester);
  });
}
