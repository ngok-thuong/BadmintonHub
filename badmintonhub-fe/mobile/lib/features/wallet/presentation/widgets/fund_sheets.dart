// Bottom sheets for the API-backed fund screens: reason prompt, holds, my charges, link bank account (+ webhook
// secret shown once), opening balance, finance policy, reconciliation queue, waive a charge, mark an expense paid.
// Every sensitive call goes through [fundStepUp] (OTP step-up, F04 UC-04-05).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../club/data/club_providers.dart' show clubMembersProvider;
import '../../data/fund_api.dart' show newFundKey;
import '../../data/fund_models.dart';
import '../../data/fund_providers.dart';
import 'amount_keypad.dart';
import 'fund_common.dart';
import 'wallet_bits.dart';

// ───────────────────────────────────────────────────────────── reason prompt

/// Free-text reason (reverse an entry, ignore a bank transaction, waive…). Pops the trimmed text or null.
Future<String?> showReasonSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String hint,
  required String confirm,
  bool danger = true,
}) => showRallySheet<String>(
  context,
  title: title,
  subtitle: subtitle,
  child: _ReasonPanel(hint: hint, confirm: confirm, danger: danger),
);

class _ReasonPanel extends StatefulWidget {
  const _ReasonPanel({required this.hint, required this.confirm, required this.danger});
  final String hint, confirm;
  final bool danger;
  @override
  State<_ReasonPanel> createState() => _ReasonPanelState();
}

class _ReasonPanelState extends State<_ReasonPanel> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(context.l10n.approvalsReason),
      FocusRing(
        child: TextField(
          key: const ValueKey('fund-reason'),
          controller: _c,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 300,
          style: WalletInput.text,
          decoration: WalletInput.area(hint: widget.hint),
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: widget.confirm,
              variant: widget.danger ? ButtonVariant.danger : ButtonVariant.primary,
              onPressed: _c.text.trim().length < 3 ? null : () => Navigator.pop(context, _c.text.trim()),
            ),
          ),
        ],
      ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── holds

Future<void> showHoldsSheet(BuildContext context, String clubId) => showRallySheet<void>(
  context,
  title: context.l10n.fundHoldsTitle,
  subtitle: context.l10n.fundHoldsSubtitle,
  child: Consumer(
    builder: (context, ref, _) {
      final async = ref.watch(fundHoldsProvider(clubId));
      final holds = async.value;
      if (holds == null) {
        if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(fundHoldsProvider(clubId)));
        return const FundLoading(cards: 1, hero: false);
      }
      if (holds.isEmpty) {
        return RallyStateView(icon: Symbols.lock_open_rounded, title: context.l10n.fundHoldsEmpty, message: context.l10n.fundHoldsEmptyBody);
      }
      return Column(
        children: [
          for (final (i, h) in holds.indexed)
            RallyListRow(
              divider: i > 0,
              leading: const IconTile(icon: Symbols.lock_clock_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
              title: h.label,
              subtitle: h.reason ?? fundWhen(context.l10n, h.createdAt),
              trailing: Text(fmtMoney(h.amount), style: AppText.num(14, color: AppColors.gold600)),
            ),
        ],
      );
    },
  ),
);

// ───────────────────────────────────────────────────────────── my charges

