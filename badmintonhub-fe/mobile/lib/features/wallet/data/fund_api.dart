// Repository over the authed Dio for the club fund (F08 §7) and session settlement (F05 UC-05-10).
// Contract: badmintonhub-be/openapi.json (tags fund). Every call throws [ApiException] (code + server message;
// fund_errors.dart turns the code into ARB copy).
//
// Sensitive calls take an optional `stepUpToken` → `X-Step-Up-Token`. Without one the backend answers
// 403 STEP_UP_REQUIRED with `details.purpose` (fund.account.update, fund.opening_balance, fund.policy.update,
// fund.payment.confirm, fund.refund, fund.entry.reverse, fund.grace.grant, fund.charge.waive, session.settle,
// expense.approve:<id>, expense.pay:<id>); `runWithStepUp` asks for the OTP and retries with the token.
// Money-moving calls carry an `Idempotency-Key`; callers keep one key per user action so the retry after
// step-up replays the same request.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart' show dioProvider;
import 'fund_models.dart';

String newFundKey() => const Uuid().v4();

Options _h(Map<String, Object?> h) => Options(
  headers: {
    for (final e in h.entries)
      if (e.value != null) e.key: e.value,
  },
);

class FundRepository {
  FundRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() send, T Function(dynamic data) parse) async {
    try {
      final r = await send();
      return parse(r.data);
    } catch (e) {
      throw toApiException(e);
    }
  }

  static Map<String, dynamic> _map(dynamic d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  static List<Map<String, dynamic>> _arr(dynamic d) => [for (final e in (d is List ? d : const [])) _map(e)];

  // ─────────────────────────────────────────────────────────── overview (UC-08-01, UC-08-12)
  Future<FundOverview> overview(String clubId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/fund'), (d) => FundOverview.fromJson(_map(d)));

  Future<FundSummary> summary(String fundId, {int months = 6}) =>
      _call(() => _dio.get<dynamic>('/funds/$fundId/summary', queryParameters: {'months': months}), (d) => FundSummary.fromJson(_map(d)));

  /// [type]: all | in | out | refund. Newest first, cursor paged.
  Future<FundPage<LedgerRow>> ledger(String fundId, {String type = 'all', String? cursor, int limit = 20}) => _call(
    () => _dio.get<dynamic>('/funds/$fundId/ledger', queryParameters: {'type': type, 'limit': limit, 'cursor': ?cursor}),
    (d) => FundPage.parse(d, LedgerRow.fromJson),
  );

  Future<JournalEntry> entry(String entryId) => _call(() => _dio.get<dynamic>('/journal-entries/$entryId'), (d) => JournalEntry.fromJson(_map(d)));

  Future<List<FundHold>> holds(String fundId) => _call(() => _dio.get<dynamic>('/funds/$fundId/holds'), (d) => [for (final j in _arr(d)) FundHold.fromJson(j)]);

  /// Own charges for everyone; other members' need `members.view_debt`.
  Future<FundPage<FundCharge>> charges(String fundId, {String? userId, bool openOnly = true, String? cursor, int limit = 50}) => _call(
    () => _dio.get<dynamic>('/funds/$fundId/charges', queryParameters: {'user_id': ?userId, 'open_only': openOnly, 'limit': limit, 'cursor': ?cursor}),
    (d) => FundPage.parse(d, FundCharge.fromJson),
  );

  // ─────────────────────────────────────────────────────────── top-up (UC-08-02)
  Future<TopupSuggestions> topupSuggestions(String fundId) =>
      _call(() => _dio.get<dynamic>('/funds/$fundId/topup-suggestions'), (d) => TopupSuggestions.fromJson(_map(d)));

  /// POST …/payment-intents. [allocations] charge id → amount; empty = everything goes to prepaid credit.
  Future<PaymentIntent> createIntent(String fundId, {required int amount, Map<String, int> allocations = const {}, required String idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/funds/$fundId/payment-intents',
      data: {'amount': amount, 'allocations': allocations},
      options: _h({'Idempotency-Key': idempotencyKey}),
    ),
    (d) => PaymentIntent.fromJson(_map(d)),
  );

  /// Read on a `topup_received` event / reconnect / expiry (the top-up screen no longer polls).
  Future<PaymentIntent> intent(String intentId) => _call(() => _dio.get<dynamic>('/payment-intents/$intentId'), (d) => PaymentIntent.fromJson(_map(d)));

  Future<PaymentIntent> cancelIntent(String intentId) =>
      _call(() => _dio.post<dynamic>('/payment-intents/$intentId/cancel'), (d) => PaymentIntent.fromJson(_map(d)));

  // ─────────────────────────────────────────────────────────── expenses (UC-08-05…07)
  Future<FundPage<Expense>> expenses(String fundId, {String? status, String? cursor, int limit = 20}) => _call(
    () => _dio.get<dynamic>('/funds/$fundId/expense-requests', queryParameters: {'status': ?status, 'limit': limit, 'cursor': ?cursor}),
    (d) => FundPage.parse(d, Expense.fromJson),
  );

  Future<Expense> expense(String expenseId) => _call(() => _dio.get<dynamic>('/expense-requests/$expenseId'), (d) => Expense.fromJson(_map(d)));

  /// [submit] true sends it for approval straight away; false keeps a draft.
  Future<Expense> createExpense(String fundId, ExpenseDraft draft, {required bool submit, required String idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/funds/$fundId/expense-requests',
      data: draft.toJson(submit: submit),
      options: _h({'Idempotency-Key': idempotencyKey}),
    ),
    (d) => Expense.fromJson(_map(d)),
  );

  Future<Expense> patchExpense(String expenseId, ExpenseDraft draft) =>
      _call(() => _dio.patch<dynamic>('/expense-requests/$expenseId', data: draft.toJson()), (d) => Expense.fromJson(_map(d)));

  Future<Expense> submitExpense(String expenseId) => _call(() => _dio.post<dynamic>('/expense-requests/$expenseId/submit'), (d) => Expense.fromJson(_map(d)));

  Future<Expense> cancelExpense(String expenseId) => _call(() => _dio.post<dynamic>('/expense-requests/$expenseId/cancel'), (d) => Expense.fromJson(_map(d)));

  /// Rejected → a new draft with the same content.
  Future<Expense> copyExpense(String expenseId) => _call(() => _dio.post<dynamic>('/expense-requests/$expenseId/copy'), (d) => Expense.fromJson(_map(d)));

  /// Step-up purpose `expense.approve:<id>`.
  Future<Expense> approveExpense(String expenseId, {String? note, String? stepUpToken, required String idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/expense-requests/$expenseId/approve',
      data: {'note': ?note},
      options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
    ),
    (d) => Expense.fromJson(_map(d)),
  );

  /// [reasonCode]: missing_receipt | amount_mismatch | not_agreed | other.
  Future<Expense> rejectExpense(String expenseId, {required String reasonCode, String? note}) => _call(
    () => _dio.post<dynamic>('/expense-requests/$expenseId/reject', data: {'reason_code': reasonCode, 'note': ?note}),
    (d) => Expense.fromJson(_map(d)),
  );

  /// Step-up purpose `expense.pay:<id>`. [receiptMediaId] is required by BR-08-28.
  Future<Expense> markPaid(
    String expenseId, {
    required String receiptMediaId,
    int? amount,
    DateTime? paidAt,
    String? stepUpToken,
    required String idempotencyKey,
  }) => _call(
    () => _dio.post<dynamic>(
      '/expense-requests/$expenseId/mark-paid',
      data: {'receipt_media_id': receiptMediaId, 'amount': ?amount, 'paid_at': ?paidAt?.toUtc().toIso8601String()},
      options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
    ),
    (d) => Expense.fromJson(_map(d)),
  );

  // ─────────────────────────────────────────────────────────── debts (UC-08-09…11)
  Future<List<DebtRow>> debts(String fundId) => _call(() => _dio.get<dynamic>('/funds/$fundId/debts'), (d) => [for (final j in _arr(d)) DebtRow.fromJson(j)]);

  Future<MyDebt> myDebt(String fundId) => _call(() => _dio.get<dynamic>('/funds/$fundId/debts/me'), (d) => MyDebt.fromJson(_map(d)));

  Future<RemindResult> remind(String fundId, List<String> userIds) =>
      _call(() => _dio.post<dynamic>('/funds/$fundId/reminders', data: {'user_ids': userIds}), (d) => RemindResult.fromJson(_map(d)));

  /// Step-up purpose `fund.grace.grant`; [commit] is the guarantor's own tick (GRACE_COMMIT_REQUIRED without it).
  Future<GracePeriod> grantGrace(String clubId, String memberId, {required bool commit, String? note, String? stepUpToken, required String idempotencyKey}) =>
      _call(
        () => _dio.post<dynamic>(
          '/clubs/$clubId/members/$memberId/grace-periods',
          data: {'commit': commit, 'note': ?note},
          options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
        ),
        (d) => GracePeriod.fromJson(_map(d)),
      );

  Future<GracePeriod> cancelGrace(String graceId) => _call(() => _dio.post<dynamic>('/grace-periods/$graceId/cancel'), (d) => GracePeriod.fromJson(_map(d)));

  /// Step-up purpose `fund.charge.waive`. [amount] null = waive the whole outstanding amount.
  Future<FundCharge> waive(String chargeId, {int? amount, required String reason, String? stepUpToken, required String idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/charges/$chargeId/waive',
      data: {'amount': amount, 'reason': reason},
      options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
    ),
    (d) => FundCharge.fromJson(_map(d)),
  );

  // ─────────────────────────────────────────────────────────── reconciliation (UC-08-03, UC-08-04)
  Future<FundPage<BankTransaction>> bankTransactions(String fundId, {String? matchStatus = 'unmatched', String? cursor, int limit = 20}) => _call(
    () => _dio.get<dynamic>('/funds/$fundId/bank-transactions', queryParameters: {'match_status': ?matchStatus, 'limit': limit, 'cursor': ?cursor}),
    (d) => FundPage.parse(d, BankTransaction.fromJson),
  );

  /// Step-up purpose `fund.payment.confirm`. Either a member ([userId], optional [allocations]) or [incomeOther].
  Future<Map<String, dynamic>> assignTransaction(
    String txnId, {
    String? userId,
    Map<String, int>? allocations,
    bool incomeOther = false,
    required String note,
    String? stepUpToken,
  }) => _call(
    () => _dio.post<dynamic>(
      '/bank-transactions/$txnId/assign',
      data: {'user_id': ?userId, 'allocations': ?allocations, 'income_other': incomeOther, 'note': note},
      options: _h({'X-Step-Up-Token': stepUpToken}),
    ),
    _map,
  );

  /// Step-up purpose `fund.payment.confirm`.
  Future<BankTransaction> ignoreTransaction(String txnId, {required String reason, String? stepUpToken}) => _call(
    () => _dio.post<dynamic>('/bank-transactions/$txnId/ignore', data: {'reason': reason}, options: _h({'X-Step-Up-Token': stepUpToken})),
    (d) => BankTransaction.fromJson(_map(d)),
  );

  // ─────────────────────────────────────────────────────────── corrections (UC-08-13)
  /// Step-up purpose `fund.entry.reverse`.
  Future<Map<String, dynamic>> reverseEntry(String entryId, {required String reason, String? stepUpToken}) =>
      _call(() => _dio.post<dynamic>('/journal-entries/$entryId/reverse', data: {'reason': reason}, options: _h({'X-Step-Up-Token': stepUpToken})), _map);

  /// Step-up purpose `fund.refund`.
  Future<Map<String, dynamic>> refund(
    String fundId, {
    required String userId,
    required int amount,
    required String reason,
    String? receiptMediaId,
    String? stepUpToken,
    required String idempotencyKey,
  }) => _call(
    () => _dio.post<dynamic>(
      '/funds/$fundId/refunds',
      data: {'user_id': userId, 'amount': amount, 'reason': reason, 'receipt_media_id': ?receiptMediaId},
      options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
    ),
    _map,
  );

  // ─────────────────────────────────────────────────────────── chairman settings
  /// Step-up purpose `fund.account.update`. Returns the webhook secret once.
  Future<BankAccountResult> linkBankAccount(
    String clubId, {
    required String bankCode,
    required String accountNo,
    required String accountHolder,
    String? transferPrefix,
    String? stepUpToken,
  }) => _call(
    () => _dio.put<dynamic>(
      '/clubs/$clubId/fund/bank-account',
      data: {'bank_code': bankCode, 'account_no': accountNo.replaceAll(' ', ''), 'account_holder': accountHolder.trim(), 'transfer_prefix': ?transferPrefix},
      options: _h({'X-Step-Up-Token': stepUpToken}),
    ),
    (d) {
      final j = _map(d);
      return BankAccountResult(
        fund: FundOverview.fromJson(_map(j['fund'])),
        webhookSecret: j['webhook_secret'] as String?,
        webhookUrl: j['webhook_url'] as String?,
      );
    },
  );

  /// Step-up purpose `fund.opening_balance`. One time only (OPENING_BALANCE_ALREADY_SET).
  Future<FundOverview> setOpeningBalance(String fundId, {required int amount, String? note, String? stepUpToken}) => _call(
    () => _dio.post<dynamic>('/funds/$fundId/opening-balance', data: {'amount': amount, 'note': ?note}, options: _h({'X-Step-Up-Token': stepUpToken})),
    (d) => FundOverview.fromJson(_map(d)),
  );

  Future<FinancePolicy> policy(String clubId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/finance-policy'), (d) => FinancePolicy.fromJson(_map(d)));

  /// Step-up purpose `fund.policy.update`.
  Future<FinancePolicy> updatePolicy(String clubId, Map<String, dynamic> body, {String? stepUpToken}) => _call(
    () => _dio.put<dynamic>('/clubs/$clubId/finance-policy', data: body, options: _h({'X-Step-Up-Token': stepUpToken})),
    (d) => FinancePolicy.fromJson(_map(d)),
  );

  // ─────────────────────────────────────────────────────────── session settlement (F05 UC-05-10)
  /// Step-up purpose `session.settle`. [version] = the session version we showed (If-Match semantics in the body).
  Future<Settlement> settleSession(String sessionId, {int? version, String? stepUpToken, required String idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/sessions/$sessionId/settle',
      data: {'version': ?version},
      options: _h({'X-Step-Up-Token': stepUpToken, 'Idempotency-Key': idempotencyKey}),
    ),
    (d) => Settlement.fromJson(_map(d)),
  );
}

final fundRepositoryProvider = Provider<FundRepository>((ref) => FundRepository(ref.watch(dioProvider)));
