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
  _ when action.startsWith('invite.') => l.auditActionInvite,
  _ when action.endsWith('.denied') => l.auditActionDenied,
  _ => l.auditActionOther,
};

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
  if (a == 'member.remove' || a == 'member.ban' || a == 'role.revoke' || a.endsWith('.denied')) return AuditTone.coral;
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
  if (key == 'approval_limit' && v is num) return fmtMoney(v);
  if (key == 'role') {
    return switch (v) {
      'chairman' => l.adminRoleChairman,
      'treasurer' => l.adminRoleTreasurer,
      'pro_committee' => l.adminRoleReferee,
      _ => l.commonMembers,
    };
  }
  if (v is bool) return v ? l.memberAccessOn : l.memberAccessOff;
  if (v is Map || v is List) return '…';
  return '$v';
}

/// First changed field between `before` and `after` → (key, before, after).
(String, Object?, Object?)? auditChange(AuditEntry e) {
  final b = e.before ?? const {};
  final a = e.after ?? const {};
  const preferred = ['role', 'approval_limit', 'max_bracket_pairs', 'can_adjust_elo', 'join_mode', 'listed'];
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
