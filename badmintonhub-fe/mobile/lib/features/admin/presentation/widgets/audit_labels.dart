// Maps API audit rows (AuditEntry) onto the timeline shapes of the prototype (AuditEvent / AuditDay).
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart' show DateUtils;

import '../../../../core/format.dart';
import '../../../../l10n/l10n.dart';
import '../../data/admin_mock.dart';
import '../../data/admin_models.dart';

AuditType auditTypeOf(AuditEntry e) => switch (e.category) {
  'roles' || 'pro' => AuditType.role,
  'expense' => AuditType.spend,
  'login' => AuditType.login,
  _ => AuditType.member,
};

/// Chip label for an `action` (unknown actions fall back to a neutral label).
String auditActionLabel(AppLocalizations l, String action) => switch (action) {
  'role.grant' => l.auditActionRoleGrant,
  'role.revoke' => l.auditActionRoleRevoke,
  'limit.change' => l.auditTypeLimitChange,
  'scope.change' => l.auditActionScopeChange,
  'member.join' || 'member.invitation.accept' => l.auditActionMemberJoin,
  'member.leave' => l.auditActionMemberLeave,
  'member.remove' => l.auditActionMemberRemove,
  'member.ban' => l.auditActionMemberBan,
  'member.request.approve' => l.auditActionRequestApprove,
  'member.request.reject' => l.auditActionRequestReject,
  'member.invitation.send' => l.auditActionInvitationSend,
  'club.create' => l.auditActionClubCreate,
  'club.update' => l.auditActionClubUpdate,
  // Fund (F08): expense approval flow, charges, grace periods, ledger corrections, reconciliation.
  'expense.approve' => l.auditActionExpenseApprove,
  'expense.reject' => l.auditActionExpenseReject,
  'expense.pay' => l.auditActionExpensePay,
  'expense.cancel' => l.auditActionExpenseCancel,
  'fund.charge.create' => l.auditActionChargeCreate,
  'fund.charge.waive' => l.auditActionChargeWaive,
  'fund.grace.grant' => l.auditActionGraceGrant,
  'fund.grace.cancel' => l.auditActionGraceCancel,
  'fund.grace.expire' => l.auditActionGraceExpire,
  'fund.refund' => l.auditActionRefund,
  'fund.entry.reverse' => l.auditActionEntryReverse,
  'fund.opening_balance' => l.auditActionOpeningBalance,
  'fund.account.update' => l.auditActionFundAccount,
  'fund.policy.update' => l.auditActionFundPolicy,
  'payment.manual_confirm' => l.auditActionPaymentConfirm,
  'payment.manual_receipt' => l.auditActionPaymentReceipt,
  'payment.ignore' => l.auditActionPaymentIgnore,
  // Sessions (F05) and matches / rating (F06).
  'session.create' => l.auditActionSessionCreate,
  'session.update' => l.auditActionSessionUpdate,
  'session.cancel' => l.auditActionSessionCancel,
  'session.expenses.update' => l.auditActionSessionExpenses,
  'session.settle' => l.auditActionSessionSettle,
  'session.roster.add' => l.auditActionRosterAdd,
  'session.roster.remove' => l.auditActionRosterRemove,
  'session.roster.mark' => l.auditActionRosterMark,
  'session.guest.approve' => l.auditActionGuestApprove,
  'session.guest.reject' => l.auditActionGuestReject,
  'match.void' => l.auditActionMatchVoid,
  'match.resolve' => l.auditActionMatchResolve,
  'match.auto_confirm' => l.auditActionMatchAutoConfirm,
  'rating.adjust' => l.auditActionRatingAdjust,
  // Invites (F10).
  'invite.create' => l.auditActionInviteCreate,
  'invite.regenerate' => l.auditActionInviteRegenerate,
  'invite.settings.change' => l.auditActionInviteSettings,
  'invite.revoke' => l.auditActionInviteRevoke,
  _ when action.endsWith('.denied') => l.auditActionDenied,
  _ when action.startsWith('invite.') => l.auditActionInvite,
  _ => l.auditActionOther,
};

