// Riverpod providers for the club fund (F08). Signed in → the API (fund_api.dart); signed out → the prototype
// mock mapped to the same models (FundPreview), so every fund screen still renders by URL (preview mode).
// Screens that keep their prototype-only widgets (ledger day groups, the approvals card stack) check
// `clubLiveModeProvider` and fall back to fund_mock.dart / approvals_mock.dart.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../auth/data/auth_providers.dart' show authControllerProvider;
import '../../club/data/club_providers.dart' show clubLive, noRetry;
import 'fund_api.dart';
import 'fund_mock.dart';
import 'fund_models.dart';

// ───────────────────────────────────────────────────────────── preview data (CANON "Quỹ CLB Smashers Q7")

abstract final class FundPreview {
  static const bank = FundBank(
    bankCode: 'ICB',
    bankName: 'VietinBank',
    accountHolder: Canon.bankHolder,
    accountMasked: '•••• 8012',
    accountNo: FundMock.bankAccountNo,
  );

  static FundOverview overview(String clubId) => FundOverview(
    id: 'fund-$clubId',
    clubId: clubId,
    balance: Canon.fundTotal,
    available: Canon.fundAvailable,
    held: Canon.fundHeld,
    bankLinked: true,
    caps: FundCaps.all,
    me: MyFund(debt: Canon.me.debt),
    monthlyDues: Canon.monthlyDues,
    bank: bank,
    dues: const DuesProgress(period: '2026-11', paid: 19, total: 24),
    lastReconciledAt: DateTime(2026, 11, 19, 9, 12),
    pendingApprovals: CountAmount(Canon.expenses.length, Canon.expenses.fold(0, (s, e) => s + e.amount)),
    transferPrefix: 'SMQ7',
    webhookEnabled: true,
  );

  static FundSummary get summary => FundSummary(
    months: [
      for (final (i, m) in FundMock.months.indexed)
        MonthSummary(period: '2026-${(6 + i).toString().padLeft(2, '0')}', income: m.income, expense: m.expense, net: m.net),
    ],
    categories: const [CategoryAmount('court', 1040000), CategoryAmount('shuttle', 360000), CategoryAmount('water', 160000), CategoryAmount('other', 80000)],
  );

  static List<DebtRow> get debts => [
    for (final p in Canon.members.where((p) => p.debt > 0))
      DebtRow(
        userId: p.id,
        memberId: p.id,
        name: p.name,
        debt: p.debt,
        openCharges: FundMock.debtItems.length,
        overdue: true,
        standing: 'restricted',
        oldestDue: DateTime(2026, 10, 25),
      ),
  ];

  static List<FundCharge> charges(String userId) => [
    for (final (i, it) in FundMock.debtItems.indexed)
      FundCharge(
        id: 'ch-$i',
        kind: it.$3 ? 'monthly_dues' : 'session_fee',
        title: it.$1,
        amount: it.$2,
        outstanding: it.$2,
        status: 'open',
        dueDate: it.$3 ? DateTime(2026, 10 + i, 25) : DateTime(2026, 11, 12),
        userId: userId,
        overdue: it.$3,
      ),
  ];

  static const policy = FinancePolicy(monthlyDues: Canon.monthlyDues, dualApprovalThreshold: Canon.dualApprovalThreshold);
}

/// Signed-in user's id (null in preview).
final fundMeIdProvider = Provider<String?>((ref) => ref.watch(authControllerProvider.select((s) => s.user?.id)));

/// Signed-in user's display name (null in preview).
final fundMeNameProvider = Provider<String?>((ref) => ref.watch(authControllerProvider.select((s) => s.user?.fullName)));

// ───────────────────────────────────────────────────────────── queries

/// GET /clubs/{id}/fund.
final fundOverviewProvider = FutureProvider.family<FundOverview, String>((ref, clubId) async {
  if (!await clubLive(ref)) return FundPreview.overview(clubId);
  return ref.watch(fundRepositoryProvider).overview(clubId);
}, retry: noRetry);

