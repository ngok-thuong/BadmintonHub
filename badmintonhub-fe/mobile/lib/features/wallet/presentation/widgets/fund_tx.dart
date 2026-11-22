import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../data/fund_mock.dart';
import 'wallet_bits.dart';
import '../../../../l10n/l10n.dart';

/// Leading tile for a ledger row: member avatar for top-ups, semantic icon tile otherwise.
Widget txLeading(FundTx t) {
  if (t.initials != null) return RallyAvatar(initials: t.initials!, tint: t.tint);
  return switch (t.icon) {
    'hold' => const IconTile(icon: Symbols.lock_clock_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
    'water' => const IconTile(icon: Symbols.water_full_rounded, bg: AppColors.court100, fg: AppColors.court600),
    'court' => const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
    _ => const IconTile(icon: Symbols.undo_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
  };
}

String txAmount(FundTx t) => t.type == TxType.hold ? fmtMoney(t.amount) : '${t.amount > 0 ? '+' : '−'}${fmtMoney(t.amount.abs())}';

Color txColor(FundTx t) => switch (t.type) {
  TxType.income => AppColors.court600,
  TxType.hold => AppColors.gold600,
  TxType.expense => AppColors.text,
};

Widget _chip(FundTx t) => switch (t.type) {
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
        Text(txAmount(tx), style: AppText.num(15, color: txColor(tx))),
        const SizedBox(height: 2),
        _chip(tx),
      ],
    ),
  );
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