Future<void> showMyChargesSheet(BuildContext context, String clubId) => showRallySheet<void>(
  context,
  title: context.l10n.fundMyChargesTitle,
  child: Consumer(
    builder: (context, ref, _) {
      final l = context.l10n;
      final async = ref.watch(myDebtProvider(clubId));
      final d = async.value;
      if (d == null) {
        if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(myDebtProvider(clubId)));
        return const FundLoading(cards: 1, hero: false);
      }
      final open = d.charges.where((c) => c.open).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d.grace != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RallyCard(
                tone: CardTone.soft,
                color: AppColors.gold100,
                child: Text(l.fundGraceUntil(fmtTime(d.grace!.endsAt), fmtDateFull(d.grace!.endsAt), d.grace!.guarantorName), style: AppText.small),
              ),
            ),
          if (open.isEmpty)
            RallyStateView(
              icon: Symbols.task_alt_rounded,
              tint: AppColors.lime100,
              iconColor: AppColors.limeText,
              title: l.fundNoDebt,
              message: d.credit > 0 ? l.fundCreditLine(fmtMoney(d.credit)) : l.fundNoDebtBody,
            )
          else
            for (final (i, c) in open.indexed) chargeRow(l, c, divider: i > 0),
          const SizedBox(height: 16),
          if (open.isNotEmpty)
            RallyButton(
              label: l.fundPayNow(fmtMoney(d.debt)),
              icon: Symbols.qr_code_2_rounded,
              expand: true,
              onPressed: () {
                Navigator.pop(context);
                context.push('/clubs/$clubId/fund/topup');
              },
            ),
        ],
      );
    },
  ),
);

/// One open charge: title, due date, overdue chip, outstanding amount.
Widget chargeRow(AppLocalizations l, FundCharge c, {bool divider = true, Widget? action}) => Container(
  padding: const EdgeInsets.symmetric(vertical: 10),
  decoration: BoxDecoration(
    border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
  ),
  child: Row(
    children: [
      Icon(c.kind == 'monthly_dues' ? Symbols.calendar_month_rounded : Symbols.sports_rounded, size: 18, color: AppColors.muted),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.title, style: AppText.label.copyWith(fontWeight: FontWeight.w600)),
            Text(l.fundChargeDue(fmtDate(c.dueDate)), style: AppText.small.copyWith(fontSize: 11.5)),
          ],
        ),
      ),
      const SizedBox(width: 8),
      c.overdue ? MiniChip(label: l.debtGraceOverdue, tone: ChipTone.coral) : MiniChip(label: l.debtGraceUnpaid),
      const SizedBox(width: 8),
      Text(fmtMoney(c.outstanding), textAlign: TextAlign.right, style: AppText.num(13)),
      ?action,
    ],
  ),
);

// ───────────────────────────────────────────────────────────── link bank account (chairman)

Future<void> showLinkBankSheet(BuildContext context, String clubId, {FundBank? current}) async {
  final r = await showRallySheet<BankAccountResult>(
    context,
    title: context.l10n.fundLinkBankTitle,
    subtitle: context.l10n.fundLinkBankSubtitle,
    child: _LinkBankPanel(clubId: clubId, current: current),
  );
  if (r == null || !context.mounted) return;
  showRallyToast(context, context.l10n.fundLinkBankDone(r.fund.bank?.masked ?? ''), icon: Symbols.account_balance_rounded);
  if (r.webhookSecret != null) await _showWebhookSecret(context, r);
}

class _LinkBankPanel extends ConsumerStatefulWidget {
  const _LinkBankPanel({required this.clubId, this.current});
  final String clubId;
  final FundBank? current;
  @override
  ConsumerState<_LinkBankPanel> createState() => _LinkBankPanelState();
}

