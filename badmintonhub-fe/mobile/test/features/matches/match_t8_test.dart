// T-8 leftovers on the API (signed in): taking the scoring lock (POST /matches/{id}/scorer, BR-06-14), the "⋯"
// options of the live screen (lock, void), the keep-screen-on toggle (wakelock seam), "Lưu đội hình chờ"
// (queue: true) and the "Ghi điểm" shortcut of home / offline screens.
import 'package:badminton_hub/features/home/presentation/home_screen.dart';
import 'package:badminton_hub/features/matches/data/live_scorer.dart';
import 'package:badminton_hub/features/matches/data/screen_wake.dart';
import 'package:badminton_hub/features/matches/presentation/match_live_screen.dart';
import 'package:badminton_hub/features/matches/presentation/match_setup_screen.dart';
import 'package:badminton_hub/features/matches/presentation/widgets/session_matches.dart';
import 'package:badminton_hub/features/system/presentation/offline_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/realtime/fake_ws.dart';
import '../club/club_test_utils.dart' show clubJson;
import '../sessions/harness.dart';
import 'match_fixtures.dart';

Map<String, dynamic> _body(RequestOptions o) => Map<String, dynamic>.from(o.data as Map);

class FakeScreenWake implements ScreenWake {
  final calls = <bool>[];
  @override
  Future<void> set(bool on) async => calls.add(on);
}

const _conflict = 'Khoá ghi điểm đang ở thiết bị khác. Chuyển khoá trước khi ghi điểm.';
const _readOnly = 'Chế độ xem · người khác đang giữ quyền ghi điểm';

/// GET /clubs/c1 with my role and permissions in the match's club.
Reply _club({String role = 'member', List<String> permissions = const []}) => (200, {...clubJson(role: role, permissions: permissions), 'id': 'c1'});

Future<void> _pumpLive(WidgetTester tester, ScriptedAdapter a, {MemoryOutboxStore? store, FakeScreenWake? wake}) async {
  await pumpHost(
    tester,
    hostScreen(const MatchLiveScreen(id: 'm1'), [
      ...apiOverrides(a),
      ...realtimeOverrides(FakeWsServer()),
      outboxStoreProvider.overrideWithValue(store ?? MemoryOutboxStore()),
      screenWakeProvider.overrideWithValue(wake ?? FakeScreenWake()),
    ]),
  );
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: 12);
}

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 10}) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: frames);
}

Future<void> _plusA(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp(r'^\+1 Đội A')));
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: 10);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await teardownScreen(tester);
}

