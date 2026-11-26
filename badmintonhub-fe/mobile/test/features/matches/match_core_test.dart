// T-8 core on the API (signed in): entered result (UC-06-09), dispute + BCM resolution (UC-06-05),
// voiding a confirmed match with step-up (UC-06-05 A1) and the session's match list.
import 'package:badminton_hub/features/matches/presentation/match_setup_screen.dart';
import 'package:badminton_hub/features/matches/presentation/widgets/match_result_sheet.dart';
import 'package:badminton_hub/features/matches/presentation/widgets/session_matches.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/realtime/fake_ws.dart';
import '../club/club_test_utils.dart' show clubJson;
import '../sessions/harness.dart';
import 'match_fixtures.dart';

Map<String, dynamic> _body(RequestOptions o) => Map<String, dynamic>.from(o.data as Map);

const _games = [
  {'no': 1, 'a': 21, 'b': 18, 'w': 'A'},
  {'no': 2, 'a': 19, 'b': 21, 'w': 'B'},
  {'no': 3, 'a': 21, 'b': 15, 'w': 'A'},
];

Map<String, dynamic> _conf(String team, String user, String decision, {String? note}) => {
  'team': team,
  'user_id': user,
  'display_name': user == uTK ? 'Tuấn Kiệt' : 'Văn Đức',
  'method': 'tap',
  'decision': decision,
  'note': note,
  'created_at': iso(DateTime.now()),
};

/// A finished / disputed / confirmed / void match of club `c1` with the CANON games.
Map<String, dynamic> _match(String status, {List<Map<String, dynamic>> confirmations = const [], String? voidReason, bool rated = false}) => {
  ...matchJson(status: status, winner: 'A', games: _games, rated: rated, confirmations: confirmations),
  'confirm_deadline_at': iso(DateTime.now().add(const Duration(hours: 20))),
  'confirmed_at': status == 'confirmed' ? iso(DateTime.now().subtract(const Duration(days: 1))) : null,
  'void_reason': voidReason,
};

/// GET /clubs/c1 for the permission check; [bcm] = holds match.void.
Reply _club(bool bcm) => (
  200,
  {
    ...clubJson(permissions: [if (bcm) 'match.void', if (bcm) 'match.create']),
    'id': 'c1',
  },
);

/// Hosts a button that opens the live result sheet for m1.
Widget _sheetHost() => Scaffold(
  body: Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => showLiveMatchResultSheet(context, matchId: 'm1'),
        child: const Text('open'),
      ),
    ),
  ),
);

List<Override> _overrides(ScriptedAdapter a) => [...apiOverrides(a), ...realtimeOverrides(FakeWsServer())];

Future<void> _openSheet(WidgetTester tester, ScriptedAdapter a) async {
  await pumpHost(tester, hostScreen(_sheetHost(), _overrides(a)));
  await tester.tap(find.text('open'));
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: 14);
}

Future<void> _note(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('match_note')), text);
  await tester.pump();
}

Future<void> _tapIn(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.runAsync(() => pause(30));
  await settle(tester, frames: 10);
}

