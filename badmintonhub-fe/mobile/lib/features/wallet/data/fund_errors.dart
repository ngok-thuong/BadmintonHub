// F08 error codes → Vietnamese copy from the ARB (reason + what to do, DESIGN-SYSTEM §11).
// Unknown codes fall back to the server's own Vietnamese `message`.
import '../../../core/format.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_models.dart' show ApiException;

String fundErrorText(AppLocalizations l, Object e) {
  if (e is! ApiException) return l.sessionLoadErrorBody;
  final threshold = e.details['threshold'];
  return switch (e.code) {
    'FUND_BANK_NOT_LINKED' => l.fundErrBankNotLinked,
    'PERMISSION_DENIED' => l.fundErrPermission,
    'PAYMENT_AMOUNT_INVALID' => l.fundErrPaymentAmount,
    'CHARGE_NOT_OPEN' => l.fundErrChargeNotOpen,
    'PAYMENT_INTENT_LIMIT' => l.fundErrIntentLimit,
    'PAYMENT_INTENT_NOT_PENDING' => l.fundErrIntentNotPending,
    'PAYMENT_INTENT_ALREADY_PAID' => l.fundErrIntentPaid,
    'BANK_TXN_ALREADY_MATCHED' => l.fundErrTxnMatched,
    'ALLOCATION_EXCEEDS_AMOUNT' => l.fundErrAllocation,
    'EXPENSE_AMOUNT_INVALID' => l.fundErrExpenseAmount,
    'EXPENSE_APPROVERS_UNAVAILABLE' => l.fundErrApproversUnavailable,
    'MEMBER_RESTRICTED_DEBT' => l.fundErrRestrictedDebt,
    'EXPENSE_NOT_DRAFT' => l.fundErrNotDraft,
    'EXPENSE_NOT_PENDING' => l.fundErrNotPending,
    'EXPENSE_SELF_APPROVAL_FORBIDDEN' => l.approvalsDenySelf,
    'EXPENSE_APPROVER_LIMIT_EXCEEDED' => l.fundErrApproverLimit,
    'EXPENSE_CHAIRMAN_REQUIRED' => l.fundErrChairmanRequired,
    'EXPENSE_DUPLICATE_APPROVER' => l.fundErrDuplicateApprover,
    'EXPENSE_ALREADY_DECIDED' => l.fundErrAlreadyDecided,
    'EXPENSE_NOT_APPROVED' => l.fundErrNotApproved,
    'EXPENSE_NOT_REJECTED' => l.fundErrNotRejected,
    'REJECT_REASON_REQUIRED' => l.fundErrRejectReason,
    'FUND_INSUFFICIENT_AVAILABLE' => l.fundErrInsufficient,
    'EXPENSE_RECEIPT_REQUIRED' || 'REFUND_RECEIPT_REQUIRED' || 'PROOF_REQUIRED' => l.fundErrReceiptRequired,
    'EXPENSE_PAID_AMOUNT_MISMATCH' => l.fundErrPaidMismatch,
    'REMINDER_RATE_LIMITED' => l.fundErrRemindLimited,
    'GRACE_ALREADY_ACTIVE' => l.fundErrGraceActive,
    'GRACE_NOT_ELIGIBLE' => l.fundErrGraceNotEligible,
    'GRACE_COMMIT_REQUIRED' => l.fundErrGraceCommit,
    'GUARANTOR_MUST_BE_CHAIRMAN' => l.fundErrGuarantorChairman,
    'GRACE_NOT_ACTIVE' => l.fundErrGraceNotActive,
    'WAIVER_EXCEEDS_OUTSTANDING' => l.fundErrWaiverExceeds,
    'WAIVER_SELF_FORBIDDEN' => l.fundErrWaiverSelf,
    'SELF_CONFIRM_FORBIDDEN' => l.fundErrSelfConfirm,
    'REFUND_EXCEEDS_CREDIT' => l.fundErrRefundExceeds,
    'ENTRY_ALREADY_REVERSED' => l.fundErrEntryReversed,
    'ENTRY_NOT_REVERSIBLE' => l.fundErrEntryNotReversible,
    'BANK_NOT_SUPPORTED' => l.fundErrBankNotSupported,
    'BANK_ACCOUNT_IN_USE' => l.fundErrBankInUse,
    'OPENING_BALANCE_ALREADY_SET' => l.fundErrOpeningSet,
    'SESSION_NOT_FINISHED' => l.fundErrSessionNotFinished,
    'SESSION_ALREADY_SETTLED' => l.fundErrSessionSettled,
    'SETTLE_CHAIRMAN_REQUIRED' => threshold is num ? l.fundErrSettleChairmanAmount(fmtMoney(threshold.toInt())) : l.fundErrSettleChairman,
    'SESSION_NO_EXPENSES' => l.fundErrSessionNoExpenses,
    'INVALID_CURSOR' => l.fundErrCursor,
    'IDEMPOTENCY_IN_PROGRESS' => l.fundErrInProgress,
    _ => e.message,
  };
}
