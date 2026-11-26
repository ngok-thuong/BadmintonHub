// Signed in, the sessions / explore / search screens never fall back to the CANON sample (ids, routes,
// amounts, people); the parts without a backend say "sắp ra mắt". Session "⋯" options are wired to the API.
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/features/explore/presentation/explore_screen.dart';
import 'package:badminton_hub/features/explore/presentation/venue_detail_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_detail_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/session_join_screen.dart';
import 'package:badminton_hub/features/sessions/presentation/widgets/me_avatar.dart';
import 'package:badminton_hub/features/system/presentation/live_search.dart';
import 'package:badminton_hub/features/system/presentation/search_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../profile/profile_fixtures.dart' show meJson;
import 'harness.dart';

class _OtherAuth extends AuthController {
  @override
  AuthState build() =>
      const AuthState(AuthStatus.signedIn, AuthUser(id: 'u-b', email: 'b@x.vn', emailVerified: true, fullName: 'Lê Văn Bình', avatarUrl: null, providers: []));
}

Reply detailRoutes(dynamic o, {String createdBy = 'u-chair', String? clubId = 'c1', void Function(Object? body)? onCancel}) {
  final p = '${o.method} ${o.path}';
  if (p == 'GET /sessions/s1') return (200, {...sessionJson(detail: true), 'created_by': createdBy, 'club_id': clubId});
  if (p == 'GET /sessions/s1/registrations') return (200, [regJson(id: 'r1', userId: 'u1', name: 'Minh Hoàng', slot: 1)]);
  if (p == 'GET /sessions/s1/settlement/preview') return (200, previewJson());
  if (p == 'POST /sessions/s1/cancel') {
    onCancel?.call(o.data);
    return (200, {...sessionJson(detail: true, status: 'cancelled'), 'created_by': createdBy});
  }
  return (404, null);
}

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('app-bar initials come from the account, never the sample "TK"', () {
    final c = ProviderContainer(overrides: [authControllerProvider.overrideWith(_OtherAuth.new)]);
    addTearDown(c.dispose);
    expect(c.read(meInitialsProvider), 'LB');
    final out = ProviderContainer(overrides: [authControllerProvider.overrideWith(() => FakeAuth(false))]);
    addTearDown(out.dispose);
    expect(out.read(meInitialsProvider), 'TK', reason: 'the CANON preview keeps Tuấn Kiệt');
  });

  group('session detail "⋯"', () {
    testWidgets('organiser: cancel the session with a reason → POST /sessions/{id}/cancel', (tester) async {
      Object? sent;
      final a = ScriptedAdapter((o) => detailRoutes(o, createdBy: 'u-me', onCancel: (b) => sent = b));
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      await tester.tap(find.byKey(const Key('session_options')));
      await settle(tester, frames: 4);
      expect(find.byKey(const Key('session_option_edit')), findsOneWidget);
      expect(find.text('Sửa giờ, sân, số slot · sắp ra mắt'), findsOneWidget);
      await tester.tap(find.byKey(const Key('session_option_cancel')));
      await settle(tester, frames: 4);
      await tester.enterText(find.byKey(const ValueKey('fund-reason')), 'Sân báo bảo trì');
      await tester.pump();
      await tester.tap(find.text('Huỷ buổi').last);
      await settle(tester);
      expect(a.hits('POST', '/sessions/s1/cancel'), hasLength(1));
      expect((sent as Map)['reason'], 'Sân báo bảo trì');
      expect(find.text('Đã huỷ buổi và báo cho người đã đăng ký'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('not the organiser: no cancel / edit, only the invite page', (tester) async {
      final a = ScriptedAdapter((o) => detailRoutes(o));
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      await tester.tap(find.byKey(const Key('session_options')));
      await settle(tester, frames: 4);
      expect(find.text('Mã mời & chia sẻ'), findsOneWidget);
      expect(find.byKey(const Key('session_option_cancel')), findsNothing);
      expect(find.byKey(const Key('session_option_edit')), findsNothing);
      await teardownScreen(tester);
    });

    testWidgets('top-up opens the session club fund, never the sample club; no club → no button', (tester) async {
      final a = ScriptedAdapter((o) => detailRoutes(o));
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
      await settle(tester);
      await scrollTo(tester, find.byKey(const Key('session_topup')));
      await tester.tap(find.byKey(const Key('session_topup')));
      await settle(tester);
      expect(find.text('ROUTE /clubs/c1/fund/topup'), findsOneWidget);
      await teardownScreen(tester);

      final b = ScriptedAdapter((o) => detailRoutes(o, clubId: null));
      await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(b)));
      await settle(tester);
      expect(find.byKey(const Key('session_topup')), findsNothing);
      expect(find.textContaining('smashers-q7'), findsNothing);
      await teardownScreen(tester);
    });
  });

  group('join /s/:code', () {
    testWidgets('MEMBER_HAS_DEBT: server message + pay into that club fund, no sample amounts', (tester) async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /invites/ABCDEF') return (200, invitePreviewJson());
        if (p == 'GET /sessions/s1/registrations') return (200, <Object>[]);
        if (p == 'POST /invites/ABCDEF/accept') return err(409, 'MEMBER_HAS_DEBT', 'Bạn đang nợ quỹ CLB. Hãy thanh toán để giữ slot.', {'club_id': 'c7'});
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'ABCDEF'), apiOverrides(a), initial: '/s/ABCDEF'));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const Key('join_claim')));
      await tester.tap(find.byKey(const Key('join_claim')));
      await settle(tester);
      expect(find.byKey(const Key('join_debt_live')), findsOneWidget);
      expect(find.textContaining('350.000'), findsNothing);
      expect(find.textContaining('Quỹ tháng 10'), findsNothing);
      await tester.tap(find.byKey(const Key('join_debt_pay')));
      await settle(tester);
      expect(find.text('ROUTE /clubs/c7/fund/topup'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('unknown code when signed in: no sample inviter', (tester) async {
      final a = ScriptedAdapter((o) => err(404, 'INVITE_NOT_FOUND', 'Không tìm thấy mã mời.'));
      await pumpHost(tester, hostScreen(const SessionJoinScreen(code: 'QQQQQQ'), apiOverrides(a), initial: '/s/QQQQQQ'));
      await settle(tester);
      expect(find.text('Không tìm thấy mã mời.'), findsOneWidget);
      expect(find.textContaining('Minh Hoàng', findRichText: true), findsNothing);
      await teardownScreen(tester);
    });
  });

  group('explore', () {
    testWidgets('venue detail: booking and reviews say "sắp ra mắt", no sample grid / reviews', (tester) async {
      final a = ScriptedAdapter((o) => o.path == '/venues/v1' ? (200, venueJson(detail: true)) : (404, null));
      await pumpHost(tester, hostScreen(const VenueDetailScreen(id: 'v1'), apiOverrides(a)));
      await settle(tester);
      await scrollTo(tester, find.byKey(const Key('venue_booking_soon')));
      expect(find.text('Đặt sân sắp ra mắt'), findsOneWidget);
      await scrollTo(tester, find.byKey(const Key('venue_reviews_soon')));
      expect(find.text('Đánh giá sân sắp ra mắt'), findsOneWidget);
      expect(find.textContaining('Smashers'), findsNothing);
      await tester.tap(find.byKey(const Key('venue_create_session')));
      await settle(tester);
      expect(find.text('ROUTE /new/session'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('"Kèo mở": my Elo comes from GET /me, not the sample 1.420', (tester) async {
      final a = ScriptedAdapter((o) {
        final venues = {
          'items': [venueJson()],
          'next_cursor': null,
        };
        if (o.path == '/venues') return (200, venues);
        if (o.path == '/me/sessions') return (200, <Object>[]);
        if (o.path == '/me') return (200, meJson(rating: 1510, tier: 'Vàng I'));
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const ExploreScreen(), apiOverrides(a)));
      await settle(tester);
      await tester.tap(find.text('Kèo mở'));
      await settle(tester);
      expect(find.byKey(const Key('explore_my_elo')), findsOneWidget);
      expect(find.textContaining('1.510', findRichText: true), findsOneWidget);
      expect(find.textContaining('1.420', findRichText: true), findsNothing);
      await teardownScreen(tester);
    });
  });

  group('search', () {
    testWidgets('venues from GET /venues?q=, the rest "sắp ra mắt", never the sample index', (tester) async {
      final a = ScriptedAdapter(
        (o) => o.path == '/venues'
            ? (
                200,
                {
                  'items': [venueJson()],
                  'next_cursor': null,
                },
              )
            : (404, null),
      );
      await pumpHost(tester, hostScreen(const SearchScreen(), [...apiOverrides(a), searchDebounceProvider.overrideWithValue(Duration.zero)]));
      await settle(tester, frames: 3);
      expect(find.byKey(const Key('search_live_soon')), findsOneWidget);
      expect(find.textContaining('Tân Phong'), findsNothing);
      expect(a.calls, isEmpty);
      await tester.enterText(find.byType(TextField), 'hoà');
      await settle(tester, frames: 4);
      expect(a.hits('GET', '/venues').single.queryParameters['q'], 'hoà');
      expect(find.byKey(const Key('search_live_venues')), findsOneWidget);
      await tester.tap(find.textContaining('Hoà Bình', findRichText: true).first);
      await settle(tester);
      expect(find.text('ROUTE /venues/v1'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('no venue matches → empty state', (tester) async {
      final a = ScriptedAdapter((o) => o.path == '/venues' ? (200, {'items': <Object>[], 'next_cursor': null}) : (404, null));
      await pumpHost(tester, hostScreen(const SearchScreen(), [...apiOverrides(a), searchDebounceProvider.overrideWithValue(Duration.zero)]));
      await tester.enterText(find.byType(TextField), 'xyz');
      await settle(tester, frames: 4);
      expect(find.byKey(const Key('search_live_empty')), findsOneWidget);
      await teardownScreen(tester);
    });
  });
}