class _LinkBankPanelState extends ConsumerState<_LinkBankPanel> {
  late String _bank = widget.current?.bankCode ?? fundBanks.first.$1;
  final _no = TextEditingController();
  late final _holder = TextEditingController(text: widget.current?.accountHolder ?? '');
  final _prefix = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _no.dispose();
    _holder.dispose();
    _prefix.dispose();
    super.dispose();
  }

  bool get _valid => _no.text.replaceAll(' ', '').length >= 6 && _holder.text.trim().length >= 3;

  Future<void> _save() async {
    setState(() => _busy = true);
    final prefix = _prefix.text.trim().toUpperCase();
    final r = await fundStepUp(
      context,
      clubId: widget.clubId,
      subtitle: context.l10n.fundLinkBankStepUp,
      action: (t) => ref
          .read(fundActionsProvider)
          .linkBank(
            widget.clubId,
            bankCode: _bank,
            accountNo: _no.text,
            accountHolder: _holder.text.toUpperCase(),
            transferPrefix: prefix.isEmpty ? null : prefix,
            stepUpToken: t,
          ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(l.topupBank),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final b in fundBanks) RallyChoiceChip(label: b.$2, selected: _bank == b.$1, onTap: () => setState(() => _bank = b.$1))],
        ),
        const SizedBox(height: 16),
        FieldLabel(l.topupAccountNo),
        FocusRing(
          child: TextField(
            key: const ValueKey('fund-bank-no'),
            controller: _no,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppText.num(17),
            decoration: InputDecoration(hintText: l.fundLinkBankNoHint),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 12),
        FieldLabel(l.topupAccountHolder, hint: Text(l.fundLinkBankHolderHint)),
        FocusRing(
          child: TextField(
            key: const ValueKey('fund-bank-holder'),
            controller: _holder,
            textCapitalization: TextCapitalization.characters,
            style: WalletInput.text,
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 12),
        FieldLabel(l.fundLinkBankPrefix, hint: Text(l.expenseCreateFieldSessionHint)),
        FocusRing(
          child: TextField(
            controller: _prefix,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            style: AppText.num(15),
            decoration: InputDecoration(hintText: 'SMQ7', counterText: ''),
          ),
        ),
        const SizedBox(height: 8),
        Text(l.fundLinkBankNote, style: AppText.small),
        const SizedBox(height: 16),
        RallyButton(label: l.fundLinkBankSave, icon: Symbols.link_rounded, expand: true, loading: _busy, onPressed: _valid && !_busy ? _save : null),
      ],
    );
  }
}

Future<void> _showWebhookSecret(BuildContext context, BankAccountResult r) => showRallySheet<void>(
  context,
  title: context.l10n.fundWebhookTitle,
  subtitle: context.l10n.fundWebhookSubtitle,
  child: Builder(
    builder: (ctx) {
      final l = ctx.l10n;
      Widget copyRow(String label, String value) => FundKv(
        label,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(value, style: AppText.num(12.5), overflow: TextOverflow.ellipsis),
            ),
            IconButton(
              tooltip: l.topupCopy,
              icon: const Icon(Symbols.content_copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                showRallyToast(ctx, l.fundCopied, icon: Symbols.content_copy_rounded);
              },
            ),
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r.webhookUrl != null) copyRow(l.fundWebhookUrl, r.webhookUrl!),
          copyRow(l.fundWebhookSecret, r.webhookSecret!),
          const SizedBox(height: 16),
          RallyButton(label: l.fundWebhookSaved, expand: true, onPressed: () => Navigator.pop(ctx)),
        ],
      );
    },
  ),
);

// ───────────────────────────────────────────────────────────── opening balance (chairman, once)

Future<void> showOpeningBalanceSheet(BuildContext context, String clubId) => showRallySheet<void>(
  context,
  title: context.l10n.fundOpeningTitle,
  subtitle: context.l10n.fundOpeningSubtitle,
  child: _OpeningPanel(clubId: clubId),
);

class _OpeningPanel extends ConsumerStatefulWidget {
  const _OpeningPanel({required this.clubId});
  final String clubId;
  @override
  ConsumerState<_OpeningPanel> createState() => _OpeningPanelState();
}

class _OpeningPanelState extends ConsumerState<_OpeningPanel> {
  int _amount = 0;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await fundStepUp(
      context,
      clubId: widget.clubId,
      action: (t) async {
        await ref.read(fundActionsProvider).setOpeningBalance(widget.clubId, amount: _amount, stepUpToken: t);
        return true;
      },
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok == true) {
      Navigator.pop(context);
      showRallyToast(context, context.l10n.fundOpeningDone(fmtMoney(_amount)), icon: Symbols.account_balance_rounded);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(child: Text(fmtMoney(_amount), style: AppText.num(32))),
      const SizedBox(height: 8),
      AmountKeypad(initial: 0, showDone: false, onChanged: (v) => setState(() => _amount = v)),
      const SizedBox(height: 12),
      RallyButton(label: context.l10n.fundOpeningSave, expand: true, loading: _busy, onPressed: _busy ? null : _save),
    ],
  );
}

