import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../data/fund_mock.dart';
import '../../data/fund_models.dart';
import '../../data/fund_providers.dart';
import 'fund_common.dart';
import 'fund_sheets.dart';
import 'wallet_bits.dart';
import '../../../../l10n/l10n.dart';

/// Title of a ledger row. The server sends `memo or kind`: a bank-webhook top-up carries only the transfer memo
/// (`SMQ7 8QXK2M`), a row without memo the raw kind. Top-ups always read "Nạp quỹ · memo" like the seeded lines.
String ledgerRowTitle(AppLocalizations l, LedgerRow r) {
  final kind = fundEntryKindLabel(l, r.kind);
  final t = r.title.trim();
  if (t.isEmpty || t == r.kind) return kind;
  if (r.kind == 'topup' && !t.toLowerCase().contains(kind.toLowerCase())) return l.fundLedgerTopupTitle(kind, t);
  return t;
}

/// LedgerRowOut → the row view the ledger already draws (sign from the server: + into the club account).
FundTx txFromRow(AppLocalizations l, LedgerRow r) {
  final type = r.amount >= 0 ? TxType.income : TxType.expense;
  final kind = fundEntryKindLabel(l, r.kind);
  final who = r.userName;
  final sub = [fmtTime(r.occurredAt), ?(r.refLabel ?? (r.kind == 'topup' ? null : who))].join(' · ');
  return FundTx(
    type: type,
    title: ledgerRowTitle(l, r),
    subtitle: sub,
    sheetTitle: ledgerRowTitle(l, r),
    amount: r.amount,
    kind: kind,
    detail: '${fmtDate(r.occurredAt)} · ${fmtTime(r.occurredAt)}',
    reason: '',
    ref: r.refLabel ?? '',
    chip: r.kind == 'topup' ? l.fundTxMatched : kind,
    initials: r.kind == 'topup' && who != null ? fundInitials(who) : null,
    tint: fundTint(r.userId ?? r.id),
    icon: switch (r.kind) {
      'refund' => 'refund',
      'reversal' => 'reversal',
      'expense_payout' when r.category == 'court' || r.category == 'water' => r.category!,
      'expense_payout' => 'expense',
      _ => r.amount >= 0 ? 'in' : 'expense',
    },
    entryId: r.id,
    reversed: r.reversed,
    hasReceipt: r.hasReceipt,
    recordedBy: r.recordedBy,
  );
}

/// Leading tile for a ledger row: member avatar for top-ups, semantic icon tile otherwise.
Widget txLeading(FundTx t) {
  if (t.initials != null) return RallyAvatar(initials: t.initials!, tint: t.tint);
  return switch (t.icon) {
    'hold' => const IconTile(icon: Symbols.lock_clock_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
    'water' => const IconTile(icon: Symbols.water_full_rounded, bg: AppColors.court100, fg: AppColors.court600),
    'court' => const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
    'expense' => const IconTile(icon: Symbols.north_east_rounded, bg: AppColors.ink100, fg: AppColors.ink900),
    'in' => const IconTile(icon: Symbols.south_west_rounded, bg: AppColors.court100, fg: AppColors.court600),
    'reversal' => const IconTile(icon: Symbols.history_rounded, bg: AppColors.ink100, fg: AppColors.ink700),
    _ => const IconTile(icon: Symbols.undo_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
  };
}

String txAmount(FundTx t) => t.type == TxType.hold ? fmtMoney(t.amount) : '${t.amount > 0 ? '+' : '−'}${fmtMoney(t.amount.abs())}';

Color txColor(FundTx t) => switch (t.type) {
  TxType.income => AppColors.court600,
  TxType.hold => AppColors.gold600,
  TxType.expense => AppColors.text,
};

Widget _chip(BuildContext context, FundTx t) => switch (t.type) {
  _ when t.reversed => MiniChip(label: context.l10n.fundTxReversed, icon: Symbols.history_rounded),
  _ when t.hasReceipt => MiniChip(label: context.l10n.fundTxHasReceipt, icon: Symbols.attach_file_rounded),
  TxType.hold => MiniChip(label: t.chip, tone: ChipTone.gold),
  TxType.income => MiniChip(label: t.chip, icon: Symbols.done_all_rounded, tone: ChipTone.limeSoft),
  TxType.expense when t.icon == 'refund' => MiniChip(label: t.chip, tone: ChipTone.coral),
  TxType.expense => MiniChip(label: t.chip, icon: Symbols.attach_file_rounded),
};

class FundTxRow extends StatelessWidget {
  const FundTxRow({super.key, required this.tx, required this.onTap, this.divider = true});
  final FundTx tx;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) => RallyListRow(
    divider: divider,
    onTap: onTap,
    leading: txLeading(tx),
    title: tx.title,
    subtitle: tx.subtitle,
    trailing: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          txAmount(tx),
          style: AppText.num(15, color: tx.reversed ? AppColors.muted : txColor(tx)).copyWith(decoration: tx.reversed ? TextDecoration.lineThrough : null),
        ),
        const SizedBox(height: 2),
        _chip(context, tx),
      ],
    ),
  );
}

/// API ledger row → GET /journal-entries/{id} sheet (postings, memo, receipts, reverse for `fund.entry.reverse`).
Future<void> showEntrySheet(BuildContext context, {required String clubId, required FundTx tx, required FundOverview fund}) => showRallySheet<void>(
  context,
  title: tx.sheetTitle,
  subtitle: tx.detail,
  child: _EntryPanel(clubId: clubId, tx: tx, fund: fund),
);