void main() {
  group('scoring lock (BR-06-14)', () {
    testWidgets('my lock is on another device: SCORER_CONFLICT → read-only + "Chuyển khoá về máy này" → POST …/scorer → scoring resumes here', (tester) async {
      var lockHere = false;
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson());
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
        if (o.method == 'POST' && o.path == '/matches/m1/events') return lockHere ? (200, ackJson([1])) : err(409, 'SCORER_CONFLICT', _conflict);
        if (o.method == 'POST' && o.path == '/matches/m1/scorer') {
          lockHere = true;
          return (200, matchJson());
        }
        if (o.path == '/clubs/c1') return _club();
        return (404, null);
      });
      final store = MemoryOutboxStore();
      await _pumpLive(tester, a, store: store);
      expect(find.byKey(const Key('match_take_lock')), findsNothing);

      await _plusA(tester);
      expect(find.text(_conflict), findsOneWidget);
      expect(find.text(_readOnly), findsOneWidget);
      expect(await store.load('m1'), hasLength(1)); // the refused tap is still queued
      await tester.pump(const Duration(seconds: 4));

      await _tap(tester, find.byKey(const Key('match_take_lock')));
      expect(find.text('Chuyển khoá ghi điểm về máy này?'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('match_confirm_yes')), frames: 14);
      final transfer = a.hits('POST', '/matches/m1/scorer').single;
      expect(transfer.data, isEmpty); // no user_id: the caller takes it on this device
      expect(a.hits('GET', '/matches/m1'), hasLength(2)); // rebuilt from the server
      expect(find.text('Máy này đang giữ khoá ghi điểm'), findsOneWidget);
      expect(find.text(_readOnly), findsNothing);
      expect(await store.load('m1'), isEmpty); // the tap made without the lock was dropped

      await tester.pump(const Duration(seconds: 4));
      await _plusA(tester);
      final ev = ((a.hits('POST', '/matches/m1/events').last.data as Map)['events'] as List).single as Map;
      expect(ev['seq'], 1);
      expect(find.text(_readOnly), findsNothing);
      await _done(tester);
    });

    testWidgets('BCM watching someone else\'s match takes the lock from "⋯"; a refusal keeps the screen read-only', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson(scorer: uVD));
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
        if (o.method == 'POST' && o.path == '/matches/m1/scorer') return err(403, 'NOT_SCORER', 'Bạn không phải người ghi điểm của trận này.');
        if (o.path == '/clubs/c1') return _club(role: 'pro_committee', permissions: ['match.score', 'match.create']);
        return (404, null);
      });
      await _pumpLive(tester, a);
      expect(find.text(_readOnly), findsOneWidget);
      expect(find.byKey(const Key('match_take_lock')), findsOneWidget);

      await _tap(tester, find.byTooltip('Tuỳ chọn'), frames: 6);
      expect(find.byKey(const Key('match_option_take_lock')), findsOneWidget);
      expect(find.byKey(const Key('match_option_void')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('match_option_take_lock')), frames: 6);
      await _tap(tester, find.byKey(const Key('match_confirm_yes')));
      expect(a.hits('POST', '/matches/m1/scorer'), hasLength(1));
      expect(find.text('Bạn không phải người ghi điểm của trận này.'), findsOneWidget);
      expect(find.text(_readOnly), findsOneWidget);
      expect(a.hits('GET', '/matches/m1'), hasLength(1));
      await _done(tester);
    });

    testWidgets('a plain member watching: no lock button, "⋯" has nothing to offer', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson(scorer: uVD));
        if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
        if (o.path == '/clubs/c1') return _club(permissions: ['match.score']);
        return (404, null);
      });
      await _pumpLive(tester, a);
      expect(find.text(_readOnly), findsOneWidget);
      expect(find.byKey(const Key('match_take_lock')), findsNothing);
      await _tap(tester, find.byTooltip('Tuỳ chọn'), frames: 6);
      expect(find.byKey(const Key('match_options_none')), findsOneWidget);
      await _done(tester);
    });
  });

  testWidgets('"⋯ → Hủy trận" (scorer): confirmation → POST …/void → voided, the menu is empty afterwards', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson());
      if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
      if (o.method == 'POST' && o.path == '/matches/m1/void') return (200, {...matchJson(status: 'void'), 'void_reason': 'Hủy khi đang ghi điểm'});
      if (o.path == '/clubs/c1') return _club();
      return (404, null);
    });
    await _pumpLive(tester, a);
    await _tap(tester, find.byTooltip('Tuỳ chọn'), frames: 6);
    expect(find.byKey(const Key('match_option_take_lock')), findsNothing); // this device scores already
    await _tap(tester, find.byKey(const Key('match_option_void')), frames: 6);
    expect(find.text('Huỷ trận này?'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('match_confirm_yes')));
    expect(_body(a.hits('POST', '/matches/m1/void').single), {'reason': 'Hủy khi đang ghi điểm'});
    expect(find.text('Đã hủy trận · không tính Elo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _tap(tester, find.byTooltip('Tuỳ chọn'), frames: 6);
    expect(find.byKey(const Key('match_options_none')), findsOneWidget);
    await _done(tester);
  });

  testWidgets('"Giữ màn hình sáng" turns the wakelock on and off, and releases it when the screen closes', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.method == 'GET' && o.path == '/matches/m1') return (200, matchJson());
      if (o.method == 'GET' && o.path == '/matches/m1/events') return (200, <Object>[]);
      return (404, null);
    });
    final wake = FakeScreenWake();
    await _pumpLive(tester, a, wake: wake);
    final toggle = find.bySemanticsLabel('Giữ màn hình sáng').last;
    await _tap(tester, toggle, frames: 4);
    expect(wake.calls, [true]);
    expect(find.text('Đang bật · màn hình không tự tắt'), findsOneWidget);
    await _tap(tester, toggle, frames: 4);
    expect(wake.calls, [true, false]);
    await _tap(tester, toggle, frames: 4);
    expect(wake.calls, [true, false, true]);
    await _done(tester);
    expect(wake.calls.last, false);
  });

  group('"Lưu đội hình chờ" (UC-06-01 A3)', () {
    Reply routes(RequestOptions o) {
      if (o.method == 'GET' && o.path == '/sessions/s1') return (200, sessionJson(detail: true));
      if (o.method == 'GET' && o.path == '/sessions/s1/bench') return (200, benchFixture());
      if (o.method == 'POST' && o.path == '/sessions/s1/pairing/suggest') {
        return (
          200,
          {
            'event_type': 'MD',
            'mode': 'balanced',
            'seed': 1,
            'team_a': [benchFixture()[0], benchFixture()[1]],
            'team_b': [benchFixture()[2], benchFixture()[3]],
            'preview': eloPreviewJson(),
          },
        );
      }
      if (o.method == 'POST' && o.path == '/sessions/s1/matches') return (201, matchJson(status: 'scheduled'));
      return (404, null);
    }

    testWidgets('picked line-up → POST …/matches with queue: true, stays on setup with an empty picker', (tester) async {
      final a = ScriptedAdapter(routes);
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 's1'), apiOverrides(a)));
      await settle(tester, frames: 12);
      await _tap(tester, find.byKey(const Key('match_setup_queue')), frames: 4);
      expect(find.text('Chọn đủ 4 người trước khi bắt đầu'), findsOneWidget);
      expect(a.hits('POST', '/sessions/s1/matches'), isEmpty);
      await tester.pump(const Duration(seconds: 4));

      await tester.scrollUntilVisible(find.text('Ghép cặp tự động'), 300);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Ghép cặp tự động'));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 14);
      await tester.pump(const Duration(seconds: 4));

      await _tap(tester, find.byKey(const Key('match_setup_queue')));
      final create = a.hits('POST', '/sessions/s1/matches').single;
      expect(_body(create)['queue'], true);
      expect(_body(create)['team_a'], [uTK, uMQ]);
      expect(_body(create)['team_b'], [uVD, uHN]);
      expect(_body(create)['court_label'], 'Sân 1');
      expect(create.headers['Idempotency-Key'], isNotEmpty);
      expect(find.text('Đã lưu đội hình chờ · trận nằm trong "Trận trong buổi"'), findsOneWidget);
      expect(find.textContaining('ROUTE'), findsNothing);
      expect(a.hits('GET', '/sessions/s1/bench'), hasLength(2)); // bench refreshed

      // The picker is empty again: queuing once more asks for four players.
      await tester.pump(const Duration(seconds: 4));
      await _tap(tester, find.byKey(const Key('match_setup_queue')), frames: 4);
      expect(find.text('Chọn đủ 4 người trước khi bắt đầu'), findsOneWidget);
      expect(a.hits('POST', '/sessions/s1/matches'), hasLength(1));
      await _done(tester);
    });

    testWidgets('signed out: the preview keeps its toast and sends nothing', (tester) async {
      final a = ScriptedAdapter((o) => (500, null));
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 'tonight'), apiOverrides(a, signedIn: false)));
      await settle(tester, frames: 12);
      await _tap(tester, find.byKey(const Key('match_setup_queue')), frames: 4);
      expect(find.text('Đã lưu nháp · trận xếp hàng chờ sân 3'), findsOneWidget);
      expect(a.calls, isEmpty);
      await _done(tester);
    });

    testWidgets('the queued match is listed in the session as scheduled', (tester) async {
      final a = ScriptedAdapter((o) => o.path == '/sessions/s1/matches' ? (200, [matchJson(status: 'scheduled')]) : (404, null));
      await pumpHost(tester, hostScreen(const Scaffold(body: SessionMatchesCard(sessionId: 's1')), apiOverrides(a)));
      await settle(tester);
      expect(find.text('Chờ bắt đầu'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('session_match_m1')));
      expect(find.text('ROUTE /matches/m1/live'), findsOneWidget);
      await _done(tester);
    });
  });

  group('"Ghi điểm" shortcut', () {
    List<Override> overrides(ScriptedAdapter a, {bool signedIn = true}) => [...apiOverrides(a, signedIn: signedIn), ...realtimeOverrides(FakeWsServer())];

    Reply home(RequestOptions o, {Object? matches, bool session = true}) {
      if (o.path == '/me/sessions') return (200, session ? [sessionJson(mine: regJson(slot: 2))] : <Object>[]);
      if (o.path == '/sessions/s1/registrations') return (200, [regJson(slot: 2)]);
      if (o.path == '/sessions/s1/matches') return matches == null ? err(403, 'NOT_A_MEMBER', 'x') : (200, matches);
      return (404, null);
    }

    Future<void> tapScore(WidgetTester tester, ScriptedAdapter a, {bool signedIn = true}) async {
      await pumpHost(tester, hostScreen(const HomeScreen(), overrides(a, signedIn: signedIn)));
      await settle(tester);
      await _tap(tester, find.text('Ghi điểm'));
    }

    testWidgets('signed in: the live match I play in my next session opens the scoring screen', (tester) async {
      final a = ScriptedAdapter(
        (o) => home(
          o,
          matches: [
            matchJson(id: 'm0', status: 'finished'),
            matchJson(id: 'm7', status: 'scheduled', scorer: uVD),
            matchJson(id: 'm1', scorer: uVD),
          ],
        ),
      );
      await tapScore(tester, a);
      expect(a.hits('GET', '/sessions/s1/matches'), hasLength(1));
      expect(find.text('ROUTE /matches/m1/live'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('signed in: no open match of mine → the session detail; match list refused → the session detail too', (tester) async {
      final a = ScriptedAdapter((o) => home(o, matches: [matchJson(status: 'confirmed')]));
      await tapScore(tester, a);
      expect(find.text('ROUTE /sessions/s1'), findsOneWidget);
      await _done(tester);

      final b = ScriptedAdapter((o) => home(o));
      await tapScore(tester, b);
      expect(find.text('ROUTE /sessions/s1'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('signed in, nothing upcoming → toast; never the sample match', (tester) async {
      final a = ScriptedAdapter((o) => home(o, session: false));
      await tapScore(tester, a);
      expect(find.text('Chưa có buổi nào để ghi điểm'), findsOneWidget);
      expect(find.textContaining('tonight'), findsNothing);
      await _done(tester);
    });

    testWidgets('signed out: the CANON preview match', (tester) async {
      final a = ScriptedAdapter((o) => (500, null));
      await tapScore(tester, a, signedIn: false);
      expect(find.text('ROUTE /matches/tonight-1/live'), findsOneWidget);
      expect(a.calls, isEmpty);
      await _done(tester);
    });

    testWidgets('offline screen "Tiếp tục ghi điểm offline" (signed in) opens my match, not tonight-1', (tester) async {
      final a = ScriptedAdapter((o) => home(o, matches: [matchJson(id: 'm1')]));
      await pumpHost(tester, hostScreen(const OfflineScreen(), overrides(a)));
      await settle(tester);
      await _tap(tester, find.text('Tiếp tục ghi điểm offline'));
      expect(find.text('ROUTE /matches/m1/live'), findsOneWidget);
      await _done(tester);
    });
  });
}
