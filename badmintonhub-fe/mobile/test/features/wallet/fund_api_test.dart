// Repository, model parsing and provider tests for the club fund (F08) against a scripted Dio adapter.
import 'dart:async';

import 'package:badminton_hub/core/mock/canon.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/wallet/data/fund_api.dart';
import 'package:badminton_hub/features/wallet/data/fund_errors.dart';
import 'package:badminton_hub/features/wallet/data/fund_models.dart';
import 'package:badminton_hub/features/wallet/data/fund_providers.dart';
import 'package:badminton_hub/features/wallet/presentation/widgets/fund_charts.dart';
import 'package:badminton_hub/features/wallet/data/fund_mock.dart';
import 'package:badminton_hub/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';
import 'fund_fixtures.dart';

void main() {
  group('models', () {
    test('overview: caps, bank, dues; pending/unmatched only when present and non-zero', () {
      final f = FundOverview.fromJson(
        overviewJson(
          caps: capsJson(set: {'view_debts': true, 'approve_expense': true}),
          pending: {'count': 2, 'amount': 6040000},
          unmatched: {'count': 0, 'amount': 0},
        ),
      );
      expect(f.id, fundId);
      expect(f.balance, 3450000);
      expect(f.caps.viewDebts, isTrue);
      expect(f.caps.approveExpense, isTrue);
      expect(f.caps.updateAccount, isFalse);
      expect(f.caps.handlesExpenses, isTrue);
      expect(f.bank!.masked, 'VietinBank •••• 8012');
      expect(f.dues!.ratio, closeTo(19 / 24, 1e-9));
      expect(f.dues!.month, 11);
      expect(f.pendingApprovals!.count, 2);
      expect(f.unmatched, isNull);
      expect(FundOverview.fromJson(overviewJson(linked: false)).bank, isNull);
    });

    test('payment intent: transfer info, terminal states, grouped account number', () {
      final pi = PaymentIntent.fromJson(intentJson());
      expect(pi.pending, isTrue);
      expect(pi.terminal, isFalse);
      expect(pi.allocations, {'ch1': 150000});
      expect(pi.transfer!.accountGrouped, '1088 2246 8012');
      expect(pi.transfer!.accountMasked, '•••• 8012');
      for (final s in ['paid', 'mismatch', 'expired', 'cancelled']) {
        expect(PaymentIntent.fromJson(intentJson(status: s)).terminal, isTrue, reason: s);
      }
    });

    test('expense detail: approvals, approver flow, rejection, label', () {
      final e = Expense.fromJson(
        expenseJson(
          status: 'rejected',
          required: 2,
          approvals: [
            {
              'approver_id': 'u-ln',
              'name': 'Lan Ngọc',
              'role': 'treasurer',
              'step': 1,
              'decision': 'reject',
              'decided_at': iso(DateTime.now()),
              'note': 'Thiếu hoá đơn',
              'reason_code': 'missing_receipt',
            },
          ],
          flow: [
            {'user_id': 'u-ln', 'name': 'Lan Ngọc', 'role': 'treasurer', 'approval_limit': null},
          ],
        ),
      );
      expect(e.label, 'EXP-1042');
      expect(e.dual, isTrue);
      expect(e.rejection!.reasonCode, 'missing_receipt');
      expect(e.approverFlow.single.name, 'Lan Ngọc');
      expect(e.beneficiary!.bankLabel, 'Vietcombank •••• 3391');
      expect(e.availableAfter, 2780000 - 1240000);
    });

    test('expense draft body: beneficiary only when complete, submit flag, spaces stripped', () {
      const d = ExpenseDraft(
        title: ' Cầu ',
        amount: 500000,
        category: 'shuttle',
        beneficiaryName: 'VNB',
        beneficiaryBankCode: 'VCB',
        beneficiaryAccountNo: '0071 0003 3391',
      );
      final j = d.toJson(submit: true);
      expect(j['title'], 'Cầu');
      expect(j['submit'], isTrue);
      expect(j['beneficiary'], {'name': 'VNB', 'bank_code': 'VCB', 'account_no': '007100033391'});
      expect(const ExpenseDraft(title: 'x', amount: 1, category: 'other', payoutMode: 'reimburse').toJson()['beneficiary'], isNull);
      expect(const ExpenseDraft(title: 'x', amount: 1, category: 'other').toJson().containsKey('submit'), isFalse);
    });

    test('ledger rows group by local day, newest first', () {
      final now = DateTime(2026, 11, 19, 21, 40);
      final rows = [
        LedgerRow.fromJson(ledgerRowJson(id: 'a', at: now)),
        LedgerRow.fromJson(ledgerRowJson(id: 'b', at: now.subtract(const Duration(minutes: 1)))),
        LedgerRow.fromJson(ledgerRowJson(id: 'c', at: now.subtract(const Duration(days: 2)))),
      ];
      final g = groupLedgerByDay(rows);
      expect(g.length, 2);
      expect(g.first.$2.map((r) => r.id), ['a', 'b']);
      expect(g.last.$2.single.id, 'c');
    });

    test('cash-flow axis: nice max covers the tallest bar (4.000.000 for CANON)', () {
      expect(CashflowChart.niceMaxOf(FundMock.months), 4000000);
      expect(CashflowChart.niceMaxOf(const [FundMonth('T1', 300000, 120000)]), 400000);
      expect(CashflowChart.niceMaxOf(const []), 2000000);
    });
  });

  group('FundRepository', () {
    test('ledger: type + cursor query, next cursor surfaces', () async {
      final a = ScriptedAdapter((o) => (200, page([ledgerRowJson()], next: 'cur-2')));
      final repo = FundRepository(dioWith(a));
      final p = await repo.ledger(fundId, type: 'in', cursor: 'cur-1');
      final q = a.hits('GET', '/funds/$fundId/ledger').single.queryParameters;
      expect(q['type'], 'in');
      expect(q['cursor'], 'cur-1');
      expect(p.items.single.kind, 'topup');
      expect(p.nextCursor, 'cur-2');
    });

    test('createIntent: Idempotency-Key + amount + allocations', () async {
      final a = ScriptedAdapter((o) => (201, intentJson()));
      final pi = await FundRepository(dioWith(a)).createIntent(fundId, amount: 150000, allocations: {'ch1': 150000}, idempotencyKey: 'k-1');
      final call = a.hits('POST', '/funds/$fundId/payment-intents').single;
      expect(call.headers['Idempotency-Key'], 'k-1');
      expect(call.data, {
        'amount': 150000,
        'allocations': {'ch1': 150000},
      });
      expect(pi.code, 'K7P2QX');
    });

    test('approve: STEP_UP_REQUIRED carries the purpose; retry sends X-Step-Up-Token with the same key', () async {
      final a = ScriptedAdapter((o) {
        if (o.headers['X-Step-Up-Token'] == null) return err(403, 'STEP_UP_REQUIRED', 'Hành động này cần xác thực lại.', {'purpose': 'expense.approve:x1'});
        return (200, expenseJson(status: 'approved', done: 1, canApprove: false));
      });
      final repo = FundRepository(dioWith(a));
      await expectLater(
        repo.approveExpense('x1', idempotencyKey: 'k'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'STEP_UP_REQUIRED').having((e) => e.details['purpose'], 'purpose', 'expense.approve:x1')),
      );
      final e = await repo.approveExpense('x1', stepUpToken: 'tok', idempotencyKey: 'k');
      expect(e.status, 'approved');
      final calls = a.hits('POST', '/expense-requests/x1/approve');
      expect(calls.map((c) => c.headers['Idempotency-Key']).toSet(), {'k'});
      expect(calls.last.headers['X-Step-Up-Token'], 'tok');
    });

    test('reject / mark-paid / grace / waive / settle bodies', () async {
      final a = ScriptedAdapter((o) {
        return switch (o.path) {
          '/expense-requests/x1/reject' => (200, expenseJson(status: 'rejected')),
          '/expense-requests/x1/mark-paid' => (200, expenseJson(status: 'paid')),
          '/clubs/c1/members/m-qa/grace-periods' => (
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
          ),
          '/charges/ch1/waive' => (200, chargeJson()),
          '/sessions/s1/settle' => (
            200,
            {
              'session_id': 's1',
              'total': 670000,
              'per_head': 65000,
              'chargeable_count': 8,
              'collected': 520000,
              'subsidy': 150000,
              'charges': [
                {'charge_id': 'c', 'user_id': 'u', 'kind': 'session_fee', 'amount': 65000, 'outstanding': 0, 'paid_from_credit': 65000},
              ],
              'charge_entry_id': null,
              'expense_entry_id': null,
              'status': 'settled',
            },
          ),
          _ => (404, null),
        };
      });
      final repo = FundRepository(dioWith(a));
      await repo.rejectExpense('x1', reasonCode: 'missing_receipt', note: 'Bổ sung hoá đơn');
      expect(a.hits('POST', '/expense-requests/x1/reject').single.data, {'reason_code': 'missing_receipt', 'note': 'Bổ sung hoá đơn'});

      await repo.markPaid('x1', receiptMediaId: 'rcpt', stepUpToken: 't', idempotencyKey: 'k');
      final mp = a.hits('POST', '/expense-requests/x1/mark-paid').single;
      expect((mp.data as Map)['receipt_media_id'], 'rcpt');
      expect(mp.headers['X-Step-Up-Token'], 't');

      final g = await repo.grantGrace('c1', 'm-qa', commit: true, note: 'Hẹn 26/11', stepUpToken: 't', idempotencyKey: 'k2');
      expect(a.hits('POST', '/clubs/c1/members/m-qa/grace-periods').single.data, {'commit': true, 'note': 'Hẹn 26/11'});
      expect(g.coveredAmount, 350000);

      await repo.waive('ch1', reason: 'Chấn thương', idempotencyKey: 'k3');
      expect(a.hits('POST', '/charges/ch1/waive').single.data, {'amount': null, 'reason': 'Chấn thương'});

      final s = await repo.settleSession('s1', version: 4, stepUpToken: 't', idempotencyKey: 'k4');
      final sc = a.hits('POST', '/sessions/s1/settle').single;
      expect(sc.data, {'version': 4});
      expect(sc.headers['Idempotency-Key'], 'k4');
      expect(s.perHead, 65000);
      expect(s.paidFromCreditCount, 1);
    });
  });

  group('providers', () {
    test('signed out → CANON preview without any request', () async {
      final a = ScriptedAdapter((o) => (500, null));
      final c = containerFor(a, signedIn: false);
      final f = await c.read(fundOverviewProvider(clubId).future);
      expect(f.balance, Canon.fundTotal);
      expect(f.caps.updateAccount, isTrue);
      expect((await c.read(fundDebtsProvider(clubId).future)).single.name, 'Lê Quốc Anh');
      expect(await c.read(topupSuggestionsProvider(clubId).future), isNull);
      expect(a.calls, isEmpty);
    });

    test('debts are not requested without caps.view_debts; with it, sorted by debt and zero rows dropped', () async {
      var caps = capsJson();
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/fund') return (200, overviewJson(caps: caps));
        if (o.path == '/funds/$fundId/debts') {
          return (200, [debtRowJson(userId: 'a', debt: 100000), debtRowJson(userId: 'b', debt: 350000), debtRowJson(userId: 'z', debt: 0)]);
        }
        return (404, null);
      });
      final c = containerFor(a);
      expect(await c.read(fundDebtsProvider(clubId).future), isEmpty);
      expect(a.hits('GET', '/funds/$fundId/debts'), isEmpty);

      caps = capsJson(set: {'view_debts': true});
      c.invalidate(fundOverviewProvider(clubId));
      final rows = await c.read(fundDebtsProvider(clubId).future);
      expect(rows.map((r) => r.userId), ['b', 'a']);
    });

    test('ledger notifier pages with the cursor', () async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/fund') return (200, overviewJson());
        if (o.path == '/funds/$fundId/ledger') {
          return o.queryParameters['cursor'] == null ? (200, page([ledgerRowJson(id: 'a')], next: 'n1')) : (200, page([ledgerRowJson(id: 'b')]));
        }
        return (404, null);
      });
      final c = containerFor(a);
      final key = (clubId, 'all');
      final first = await c.read(fundLedgerStateProvider(key).future);
      expect(first.rows.map((r) => r.id), ['a']);
      expect(first.hasMore, isTrue);
      await c.read(fundLedgerStateProvider(key).notifier).loadMore();
      final st = c.read(fundLedgerStateProvider(key)).value!;
      expect(st.rows.map((r) => r.id), ['a', 'b']);
      expect(st.hasMore, isFalse);
    });

    test('expense list merges the statuses of a tab', () async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/fund') return (200, overviewJson());
        if (o.path == '/funds/$fundId/expense-requests') {
          final s = o.queryParameters['status'] as String;
          return (200, page(s == 'paid' || s == 'rejected' ? [expenseJson(id: s, status: s)] : []));
        }
        return (404, null);
      });
      final c = containerFor(a);
      final list = await c.read(expenseListProvider((clubId, ExpenseTab.history)).future);
      expect(list!.map((e) => e.status).toSet(), {'paid', 'rejected'});
      expect(a.hits('GET', '/funds/$fundId/expense-requests').map((o) => o.queryParameters['status']).toSet(), {'paid', 'rejected', 'cancelled', 'draft'});
    });
  });

  group('PaymentIntentPoller', () {
    test('polls until a terminal status, then stops', () async {
      var n = 0;
      final seen = <String>[];
      final done = Completer<void>();
      final p = PaymentIntentPoller(
        interval: const Duration(milliseconds: 5),
        fetch: (id) async {
          n++;
          if (n == 2) throw const ApiException('NETWORK', 'offline');
          return PaymentIntent.fromJson(intentJson(status: n >= 3 ? 'paid' : 'pending', paid: n >= 3 ? 150000 : null));
        },
        onUpdate: (pi) {
          seen.add(pi.status);
          if (pi.terminal && !done.isCompleted) done.complete();
        },
      );
      p.start('pi1');
      await done.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(p.running, isFalse);
      expect(seen, ['pending', 'paid']);
      expect(n, 3);
    });
  });

  test('error codes map to Vietnamese ARB copy (unknown → server message)', () async {
    final l = await AppLocalizations.delegate.load(const Locale('vi'));
    expect(fundErrorText(l, const ApiException('FUND_INSUFFICIENT_AVAILABLE', 'x')), l.fundErrInsufficient);
    expect(
      fundErrorText(l, const ApiException('SETTLE_CHAIRMAN_REQUIRED', 'x', details: {'threshold': 2000000})),
      'Chi phí từ 2.000.000 ₫ trở lên cần Chủ nhiệm tất toán.',
    );
    expect(fundErrorText(l, const ApiException('SOMETHING_NEW', 'Lỗi mới từ máy chủ')), 'Lỗi mới từ máy chủ');
  });
}
