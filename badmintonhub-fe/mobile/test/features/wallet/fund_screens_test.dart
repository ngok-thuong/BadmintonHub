// Widget tests for the fund screens on the API (signed in) and the preview (signed out).
import 'package:badminton_hub/core/ui/ui.dart';
import 'package:badminton_hub/features/sessions/presentation/session_detail_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/approvals_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/debt_grace_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/topup_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/wallet_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/widgets/topup_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/realtime/fake_ws.dart';
import '../club/club_test_utils.dart' as cu;
import '../sessions/harness.dart';
import 'fund_fixtures.dart';

Reply walletRoutes(dynamic o, {required Map<String, dynamic> overview, List<Map<String, dynamic>> debts = const []}) {
  final path = o.path as String;
  if (path == '/clubs/$clubId/fund') return (200, overview);
  if (path == '/funds/$fundId/summary') return (200, summaryJson());
  if (path == '/funds/$fundId/ledger') {
    return (200, page([ledgerRowJson(), ledgerRowJson(id: 'e2', kind: 'expense_payout', amount: -120000, title: 'Tiền nước buổi 18/11', receipt: true)]));
  }
  if (path == '/funds/$fundId/debts') return (200, debts);
  return (404, null);
}

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('Quỹ CLB (signed in)', () {
    testWidgets('balance, pending banner, unmatched queue, debts and ledger labels from the API', (tester) async {
      final a = ScriptedAdapter(
        (o) => walletRoutes(
          o,
          overview: overviewJson(
            caps: capsJson(set: {'view_debts': true, 'confirm_payments': true, 'approve_expense': true}),
            pending: {'count': 2, 'amount': 6040000},
            unmatched: {'count': 1, 'amount': 200000},
          ),
          debts: [debtRowJson()],
        ),
      );
      await pumpHost(tester, hostScreen(const WalletScreen(id: clubId), apiOverrides(a)));
      await settle(tester, frames: 20);
      expect(find.text('2 yêu cầu chi đang chờ duyệt'), findsOneWidget);
      expect(find.byKey(const Key('fund_unmatched')), findsOneWidget);
      expect(find.text('1 khoản tiền về chưa rõ người nộp'), findsOneWidget);
      await scrollTo(tester, find.byKey(const Key('fund_debts')));
      expect(find.text('Lê Quốc Anh'), findsOneWidget);
      expect(find.text('19/24'), findsOneWidget);
      await scrollTo(tester, find.text('Có biên lai'));
      expect(find.text('Tiền nước buổi 18/11'), findsOneWidget);
      expect(a.hits('GET', '/funds/$fundId/ledger').single.queryParameters['type'], 'all');
      await teardownScreen(tester);
    });

    testWidgets('no pending / unmatched banners and no debts list without the caps', (tester) async {
      final a = ScriptedAdapter((o) => walletRoutes(o, overview: overviewJson()));
      await pumpHost(tester, hostScreen(const WalletScreen(id: clubId), apiOverrides(a)));
      await settle(tester, frames: 20);
      expect(find.textContaining('yêu cầu chi đang chờ duyệt'), findsNothing);
      expect(find.byKey(const Key('fund_unmatched')), findsNothing);
      expect(find.byKey(const Key('fund_debts')), findsNothing);
      expect(a.hits('GET', '/funds/$fundId/debts'), isEmpty);
      // Members without approve rights see "Phiếu chi" instead of "Duyệt chi".
      expect(find.text('Duyệt chi'), findsNothing);
      expect(find.text('Phiếu chi'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('bank not linked: chairman gets the link CTA, others a hint', (tester) async {
      final a = ScriptedAdapter(
        (o) => walletRoutes(
          o,
          overview: overviewJson(linked: false, caps: capsJson(set: {'update_account': true})),
        ),
      );
      await pumpHost(tester, hostScreen(const WalletScreen(id: clubId), apiOverrides(a)));
      await settle(tester, frames: 20);
      expect(find.byKey(const Key('fund_bank_not_linked')), findsOneWidget);
      expect(find.text('Liên kết tài khoản'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('error → retry', (tester) async {
      var fail = true;
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/fund' && fail) return err(503, 'SERVICE_UNAVAILABLE', 'Máy chủ đang bảo trì.');
        return walletRoutes(o, overview: overviewJson());
      });
      await pumpHost(tester, hostScreen(const WalletScreen(id: clubId), apiOverrides(a)));
      await settle(tester);
      expect(find.byKey(const Key('fund_error')), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester, frames: 12);
      expect(find.byKey(const Key('fund_error')), findsNothing);
      await teardownScreen(tester);
    });
  });

  testWidgets('Quỹ CLB preview (signed out) keeps the CANON numbers', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const WalletScreen(id: 'smashers-q7'), apiOverrides(a, signedIn: false)));
    await settle(tester, frames: 20);
    expect(find.text('2 yêu cầu chi đang chờ duyệt'), findsOneWidget);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });

  group('Nạp quỹ (no timer polling, club:{id}:fund socket)', () {
    Reply topupRoutes(dynamic o, {required void Function() onIntentRead, required String Function() intentStatus}) {
      if (o.path == '/clubs/$clubId/fund') return (200, overviewJson());
      if (o.path == '/funds/$fundId/topup-suggestions') {
        return (
          200,
          {
            'charges': [chargeJson()],
            'credit': 0,
            'total_debt': 150000,
            'suggested_amount': 150000,
            'suggested_allocations': {'ch1': 150000},
            'min_amount': 10000,
            'max_amount': 50000000,
          },
        );
      }
      if (o.method == 'POST' && o.path == '/funds/$fundId/payment-intents') return (201, intentJson());
      if (o.path == '/payment-intents/pi1') {
        onIntentRead();
        final st = intentStatus();
        return (200, intentJson(status: st, paid: st == 'paid' ? 150000 : null));
      }
      return (404, null);
    }

    Future<(ScriptedAdapter, FakeWsServer)> pumpTopup(WidgetTester tester, {required void Function() onRead, required String Function() status}) async {
      final a = ScriptedAdapter((o) => topupRoutes(o, onIntentRead: onRead, intentStatus: status));
      final ws = FakeWsServer();
      await pumpHost(tester, hostScreen(const TopupScreen(id: clubId), [...apiOverrides(a), ...realtimeOverrides(ws)]));
      await tester.runAsync(() => pause(30));
      await settle(tester, frames: 12);
      expect(find.text('Chọn khoản rồi tạo mã QR'), findsOneWidget);
      await tester.tap(find.byKey(const Key('topup_create')));
      await settle(tester);
      return (a, ws);
    }

    testWidgets('create intent (Idempotency-Key) → VietQR → no GETs on a timer → topup_received → one read → success', (tester) async {
      var reads = 0;
      var status = 'pending';
      final (a, ws) = await pumpTopup(tester, onRead: () => reads++, status: () => status);
      final post = a.hits('POST', '/funds/$fundId/payment-intents').single;
      expect(post.headers['Idempotency-Key'], isNotEmpty);
      expect(post.data, {
        'amount': 150000,
        'allocations': {'ch1': 150000},
      });
      expect(find.byType(VietQrBox), findsOneWidget);
      expect(find.text('SMQ7 K7P2QX'), findsOneWidget);
      expect(find.byKey(const Key('topup_countdown')), findsOneWidget);
      expect(ws.last.framesOf('sub').map((f) => f['channel']), contains('club:$clubId:fund'));

      await tester.pump(const Duration(seconds: 9)); // three old polling periods
      await settle(tester);
      expect(reads, 0, reason: 'the screen must not poll');
      expect(find.text('Về Quỹ CLB'), findsNothing);

      status = 'paid';
      ws.last.push({
        'type': 'event',
        'channel': 'club:$clubId:fund',
        'event': 'topup_received',
        'data': {'club_id': clubId, 'fund_id': fundId, 'intent_id': 'pi1', 'user_id': 'u-me'},
      });
      await tester.runAsync(() => pause(40));
      await settle(tester, frames: 12);
      expect(reads, 1);
      expect(find.text('Về Quỹ CLB'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('other fund events do not trigger a read; leaving the screen unsubscribes', (tester) async {
      var reads = 0;
      final (_, ws) = await pumpTopup(tester, onRead: () => reads++, status: () => 'pending');
      ws.last.push({'type': 'event', 'channel': 'club:$clubId:fund', 'event': 'expense_status', 'data': {}});
      await tester.runAsync(() => pause(40));
      await settle(tester);
      expect(reads, 0);
      await teardownScreen(tester);
      expect(ws.last.framesOf('unsub').map((f) => f['channel']), contains('club:$clubId:fund'));
    });

    testWidgets("another member's topup_received (other intent_id) does not trigger a read", (tester) async {
      var reads = 0;
      final (_, ws) = await pumpTopup(tester, onRead: () => reads++, status: () => 'pending');
      ws.last.push({
        'type': 'event',
        'channel': 'club:$clubId:fund',
        'event': 'topup_received',
        'data': {'club_id': clubId, 'fund_id': fundId, 'intent_id': 'pi-other', 'user_id': 'u-2'},
      });
      await tester.runAsync(() => pause(40));
      await settle(tester);
      expect(reads, 0);
      await teardownScreen(tester);
    });

    testWidgets('payment_intent.updated on user:{id} (e.g. mismatch) → one read', (tester) async {
      var reads = 0;
      var status = 'pending';
      final (_, ws) = await pumpTopup(tester, onRead: () => reads++, status: () => status);
      expect(ws.last.framesOf('sub').map((f) => f['channel']), contains('user:u-me'));
      status = 'mismatch';
      ws.last.push({
        'type': 'event',
        'channel': 'user:u-me',
        'event': 'payment_intent.updated',
        'data': {'intent_id': 'pi1', 'status': 'mismatch', 'fund_id': fundId},
      });
      await tester.runAsync(() => pause(40));
      await settle(tester, frames: 12);
      expect(reads, 1);
      await teardownScreen(tester);
      expect(ws.last.framesOf('unsub').map((f) => f['channel']), contains('user:u-me'));
    });

    testWidgets('reconnect re-reads the intent (a payment that landed while offline)', (tester) async {
      var reads = 0;
      var status = 'pending';
      final (_, ws) = await pumpTopup(tester, onRead: () => reads++, status: () => status);
      status = 'paid';
      ws.last.drop();
      await tester.runAsync(() => pause(120));
      await settle(tester, frames: 12);
      expect(ws.conns.length, 2);
      expect(reads, 1);
      expect(find.text('Về Quỹ CLB'), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  testWidgets('Trung tâm phê duyệt: approve → POST approve with Idempotency-Key → result card', (tester) async {
    var approved = false;
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/fund') return (200, overviewJson(caps: capsJson(set: {'approve_expense': true, 'pay_expense': true})));
      if (o.path == '/clubs/$clubId/finance-policy') return (200, policyJson());
      if (o.path == '/funds/$fundId/expense-requests') {
        final s = o.queryParameters['status'];
        return (200, page(s == 'pending' && !approved ? [expenseJson()] : []));
      }
      if (o.path == '/expense-requests/x1' && o.method == 'GET') return (200, expenseJson());
      if (o.path == '/expense-requests/x1/approve') {
        approved = true;
        return (200, expenseJson(status: 'approved', done: 1, canApprove: false));
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const ApprovalsScreen(id: clubId), apiOverrides(a)));
    await settle(tester, frames: 12);
    expect(find.text('Mua 2 hộp cầu Yonex AS40'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('expense_approve')));
    await tester.tap(find.byKey(const Key('expense_approve')));
    await settle(tester, frames: 12);
    final call = a.hits('POST', '/expense-requests/x1/approve').single;
    expect(call.headers['Idempotency-Key'], isNotEmpty);
    expect(find.text('Ghi đã chi'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('Gia hạn nợ: confirm stays disabled until the guarantor ticks; POST commit=true', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/fund') return (200, overviewJson(caps: capsJson(set: {'view_debts': true, 'grant_grace': true})));
      if (o.path == '/clubs/$clubId/finance-policy') return (200, policyJson());
      if (o.path == '/funds/$fundId/debts') return (200, [debtRowJson()]);
      if (o.path == '/funds/$fundId/charges') {
        return (200, page([chargeJson(userId: 'u-qa', overdue: true), chargeJson(id: 'ch2', title: 'Quỹ tháng 10', userId: 'u-qa', overdue: true)]));
      }
      if (o.path == '/clubs/$clubId/members/m-qa/grace-periods') {
        return (
          201,
          {
            'id': 'g1',
            'status': 'active',
            'starts_at': iso(DateTime.now()),
            'ends_at': iso(DateTime.now().add(const Duration(days: 7))),
            'covered_amount': 350000,
            'user_id': 'u-qa',
            'note': null,
          },
        );
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const DebtGraceScreen(id: clubId, mid: 'm-qa'), apiOverrides(a)));
    await settle(tester, frames: 24);
    expect(find.text('Lê Quốc Anh'), findsWidgets);
    expect(a.hits('GET', '/funds/$fundId/charges').single.queryParameters['user_id'], 'u-qa');
    expect(tester.widget<RallyButton>(find.byKey(const Key('grace_confirm'))).onPressed, isNull);
    await scrollTo(tester, find.byKey(const Key('grace_commit')));
    await tester.tap(find.byKey(const Key('grace_commit')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<RallyButton>(find.byKey(const Key('grace_confirm'))).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('grace_confirm')));
    await settle(tester, frames: 12);
    final post = a.hits('POST', '/clubs/$clubId/members/m-qa/grace-periods').single;
    expect((post.data as Map)['commit'], isTrue);
    expect(post.headers['Idempotency-Key'], isNotEmpty);
    expect(find.text('ROUTE /clubs/$clubId/fund'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('Tất toán: finished session + session.settle → confirm → POST settle (version, Idempotency-Key) → result', (tester) async {
    var settled = false;
    final a = ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /sessions/s1') {
        return (200, sessionJson(detail: true, status: settled ? 'settled' : 'finished', start: DateTime.now().subtract(const Duration(hours: 3))));
      }
      if (p == 'GET /sessions/s1/registrations') return (200, <Object>[]);
      if (p == 'GET /sessions/s1/settlement/preview') return (200, previewJson());
      if (p == 'GET /clubs/c1') return (200, cu.clubJson(permissions: const ['session.settle']));
      if (p == 'POST /sessions/s1/settle') {
        settled = true;
        return (
          200,
          {
            'session_id': 's1',
            'total': 670000,
            'per_head': 65000,
            'chargeable_count': 8,
            'collected': 520000,
            'subsidy': 150000,
            'charges': <Object>[],
            'charge_entry_id': null,
            'expense_entry_id': null,
            'status': 'settled',
          },
        );
      }
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const SessionDetailScreen(id: 's1'), apiOverrides(a)));
    await settle(tester, frames: 12);
    await scrollTo(tester, find.byKey(const Key('session_settle_btn')));
    await tester.tap(find.byKey(const Key('session_settle_btn')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('settle_confirm')));
    await settle(tester, frames: 12);
    final post = a.hits('POST', '/sessions/s1/settle').single;
    expect(post.headers['Idempotency-Key'], isNotEmpty);
    expect((post.data as Map).containsKey('version'), isTrue);
    expect(find.text('Đã tất toán buổi'), findsOneWidget);
    await teardownScreen(tester);
  });
}