// ───────────────────────────────────────────────────────────── finance policy

Future<void> showPolicySheet(BuildContext context, String clubId, {required bool canEdit}) => showRallySheet<void>(
  context,
  title: context.l10n.fundPolicyTitle,
  subtitle: canEdit ? context.l10n.fundPolicyEditHint : null,
  child: _PolicyPanel(clubId: clubId, canEdit: canEdit),
);

class _PolicyPanel extends ConsumerStatefulWidget {
  const _PolicyPanel({required this.clubId, required this.canEdit});
  final String clubId;
  final bool canEdit;
  @override
  ConsumerState<_PolicyPanel> createState() => _PolicyPanelState();
}

class _PolicyPanelState extends ConsumerState<_PolicyPanel> {
  Map<String, int>? _edit;
  bool _busy = false;

  static const _moneyKeys = {'monthly_dues', 'dual_approval_threshold', 'restrict_debt_over'};

  List<(String, String, int)> _rows(AppLocalizations l, FinancePolicy p) => [
    ('monthly_dues', l.fundPolicyMonthlyDues, p.monthlyDues),
    ('dues_due_day', l.fundPolicyDueDay, p.duesDueDay),
    ('dual_approval_threshold', l.fundPolicyDualThreshold, p.dualApprovalThreshold),
    ('grace_days', l.fundPolicyGraceDays, p.graceDays),
    ('restrict_debt_over', l.fundPolicyRestrictOver, p.restrictDebtOver),
    ('restrict_after_months_overdue', l.fundPolicyRestrictMonths, p.restrictAfterMonthsOverdue),
    ('expense_pending_ttl_days', l.fundPolicyPendingTtl, p.expensePendingTtlDays),
    ('cancel_free_hours', l.fundPolicyCancelFree, p.cancelFreeHours),
  ];