void main() {
  group('entered result (UC-06-09)', () {
    Reply routes(RequestOptions o, {bool invalid = false}) {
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
      if (o.method == 'POST' && o.path == '/sessions/s1/matches/results') return (201, _match('finished'));
      if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('finished'));
      if (o.path == '/clubs/c1') return _club(true);
      return (404, null);
    }

    Future<void> pickAndOpenEntry(WidgetTester tester, ScriptedAdapter a) async {
      await pumpHost(tester, hostScreen(const MatchSetupScreen(id: 's1'), _overrides(a)));
      await settle(tester, frames: 12);
      await tester.scrollUntilVisible(find.text('Ghép cặp tự động'), 300);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Ghép cặp tự động'));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 30);
      await tester.tap(find.byTooltip('Tuỳ chọn'));
      await settle(tester, frames: 6);
      await tester.tap(find.byKey(const Key('match_entry_option')));
      await settle(tester, frames: 6);
    }

    Future<void> type(WidgetTester tester, List<(int, int)> games) async {
      for (var i = 0; i < games.length; i++) {
        if (find.byKey(Key('game_${i + 1}_a')).evaluate().isEmpty) {
          await tester.tap(find.text('Thêm game'));
          await tester.pump();
        }
        await tester.enterText(find.byKey(Key('game_${i + 1}_a')), '${games[i].$1}');
        await tester.enterText(find.byKey(Key('game_${i + 1}_b')), '${games[i].$2}');
      }
      await tester.pump();
    }

    testWidgets('line-up + 21–18, 19–21, 21–15 → POST …/matches/results → result sheet waits for both teams', (tester) async {
      final a = ScriptedAdapter(routes);
      await pickAndOpenEntry(tester, a);
      expect(find.text('Nhập điểm từng game. Hai đội vẫn phải xác nhận kết quả.'), findsOneWidget);
      await type(tester, [(21, 18), (19, 21), (21, 15)]);
      await _tapIn(tester, find.text('Lưu kết quả'));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 14);
      final post = a.hits('POST', '/sessions/s1/matches/results').single;
      final body = _body(post);
      expect(body['games'], [
        {'a': 21, 'b': 18},
        {'a': 19, 'b': 21},
        {'a': 21, 'b': 15},
      ]);
      expect(body['team_a'], [uTK, uMQ]);
      expect(body['team_b'], [uVD, uHN]);
      expect(post.headers['Idempotency-Key'], isNotNull);
      expect(find.text('Đội A thắng 2–1'), findsWidgets);
      expect(find.text('Xác nhận kết quả'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });

    testWidgets('an illegal score (21–20) or an extra game is refused before any request', (tester) async {
      final a = ScriptedAdapter(routes);
      await pickAndOpenEntry(tester, a);
      await type(tester, [(21, 20), (21, 18)]);
      await tester.tap(find.text('Lưu kết quả'));
      await tester.pump();
      expect(find.textContaining('Game 1: tỉ số không hợp lệ'), findsOneWidget);
      await type(tester, [(21, 18), (21, 15), (15, 21)]);
      await tester.tap(find.text('Lưu kết quả'));
      await tester.pump();
      expect(find.text('Game 3 thừa: trận đã có đội thắng'), findsOneWidget);
      expect(a.hits('POST', '/sessions/s1/matches/results'), isEmpty);
      await teardownScreen(tester);
    });

    testWidgets('server refusal (PLAYER_NOT_CHECKED_IN) shows its message', (tester) async {
      final a = ScriptedAdapter(
        (o) =>
            o.method == 'POST' && o.path == '/sessions/s1/matches/results' ? err(409, 'PLAYER_NOT_CHECKED_IN', 'Hải Nam chưa điểm danh buổi này.') : routes(o),
      );
      await pickAndOpenEntry(tester, a);
      await type(tester, [(21, 18), (21, 15)]);
      await _tapIn(tester, find.text('Lưu kết quả'));
      expect(find.text('Hải Nam chưa điểm danh buổi này.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });
  });

  group('dispute and resolution (UC-06-05)', () {
    testWidgets('my team disputes with a note → POST confirmations decision=dispute', (tester) async {
      var disputed = false;
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') {
          return (200, disputed ? _match('disputed', confirmations: [_conf('A', uTK, 'dispute', note: 'game 2 thực tế 21–19')]) : _match('finished'));
        }
        if (o.method == 'POST' && o.path == '/matches/m1/confirmations') {
          disputed = true;
          return (200, _match('disputed'));
        }
        if (o.path == '/clubs/c1') return _club(false);
        return (404, null);
      });
      await _openSheet(tester, a);
      await _tapIn(tester, find.byKey(const Key('match_dispute')));
      expect(find.text('Khiếu nại kết quả'), findsOneWidget);
      await tester.tap(find.text('Gửi khiếu nại'));
      await tester.pump();
      expect(find.text('Cần ít nhất 3 ký tự'), findsOneWidget);
      await _note(tester, 'game 2 thực tế 21–19');
      await _tapIn(tester, find.text('Gửi khiếu nại'));
      expect(_body(a.hits('POST', '/matches/m1/confirmations').single), {'team': 'A', 'decision': 'dispute', 'method': 'tap', 'note': 'game 2 thực tế 21–19'});
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 10);
      expect(find.text('Đội A khiếu nại: game 2 thực tế 21–19'), findsOneWidget);
      // A plain member cannot resolve.
      expect(find.text('Giữ kết quả'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });

    testWidgets('BCM keeps the result → POST resolve {action: keep, note}', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('disputed', confirmations: [_conf('B', uVD, 'dispute', note: 'sai điểm')]));
        if (o.method == 'POST' && o.path == '/matches/m1/resolve') return (200, _match('confirmed', rated: true));
        if (o.path == '/clubs/c1') return _club(true);
        return (404, null);
      });
      await _openSheet(tester, a);
      expect(find.byKey(const Key('match_disputed')), findsOneWidget);
      await _tapIn(tester, find.text('Giữ kết quả'));
      await _note(tester, 'Xem lại nhật ký, điểm đúng');
      await _tapIn(tester, find.text('Giữ nguyên kết quả'));
      expect(_body(a.hits('POST', '/matches/m1/resolve').single), {'action': 'keep', 'note': 'Xem lại nhật ký, điểm đúng'});
      expect(find.text('Đã giữ kết quả, Elo đã được tính'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });

    testWidgets('BCM corrects game 2 → POST resolve {action: edit, games}', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') {
          return (200, _match('disputed', confirmations: [_conf('B', uVD, 'dispute', note: 'game 2 là 21–19')]));
        }
        if (o.method == 'POST' && o.path == '/matches/m1/resolve') return (200, _match('confirmed', rated: true));
        if (o.path == '/clubs/c1') return _club(true);
        return (404, null);
      });
      await _openSheet(tester, a);
      await _tapIn(tester, find.text('Sửa điểm'));
      // Pre-filled with the stored games.
      expect(tester.widget<TextField>(find.byKey(const Key('game_2_a'))).controller!.text, '19');
      await tester.enterText(find.byKey(const Key('game_2_a')), '21');
      await tester.enterText(find.byKey(const Key('game_2_b')), '19');
      await tester.pump();
      // Now A won 2–0: the third game is extra and must go.
      await tester.tap(find.text('Lưu kết quả'));
      await tester.pump();
      expect(find.text('Game 3 thừa: trận đã có đội thắng'), findsOneWidget);
      await tester.tap(find.text('Bỏ game cuối'));
      await tester.pump();
      await _tapIn(tester, find.text('Lưu kết quả'));
      await _note(tester, 'Đội B xác nhận game 2 là 21–19');
      await _tapIn(tester, find.text('Lưu kết quả'));
      expect(_body(a.hits('POST', '/matches/m1/resolve').single), {
        'action': 'edit',
        'note': 'Đội B xác nhận game 2 là 21–19',
        'games': [
          {'a': 21, 'b': 18},
          {'a': 21, 'b': 19},
        ],
      });
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });

    testWidgets('a voided match shows its reason and no action', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('void', voidReason: 'Ghi nhầm đội hình'));
        if (o.path == '/clubs/c1') return _club(true);
        return (404, null);
      });
      await _openSheet(tester, a);
      expect(find.text('Trận đã huỷ: Ghi nhầm đội hình'), findsOneWidget);
      expect(find.byKey(const Key('match_dispute')), findsNothing);
      expect(find.byKey(const Key('match_void_confirmed')), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await teardownScreen(tester);
    });
  });

  testWidgets('BCM voids a confirmed match: reason → 403 STEP_UP_REQUIRED → OTP → retry with the token', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('confirmed', rated: true));
      if (o.method == 'POST' && o.path == '/matches/m1/void') {
        if (o.headers['X-Step-Up-Token'] != 'tok-9') return err(403, 'STEP_UP_REQUIRED', 'Hành động này cần xác thực lại.', {'purpose': 'match.void'});
        return (200, _match('void', voidReason: 'Sai đội hình'));
      }
      if (o.path == '/me/step-up') {
        return (
          201,
          {
            'challenge_id': 'ch-1',
            'masked_phone': '+84 •••• 678',
            'resend_after_s': 60,
            'expires_at': '2026-11-22T10:05:00Z',
            'methods': ['otp'],
            'debug_code': '246810',
          },
        );
      }
      if (o.path == '/me/step-up/ch-1:complete') return (200, {'step_up_token': 'tok-9', 'expires_in': 300});
      if (o.path == '/clubs/c1') return _club(true);
      return (404, null);
    });
    await _openSheet(tester, a);
    await _tapIn(tester, find.byKey(const Key('match_void_confirmed')));
    await _note(tester, 'Sai đội hình');
    // The note sheet's confirm button sits on top of the result sheet's own "Huỷ kết quả".
    await _tapIn(tester, find.text('Huỷ kết quả').last);
    await tester.runAsync(() => pause(30));
    await settle(tester, frames: 10);
    expect((a.hits('POST', '/me/step-up').single.data as Map)['purpose'], 'match.void');
    await tester.tap(find.text('Mã demo: 246810'));
    await tester.runAsync(() => pause(30));
    await settle(tester, frames: 14);
    final voids = a.hits('POST', '/matches/m1/void');
    expect(voids, hasLength(2));
    expect(voids.first.headers['X-Step-Up-Token'], isNull);
    expect(voids.last.headers['X-Step-Up-Token'], 'tok-9');
    expect(_body(voids.last), {'reason': 'Sai đội hình'});
    expect(find.text('Đã huỷ kết quả và đảo Elo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await teardownScreen(tester);
  });

  testWidgets('a plain member sees no "Huỷ kết quả" on a confirmed match', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('confirmed', rated: true));
      if (o.path == '/clubs/c1') return _club(false);
      return (404, null);
    });
    await _openSheet(tester, a);
    expect(find.byKey(const Key('match_void_confirmed')), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await teardownScreen(tester);
  });

  group('session match list', () {
    testWidgets('live and finished matches with status and score; a finished one opens the result sheet', (tester) async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/sessions/s1/matches') {
          return (
            200,
            [
              {...matchJson(id: 'm0', status: 'live'), 'state': ackJson(const [])['state']},
              _match('finished'),
            ],
          );
        }
        if (o.method == 'GET' && o.path == '/matches/m1') return (200, _match('finished'));
        if (o.path == '/clubs/c1') return _club(false);
        return (404, null);
      });
      await pumpHost(
        tester,
        hostScreen(
          const Scaffold(
            body: SingleChildScrollView(child: SessionMatchesCard(sessionId: 's1')),
          ),
          _overrides(a),
        ),
      );
      await settle(tester, frames: 8);
      expect(find.text('Trận trong buổi'), findsOneWidget);
      expect(find.text('Đang đấu'), findsOneWidget);
      expect(find.text('Chờ xác nhận'), findsOneWidget);
      expect(find.text('2–1'), findsOneWidget);
      expect(find.text('Tuấn Kiệt & Minh Quân  vs  Văn Đức & Hải Nam'), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('session_match_m0')));
      await settle(tester, frames: 4);
      expect(find.text('ROUTE /matches/m0/live'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('not a member (403) or no match → nothing rendered', (tester) async {
      for (final reply in [err(403, 'NOT_A_MEMBER', 'Bạn chưa là thành viên CLB này.'), (200, <Object>[])]) {
        final a = ScriptedAdapter((o) => o.path == '/sessions/s1/matches' ? reply : (404, null));
        await pumpHost(tester, hostScreen(const SessionMatchesCard(sessionId: 's1'), _overrides(a)));
        await settle(tester, frames: 6);
        expect(find.text('Trận trong buổi'), findsNothing);
        expect(find.byKey(const Key('session_matches_error')), findsNothing);
        await teardownScreen(tester);
      }
    });
  });
}
