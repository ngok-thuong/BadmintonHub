// View models + hand-written JSON mapping for the club fund (F08). Shapes follow badmintonhub-be/openapi.json
// (FundOverviewOut, LedgerRowOut, PaymentIntentOut, ExpenseDetailOut, DebtRowOut…). Money is integer VND.
// Screens only see these types; fund_providers.dart fills them from the API (signed in) or the mock (preview).

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _i(Object? v, [int or = 0]) => v is num ? v.toInt() : or;
int? _in(Object? v) => v is num ? v.toInt() : null;
bool _b(Object? v, [bool or = false]) => v is bool ? v : or;
DateTime? _dt(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
Map<String, dynamic>? _mn(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;
List<Map<String, dynamic>> _list(Object? v) => [for (final e in (v is List ? v : const [])) _m(e)];
List<String> _strs(Object? v) => [for (final e in (v is List ? v : const [])) '$e'];
Map<String, int> _intMap(Object? v) => {for (final e in _m(v).entries) e.key: _i(e.value)};

/// A cursor page (`Page_*`).
class FundPage<T> {
  const FundPage(this.items, this.nextCursor);
  final List<T> items;
  final String? nextCursor;
  bool get hasMore => nextCursor != null;

  static FundPage<T> parse<T>(Object? d, T Function(Map<String, dynamic>) f) =>
      FundPage([for (final j in _list(_m(d)['items'])) f(j)], _s(_m(d)['next_cursor']));
}

// ───────────────────────────────────────────────────────────── overview

/// What the signed-in member may do on this fund (FundCapsOut). The UI hides buttons it does not allow.
class FundCaps {
  const FundCaps({
    this.topup = false,
    this.createExpense = false,
    this.approveExpense = false,
    this.payExpense = false,
    this.confirmPayments = false,
    this.grantGrace = false,
    this.waive = false,
    this.refund = false,
    this.reverse = false,
    this.updateAccount = false,
    this.updatePolicy = false,
    this.viewDebts = false,
    this.remind = false,
  });
  final bool topup,
      createExpense,
      approveExpense,
      payExpense,
      confirmPayments,
      grantGrace,
      waive,
      refund,
      reverse,
      updateAccount,
      updatePolicy,
      viewDebts,
      remind;

  /// Preview (signed out): every button visible, like the prototype.
  static const all = FundCaps(
    topup: true,
    createExpense: true,
    approveExpense: true,
    payExpense: true,
    confirmPayments: true,
    grantGrace: true,
    waive: true,
    refund: true,
    reverse: true,
    updateAccount: true,
    updatePolicy: true,
    viewDebts: true,
    remind: true,
  );

  factory FundCaps.fromJson(Map<String, dynamic> j) => FundCaps(
    topup: _b(j['topup']),
    createExpense: _b(j['create_expense']),
    approveExpense: _b(j['approve_expense']),
    payExpense: _b(j['pay_expense']),
    confirmPayments: _b(j['confirm_payments']),
    grantGrace: _b(j['grant_grace']),
    waive: _b(j['waive']),
    refund: _b(j['refund']),
    reverse: _b(j['reverse']),
    updateAccount: _b(j['update_account']),
    updatePolicy: _b(j['update_policy']),
    viewDebts: _b(j['view_debts']),
    remind: _b(j['remind']),
  );

  bool get handlesExpenses => approveExpense || payExpense;
}

class FundBank {
  const FundBank({required this.bankCode, required this.bankName, required this.accountHolder, required this.accountMasked, this.accountNo});
  final String bankCode;
  final String? bankName;
  final String accountHolder, accountMasked;
  final String? accountNo;

  String get label => bankName ?? bankCode;

  /// "VietinBank •••• 8012".
  String get masked => '$label $accountMasked';

  factory FundBank.fromJson(Map<String, dynamic> j) => FundBank(
    bankCode: _s(j['bank_code']) ?? '',
    bankName: _s(j['bank_name']),
    accountHolder: _s(j['account_holder']) ?? '',
    accountMasked: _s(j['account_masked']) ?? '',
    accountNo: _s(j['account_no']),
  );
}

class CountAmount {
  const CountAmount(this.count, this.amount);
  final int count, amount;
  static CountAmount? fromJson(Object? v) {
    final j = _mn(v);
    if (j == null) return null;
    final c = CountAmount(_i(j['count']), _i(j['amount']));
    return c.count > 0 ? c : null;
  }
}

class DuesProgress {
  const DuesProgress({required this.period, required this.paid, required this.total});
  final String period; // "2026-11"
  final int paid, total;
  double get ratio => total <= 0 ? 0 : (paid / total).clamp(0, 1).toDouble();
  int get month => periodMonth(period);
}

/// "2026-11" → 11 (0 when unparsable).
int periodMonth(String period) => int.tryParse(period.split('-').last) ?? 0;

/// "2026-11" → 2026.
int periodYear(String period) => int.tryParse(period.split('-').first) ?? 0;

class MyFund {
  const MyFund({this.credit = 0, this.debt = 0, this.openCharges = 0, this.standing});
  final int credit, debt, openCharges;
  final String? standing; // good | restricted
  bool get restricted => standing == 'restricted';
}

class FundOverview {
  const FundOverview({
    required this.id,
    required this.clubId,
    required this.balance,
    required this.available,
    required this.held,
    required this.bankLinked,
    required this.caps,
    required this.me,
    required this.monthlyDues,
    this.bank,
    this.dues,
    this.lastReconciledAt,
    this.openingBalanceSet = true,
    this.pendingApprovals,
    this.unmatched,
    this.reconcileDelayed = false,
    this.transferPrefix = '',
    this.webhookEnabled = false,
  });
  final String id, clubId;
  final int balance, available, held, monthlyDues;
  final bool bankLinked, openingBalanceSet, reconcileDelayed, webhookEnabled;
  final FundCaps caps;
  final MyFund me;
  final FundBank? bank;
  final DuesProgress? dues;
  final DateTime? lastReconciledAt;
  final CountAmount? pendingApprovals, unmatched;
  final String transferPrefix;

  factory FundOverview.fromJson(Map<String, dynamic> j) {
    final me = _m(j['me']);
    final dues = _mn(j['dues']);
    return FundOverview(
      id: _s(j['id']) ?? '',
      clubId: _s(j['club_id']) ?? '',
      balance: _i(j['balance']),
      available: _i(j['available']),
      held: _i(j['held']),
      bankLinked: _b(j['bank_linked']),
      caps: FundCaps.fromJson(_m(j['caps'])),
      me: MyFund(credit: _i(me['credit']), debt: _i(me['debt']), openCharges: _i(me['open_charges']), standing: _s(me['standing'])),
      monthlyDues: _i(j['monthly_dues']),
      bank: _mn(j['bank']) == null ? null : FundBank.fromJson(_m(j['bank'])),
      dues: dues == null ? null : DuesProgress(period: _s(dues['period']) ?? '', paid: _i(dues['paid']), total: _i(dues['total'])),
      lastReconciledAt: _dt(j['last_reconciled_at']),
      openingBalanceSet: _b(j['opening_balance_set'], true),
      pendingApprovals: CountAmount.fromJson(j['pending_approvals']),
      unmatched: CountAmount.fromJson(j['unmatched']),
      reconcileDelayed: _b(j['reconcile_delayed']),
      transferPrefix: _s(j['transfer_prefix']) ?? '',
      webhookEnabled: _b(j['webhook_enabled']),
    );
  }
}

// ───────────────────────────────────────────────────────────── summary

class MonthSummary {
  const MonthSummary({required this.period, required this.income, required this.expense, required this.net});
  final String period;
  final int income, expense, net;
  factory MonthSummary.fromJson(Map<String, dynamic> j) =>
      MonthSummary(period: _s(j['period']) ?? '', income: _i(j['income']), expense: _i(j['expense']), net: _i(j['net'], _i(j['income']) - _i(j['expense'])));
}

class CategoryAmount {
  const CategoryAmount(this.category, this.amount);
  final String category; // court | shuttle | water | other
  final int amount;
}

class FundSummary {
  const FundSummary({required this.months, required this.categories});
  final List<MonthSummary> months;
  final List<CategoryAmount> categories;
  factory FundSummary.fromJson(Map<String, dynamic> j) => FundSummary(
    months: [for (final m in _list(j['months'])) MonthSummary.fromJson(m)],
    categories: [for (final c in _list(j['categories'])) CategoryAmount(_s(c['category']) ?? 'other', _i(c['amount']))],
  );
}

// ───────────────────────────────────────────────────────────── ledger

/// `LedgerRowOut.kind`.
abstract final class EntryKind {
  static const income = {'opening_balance', 'topup'};
  static const out = {'expense_payout', 'refund'};
}

class LedgerRow {
  const LedgerRow({
    required this.id,
    required this.kind,
    required this.title,
    required this.amount,
    required this.occurredAt,
    this.hasReceipt = false,
    this.reversed = false,
    this.reversesId,
    this.recordedBy,
    this.refId,
    this.refLabel,
    this.refType,
    this.userId,
    this.userName,
    this.category,
  });
  final String id, kind, title;

  /// Signed: + money into the club account, − money out (server sign).
  final int amount;
  final DateTime occurredAt;
  final bool hasReceipt, reversed;
  final String? reversesId, recordedBy, refId, refLabel, refType, userId, userName;

  /// Expense category of a payout (court / shuttle / water / other), for the icon.
  final String? category;

  factory LedgerRow.fromJson(Map<String, dynamic> j) => LedgerRow(
    id: _s(j['id']) ?? '',
    kind: _s(j['kind']) ?? 'adjust',
    title: _s(j['title']) ?? '',
    amount: _i(j['amount']),
    occurredAt: _dt(j['occurred_at']) ?? DateTime.now(),
    hasReceipt: _b(j['has_receipt']),
    reversed: _b(j['reversed']),
    reversesId: _s(j['reverses_id']),
    recordedBy: _s(j['recorded_by']),
    refId: _s(j['ref_id']),
    refLabel: _s(j['ref_label']),
    refType: _s(j['ref_type']),
    userId: _s(j['user_id']),
    userName: _s(j['user_name']),
    category: _s(j['category']),
  );
}

class Posting {
  const Posting({required this.accountType, required this.amount, this.category, this.userName});
  final String accountType;
  final int amount;
  final String? category, userName;
}

class JournalEntry {
  const JournalEntry({required this.row, required this.postings, this.memo, this.receiptMediaIds = const [], this.reversedById});
  final LedgerRow row;
  final List<Posting> postings;
  final String? memo, reversedById;
  final List<String> receiptMediaIds;

  /// Reversals and already reversed entries cannot be reversed again (ENTRY_ALREADY_REVERSED / ENTRY_NOT_REVERSIBLE).
  bool get reversible => !row.reversed && row.kind != 'reversal' && row.kind != 'opening_balance';

  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
    row: LedgerRow.fromJson(j),
    postings: [
      for (final p in _list(j['postings']))
        Posting(accountType: _s(p['account_type']) ?? '', amount: _i(p['amount']), category: _s(p['category']), userName: _s(p['user_name'])),
    ],
    memo: _s(j['memo']),
    receiptMediaIds: _strs(j['receipt_media_ids']),
    reversedById: _s(j['reversed_by_id']),
  );
}

class FundHold {
  const FundHold({required this.id, required this.label, required this.amount, required this.createdAt, this.reason, this.sessionId, this.expenseRequestId});
  final String id, label;
  final int amount;
  final DateTime createdAt;
  final String? reason, sessionId, expenseRequestId;
  factory FundHold.fromJson(Map<String, dynamic> j) => FundHold(
    id: _s(j['id']) ?? '',
    label: _s(j['label']) ?? '',
    amount: _i(j['amount']),
    createdAt: _dt(j['created_at']) ?? DateTime.now(),
    reason: _s(j['reason']),
    sessionId: _s(j['session_id']),
    expenseRequestId: _s(j['expense_request_id']),
  );
}

// ───────────────────────────────────────────────────────────── charges / debts

class FundCharge {
  const FundCharge({
    required this.id,
    required this.kind,
    required this.title,
    required this.amount,
    required this.outstanding,
    required this.status,
    required this.dueDate,
    required this.userId,
    this.paidAmount = 0,
    this.waivedAmount = 0,
    this.overdue = false,
    this.period,
    this.sessionId,
  });
  final String id, kind, title, status, userId;
  final int amount, outstanding, paidAmount, waivedAmount;
  final DateTime dueDate;
  final bool overdue;
  final String? period, sessionId;

  bool get open => status == 'open' || status == 'partially_paid';

  factory FundCharge.fromJson(Map<String, dynamic> j) => FundCharge(
    id: _s(j['id']) ?? '',
    kind: _s(j['kind']) ?? 'other',
    title: _s(j['title']) ?? '',
    amount: _i(j['amount']),
    outstanding: _i(j['outstanding']),
    status: _s(j['status']) ?? 'open',
    dueDate: _date(j['due_date']) ?? DateTime.now(),
    userId: _s(j['user_id']) ?? '',
    paidAmount: _i(j['paid_amount']),
    waivedAmount: _i(j['waived_amount']),
    overdue: _b(j['overdue']),
    period: _s(j['period']),
    sessionId: _s(j['session_id']),
  );
}

class GraceBrief {
  const GraceBrief({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.coveredAmount,
    required this.guarantorId,
    required this.guarantorName,
  });
  final String id, guarantorId, guarantorName;
  final DateTime startsAt, endsAt;
  final int coveredAmount;
  static GraceBrief? fromJson(Object? v) {
    final j = _mn(v);
    if (j == null) return null;
    return GraceBrief(
      id: _s(j['id']) ?? '',
      startsAt: _dt(j['starts_at']) ?? DateTime.now(),
      endsAt: _dt(j['ends_at']) ?? DateTime.now(),
      coveredAmount: _i(j['covered_amount']),
      guarantorId: _s(j['guarantor_id']) ?? '',
      guarantorName: _s(j['guarantor_name']) ?? '',
    );
  }
}

class DebtRow {
  const DebtRow({
    required this.userId,
    required this.name,
    required this.debt,
    this.memberId,
    this.openCharges = 0,
    this.overdue = false,
    this.oldestDue,
    this.standing,
    this.grace,
    this.leftClub = false,
  });
  final String userId, name;
  final String? memberId, standing;
  final int debt, openCharges;
  final bool overdue, leftClub;
  final DateTime? oldestDue;
  final GraceBrief? grace;
  bool get restricted => standing == 'restricted';

  factory DebtRow.fromJson(Map<String, dynamic> j) => DebtRow(
    userId: _s(j['user_id']) ?? '',
    name: _s(j['name']) ?? '',
    debt: _i(j['debt']),
    memberId: _s(j['member_id']),
    openCharges: _i(j['open_charges']),
    overdue: _b(j['overdue']),
    oldestDue: _date(j['oldest_due']),
    standing: _s(j['standing']),
    grace: GraceBrief.fromJson(j['grace']),
    leftClub: _b(j['left_club']),
  );
}

class MyDebt {
  const MyDebt({required this.charges, this.credit = 0, this.debt = 0, this.overdue = false, this.oldestDue, this.standing, this.grace});
  final List<FundCharge> charges;
  final int credit, debt;
  final bool overdue;
  final DateTime? oldestDue;
  final String? standing;
  final GraceBrief? grace;
  factory MyDebt.fromJson(Map<String, dynamic> j) => MyDebt(
    charges: [for (final c in _list(j['charges'])) FundCharge.fromJson(c)],
    credit: _i(j['credit']),
    debt: _i(j['debt']),
    overdue: _b(j['overdue']),
    oldestDue: _date(j['oldest_due']),
    standing: _s(j['standing']),
    grace: GraceBrief.fromJson(j['grace']),
  );
}

class GracePeriod {
  const GracePeriod({
    required this.id,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.coveredAmount,
    required this.userId,
    this.note,
  });
  final String id, status, userId;
  final DateTime startsAt, endsAt;
  final int coveredAmount;
  final String? note;
  factory GracePeriod.fromJson(Map<String, dynamic> j) => GracePeriod(
    id: _s(j['id']) ?? '',
    status: _s(j['status']) ?? 'active',
    startsAt: _dt(j['starts_at']) ?? DateTime.now(),
    endsAt: _dt(j['ends_at']) ?? DateTime.now(),
    coveredAmount: _i(j['covered_amount']),
    userId: _s(j['user_id']) ?? '',
    note: _s(j['note']),
  );
}

/// POST /funds/{id}/reminders → who got a push, who was skipped (REMINDER_RATE_LIMITED / NO_DEBT).
class RemindResult {
  const RemindResult(this.sent, this.skipped);
  final List<String> sent;
  final List<(String userId, String code)> skipped;
  bool get rateLimited => skipped.any((s) => s.$2 == 'REMINDER_RATE_LIMITED');
  factory RemindResult.fromJson(Map<String, dynamic> j) =>
      RemindResult(_strs(j['sent']), [for (final s in _list(j['skipped'])) (_s(s['user_id']) ?? '', _s(s['code']) ?? '')]);
}

// ───────────────────────────────────────────────────────────── top-up

class TopupSuggestions {
  const TopupSuggestions({
    required this.charges,
    this.credit = 0,
    this.totalDebt = 0,
    this.suggestedAmount,
    this.suggestedAllocations = const {},
    this.minAmount = 10000,
    this.maxAmount = 50000000,
  });
  final List<FundCharge> charges;
  final int credit, totalDebt, minAmount, maxAmount;
  final int? suggestedAmount;
  final Map<String, int> suggestedAllocations;
  factory TopupSuggestions.fromJson(Map<String, dynamic> j) => TopupSuggestions(
    charges: [for (final c in _list(j['charges'])) FundCharge.fromJson(c)],
    credit: _i(j['credit']),
    totalDebt: _i(j['total_debt']),
    suggestedAmount: _in(j['suggested_amount']),
    suggestedAllocations: _intMap(j['suggested_allocations']),
    minAmount: _i(j['min_amount'], 10000),
    maxAmount: _i(j['max_amount'], 50000000),
  );
}

class TransferInfo {
  const TransferInfo({
    required this.bankCode,
    required this.accountNo,
    required this.accountHolder,
    required this.amount,
    required this.content,
    this.bankName,
  });
  final String bankCode, accountNo, accountHolder, content;
  final String? bankName;
  final int amount;
  String get bankLabel => bankName ?? bankCode;

  /// "1088 2246 8012".
  String get accountGrouped =>
      [for (var i = 0; i < accountNo.length; i += 4) accountNo.substring(i, i + 4 > accountNo.length ? accountNo.length : i + 4)].join(' ');
  String get accountMasked => accountNo.length <= 4 ? accountNo : '•••• ${accountNo.substring(accountNo.length - 4)}';
}

/// `pending | paid | expired | cancelled | mismatch`.
class PaymentIntent {
  const PaymentIntent({
    required this.id,
    required this.status,
    required this.amount,
    required this.code,
    required this.transferContent,
    required this.createdAt,
    required this.expiresAt,
    this.allocations = const {},
    this.qr,
    this.transfer,
    this.paidAmount,
    this.paidAt,
    this.paidLate = false,
  });
  final String id, status, code, transferContent;
  final int amount;
  final int? paidAmount;
  final Map<String, int> allocations;
  final String? qr;
  final TransferInfo? transfer;
  final DateTime createdAt, expiresAt;
  final DateTime? paidAt;
  final bool paidLate;

  bool get pending => status == 'pending';

  /// Polling stops here.
  bool get terminal => status == 'paid' || status == 'mismatch' || status == 'expired' || status == 'cancelled';

  factory PaymentIntent.fromJson(Map<String, dynamic> j) {
    final t = _mn(j['transfer']);
    return PaymentIntent(
      id: _s(j['id']) ?? '',
      status: _s(j['status']) ?? 'pending',
      amount: _i(j['amount']),
      code: _s(j['code']) ?? '',
      transferContent: _s(j['transfer_content']) ?? _s(j['code']) ?? '',
      createdAt: _dt(j['created_at']) ?? DateTime.now(),
      expiresAt: _dt(j['expires_at']) ?? DateTime.now().add(const Duration(minutes: 15)),
      allocations: _intMap(j['allocations']),
      qr: _s(j['qr']),
      transfer: t == null
          ? null
          : TransferInfo(
              bankCode: _s(t['bank_code']) ?? '',
              bankName: _s(t['bank_name']),
              accountNo: _s(t['account_no']) ?? '',
              accountHolder: _s(t['account_holder']) ?? '',
              amount: _i(t['amount']),
              content: _s(t['content']) ?? '',
            ),
      paidAmount: _in(j['paid_amount']),
      paidAt: _dt(j['paid_at']),
      paidLate: _b(j['paid_late']),
    );
  }
}

// ───────────────────────────────────────────────────────────── expenses

class FundPerson {
  const FundPerson(this.userId, this.name);
  final String userId, name;
  static FundPerson? fromJson(Object? v) {
    final j = _mn(v);
    return j == null ? null : FundPerson(_s(j['user_id']) ?? '', _s(j['name']) ?? '');
  }
}

class Beneficiary {
  const Beneficiary({required this.name, required this.bankCode, required this.accountMasked, this.bankName});
  final String name, bankCode, accountMasked;
  final String? bankName;
  String get bankLabel => '${bankName ?? bankCode} $accountMasked';
}

class ExpenseApproval {
  const ExpenseApproval({
    required this.approverId,
    required this.name,
    required this.role,
    required this.step,
    required this.decision,
    required this.decidedAt,
    this.note,
    this.reasonCode,
  });
  final String approverId, name, role, decision;
  final int step;
  final DateTime decidedAt;
  final String? note, reasonCode;
}

class Approver {
  const Approver({required this.userId, required this.name, required this.role, this.approvalLimit});
  final String userId, name, role;
  final int? approvalLimit;
}

/// `draft | pending | approved | rejected | cancelled | paid`. List rows (ExpenseOut) leave the detail-only fields empty.
class Expense {
  const Expense({
    required this.id,
    required this.fundId,
    required this.title,
    required this.amount,
    required this.category,
    required this.status,
    required this.requestedBy,
    required this.createdAt,
    this.code,
    this.description,
    this.payoutMode = 'direct_payee',
    this.beneficiary,
    this.approvalsDone = 0,
    this.requiredApprovals = 1,
    this.canApprove = false,
    this.receiptMediaIds = const [],
    this.rejectReasonCode,
    this.sessionId,
    this.submittedAt,
    this.decidedAt,
    this.paidAt,
    this.paidBy,
    this.paidEntryId,
    this.copiedFromId,
    this.approvals = const [],
    this.approverFlow = const [],
    this.available,
    this.availableAfter,
  });
  final String id, fundId, title, category, status, payoutMode;
  final int amount, approvalsDone, requiredApprovals;
  final FundPerson requestedBy;
  final DateTime createdAt;
  final String? code, description, rejectReasonCode, sessionId, paidEntryId, copiedFromId;
  final Beneficiary? beneficiary;
  final bool canApprove;
  final List<String> receiptMediaIds;
  final DateTime? submittedAt, decidedAt, paidAt;
  final FundPerson? paidBy;
  final List<ExpenseApproval> approvals;
  final List<Approver> approverFlow;
  final int? available, availableAfter;

  /// "EXP-1042" (falls back to a short id for drafts without a code yet).
  String get label => code ?? id.substring(0, id.length < 8 ? id.length : 8).toUpperCase();
  bool get dual => requiredApprovals >= 2;

  /// The rejecting approval's note, if any.
  ExpenseApproval? get rejection => approvals.where((a) => a.decision == 'reject').lastOrNull;

  factory Expense.fromJson(Map<String, dynamic> j) {
    final b = _mn(j['beneficiary']);
    return Expense(
      id: _s(j['id']) ?? '',
      fundId: _s(j['fund_id']) ?? '',
      title: _s(j['title']) ?? '',
      amount: _i(j['amount']),
      category: _s(j['category']) ?? 'other',
      status: _s(j['status']) ?? 'draft',
      requestedBy: FundPerson.fromJson(j['requested_by']) ?? const FundPerson('', ''),
      createdAt: _dt(j['created_at']) ?? DateTime.now(),
      code: _s(j['code']),
      description: _s(j['description']),
      payoutMode: _s(j['payout_mode']) ?? 'direct_payee',
      beneficiary: b == null
          ? null
          : Beneficiary(
              name: _s(b['name']) ?? '',
              bankCode: _s(b['bank_code']) ?? '',
              bankName: _s(b['bank_name']),
              accountMasked: _s(b['account_masked']) ?? '',
            ),
      approvalsDone: _i(j['approvals_done']),
      requiredApprovals: _i(j['required_approvals'], 1),
      canApprove: _b(j['can_approve']),
      receiptMediaIds: _strs(j['receipt_media_ids']),
      rejectReasonCode: _s(j['reject_reason_code']),
      sessionId: _s(j['session_id']),
      submittedAt: _dt(j['submitted_at']),
      decidedAt: _dt(j['decided_at']),
      paidAt: _dt(j['paid_at']),
      paidBy: FundPerson.fromJson(j['paid_by']),
      paidEntryId: _s(j['paid_entry_id']),
      copiedFromId: _s(j['copied_from_id']),
      approvals: [
        for (final a in _list(j['approvals']))
          ExpenseApproval(
            approverId: _s(a['approver_id']) ?? '',
            name: _s(a['name']) ?? '',
            role: _s(a['role']) ?? '',
            step: _i(a['step'], 1),
            decision: _s(a['decision']) ?? 'approve',
            decidedAt: _dt(a['decided_at']) ?? DateTime.now(),
            note: _s(a['note']),
            reasonCode: _s(a['reason_code']),
          ),
      ],
      approverFlow: [
        for (final a in _list(j['approver_flow']))
          Approver(userId: _s(a['user_id']) ?? '', name: _s(a['name']) ?? '', role: _s(a['role']) ?? '', approvalLimit: _in(a['approval_limit'])),
      ],
      available: _in(j['available']),
      availableAfter: _in(j['available_after']),
    );
  }
}

/// Body of POST /funds/{id}/expense-requests and PATCH /expense-requests/{id}.
class ExpenseDraft {
  const ExpenseDraft({
    required this.title,
    required this.amount,
    required this.category,
    this.description,
    this.payoutMode = 'direct_payee',
    this.beneficiaryName,
    this.beneficiaryBankCode,
    this.beneficiaryAccountNo,
    this.receiptMediaIds = const [],
    this.sessionId,
  });
  final String title, category, payoutMode;
  final int amount;
  final String? description, beneficiaryName, beneficiaryBankCode, beneficiaryAccountNo, sessionId;
  final List<String> receiptMediaIds;

  bool get hasBeneficiary =>
      (beneficiaryName?.isNotEmpty ?? false) && (beneficiaryBankCode?.isNotEmpty ?? false) && (beneficiaryAccountNo?.isNotEmpty ?? false);

  Map<String, dynamic> toJson({bool? submit}) => {
    'title': title.trim(),
    'amount': amount,
    'category': category,
    'description': (description?.trim().isEmpty ?? true) ? null : description!.trim(),
    'payout_mode': payoutMode,
    'beneficiary': hasBeneficiary
        ? {'name': beneficiaryName!.trim(), 'bank_code': beneficiaryBankCode, 'account_no': beneficiaryAccountNo!.replaceAll(' ', '')}
        : null,
    'receipt_media_ids': receiptMediaIds,
    'session_id': sessionId,
    'submit': ?submit,
  };
}

// ───────────────────────────────────────────────────────────── reconciliation queue

class IntentSuggestion {
  const IntentSuggestion({
    required this.intentId,
    required this.userId,
    required this.amount,
    required this.status,
    required this.transferContent,
    this.userName,
  });
  final String intentId, userId, status, transferContent;
  final String? userName;
  final int amount;
}

class BankTransaction {
  const BankTransaction({
    required this.id,
    required this.amount,
    required this.content,
    required this.bookedAt,
    required this.matchStatus,
    this.direction = 'in',
    this.flags = const [],
    this.suggestions = const [],
    this.userId,
    this.userName,
    this.note,
  });
  final String id, content, matchStatus, direction;
  final int amount;
  final DateTime bookedAt;
  final List<String> flags;
  final List<IntentSuggestion> suggestions;
  final String? userId, userName, note;

  factory BankTransaction.fromJson(Map<String, dynamic> j) => BankTransaction(
    id: _s(j['id']) ?? '',
    amount: _i(j['amount']),
    content: _s(j['content']) ?? '',
    bookedAt: _dt(j['booked_at']) ?? DateTime.now(),
    matchStatus: _s(j['match_status']) ?? 'unmatched',
    direction: _s(j['direction']) ?? 'in',
    flags: _strs(j['flags']),
    suggestions: [
      for (final s in _list(j['suggestions']))
        IntentSuggestion(
          intentId: _s(s['intent_id']) ?? '',
          userId: _s(s['user_id']) ?? '',
          userName: _s(s['user_name']),
          amount: _i(s['amount']),
          status: _s(s['status']) ?? '',
          transferContent: _s(s['transfer_content']) ?? '',
        ),
    ],
    userId: _s(j['user_id']),
    userName: _s(j['user_name']),
    note: _s(j['note']),
  );
}

// ───────────────────────────────────────────────────────────── policy / account / settlement

class FinancePolicy {
  const FinancePolicy({
    this.monthlyDues = 150000,
    this.duesDayOfMonth = 1,
    this.duesDueDay = 25,
    this.dualApprovalThreshold = 2000000,
    this.creatorCannotApprove = true,
    this.expensePendingTtlDays = 7,
    this.graceDays = 7,
    this.restrictDebtOver = 300000,
    this.restrictAfterMonthsOverdue = 1,
    this.feedBlockedWhenRestricted = false,
    this.cancelFreeHours = 4,
  });
  final int monthlyDues,
      duesDayOfMonth,
      duesDueDay,
      dualApprovalThreshold,
      expensePendingTtlDays,
      graceDays,
      restrictDebtOver,
      restrictAfterMonthsOverdue,
      cancelFreeHours;
  final bool creatorCannotApprove, feedBlockedWhenRestricted;

  factory FinancePolicy.fromJson(Map<String, dynamic> j) => FinancePolicy(
    monthlyDues: _i(j['monthly_dues']),
    duesDayOfMonth: _i(j['dues_day_of_month'], 1),
    duesDueDay: _i(j['dues_due_day'], 25),
    dualApprovalThreshold: _i(j['dual_approval_threshold'], 2000000),
    creatorCannotApprove: _b(j['creator_cannot_approve'], true),
    expensePendingTtlDays: _i(j['expense_pending_ttl_days'], 7),
    graceDays: _i(j['grace_days'], 7),
    restrictDebtOver: _i(j['restrict_debt_over']),
    restrictAfterMonthsOverdue: _i(j['restrict_after_months_overdue'], 1),
    feedBlockedWhenRestricted: _b(j['feed_blocked_when_restricted']),
    cancelFreeHours: _i(j['cancel_free_hours'], 4),
  );

  Map<String, dynamic> toJson() => {
    'monthly_dues': monthlyDues,
    'dues_day_of_month': duesDayOfMonth,
    'dues_due_day': duesDueDay,
    'dual_approval_threshold': dualApprovalThreshold,
    'expense_pending_ttl_days': expensePendingTtlDays,
    'grace_days': graceDays,
    'restrict_debt_over': restrictDebtOver,
    'restrict_after_months_overdue': restrictAfterMonthsOverdue,
    'feed_blocked_when_restricted': feedBlockedWhenRestricted,
    'cancel_free_hours': cancelFreeHours,
  };
}

/// PUT /clubs/{id}/fund/bank-account → the refreshed overview + the webhook secret (shown once).
class BankAccountResult {
  const BankAccountResult({required this.fund, this.webhookSecret, this.webhookUrl});
  final FundOverview fund;
  final String? webhookSecret, webhookUrl;
}

class SettledCharge {
  const SettledCharge({
    required this.chargeId,
    required this.userId,
    required this.kind,
    required this.amount,
    required this.outstanding,
    required this.paidFromCredit,
  });
  final String chargeId, userId, kind;
  final int amount, outstanding, paidFromCredit;
}

class Settlement {
  const Settlement({
    required this.sessionId,
    required this.total,
    required this.perHead,
    required this.chargeableCount,
    required this.collected,
    required this.subsidy,
    required this.charges,
    this.status,
  });
  final String sessionId;
  final int total, perHead, chargeableCount, collected, subsidy;
  final List<SettledCharge> charges;
  final String? status;

  /// Members whose fee was fully covered by their prepaid credit.
  int get paidFromCreditCount => charges.where((c) => c.outstanding == 0 && c.paidFromCredit > 0).length;

  factory Settlement.fromJson(Map<String, dynamic> j) => Settlement(
    sessionId: _s(j['session_id']) ?? '',
    total: _i(j['total']),
    perHead: _i(j['per_head']),
    chargeableCount: _i(j['chargeable_count']),
    collected: _i(j['collected']),
    subsidy: _i(j['subsidy']),
    status: _s(j['status']),
    charges: [
      for (final c in _list(j['charges']))
        SettledCharge(
          chargeId: _s(c['charge_id']) ?? '',
          userId: _s(c['user_id']) ?? '',
          kind: _s(c['kind']) ?? 'session_fee',
          amount: _i(c['amount']),
          outstanding: _i(c['outstanding']),
          paidFromCredit: _i(c['paid_from_credit']),
        ),
    ],
  );
}

/// Banks the backend can build a VietQR for (badmintonhub-be app/services/fund/vietqr.py BANKS).
const fundBanks = <(String code, String name)>[
  ('ICB', 'VietinBank'),
  ('VCB', 'Vietcombank'),
  ('BIDV', 'BIDV'),
  ('VBA', 'Agribank'),
  ('TCB', 'Techcombank'),
  ('MB', 'MB Bank'),
  ('ACB', 'ACB'),
  ('VPB', 'VPBank'),
  ('TPB', 'TPBank'),
  ('STB', 'Sacombank'),
  ('HDB', 'HDBank'),
  ('VIB', 'VIB'),
  ('SHB', 'SHB'),
  ('MSB', 'MSB'),
  ('OCB', 'OCB'),
  ('EIB', 'Eximbank'),
  ('LPB', 'LPBank'),
  ('SEAB', 'SeABank'),
];