/// "Đối tượng" of a row (`target_type`). Unknown types → a neutral label, never the raw type.
String auditTargetLabel(AppLocalizations l, String? type) => switch (type) {
  'club_member' => l.commonMembers,
  'club' => l.auditTargetClub,
  'invite' => l.auditActionInvite,
  'club_join_request' || 'join_request' => l.auditTargetJoinRequest,
  'club_invitation' => l.auditTargetInvitation,
  'expense_request' => l.auditTargetExpense,
  'fund' => l.auditTargetFund,
  'charge' => l.auditTargetCharge,
  'grace_period' => l.auditTargetGrace,
  'journal_entry' => l.auditTargetEntry,
  'bank_transaction' => l.auditTargetBankTxn,
  'session' => l.auditTargetSession,
  'session_registration' => l.auditTargetRegistration,
  'match' => l.auditTargetMatch,
  'user' => l.auditTargetPlayer,
  _ => '—',
};

/// Status values written into `before` / `after` (expense, member, session, match, grace, bank transaction).
String? auditStatusLabel(AppLocalizations l, Object? v) => switch (v) {
  'draft' => l.auditStatusDraft,
  'pending' => l.auditStatusPending,
  'approved' => l.auditStatusApproved,
  'rejected' => l.auditStatusRejected,
  'paid' => l.auditStatusPaid,
  'cancelled' || 'canceled' => l.auditStatusCancelled,
  'active' => l.auditStatusActive,
  'left' => l.auditStatusLeft,
  'removed' => l.auditStatusRemoved,
  'banned' => l.auditStatusBanned,
  'open' => l.auditStatusOpen,
  'finished' => l.auditStatusFinished,
  'settled' => l.auditStatusSettled,
  'confirmed' => l.auditStatusConfirmed,
  'void' => l.auditStatusVoid,
  'unmatched' => l.auditStatusUnmatched,
  'ignored' => l.auditStatusIgnored,
  'manual' => l.auditStatusManual,
  'expired' => l.auditStatusExpired,
  'waived' => l.auditStatusWaived,
  _ => null,
};

/// Field name in the "chi tiết thay đổi" list; unknown keys keep their API name.
String auditFieldLabel(AppLocalizations l, String key) => switch (key) {
  'status' || 'match_status' => l.auditFieldStatus,
  'amount' => l.auditFieldAmount,
  'approvals' => l.auditFieldApprovals,
  'step' => l.auditFieldStep,
  'role' || 'requested_role' => l.auditFieldRole,
  'approval_limit' => l.auditFieldApprovalLimit,
  'note' => l.auditFieldNote,
  'total' => l.auditFieldTotal,
  'per_head' => l.auditFieldPerHead,
  'reason_code' => l.auditFieldRejectReason,
  'code' => l.auditFieldCode,
  'title' => l.auditFieldTitle,
  'rating' => l.auditFieldRating,
  'delta' => l.auditFieldDelta,
  'standing' => l.auditFieldStanding,
  _ => key,
};

const _moneyKeys = {
  'approval_limit',
  'amount',
  'total',
  'per_head',
  'covered_amount',
  'credit',
  'remaining',
  'waived_amount',
  'written_off',
  'collected',
  'fund_subsidy',
  'income_other',
  'monthly_dues',
  'dual_approval_threshold',
  'restrict_debt_over',
};

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

String _icon(AuditEntry e) {
  final a = e.action;
  if (a == 'scope.change') return 'sports';
  if (a.startsWith('role.') || a == 'limit.change') return 'admin';
  if (a == 'member.remove' || a == 'member.ban' || a == 'member.leave' || a.endsWith('.denied')) return 'block';
  if (a.startsWith('invite.')) return 'remind';
  return switch (auditTypeOf(e)) {
    AuditType.spend => 'payments',
    AuditType.login => 'login',
    AuditType.role => 'admin',
    AuditType.member => 'person_add',
  };
}

