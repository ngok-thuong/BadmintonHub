// Trung tâm phê duyệt on the API (signed in). Tabs: Chờ duyệt / Đã duyệt / Lịch sử (paid, rejected, cancelled,
// drafts). The focused pending request shows GET /expense-requests/{id} (approval progress, approver flow,
// available after paying). Approve → OTP step-up `expense.approve:<id>`; reject → reason code + note;
// mark paid → receipt + step-up `expense.pay:<id>`. Buttons follow `can_approve` and the fund caps.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/data/club_providers.dart' show clubCanProvider, clubDetailProvider;
import '../data/fund_api.dart' show newFundKey;
import '../data/fund_models.dart';
import '../data/fund_providers.dart';
import 'approvals_screen.dart' show ApprovalPolicyCard, ApprovalTimeline;
import 'widgets/approval_sheets.dart';
import 'widgets/fund_common.dart';
import 'widgets/fund_sheets.dart';
import 'widgets/wallet_bits.dart';

class LiveApprovals extends ConsumerStatefulWidget {
  const LiveApprovals({super.key, required this.clubId});
  final String clubId;
  @override
  ConsumerState<LiveApprovals> createState() => _LiveApprovalsState();
}

class _LiveApprovalsState extends ConsumerState<LiveApprovals> {
  ExpenseTab _tab = ExpenseTab.pending;
  String? _focusId;
  bool _busy = false;
  Expense? _result;

  String get _clubId => widget.clubId;
  FundActions get _actions => ref.read(fundActionsProvider);

