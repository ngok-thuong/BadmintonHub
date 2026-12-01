// J0 screens for a signed-in account never show the prototype's sample player, session or clubs.
import 'package:badminton_hub/features/onboarding/presentation/join_club_onboarding_screen.dart';
import 'package:badminton_hub/features/onboarding/presentation/profile_setup_screen.dart';
import 'package:badminton_hub/features/onboarding/presentation/splash_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../profile/profile_fixtures.dart';
import '../sessions/harness.dart';

Future<void> _splashDone(WidgetTester tester) async {
  // Staggered entrance (~2 s of one-shot delays) has to run out before teardown.
  await tester.pump(const Duration(seconds: 3));
  await teardownScreen(tester);
}

void main() {
  testWidgets('splash, signed in: my own Elo, no sample "tonight" pill', (tester) async {
    final a = ScriptedAdapter((o) => o.path == '/me' ? (200, meJson()) : (404, null));
    await pumpHost(tester, hostScreen(const SplashScreen(), apiOverrides(a)));
    await settle(tester, frames: 20);
    expect(find.byKey(const Key('splash_elo')), findsOneWidget);
    expect(find.text('1.250'), findsOneWidget);
    expect(find.text('1.420'), findsNothing);
    expect(find.byKey(const Key('splash_tonight')), findsNothing);
    await _splashDone(tester);
  });

  testWidgets('splash, signed out: the CANON pills', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const SplashScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester, frames: 20);
    expect(find.text('1.420'), findsOneWidget);
    expect(find.byKey(const Key('splash_tonight')), findsOneWidget);
    expect(a.calls, isEmpty);
    await _splashDone(tester);
  });

  testWidgets('join club, signed in: no sample suggestions, a link to Khám phá CLB instead', (tester) async {
    final a = ScriptedAdapter((o) => (404, null));
    await pumpHost(tester, hostScreen(const JoinClubOnboardingScreen(), apiOverrides(a)));
    await settle(tester);
    expect(find.text('Badminton Thủ Đức Club'), findsNothing);
    expect(find.text('Kèo Trưa Văn Phòng Q1'), findsNothing);
    await tester.tap(find.byKey(const Key('join_club_discover')));
    await settle(tester);
    expect(find.text('ROUTE /discover/clubs'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('join club, signed in: GET /clubs/suggestions rows open /discover/clubs/:id', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/suggestions') {
        return (
          200,
          {
            'items': [
              {
                'id': 'c-td',
                'name': 'Badminton Thủ Đức Club',
                'slug': 'thu-duc',
                'monogram': 'TĐ',
                'color': null,
                'area_code': 'hcm_thu_duc',
                'member_count': 42,
                'avg_elo': 1430,
                'join_mode': 'open',
                'schedules': [
                  {'id': 's1', 'weekday': 6, 'start_time': '19:30:00', 'end_time': '21:30:00', 'venue_id': null},
                ],
                'home_venue': null,
                'elo_min': null,
                'elo_max': null,
                'distance_m': null,
                'match_score': 92,
                'match_reasons': ['elo'],
                'is_member': false,
              },
            ],
          },
        );
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const JoinClubOnboardingScreen(), apiOverrides(a)));
    await settle(tester);
    expect(a.calls.where((o) => o.path == '/clubs/suggestions' && o.queryParameters['context'] == 'onboarding'), isNotEmpty);
    expect(find.text('Badminton Thủ Đức Club'), findsOneWidget);
    expect(find.text('42 TV · T7 19:30'), findsOneWidget);
    expect(find.byKey(const Key('join_club_discover')), findsNothing);
    await tester.tap(find.text('Xem'));
    await settle(tester);
    expect(find.text('ROUTE /discover/clubs/c-td'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('join club, signed out: the prototype suggestions stay', (tester) async {
    final a = ScriptedAdapter((o) => (404, null));
    await pumpHost(tester, hostScreen(const JoinClubOnboardingScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(find.text('Badminton Thủ Đức Club'), findsOneWidget);
    expect(find.byKey(const Key('join_club_discover')), findsNothing);
    await teardownScreen(tester);
  });

  // Format / area chips and time-slot tiles are private widgets with a `selected` flag.
  List<bool> picks(WidgetTester tester) => [
    for (final type in const ['_SelectChip', '_SlotTile'])
      for (final dynamic w in tester.widgetList(find.byWidgetPredicate((w) => w.runtimeType.toString() == type))) w.selected as bool,
  ];

  testWidgets('profile setup, signed out: the prototype picks stay', (tester) async {
    final a = ScriptedAdapter((o) => (404, null));
    await pumpHost(tester, hostScreen(const ProfileSetupScreen(), apiOverrides(a, signedIn: false)));
    await settle(tester);
    expect(picks(tester).where((p) => p), isNotEmpty);
    await teardownScreen(tester);
  });

  testWidgets("profile setup, signed in: nothing pre-picked from the sample player's profile", (tester) async {
    final a = ScriptedAdapter((o) => (404, null));
    await pumpHost(tester, hostScreen(const ProfileSetupScreen(), apiOverrides(a)));
    await settle(tester);
    expect(picks(tester), isNotEmpty);
    expect(picks(tester).where((p) => p), isEmpty);
    await teardownScreen(tester);
  });
}