Future<FundOverview> _fund(Ref ref, String clubId) => ref.watch(fundOverviewProvider(clubId).future);

/// GET /funds/{id}/summary?months=6 (cash-flow chart + expense mix).
final fundSummaryProvider = FutureProvider.family<FundSummary, String>((ref, clubId) async {
  if (!await clubLive(ref)) return FundPreview.summary;
  final f = await _fund(ref, clubId);
  return ref.watch(fundRepositoryProvider).summary(f.id);
}, retry: noRetry);

/// GET /funds/{id}/debts — only for members with `members.view_debt` (caps.view_debts); empty otherwise.
final fundDebtsProvider = FutureProvider.family<List<DebtRow>, String>((ref, clubId) async {
  if (!await clubLive(ref)) return FundPreview.debts;
  final f = await _fund(ref, clubId);
  if (!f.caps.viewDebts) return const [];
  final rows = await ref.watch(fundRepositoryProvider).debts(f.id);
  return [...rows.where((r) => r.debt > 0)]..sort((a, b) => b.debt.compareTo(a.debt));
}, retry: noRetry);

/// GET /funds/{id}/debts/me.
final myDebtProvider = FutureProvider.family<MyDebt, String>((ref, clubId) async {
  if (!await clubLive(ref)) return MyDebt(charges: const [], debt: Canon.me.debt);
  final f = await _fund(ref, clubId);
  return ref.watch(fundRepositoryProvider).myDebt(f.id);
}, retry: noRetry);

/// GET /funds/{id}/charges?user_id=&open_only=true — a member's open charges (grace / waive screen).
final memberChargesProvider = FutureProvider.family<List<FundCharge>, (String clubId, String userId)>((ref, key) async {
  if (!await clubLive(ref)) return FundPreview.charges(key.$2);
  final f = await _fund(ref, key.$1);
  return (await ref.watch(fundRepositoryProvider).charges(f.id, userId: key.$2)).items;
}, retry: noRetry);

/// GET /funds/{id}/holds.
final fundHoldsProvider = FutureProvider.family<List<FundHold>, String>((ref, clubId) async {
  if (!await clubLive(ref)) return const [];
  final f = await _fund(ref, clubId);
  return ref.watch(fundRepositoryProvider).holds(f.id);
}, retry: noRetry);

/// GET /clubs/{id}/finance-policy.
final financePolicyProvider = FutureProvider.family<FinancePolicy, String>((ref, clubId) async {
  if (!await clubLive(ref)) return FundPreview.policy;
  return ref.watch(fundRepositoryProvider).policy(clubId);
}, retry: noRetry);

/// GET /funds/{id}/topup-suggestions. null = preview (the screen keeps its CANON tiles).
final topupSuggestionsProvider = FutureProvider.family<TopupSuggestions?, String>((ref, clubId) async {
  if (!await clubLive(ref)) return null;
  final f = await _fund(ref, clubId);
  return ref.watch(fundRepositoryProvider).topupSuggestions(f.id);
}, retry: noRetry);

/// GET /journal-entries/{id}.
final journalEntryProvider = FutureProvider.family<JournalEntry, String>((ref, entryId) => ref.watch(fundRepositoryProvider).entry(entryId), retry: noRetry);

/// GET /expense-requests/{id} (approval progress, approver flow, available after paying).
final expenseDetailProvider = FutureProvider.family<Expense, String>((ref, id) => ref.watch(fundRepositoryProvider).expense(id), retry: noRetry);

/// Unmatched bank transactions (reconciliation queue). Empty in preview.
final unmatchedQueueProvider = FutureProvider.family<List<BankTransaction>, String>((ref, clubId) async {
  if (!await clubLive(ref)) return const [];
  final f = await _fund(ref, clubId);
  if (!f.caps.confirmPayments) return const [];
  return (await ref.watch(fundRepositoryProvider).bankTransactions(f.id)).items;
}, retry: noRetry);