AuditTone _tone(AuditEntry e) {
  final a = e.action;
  const red = {'member.remove', 'member.ban', 'role.revoke', 'expense.reject', 'expense.cancel', 'match.void', 'session.cancel', 'invite.revoke', 'fund.entry.reverse'};
  if (red.contains(a) || a.endsWith('.denied')) return AuditTone.coral;
  return switch (auditTypeOf(e)) {
    AuditType.role => AuditTone.ink,
    AuditType.spend => AuditTone.gold,
    AuditType.login => AuditTone.coral,
    AuditType.member => AuditTone.court,
  };
}

/// Formats one scope / role value for the diff line.
String auditValue(AppLocalizations l, String key, Object? v) {
  if (v == null) return '—';
  if (_moneyKeys.contains(key) && v is num) return fmtMoney(v);
  if (key == 'status' || key == 'match_status') return auditStatusLabel(l, v) ?? '$v';
  if (key == 'role' || key == 'requested_role') {
    return switch (v) {
      'chairman' => l.adminRoleChairman,
      'treasurer' => l.adminRoleTreasurer,
      'pro_committee' => l.adminRoleReferee,
      _ => l.commonMembers,
    };
  }
  if (v is bool) return v ? l.memberAccessOn : l.memberAccessOff;
  if (v is Map || v is List) return '…';
  if (v is String && _uuid.hasMatch(v)) return '${v.substring(0, 8)}…';
  return '$v';
}

/// First changed field between `before` and `after` → (key, before, after).
(String, Object?, Object?)? auditChange(AuditEntry e) {
  final b = e.before ?? const {};
  final a = e.after ?? const {};
  const preferred = ['role', 'approval_limit', 'max_bracket_pairs', 'can_adjust_elo', 'join_mode', 'listed', 'status', 'match_status'];
  final keys = [
    ...preferred.where((k) => a.containsKey(k) || b.containsKey(k)),
    ...{...b.keys, ...a.keys}.where((k) => !preferred.contains(k) && k != 'reason'),
  ];
  for (final k in keys) {
    if ('${b[k]}' != '${a[k]}') return (k, b[k], a[k]);
  }
  return null;
}

AuditEvent auditEventOf(AppLocalizations l, AuditEntry e) {
  final label = auditActionLabel(l, e.action);
  final ch = auditChange(e);
  final reason = e.after?['reason'];
  final device = [?e.device, ?e.ipMasked].join(' · ');
  return AuditEvent(
    type: auditTypeOf(e),
    icon: _icon(e),
    chip: label,
    tone: _tone(e),
    code: e.code,
    time: fmtTime(e.createdAt),
    title: l.auditEventTitle(e.actorName ?? l.auditSystem, label.toLowerCase()),
    subtitle: reason is String && reason.trim().isNotEmpty ? reason : null,
    diff: ch == null || ch.$2 == null ? null : (auditValue(l, ch.$1, ch.$2), auditValue(l, ch.$1, ch.$3)),
    authChips: e.authMethod == 'otp',
    device: device.isEmpty ? null : device,
    id: e.id,
    authMethod: e.authMethod,
  );
}

/// Groups newest-first rows by local day: "Hôm nay · 19/11", "Hôm qua · 18/11", "17/11".
List<AuditDay> auditDaysOf(AppLocalizations l, List<AuditEntry> entries, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = <AuditDay>[];
  DateTime? cur;
  var bucket = <AuditEvent>[];
  String label(DateTime d) {
    final dm = DateFormat('dd/MM').format(d);
    if (DateUtils.isSameDay(d, today)) return '${l.commonToday} · $dm';
    if (DateUtils.isSameDay(d, today.subtract(const Duration(days: 1)))) return '${l.auditYesterday} · $dm';
    return dm;
  }

  for (final e in entries) {
    if (cur == null || !DateUtils.isSameDay(cur, e.createdAt)) {
      if (cur != null) days.add(AuditDay(label(cur), bucket));
      cur = e.createdAt;
      bucket = [];
    }
    bucket.add(auditEventOf(l, e));
  }
  if (cur != null) days.add(AuditDay(label(cur), bucket));
  return days;
}