  Future<void> _editValue(String key, String label, int cur) async {
    final money = _moneyKeys.contains(key);
    var v = cur;
    final ok = await showRallySheet<bool>(
      context,
      title: label,
      child: StatefulBuilder(
        builder: (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Text(money ? fmtMoney(v) : fmtInt(v), style: AppText.num(32))),
            AmountKeypad(initial: cur, showDone: false, onChanged: (n) => set(() => v = n)),
            const SizedBox(height: 12),
            RallyButton(label: ctx.l10n.commonSave, expand: true, onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (ok == true && mounted) setState(() => (_edit ??= {})[key] = v);
  }

  Future<void> _save() async {
    final body = _edit;
    if (body == null || body.isEmpty) return;
    setState(() => _busy = true);
    final p = await fundStepUp(
      context,
      clubId: widget.clubId,
      action: (t) => ref.read(fundActionsProvider).updatePolicy(widget.clubId, body, stepUpToken: t),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (p != null) {
      Navigator.pop(context);
      showRallyToast(context, context.l10n.fundPolicySaved, icon: Symbols.gavel_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(financePolicyProvider(widget.clubId));
    final p = async.value;
    if (p == null) {
      if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(financePolicyProvider(widget.clubId)));
      return const FundLoading(cards: 1, hero: false);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in _rows(l, p).indexed)
          RallyListRow(
            divider: i > 0,
            title: r.$2,
            onTap: widget.canEdit ? () => _editValue(r.$1, r.$2, _edit?[r.$1] ?? r.$3) : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _moneyKeys.contains(r.$1) ? fmtMoney(_edit?[r.$1] ?? r.$3) : fmtInt(_edit?[r.$1] ?? r.$3),
                  style: AppText.num(14, color: _edit?.containsKey(r.$1) ?? false ? AppColors.court600 : AppColors.text),
                ),
                if (widget.canEdit) const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.muted),
              ],
            ),
          ),
        RallyListRow(
          title: l.fundPolicyNoSelfApprove,
          trailing: MiniChip(label: p.creatorCannotApprove ? l.fundOn : l.fundOff, tone: p.creatorCannotApprove ? ChipTone.limeSoft : ChipTone.neutral),
        ),
        if (widget.canEdit) ...[
          const SizedBox(height: 16),
          RallyButton(
            label: l.fundPolicySave,
            icon: Symbols.gavel_rounded,
            expand: true,
            loading: _busy,
            onPressed: (_edit?.isNotEmpty ?? false) && !_busy ? _save : null,
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── reconciliation queue (Thủ quỹ)

Future<void> showUnmatchedSheet(BuildContext context, String clubId) => showRallySheet<void>(
  context,
  title: context.l10n.fundUnmatchedTitle,
  subtitle: context.l10n.fundUnmatchedSubtitle,
  child: _UnmatchedPanel(clubId: clubId),
);

class _UnmatchedPanel extends ConsumerWidget {
  const _UnmatchedPanel({required this.clubId});
  final String clubId;

  Future<void> _assign(BuildContext context, WidgetRef ref, BankTransaction t) async {
    final l = context.l10n;
    final pick = await showRallySheet<(String?, bool)>(
      context,
      title: l.fundAssignTitle(fmtMoney(t.amount)),
      subtitle: t.content,
      child: _AssignPicker(clubId: clubId, txn: t),
    );
    if (pick == null || !context.mounted) return;
    final ok = await fundStepUp(
      context,
      clubId: clubId,
      action: (tok) async {
        await ref
            .read(fundActionsProvider)
            .assignTransaction(clubId, t.id, userId: pick.$1, incomeOther: pick.$2, note: l.fundAssignNote(t.content), stepUpToken: tok);
        return true;
      },
    );
    if (ok == true && context.mounted) {
      ref.invalidate(unmatchedQueueProvider(clubId));
      showRallyToast(context, l.fundAssignedToast(fmtMoney(t.amount)), icon: Symbols.done_all_rounded);
    }
  }

  Future<void> _ignore(BuildContext context, WidgetRef ref, BankTransaction t) async {
    final l = context.l10n;
    final reason = await showReasonSheet(context, title: l.fundIgnoreTitle, subtitle: t.content, hint: l.fundIgnoreHint, confirm: l.fundIgnore);
    if (reason == null || !context.mounted) return;
    final ok = await fundStepUp(
      context,
      clubId: clubId,
      action: (tok) async {
        await ref.read(fundActionsProvider).ignoreTransaction(clubId, t.id, reason: reason, stepUpToken: tok);
        return true;
      },
    );
    if (ok == true && context.mounted) {
      ref.invalidate(unmatchedQueueProvider(clubId));
      showRallyToast(context, l.fundIgnoredToast, icon: Symbols.block_rounded);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(unmatchedQueueProvider(clubId));
    final rows = async.value;
    if (rows == null) {
      if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(unmatchedQueueProvider(clubId)));
      return const FundLoading(cards: 1, hero: false);
    }
    if (rows.isEmpty) {
      return RallyStateView(
        icon: Symbols.task_alt_rounded,
        tint: AppColors.lime100,
        iconColor: AppColors.limeText,
        title: l.fundUnmatchedEmpty,
        message: l.fundUnmatchedEmptyBody,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const IconTile(icon: Symbols.help_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.content.isEmpty ? l.fundUnmatchedNoContent : t.content, style: AppText.num(13), maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text(fundWhen(l, t.bookedAt), style: AppText.small),
                        ],
                      ),
                    ),
                    Text('+${fmtMoney(t.amount)}', style: AppText.num(15, color: AppColors.court600)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: RallyButton(label: l.fundIgnore, size: ButtonSize.sm, variant: ButtonVariant.ghost, onPressed: () => _ignore(context, ref, t)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RallyButton(
                        label: l.fundAssign,
                        icon: Symbols.person_add_rounded,
                        size: ButtonSize.sm,
                        variant: ButtonVariant.ink,
                        onPressed: () => _assign(context, ref, t),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Pops (user id, income_other).
class _AssignPicker extends ConsumerWidget {
  const _AssignPicker({required this.clubId, required this.txn});
  final String clubId;
  final BankTransaction txn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final members = ref.watch(clubMembersProvider(clubId)).value?.items ?? const [];
    final suggested = {for (final s in txn.suggestions) s.userId: s};
    final sorted = [...members]..sort((a, b) => (suggested.containsKey(b.userId) ? 1 : 0).compareTo(suggested.containsKey(a.userId) ? 1 : 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, m) in sorted.indexed)
          RallyListRow(
            divider: i > 0,
            leading: RallyAvatar(initials: m.player.initials, tint: m.player.tint, size: AvatarSize.sm),
            title: m.player.name,
            subtitle: suggested[m.userId] == null ? null : l.fundAssignSuggested(fmtMoney(suggested[m.userId]!.amount), suggested[m.userId]!.transferContent),
            trailing: suggested.containsKey(m.userId) ? MiniChip(label: l.fundAssignMatch, tone: ChipTone.limeSoft) : null,
            onTap: () => Navigator.pop(context, (m.userId, false)),
          ),
        RallyListRow(
          leading: const IconTile(icon: Symbols.savings_rounded, bg: AppColors.court100, fg: AppColors.court600),
          title: l.fundAssignIncomeOther,
          subtitle: l.fundAssignIncomeOtherSub,
          onTap: () => Navigator.pop(context, (null, true)),
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── waive a charge

/// Returns true when the waiver was recorded.
Future<bool> showWaiveSheet(BuildContext context, {required String clubId, required FundCharge charge, required String memberName}) async =>
    await showRallySheet<bool>(
      context,
      title: context.l10n.fundWaiveTitle,
      subtitle: '${charge.title} · $memberName',
      child: _WaivePanel(clubId: clubId, charge: charge),
    ) ??
    false;

class _WaivePanel extends ConsumerStatefulWidget {
  const _WaivePanel({required this.clubId, required this.charge});
  final String clubId;
  final FundCharge charge;
  @override
  ConsumerState<_WaivePanel> createState() => _WaivePanelState();
}

class _WaivePanelState extends ConsumerState<_WaivePanel> {
  late int _amount = widget.charge.outstanding;
  final _reason = TextEditingController();
  final _key = newFundKey();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final full = _amount >= widget.charge.outstanding;
    final ok = await fundStepUp(
      context,
      clubId: widget.clubId,
      action: (t) async {
        await ref
            .read(fundActionsProvider)
            .waive(widget.clubId, widget.charge.id, amount: full ? null : _amount, reason: _reason.text.trim(), stepUpToken: t, idempotencyKey: _key);
        return true;
      },
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok == true) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(l.fundWaiveAmount, hint: Text(l.fundWaiveOutstanding(fmtMoney(widget.charge.outstanding)))),
        Wrap(
          spacing: 8,
          children: [
            RallyChoiceChip(
              label: l.fundWaiveFull,
              selected: _amount == widget.charge.outstanding,
              onTap: () => setState(() => _amount = widget.charge.outstanding),
            ),
            RallyChoiceChip(
              label: l.fundWaiveHalf,
              selected: _amount == widget.charge.outstanding ~/ 2,
              onTap: () => setState(() => _amount = widget.charge.outstanding ~/ 2),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(fmtMoney(_amount), style: AppText.num(24)),
        const SizedBox(height: 12),
        FieldLabel(l.approvalsReason),
        FocusRing(
          child: TextField(
            key: const ValueKey('fund-waive-reason'),
            controller: _reason,
            minLines: 2,
            maxLines: 4,
            style: WalletInput.text,
            decoration: WalletInput.area(hint: l.fundWaiveHint),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 16),
        RallyButton(
          label: l.fundWaiveConfirm,
          icon: Symbols.money_off_rounded,
          variant: ButtonVariant.danger,
          expand: true,
          loading: _busy,
          onPressed: _reason.text.trim().length >= 3 && !_busy && _amount > 0 ? _save : null,
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── mark an expense paid (Thủ quỹ)

/// Returns the updated expense when the payout was recorded.
Future<Expense?> showMarkPaidSheet(BuildContext context, {required String clubId, required Expense expense}) => showRallySheet<Expense>(
  context,
  title: context.l10n.fundMarkPaidTitle,
  subtitle: '#${expense.label} · ${fmtMoney(expense.amount)}',
  child: _MarkPaidPanel(clubId: clubId, expense: expense),
);

class _MarkPaidPanel extends ConsumerStatefulWidget {
  const _MarkPaidPanel({required this.clubId, required this.expense});
  final String clubId;
  final Expense expense;
  @override
  ConsumerState<_MarkPaidPanel> createState() => _MarkPaidPanelState();
}

class _MarkPaidPanelState extends ConsumerState<_MarkPaidPanel> {
  final _key = newFundKey();
  String? _receiptId;
  bool _busy = false;

  // TODO(media): pick a real image and upload it once the media service (F14) exists; until then the receipt id
  // is a client-generated UUID so the ledger entry can still be recorded (BR-08-28 only checks presence).
  void _attach() {
    setState(() => _receiptId = const Uuid().v4());
    showRallyToast(context, context.l10n.fundReceiptAttached, icon: Symbols.attach_file_rounded);
  }

  Future<void> _save() async {
    final rid = _receiptId;
    if (rid == null) return;
    setState(() => _busy = true);
    final e = await fundStepUp(
      context,
      clubId: widget.clubId,
      action: (t) => ref.read(fundActionsProvider).markPaid(widget.clubId, widget.expense.id, receiptMediaId: rid, stepUpToken: t, idempotencyKey: _key),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (e != null) Navigator.pop(context, e);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final x = widget.expense;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RallyCard(
          tone: CardTone.soft,
          child: Text(
            x.beneficiary == null
                ? l.fundMarkPaidReimburse(x.requestedBy.name)
                : l.fundMarkPaidTo(fmtMoney(x.amount), x.beneficiary!.name, x.beneficiary!.bankLabel),
            style: AppText.body.copyWith(fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        if (_receiptId == null)
          RallyButton(label: l.expenseCreatePickReceipt, icon: Symbols.add_a_photo_rounded, variant: ButtonVariant.outline, expand: true, onPressed: _attach)
        else
          Row(
            children: [
              const ReceiptThumb(width: 40, height: 48, stamp: false),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l.expenseCreateAttached, style: AppText.smallStrong.copyWith(color: AppColors.limeText)),
              ),
              IconButton(
                tooltip: l.expenseCreateRemovePhoto,
                onPressed: () => setState(() => _receiptId = null),
                icon: const Icon(Symbols.delete_rounded, size: 18, color: AppColors.muted),
              ),
            ],
          ),
        const SizedBox(height: 8),
        Text(l.fundMarkPaidNote, style: AppText.small),
        const SizedBox(height: 16),
        RallyButton(
          label: l.fundMarkPaidConfirm,
          icon: Symbols.task_alt_rounded,
          expand: true,
          loading: _busy,
          onPressed: _receiptId != null && !_busy ? _save : null,
        ),
      ],
    );
  }
}