  Future<void> _approve(Expense e) async {
    final l = context.l10n;
    final key = newFundKey();
    setState(() => _busy = true);
    final r = await fundStepUp(
      context,
      clubId: _clubId,
      subtitle: '#${e.label} · ${fmtMoney(e.amount)}',
      action: (t) => _actions.approve(_clubId, e.id, stepUpToken: t, idempotencyKey: key),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) {
        _focusId = null;
        if (r.status == 'approved') _result = r;
      }
    });
    if (r == null) return;
    final step = l.approvalsStepFull(r.approvalsDone, r.requiredApprovals);
    showRallyToast(
      context,
      r.status == 'approved' ? l.approvalsApprovedToast(r.label, step) : l.fundApprovedStep(r.label, r.approvalsDone, r.requiredApprovals),
      icon: Symbols.verified_rounded,
    );
  }

  Future<void> _reject(Expense e) async {
    final l = context.l10n;
    final pick = await showRallySheet<(String, String?)>(
      context,
      title: l.approvalsRejectTitle,
      subtitle: '#${e.label} · ${fmtMoney(e.amount)}',
      child: const RejectSheet(),
    );
    if (pick == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _actions.reject(_clubId, e.id, reasonCode: pick.$1, note: pick.$2);
      if (!mounted) return;
      setState(() => _focusId = null);
      showRallyToast(context, l.approvalsRejectedToast(e.label), icon: Symbols.cancel_rounded);
    } catch (err) {
      if (mounted) showFundError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markPaid(Expense e) async {
    final paid = await showMarkPaidSheet(context, clubId: _clubId, expense: e);
    if (paid == null || !mounted) return;
    setState(() => _result = null);
    showRallyToast(context, context.l10n.fundMarkPaidDone(paid.label), icon: Symbols.task_alt_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final f = ref.watch(fundOverviewProvider(_clubId)).value;
    final policy = ref.watch(financePolicyProvider(_clubId)).value;
    final clubName = ref.watch(clubDetailProvider(_clubId)).value?.name ?? '';
    final pendingCount = ref.watch(expenseListProvider((_clubId, ExpenseTab.pending))).value?.where((e) => e.canApprove).length ?? 0;
    final async = ref.watch(expenseListProvider((_clubId, _tab)));
    final items = async.value;
    final Widget panel;
    if (items == null) {
      panel = async.hasError
          ? FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(expenseListProvider((_clubId, _tab))))
          : const FundLoading(cards: 2, hero: false);
    } else {
      panel = switch (_tab) {
        ExpenseTab.pending => _pending(items, f),
        ExpenseTab.approved => _list(items, empty: l.fundApprovedEmpty),
        ExpenseTab.history => _list(items, empty: l.fundHistoryEmpty),
      };
    }
    final sections = <Widget>[
      ApprovalPolicyCard(threshold: policy?.dualApprovalThreshold ?? 2000000),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WalletSeg<ExpenseTab>(
            items: {
              ExpenseTab.pending: WalletSegItem(l.commonPendingApproval, badge: pendingCount > 0 ? _Count(pendingCount) : null),
              ExpenseTab.approved: WalletSegItem(l.approvalsTabApproved),
              ExpenseTab.history: WalletSegItem(l.fundTabHistory),
            },
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          Padding(padding: const EdgeInsets.only(top: 16), child: panel),
        ],
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.approvalsKicker(clubName),
        title: l.approvalsTitle,
        showBack: true,
        actions: [if (ref.watch(clubCanProvider((_clubId, 'audit.view')))) RallyIconButton(icon: Symbols.history_edu_rounded, tooltip: l.approvalsViewRecord, onPressed: () => context.push('/clubs/$_clubId/audit'))],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _pending(List<Expense> items, FundOverview? f) {
    final l = context.l10n;
    final sorted = [...items]..sort((a, b) => (b.canApprove ? 1 : 0).compareTo(a.canApprove ? 1 : 0));
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: _resultCard(result, f)),
        if (sorted.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 64, filled: true),
                const SizedBox(height: 12),
                Text(l.approvalsEmptyTitle, style: AppText.h3),
                Text(l.approvalsEmptyBody, style: AppText.small),
                const SizedBox(height: 16),
                RallyButton(
                  label: l.approvalsBackToFund,
                  icon: Symbols.account_balance_wallet_rounded,
                  variant: ButtonVariant.outline,
                  size: ButtonSize.sm,
                  onPressed: () => context.go('/clubs/$_clubId/fund'),
                ),
              ],
            ),
          )
        else ...[
          _focused(sorted.firstWhere((e) => e.id == _focusId, orElse: () => sorted.first)),
          if (sorted.length > 1) ...[
            const SizedBox(height: 16),
            Text(l.fundOtherPending(sorted.length - 1), style: AppText.micro.copyWith(letterSpacing: .84)),
            const SizedBox(height: 8),
            RallyCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (final (i, e) in sorted.where((e) => e.id != (_focusId ?? sorted.first.id)).indexed)
                    RallyListRow(
                      divider: i > 0,
                      leading: IconTile(icon: fundCategoryIcon(e.category), bg: AppColors.ink100, fg: AppColors.ink900),
                      title: e.title,
                      subtitle: '#${e.label} · ${e.requestedBy.name}',
                      trailing: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(fmtMoney(e.amount), style: AppText.num(14)),
                          const SizedBox(height: 2),
                          expenseStatusChip(l, e.status),
                        ],
                      ),
                      onTap: () => setState(() => _focusId = e.id),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _focused(Expense e) {
    final l = context.l10n;
    final me = ref.watch(fundMeIdProvider);
    final mine = e.requestedBy.userId == me;
    final why = e.canApprove ? '' : (mine ? l.approvalsDenySelf : l.fundApproveNotYours);
    final detail = ref.watch(expenseDetailProvider(e.id)).value ?? e;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: ValueKey('expense_card_${e.id}'),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: const [
              BoxShadow(color: Color(0x0F0B1026), blurRadius: 4, offset: Offset(0, 2)),
              BoxShadow(color: Color(0x590B1026), blurRadius: 44, spreadRadius: -20, offset: Offset(0, 22)),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: ExpenseBody(expense: detail),
        ),
        const SizedBox(height: 16),
        if (e.canApprove)
          Row(
            children: [
              Expanded(
                child: RallyButton(
                  key: const Key('expense_reject'),
                  label: l.commonReject,
                  icon: Symbols.close_rounded,
                  variant: ButtonVariant.dangerSoft,
                  size: ButtonSize.lg,
                  onPressed: _busy ? null : () => _reject(e),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RallyButton(
                  key: const Key('expense_approve'),
                  label: l.commonApprove,
                  icon: Symbols.verified_user_rounded,
                  size: ButtonSize.lg,
                  loading: _busy,
                  onPressed: _busy ? null : () => _approve(e),
                ),
              ),
            ],
          )
        else ...[
          Text(
            why,
            textAlign: TextAlign.center,
            style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600),
          ),
          if (mine) ...[
            const SizedBox(height: 8),
            RallyButton(label: l.fundExpenseCancel, icon: Symbols.cancel_rounded, variant: ButtonVariant.ghost, onPressed: _busy ? null : () => _cancelMine(e)),
          ],
        ],
      ],
    );
  }

  Future<void> _cancelMine(Expense e) async {
    setState(() => _busy = true);
    try {
      await _actions.cancelExpense(_clubId, e.id);
      if (mounted) showRallyToast(context, context.l10n.fundExpenseCancelledToast(e.label), icon: Symbols.cancel_rounded);
    } catch (err) {
      if (mounted) showFundError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _resultCard(Expense r, FundOverview? f) {
    final l = context.l10n;
    final payee = r.beneficiary == null ? r.requestedBy.name : '${r.beneficiary!.name} · ${r.beneficiary!.bankLabel}';
    return RallyHeroCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: l.approvalsTabApproved, icon: Symbols.check_rounded, tone: ChipTone.lime),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '#${r.label} · ${l.approvalsStepFull(r.approvalsDone, r.requiredApprovals)}',
                  style: AppText.num(12, color: Colors.white60, weight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: AppText.body.copyWith(fontSize: 13.5, color: Colors.white.withValues(alpha: .85)),
              children: [
                TextSpan(text: l.approvalsNextStepPrefix),
                TextSpan(
                  text: fmtMoney(r.amount),
                  style: AppText.num(13.5, color: AppColors.lime400),
                ),
                TextSpan(text: l.approvalsNextStepFrom(f?.bank?.masked ?? '')),
                TextSpan(
                  text: payee,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: l.approvalsNextStepSuffix),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (f?.caps.payExpense ?? false) ...[
                Expanded(
                  child: RallyButton(
                    label: l.fundMarkPaid,
                    icon: Symbols.attach_file_rounded,
                    variant: ButtonVariant.lime,
                    size: ButtonSize.sm,
                    onPressed: () => _markPaid(r),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: RallyButton(label: l.commonClose, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: () => setState(() => _result = null)),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms, curve: AppMotion.spring).moveY(begin: -14, end: 0, duration: 600.ms, curve: AppMotion.spring);
  }

  Widget _list(List<Expense> items, {required String empty}) {
    final l = context.l10n;
    if (items.isEmpty) {
      return RallyCard(
        child: RallyStateView(icon: Symbols.receipt_long_rounded, title: empty, message: l.fundListEmptyBody),
      );
    }
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (final (i, e) in items.indexed)
            RallyListRow(
              divider: i > 0,
              leading: IconTile(
                icon: fundCategoryIcon(e.category),
                bg: e.status == 'rejected' ? AppColors.coral100 : AppColors.court100,
                fg: e.status == 'rejected' ? AppColors.coral600 : AppColors.court600,
              ),
              title: e.title,
              subtitle: l.approvalsCreatedSubtitle(e.label, e.requestedBy.name, fmtDate(e.submittedAt ?? e.createdAt)),
              trailing: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    e.status == 'paid' ? '−${fmtMoney(e.amount)}' : fmtMoney(e.amount),
                    style: AppText.num(
                      14,
                      color: e.status == 'rejected' || e.status == 'cancelled' ? AppColors.muted : AppColors.text,
                    ).copyWith(decoration: e.status == 'rejected' || e.status == 'cancelled' ? TextDecoration.lineThrough : null),
                  ),
                  const SizedBox(height: 2),
                  expenseStatusChip(l, e.status),
                ],
              ),
              onTap: () => showExpenseSheet(context, clubId: _clubId, expense: e),
            ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: Text('$n', style: AppText.smallStrong.copyWith(fontSize: 11.5, height: 1, color: AppColors.coral600)),
  );
}

/// Card body of one expense request (creator, code, amount, payee, receipts, approval timeline, available after).
class ExpenseBody extends StatelessWidget {
  const ExpenseBody({super.key, required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final e = expense;
    final after = e.availableAfter;
    final approved = e.approvals.where((a) => a.decision == 'approve').toList();
    final waitingNames = [
      for (final a in e.approverFlow)
        if (!approved.any((x) => x.approverId == a.userId)) a.name,
    ];
    final steps = <(String, String, bool)>[
      for (final a in approved) ('${a.name} · ${fundRoleLabel(a.role)}', l.fundStepApproved(a.step, e.requiredApprovals, fundWhen(l, a.decidedAt)), true),
      if (e.status == 'pending')
        for (var k = approved.length + 1; k <= e.requiredApprovals; k++)
          (waitingNames.isEmpty ? l.approvalsRoleTreasurerChair : waitingNames.join(' / '), l.fundStepWaiting(k, e.requiredApprovals), false),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RallyAvatar(initials: fundInitials(e.requestedBy.name), tint: fundTint(e.requestedBy.userId)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.requestedBy.name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    '#${e.label} · ${fundWhen(l, e.submittedAt ?? e.createdAt)}',
                    style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            RallyChip(label: l.approvalsApproverCount(e.requiredApprovals), tone: e.dual ? ChipTone.gold : ChipTone.court),
          ],
        ),
        const SizedBox(height: 12),
        Text(e.title, style: AppText.h3),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(fmtMoney(e.amount), style: AppText.num(30, height: 36 / 30)),
            ),
            RallyChip(label: fundCategoryLabel(l, e.category), icon: fundCategoryIcon(e.category)),
          ],
        ),
        if (e.description != null) ...[const SizedBox(height: 6), Text(e.description!, style: AppText.small.copyWith(height: 1.45))],
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(e.beneficiary == null ? Symbols.person_rounded : Symbols.storefront_rounded, size: 18, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.beneficiary?.name ?? l.fundReimburseTo(e.requestedBy.name), style: AppText.body.copyWith(fontSize: 12.5))),
                  if (e.beneficiary != null)
                    Text('${e.beneficiary!.bankName ?? e.beneficiary!.bankCode} ${e.beneficiary!.accountMasked}', style: AppText.num(12.5)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const ReceiptThumb(width: 40, height: 48, stamp: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      e.receiptMediaIds.isEmpty ? l.fundNoInvoice : l.fundInvoiceCount(e.receiptMediaIds.length),
                      style: AppText.smallStrong.copyWith(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          ApprovalTimeline(
            rows: [
              for (final st in steps)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(st.$1, style: AppText.label),
                            Text(st.$2, style: AppText.small.copyWith(fontSize: 11.5)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      st.$3 ? RallyChip(label: l.approvalsTabApproved, tone: ChipTone.limeSoft) : RallyChip(label: l.approvalsWaiting, tone: ChipTone.gold),
                    ],
                  ),
                ),
            ],
            dots: [for (final st in steps) st.$3],
          ),
        ],
        if (e.rejection != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: RallyCard(
              tone: CardTone.soft,
              padding: const EdgeInsets.all(10),
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 12.5),
                  children: [
                    TextSpan(
                      text: '${e.rejection!.name}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: [fundRejectReasonLabel(l, e.rejection!.reasonCode ?? e.rejectReasonCode), ?e.rejection!.note].join('. ')),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (after != null && e.status == 'pending') ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                after >= 0 ? Symbols.account_balance_wallet_rounded : Symbols.warning_rounded,
                size: 15,
                color: after >= 0 ? AppColors.lime600 : AppColors.coral500,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: after >= 0
                    ? Text.rich(
                        TextSpan(
                          style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                          children: [
                            TextSpan(text: l.approvalsAvailableAfter),
                            TextSpan(text: fmtMoney(after), style: AppText.num(12)),
                          ],
                        ),
                      )
                    : Text(
                        l.fundShortfall(fmtMoney(-after)),
                        style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600),
                      ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Detail sheet for any expense row, with the actions its status and my role allow.
Future<void> showExpenseSheet(BuildContext context, {required String clubId, required Expense expense}) => showRallySheet<void>(
  context,
  title: expense.title,
  subtitle: '#${expense.label}',
  child: _ExpensePanel(clubId: clubId, expense: expense),
);

class _ExpensePanel extends ConsumerStatefulWidget {
  const _ExpensePanel({required this.clubId, required this.expense});
  final String clubId;
  final Expense expense;
  @override
  ConsumerState<_ExpensePanel> createState() => _ExpensePanelState();
}

class _ExpensePanelState extends ConsumerState<_ExpensePanel> {
  bool _busy = false;

  Future<void> _run(Future<Expense> Function() call, String Function(Expense) toast) async {
    setState(() => _busy = true);
    try {
      final e = await call();
      if (!mounted) return;
      Navigator.pop(context);
      showRallyToast(context, toast(e), icon: Symbols.task_alt_rounded);
    } catch (err) {
      if (mounted) showFundError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final a = ref.read(fundActionsProvider);
    final async = ref.watch(expenseDetailProvider(widget.expense.id));
    final e = async.value ?? widget.expense;
    final caps = ref.watch(fundOverviewProvider(widget.clubId)).value?.caps ?? const FundCaps();
    final mine = e.requestedBy.userId == ref.watch(fundMeIdProvider);
    final c = widget.clubId;
    final actions = <Widget>[
      if (e.status == 'approved' && caps.payExpense)
        RallyButton(
          label: l.fundMarkPaid,
          icon: Symbols.attach_file_rounded,
          expand: true,
          onPressed: _busy
              ? null
              : () async {
                  final paid = await showMarkPaidSheet(context, clubId: c, expense: e);
                  if (paid != null && context.mounted) {
                    Navigator.pop(context);
                    showRallyToast(context, l.fundMarkPaidDone(paid.label), icon: Symbols.task_alt_rounded);
                  }
                },
        ),
      if (mine && e.status == 'draft') ...[
        RallyButton(
          label: l.fundExpenseSubmit,
          icon: Symbols.send_rounded,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : () => _run(() => a.submit(c, e.id), (x) => l.fundExpenseSubmitted(x.label)),
        ),
        const SizedBox(height: 8),
        RallyButton(
          label: l.fundExpenseCancel,
          variant: ButtonVariant.ghost,
          expand: true,
          onPressed: _busy ? null : () => _run(() => a.cancelExpense(c, e.id), (x) => l.fundExpenseCancelledToast(x.label)),
        ),
      ],
      if (mine && e.status == 'pending')
        RallyButton(
          label: l.fundExpenseCancel,
          icon: Symbols.cancel_rounded,
          variant: ButtonVariant.dangerSoft,
          expand: true,
          onPressed: _busy ? null : () => _run(() => a.cancelExpense(c, e.id), (x) => l.fundExpenseCancelledToast(x.label)),
        ),
      if (mine && e.status == 'rejected')
        RallyButton(
          label: l.fundExpenseCopy,
          icon: Symbols.content_copy_rounded,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : () => _run(() => a.copyExpense(c, e.id), (x) => l.fundExpenseCopied(x.label)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            expenseStatusChip(l, e.status),
            const Spacer(),
            if (e.paidAt != null) Text(l.fundPaidAt(fundWhen(l, e.paidAt!)), style: AppText.small),
          ],
        ),
        const SizedBox(height: 12),
        if (async.hasError)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l.fundDetailStale, style: AppText.small.copyWith(color: AppColors.coral600)),
          ),
        ExpenseBody(expense: e),
        if (actions.isNotEmpty) ...[const SizedBox(height: 16), ...actions],
      ],
    );
  }
}
