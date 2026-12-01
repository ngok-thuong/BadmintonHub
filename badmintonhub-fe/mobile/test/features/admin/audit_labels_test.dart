// T-4: Vietnamese labels for the audit actions the backend actually emits (AuditService.record), the entity types
// and the status values in before/after — no generic "thay đổi", no raw `expense_request` / `pending`.
import 'package:badminton_hub/features/admin/data/admin_models.dart';
import 'package:badminton_hub/features/admin/presentation/audit_detail_screen.dart';
import 'package:badminton_hub/features/admin/presentation/widgets/audit_labels.dart';
import 'package:badminton_hub/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../club/club_test_utils.dart';

AuditEntry _entry(String action, {String? target, Map<String, dynamic>? before, Map<String, dynamic>? after}) => AuditEntry(
  id: 'a',
  seq: 1,
  code: 'AUD-1',
  action: action,
  createdAt: DateTime(2026, 11, 25, 10),
  category: 'expense',
  actorName: 'Lan Ngọc',
  targetType: target,
  before: before,
  after: after,
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  final l = lookupAppLocalizations(const Locale('vi'));

  test('every action the backend records has its own label (none falls back to "Thay đổi")', () {
    // grep -rn ".record(" badmintonhub-be/app/services (+ helpers that pass the action through).
    const emitted = [
      'club.update', 'expense.approve', 'expense.cancel', 'expense.pay', 'expense.reject', //
      'fund.account.update', 'fund.charge.create', 'fund.charge.waive', 'fund.entry.reverse', 'fund.grace.cancel',
      'fund.grace.expire', 'fund.grace.grant', 'fund.opening_balance', 'fund.policy.update', 'fund.refund',
      'invite.create', 'invite.regenerate', 'invite.settings.change', 'invite.revoke', 'limit.change',
      'match.auto_confirm', 'match.resolve', 'match.void', 'member.ban', 'member.invitation.send',
      'member.invitation.accept', 'member.join', 'member.leave', 'member.remove', 'member.request.approve',
      'member.request.reject', 'payment.ignore', 'payment.manual_confirm', 'payment.manual_receipt', 'rating.adjust',
      'role.grant', 'role.grant.denied', 'role.revoke', 'scope.change', 'session.cancel', 'session.create',
      'session.expenses.update', 'session.roster.add', 'session.roster.remove', 'session.roster.mark',
      'session.guest.approve', 'session.guest.reject', 'session.settle', 'session.update',
    ];
    for (final a in emitted) {
      expect(auditActionLabel(l, a), isNot(l.auditActionOther), reason: a);
    }
    expect(auditActionLabel(l, 'expense.approve'), 'Duyệt chi');
    expect(auditActionLabel(l, 'role.grant.denied'), 'Bị từ chối');
    expect(auditActionLabel(l, 'something.new'), 'Thay đổi');
  });

  test('entity types and statuses read in Vietnamese', () {
    expect(auditTargetLabel(l, 'expense_request'), 'Khoản chi');
    expect(auditTargetLabel(l, 'club_join_request'), 'Yêu cầu vào CLB');
    expect(auditTargetLabel(l, 'grace_period'), 'Kỳ gia hạn nợ');
    expect(auditTargetLabel(l, 'weird_type'), '—');
    expect(auditValue(l, 'status', 'pending'), 'Chờ duyệt');
    expect(auditValue(l, 'status', 'approved'), 'Đã duyệt');
    expect(auditValue(l, 'status', 'paid'), 'Đã chi');
    expect(auditValue(l, 'amount', 1500000), '1.500.000 ₫');
    expect(auditValue(l, 'hold_id', '9f2c0000-0000-4000-8000-00000000a71e'), '9f2c0000…');
    expect(auditFieldLabel(l, 'status'), 'Trạng thái');
  });

  test('timeline row: "Lan Ngọc: duyệt chi", diff on the status', () {
    final ev = auditEventOf(
      l,
      _entry('expense.approve', target: 'expense_request', before: {'status': 'pending', 'approvals': 0}, after: {'status': 'approved', 'step': 1}),
    );
    expect(ev.title, 'Lan Ngọc: duyệt chi');
    expect(ev.chip, 'Duyệt chi');
    expect(ev.diff, ('Chờ duyệt', 'Đã duyệt'));
  });

  testWidgets('audit detail of a fund approval: Vietnamese action, entity and statuses (T-4)', (t) async {
    phone(t, height: 8000);
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId') return (200, clubJson()); // permissions (audit.view)
      if (o.path == '/clubs/$clubId/audit-logs/aud-7') {
        return (
          200,
          {
            ...auditJson(7, action: 'expense.approve', actor: 'Lan Ngọc'),
            'category': 'expense',
            'target_type': 'expense_request',
            'before': {'status': 'pending', 'approvals': 0},
            'after': {'status': 'approved', 'step': 1, 'hold_id': null},
            'hash': null,
            'prev_hash': null,
            'previous': null,
            'next': null,
          },
        );
      }
      return err(404, 'NOT_FOUND', 'x');
    });
    await t.pumpWidget(host(const AuditDetailScreen(id: clubId, aid: 'aud-7'), signedIn(a)));
    await settle(t, 1500);
    expect(find.text('Lan Ngọc: duyệt chi'), findsOneWidget);
    expect(find.text('Duyệt chi'), findsWidgets);
    expect(find.text('Khoản chi'), findsOneWidget);
    expect(find.text('Chờ duyệt'), findsOneWidget);
    expect(find.text('Đã duyệt'), findsOneWidget);
    expect(find.text('Trạng thái: Chờ duyệt'), findsOneWidget);
    expect(find.text('Trạng thái: Đã duyệt'), findsOneWidget);
    expect(find.text('Lan Ngọc: thay đổi'), findsNothing);
    expect(find.text('expense_request'), findsNothing);
    expect(find.textContaining('pending'), findsNothing);
    expect(find.textContaining('approved'), findsNothing);
    await unmount(t);
  });
}