// ───────────────────────────────────────────────────────────── ledger (cursor paged)

class LedgerState {
  const LedgerState({this.rows = const [], this.nextCursor, this.loadingMore = false, this.mock = false});
  final List<LedgerRow> rows;
  final String? nextCursor;
  final bool loadingMore;

  /// Preview: the screen renders FundMock.ledger instead.
  final bool mock;
  bool get hasMore => nextCursor != null;
}

typedef LedgerKey = (String clubId, String type);

class LedgerNotifier extends AsyncNotifier<LedgerState> {
  LedgerNotifier(this.key);
  final LedgerKey key;

  @override
  Future<LedgerState> build() async {
    if (!await clubLive(ref)) return const LedgerState(mock: true);
    final f = await _fund(ref, key.$1);
    final page = await ref.watch(fundRepositoryProvider).ledger(f.id, type: key.$2);
    return LedgerState(rows: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.hasMore || cur.loadingMore) return;
    state = AsyncData(LedgerState(rows: cur.rows, nextCursor: cur.nextCursor, loadingMore: true));
    try {
      final f = await ref.read(fundOverviewProvider(key.$1).future);
      final page = await ref.read(fundRepositoryProvider).ledger(f.id, type: key.$2, cursor: cur.nextCursor);
      state = AsyncData(LedgerState(rows: [...cur.rows, ...page.items], nextCursor: page.nextCursor));
    } catch (e) {
      state = AsyncData(LedgerState(rows: cur.rows, nextCursor: cur.nextCursor));
      rethrow;
    }
  }
}

final fundLedgerStateProvider = AsyncNotifierProvider.family<LedgerNotifier, LedgerState, LedgerKey>(LedgerNotifier.new, retry: noRetry);

/// Rows grouped by local calendar day, newest day first (rows arrive newest first).
List<(DateTime day, List<LedgerRow> rows)> groupLedgerByDay(List<LedgerRow> rows) {
  final out = <(DateTime, List<LedgerRow>)>[];
  for (final r in rows) {
    final d = DateTime(r.occurredAt.year, r.occurredAt.month, r.occurredAt.day);
    if (out.isNotEmpty && out.last.$1 == d) {
      out.last.$2.add(r);
    } else {
      out.add((d, [r]));
    }
  }
  return out;
}

// ───────────────────────────────────────────────────────────── expenses (approvals centre)

/// Tabs of the approvals centre → the statuses they list.
enum ExpenseTab {
  pending(['pending']),
  approved(['approved']),
  history(['paid', 'rejected', 'cancelled', 'draft']);

  const ExpenseTab(this.statuses);
  final List<String> statuses;
}

/// One list per tab (statuses merged, newest first). null = preview.
final expenseListProvider = FutureProvider.family<List<Expense>?, (String clubId, ExpenseTab tab)>((ref, key) async {
  if (!await clubLive(ref)) return null;
  final f = await _fund(ref, key.$1);
  final repo = ref.watch(fundRepositoryProvider);
  final pages = await Future.wait([for (final s in key.$2.statuses) repo.expenses(f.id, status: s, limit: 50)]);
  final all = [for (final p in pages) ...p.items]..sort((a, b) => (b.submittedAt ?? b.createdAt).compareTo(a.submittedAt ?? a.createdAt));
  return all;
}, retry: noRetry);

// ───────────────────────────────────────────────────────────── top-up polling

/// Polls GET /payment-intents/{id} every [interval] until the intent is paid / mismatch / expired / cancelled
/// (there is no SSE endpoint yet). Survives transient errors; [stop] when the screen closes.
class PaymentIntentPoller {
  PaymentIntentPoller({required this.fetch, required this.onUpdate, this.interval = const Duration(seconds: 3)});
  final Future<PaymentIntent> Function(String id) fetch;
  final void Function(PaymentIntent intent) onUpdate;
  final Duration interval;
  Timer? _timer;
  bool _inFlight = false;
  String? _id;

