// JSON fixtures for the fund (F08) tests, shaped like badmintonhub-be/openapi.json (FundOverviewOut, LedgerRowOut…).
import '../sessions/harness.dart' show iso;

const clubId = 'c1';
const fundId = 'f1';

Map<String, dynamic> capsJson({bool all = false, Map<String, bool> set = const {}}) => {
  for (final k in [
    'topup',
    'create_expense',
    'approve_expense',
    'pay_expense',
    'confirm_payments',
    'grant_grace',
    'waive',
    'refund',
    'reverse',
    'update_account',
    'update_policy',
    'view_debts',
  ])
    k: set[k] ?? (all || k == 'topup' || k == 'create_expense'),
};

Map<String, dynamic> overviewJson({
  bool linked = true,
  Map<String, dynamic>? caps,
  Map<String, dynamic>? pending,
  Map<String, dynamic>? unmatched,
  int balance = 3450000,
  int available = 2780000,
  int held = 670000,
  Map<String, dynamic> me = const {'credit': 0, 'debt': 0, 'open_charges': 0, 'standing': 'good'},
  bool openingSet = true,
}) => {
  'id': fundId,
  'club_id': clubId,
  'balance': balance,
  'available': available,
  'held': held,
  'bank_linked': linked,
  'bank': linked ? {'bank_code': 'ICB', 'bank_name': 'VietinBank', 'account_holder': 'CLB TEST Q1', 'account_masked': '•••• 8012', 'account_no': null} : null,
  'caps': caps ?? capsJson(),
  'dues': {'period': '2026-11', 'paid': 19, 'total': 24},
  'last_reconciled_at': iso(DateTime.now().subtract(const Duration(minutes: 5))),
  'me': me,
  'monthly_dues': 150000,
  'opening_balance_set': openingSet,
  'pending_approvals': pending,
  'reconcile_delayed': false,
  'transfer_prefix': 'SMQ7',
  'unmatched': unmatched,
  'webhook_enabled': true,
};

Map<String, dynamic> summaryJson() => {
  'months': [
    for (var m = 6; m <= 11; m++)
      {'period': '2026-${m.toString().padLeft(2, '0')}', 'income': 3000000 + m * 10000, 'expense': 2500000, 'net': 500000 + m * 10000},
  ],
  'categories': [
    {'category': 'court', 'amount': 1040000},
    {'category': 'shuttle', 'amount': 360000},
  ],
};

Map<String, dynamic> ledgerRowJson({
  String id = 'e1',
  String kind = 'topup',
  int amount = 150000,
  DateTime? at,
  bool reversed = false,
  bool receipt = false,
  String title = 'Thu Hà nạp quỹ',
}) => {
  'id': id,
  'kind': kind,
  'title': title,
  'amount': amount,
  'occurred_at': iso(at ?? DateTime.now()),
  'has_receipt': receipt,
  'reversed': reversed,
  'reverses_id': null,
  'recorded_by': null,
  'ref_id': null,
  'ref_label': 'SMQ7 R4M8TD',
  'ref_type': 'payment_intent',
  'user_id': 'u-th',
  'user_name': 'Thu Hà',
};

Map<String, dynamic> chargeJson({String id = 'ch1', String title = 'Quỹ tháng 11', int outstanding = 150000, bool overdue = false, String userId = 'u-me'}) => {
  'id': id,
  'kind': 'monthly_dues',
  'title': title,
  'amount': outstanding,
  'outstanding': outstanding,
  'paid_amount': 0,
  'waived_amount': 0,
  'status': 'open',
  'due_date': '2026-11-25',
  'overdue': overdue,
  'period': '2026-11',
  'session_id': null,
  'user_id': userId,
  'created_at': iso(DateTime.now()),
};

Map<String, dynamic> intentJson({String id = 'pi1', String status = 'pending', int amount = 150000, int? paid, Duration ttl = const Duration(minutes: 15)}) => {
  'id': id,
  'fund_id': fundId,
  'user_id': 'u-me',
  'status': status,
  'amount': amount,
  'allocations': {'ch1': amount},
  'code': 'K7P2QX',
  'transfer_content': 'SMQ7 K7P2QX',
  'qr': '00020101021238570010A00000072701270006970415011310882246801202QRIBFTTA53037045406150000',
  'transfer': {
    'bank_code': 'ICB',
    'bank_name': 'VietinBank',
    'account_no': '108822468012',
    'account_holder': 'CLB TEST Q1',
    'amount': amount,
    'content': 'SMQ7 K7P2QX',
  },
  'created_at': iso(DateTime.now()),
  'expires_at': iso(DateTime.now().add(ttl)),
  'paid_amount': paid,
  'paid_at': status == 'paid' ? iso(DateTime.now()) : null,
  'paid_late': false,
  'cancelled_at': null,
  'proof_media_id': null,
};

Map<String, dynamic> expenseJson({
  String id = 'x1',
  String status = 'pending',
  int amount = 1240000,
  bool canApprove = true,
  String requester = 'u-tk',
  int required = 1,
  int done = 0,
  List<Map<String, dynamic>> approvals = const [],
  List<Map<String, dynamic>> flow = const [],
}) => {
  'id': id,
  'fund_id': fundId,
  'code': 'EXP-1042',
  'title': 'Mua 2 hộp cầu Yonex AS40',
  'amount': amount,
  'category': 'shuttle',
  'status': status,
  'description': null,
  'payout_mode': 'direct_payee',
  'beneficiary': {'name': 'VNB Sports Q7', 'bank_code': 'VCB', 'bank_name': 'Vietcombank', 'account_masked': '•••• 3391'},
  'approvals_done': done,
  'required_approvals': required,
  'can_approve': canApprove,
  'receipt_media_ids': <String>[],
  'reject_reason_code': null,
  'session_id': null,
  'submitted_at': iso(DateTime.now()),
  'decided_at': null,
  'paid_at': null,
  'paid_by': null,
  'paid_entry_id': null,
  'payout_receipt_media_id': null,
  'copied_from_id': null,
  'created_at': iso(DateTime.now()),
  'requested_by': {'user_id': requester, 'name': 'Tuấn Kiệt'},
  'approvals': approvals,
  'approver_flow': flow,
  'available': 2780000,
  'available_after': 2780000 - amount,
};

Map<String, dynamic> debtRowJson({String userId = 'u-qa', String memberId = 'm-qa', int debt = 350000, Map<String, dynamic>? grace}) => {
  'user_id': userId,
  'member_id': memberId,
  'name': 'Lê Quốc Anh',
  'debt': debt,
  'open_charges': 3,
  'overdue': true,
  'oldest_due': '2026-10-25',
  'standing': 'restricted',
  'grace': grace,
  'left_club': false,
};

Map<String, dynamic> policyJson() => {
  'monthly_dues': 150000,
  'dues_day_of_month': 1,
  'dues_due_day': 25,
  'dual_approval_threshold': 2000000,
  'creator_cannot_approve': true,
  'expense_pending_ttl_days': 7,
  'grace_days': 7,
  'restrict_debt_over': 300000,
  'restrict_after_months_overdue': 1,
  'feed_blocked_when_restricted': false,
  'cancel_free_hours': 4,
};

Map<String, dynamic> page(List<Map<String, dynamic>> items, {String? next}) => {'items': items, 'next_cursor': next};