class _EntryPanel extends ConsumerWidget {
  const _EntryPanel({required this.clubId, required this.tx, required this.fund});
  final String clubId;
  final FundTx tx;
  final FundOverview fund;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(journalEntryProvider(tx.entryId!));
    final e = async.value;
    if (e == null) {
      if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(journalEntryProvider(tx.entryId!)));
      return const FundLoading(cards: 1, hero: false);
    }
    final r = e.row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            RallyChip(label: tx.kind, tone: r.amount >= 0 ? ChipTone.court : ChipTone.coral),
            if (r.reversed) ...[const SizedBox(width: 6), RallyChip(label: l.fundTxReversed, icon: Symbols.history_rounded)],
          ],
        ),
        const SizedBox(height: 12),
        Text(
          txAmount(tx),
          style: AppText.money.copyWith(color: r.reversed ? AppColors.muted : txColor(tx), decoration: r.reversed ? TextDecoration.lineThrough : null),
        ),
        if (e.memo != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: RallyCard(
              tone: CardTone.soft,
              child: Text(e.memo!, style: AppText.body.copyWith(fontSize: 13)),
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (r.refLabel != null) FundKv(l.fundTxRef, Text(r.refLabel!, style: AppText.num(13)), divider: false),
        if (r.userName != null) FundKv(l.fundTxMember, Text(r.userName!, style: AppText.label)),
        if (fund.bank != null) FundKv(l.fundTxClubAccount, Text(fund.bank!.masked, style: AppText.num(13))),
        FundKv(l.fundTxRecordedBy, Text(r.recordedBy ?? l.fundTxReconSystem, style: AppText.label)),
        FundKv(l.fundTxReceipt, Text(e.receiptMediaIds.isEmpty ? l.fundTxNoReceipt : l.fundTxReceiptCount(e.receiptMediaIds.length), style: AppText.label)),
        if (e.postings.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l.fundTxPostings, style: AppText.micro.copyWith(letterSpacing: .84)),
          const SizedBox(height: 4),
          for (final p in e.postings)
            FundKv(
              [fundAccountLabel(l, p.accountType), ?(p.category == null ? null : fundCategoryLabel(l, p.category!)), ?p.userName].join(' · '),
              Text(fmtSigned(p.amount), style: AppText.num(13)),
            ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            if (e.receiptMediaIds.isNotEmpty)
              Expanded(
                child: RallyButton(
                  label: l.fundTxReceipt,
                  icon: Symbols.image_rounded,
                  variant: ButtonVariant.ghost,
                  // TODO(media): open the receipt image once the media service (F14) serves files.
                  onPressed: () => comingSoon(context, l.fundTxReceipt),
                ),
              ),
            if (e.receiptMediaIds.isNotEmpty && fund.caps.reverse && e.reversible) const SizedBox(width: 8),
            if (fund.caps.reverse && e.reversible)
              Expanded(
                child: RallyButton(
                  label: l.fundTxReverse,
                  icon: Symbols.history_rounded,
                  variant: ButtonVariant.dangerSoft,
                  onPressed: () => _reverse(context, ref),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _reverse(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final reason = await showReasonSheet(
      context,
      title: l.fundTxReverseTitle,
      subtitle: l.fundTxReverseBody,
      hint: l.fundTxReverseHint,
      confirm: l.fundTxReverse,
    );
    if (reason == null || !context.mounted) return;
    final ok = await fundStepUp(
      context,
      clubId: clubId,
      action: (t) async {
        await ref.read(fundActionsProvider).reverseEntry(clubId, tx.entryId!, reason: reason, stepUpToken: t);
        return true;
      },
    );
    if (ok == true && context.mounted) {
      Navigator.of(context).pop();
      showRallyToast(context, l.fundTxReversedToast, icon: Symbols.history_rounded);
    }
  }
}

/// Transaction detail sheet (`#tx-sheet`).
Future<void> showTxSheet(BuildContext context, FundTx t) => showRallySheet<void>(
  context,
  title: t.sheetTitle,
  subtitle: t.detail,
  child: Builder(
    builder: (ctx) {
      final tone = switch (t.type) {
        TxType.income => ChipTone.court,
        TxType.hold => ChipTone.gold,
        TxType.expense => ChipTone.coral,
      };
      Widget row(String k, Widget v, {bool divider = true}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(k, style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted)),
            ),
            v,
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RallyChip(label: t.kind, tone: tone),
          const SizedBox(height: 12),
          Text(txAmount(t), style: AppText.money.copyWith(color: txColor(t))),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: RallyCard(
              tone: CardTone.soft,
              child: Text(t.reason, style: AppText.body.copyWith(fontSize: 13)),
            ),
          ),
          const SizedBox(height: 8),
          row(context.l10n.fundTxRef, Text(t.ref, style: AppText.num(13)), divider: false),
          row(
            context.l10n.fundTxClubAccount,
            Text.rich(
              TextSpan(
                style: AppText.label,
                children: [
                  const TextSpan(text: 'VietinBank '),
                  TextSpan(text: '•••• 8012', style: AppText.num(13)),
                ],
              ),
            ),
          ),
          row(context.l10n.fundTxRecordedBy, Text(context.l10n.fundTxReconSystem, style: AppText.label)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: RallyButton(
                  label: context.l10n.fundTxReceipt,
                  icon: Symbols.download_rounded,
                  variant: ButtonVariant.ghost,
                  onPressed: () {
                    Navigator.pop(ctx);
                    showRallyToast(context, context.l10n.fundTxReceiptToast, icon: Symbols.download_rounded);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(
                  label: context.l10n.fundTxReport,
                  icon: Symbols.flag_rounded,
                  variant: ButtonVariant.ink,
                  onPressed: () {
                    Navigator.pop(ctx);
                    showRallyToast(context, context.l10n.fundTxReportToast(Canon.members[4].name), icon: Symbols.flag_rounded);
                  },
                ),
              ),
            ],
          ),
        ],
      );
    },
  ),
);