  bool get running => _timer != null;

  void start(String intentId) {
    stop();
    _id = intentId;
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  Future<void> _tick() async {
    final id = _id;
    if (id == null || _inFlight) return;
    _inFlight = true;
    try {
      final pi = await fetch(id);
      if (_id != id) return;
      onUpdate(pi);
      if (pi.terminal) stop();
    } catch (_) {
      // Network blips: keep polling; the countdown still tells the user how long the code is valid.
    } finally {
      _inFlight = false;
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _id = null;
  }
}

// ───────────────────────────────────────────────────────────── commands

/// Mutations used by the fund screens (API mode only); each refreshes the queries it affects.
class FundActions {
  FundActions(this._ref);
  final Ref _ref;

  FundRepository get _repo => _ref.read(fundRepositoryProvider);

  Future<FundOverview> _overview(String clubId) => _ref.read(fundOverviewProvider(clubId).future);

  /// Overview + everything keyed on it (summary, ledger, debts, holds, expense lists…).
  void refresh(String clubId) => _ref.invalidate(fundOverviewProvider(clubId));

  void _refreshExpenses(String clubId, [String? expenseId]) {
    for (final t in ExpenseTab.values) {
      _ref.invalidate(expenseListProvider((clubId, t)));
    }
    if (expenseId != null) _ref.invalidate(expenseDetailProvider(expenseId));
  }

  // top-up
  Future<PaymentIntent> createIntent(String clubId, {required int amount, Map<String, int> allocations = const {}, required String idempotencyKey}) async {
    final f = await _overview(clubId);
    return _repo.createIntent(f.id, amount: amount, allocations: allocations, idempotencyKey: idempotencyKey);
  }

  Future<PaymentIntent> intent(String id) => _repo.intent(id);

  Future<PaymentIntent> cancelIntent(String id) => _repo.cancelIntent(id);

  // expenses
  /// Creates a draft (or sends it). An existing draft is PATCHed then submitted.
  Future<Expense> saveExpense(String clubId, ExpenseDraft draft, {String? draftId, required bool submit, required String idempotencyKey}) async {
    Expense out;
    if (draftId == null) {
      final f = await _overview(clubId);
      out = await _repo.createExpense(f.id, draft, submit: submit, idempotencyKey: idempotencyKey);
    } else {
      out = await _repo.patchExpense(draftId, draft);
      if (submit) out = await _repo.submitExpense(draftId);
    }
    _refreshExpenses(clubId, out.id);
    if (submit) refresh(clubId);
    return out;
  }

  Future<Expense> approve(String clubId, String id, {String? stepUpToken, required String idempotencyKey}) async {
    final e = await _repo.approveExpense(id, stepUpToken: stepUpToken, idempotencyKey: idempotencyKey);
    _refreshExpenses(clubId, id);
    refresh(clubId);
    return e;
  }

  Future<Expense> reject(String clubId, String id, {required String reasonCode, String? note}) async {
    final e = await _repo.rejectExpense(id, reasonCode: reasonCode, note: note);
    _refreshExpenses(clubId, id);
    refresh(clubId);
    return e;
  }

  Future<Expense> markPaid(String clubId, String id, {required String receiptMediaId, int? amount, String? stepUpToken, required String idempotencyKey}) async {
    final e = await _repo.markPaid(
      id,
      receiptMediaId: receiptMediaId,
      amount: amount,
      paidAt: DateTime.now(),
      stepUpToken: stepUpToken,
      idempotencyKey: idempotencyKey,
    );
    _refreshExpenses(clubId, id);
    refresh(clubId);
    return e;
  }

  Future<Expense> submit(String clubId, String id) async {
    final e = await _repo.submitExpense(id);
    _refreshExpenses(clubId, id);
    refresh(clubId);
    return e;
  }

  Future<Expense> cancelExpense(String clubId, String id) async {
    final e = await _repo.cancelExpense(id);
    _refreshExpenses(clubId, id);
    refresh(clubId);
    return e;
  }

  Future<Expense> copyExpense(String clubId, String id) async {
    final e = await _repo.copyExpense(id);
    _refreshExpenses(clubId, id);
    return e;
  }

  // debts
  Future<RemindResult> remind(String clubId, List<String> userIds) async {
    final f = await _overview(clubId);
    return _repo.remind(f.id, userIds);
  }

  Future<GracePeriod> grantGrace(String clubId, String memberId, {String? note, String? stepUpToken, required String idempotencyKey}) async {
    final g = await _repo.grantGrace(clubId, memberId, commit: true, note: note, stepUpToken: stepUpToken, idempotencyKey: idempotencyKey);
    refresh(clubId);
    return g;
  }

  Future<GracePeriod> cancelGrace(String clubId, String graceId) async {
    final g = await _repo.cancelGrace(graceId);
    refresh(clubId);
    return g;
  }

  Future<FundCharge> waive(String clubId, String chargeId, {int? amount, required String reason, String? stepUpToken, required String idempotencyKey}) async {
    final c = await _repo.waive(chargeId, amount: amount, reason: reason, stepUpToken: stepUpToken, idempotencyKey: idempotencyKey);
    refresh(clubId);
    return c;
  }

  // reconciliation
  Future<void> assignTransaction(String clubId, String txnId, {String? userId, bool incomeOther = false, required String note, String? stepUpToken}) async {
    await _repo.assignTransaction(txnId, userId: userId, incomeOther: incomeOther, note: note, stepUpToken: stepUpToken);
    refresh(clubId);
  }

  Future<void> ignoreTransaction(String clubId, String txnId, {required String reason, String? stepUpToken}) async {
    await _repo.ignoreTransaction(txnId, reason: reason, stepUpToken: stepUpToken);
    refresh(clubId);
  }

  Future<void> reverseEntry(String clubId, String entryId, {required String reason, String? stepUpToken}) async {
    await _repo.reverseEntry(entryId, reason: reason, stepUpToken: stepUpToken);
    _ref.invalidate(journalEntryProvider(entryId));
    refresh(clubId);
  }

  // session settlement (F05 UC-05-10)
  Future<Settlement> settleSession(String clubId, String sessionId, {int? version, String? stepUpToken, required String idempotencyKey}) async {
    final s = await _repo.settleSession(sessionId, version: version, stepUpToken: stepUpToken, idempotencyKey: idempotencyKey);
    refresh(clubId);
    return s;
  }

  // chairman settings
  Future<BankAccountResult> linkBank(
    String clubId, {
    required String bankCode,
    required String accountNo,
    required String accountHolder,
    String? transferPrefix,
    String? stepUpToken,
  }) async {
    final r = await _repo.linkBankAccount(
      clubId,
      bankCode: bankCode,
      accountNo: accountNo,
      accountHolder: accountHolder,
      transferPrefix: transferPrefix,
      stepUpToken: stepUpToken,
    );
    refresh(clubId);
    return r;
  }

  Future<void> setOpeningBalance(String clubId, {required int amount, String? note, String? stepUpToken}) async {
    final f = await _overview(clubId);
    await _repo.setOpeningBalance(f.id, amount: amount, note: note, stepUpToken: stepUpToken);
    refresh(clubId);
  }

  Future<FinancePolicy> updatePolicy(String clubId, Map<String, dynamic> body, {String? stepUpToken}) async {
    final p = await _repo.updatePolicy(clubId, body, stepUpToken: stepUpToken);
    _ref.invalidate(financePolicyProvider(clubId));
    refresh(clubId);
    return p;
  }
}

final fundActionsProvider = Provider<FundActions>(FundActions.new);
