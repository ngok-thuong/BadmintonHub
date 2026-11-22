// Quỹ CLB — mirrors prototype/pages/wallet/wallet.html (route /clubs/:id/fund).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/fund_mock.dart';
import 'widgets/fund_charts.dart';
import 'widgets/fund_tx.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingExpensesProvider);
    final sections = <Widget>[
      _BalanceHero(clubId: id, pendingCount: pending.length),
      _PendingCard(expenses: pending, onTap: () => context.push('/clubs/$id/fund/approvals')),
      _FlowCard(months: ref.watch(fundMonthsProvider)),
      _MixCard(slices: ref.watch(expenseMixProvider)),
      _DebtCard(clubId: id, debtor: ref.watch(membersProvider).firstWhere((p) => p.debt > 0)),
      _Ledger(groups: ref.watch(fundLedgerProvider)),
      const _BankNote(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: context.l10n.walletTitle,
        showBack: true,
        onBack: () => context.go('/clubs/$id'),
        actions: [
          RallyIconButton(icon: Symbols.notifications_rounded, tooltip: context.l10n.commonNotifications, badge: true, onPressed: () => context.go('/notifications')),
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: context.l10n.commonMore, onPressed: () => _moreSheet(context)),
        ],
      ),
      padding: EdgeInsets.fromLTRB(0, 8, 0, StatefulNavigationShell.maybeOf(context) != null && isIOS(context) ? 100 : 24),
      children: [
        ClubTabBar(active: ClubTab.fund, clubId: id),
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageGutter),
            child: Reveal(index: i, child: sections[i]),
          ),
      ],
    );
  }

  void _moreSheet(BuildContext context) => showRallySheet<void>(
    context,
    title: context.l10n.walletTitle,
    child: Column(
      children: [
        RallyListRow(
          divider: false,
          leading: const IconTile(icon: Symbols.download_rounded, bg: AppColors.court100, fg: AppColors.court600),
          title: context.l10n.walletExportStatement(11),
          subtitle: context.l10n.walletExportStatementSub('VietinBank •••• 8012'),
          onTap: () {
            Navigator.pop(context);
            showRallyToast(context, context.l10n.walletExportingToast(11), icon: Symbols.download_rounded);
          },
        ),
        RallyListRow(
          leading: const IconTile(icon: Symbols.workspace_premium_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
          title: context.l10n.walletUpgradePro,
          subtitle: context.l10n.walletUpgradeProSub,
          onTap: () {
            Navigator.pop(context);
            context.push('/clubs/$id/upgrade');
          },
        ),
      ],
    ),
  );
}

class _BalanceHero extends StatefulWidget {
  const _BalanceHero({required this.clubId, required this.pendingCount});
  final String clubId;
  final int pendingCount;
  @override
  State<_BalanceHero> createState() => _BalanceHeroState();
}

class _BalanceHeroState extends State<_BalanceHero> {
  bool _hidden = false;

  Widget _money(int v, TextStyle style) => _hidden ? Text('••••••• ₫', style: style) : CountUpText(value: v, money: true, style: style);

  @override
  Widget build(BuildContext context) {
    final white60 = Colors.white.withValues(alpha: .6);
    return RallyTilt(
      maxDeg: 6,
      child: Stack(
        children: [
          RallyHeroCard(child: _content(white60)),
          const Positioned.fill(child: ShineSweep()),
        ],
      ),
    );
  }

  Widget _content(Color white60) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Symbols.account_balance_rounded, size: 18, color: AppColors.lime400),
            const SizedBox(width: 6),
            Expanded(
              child: Text(context.l10n.walletTotalBooked, style: AppText.micro.copyWith(color: white60, letterSpacing: .8)),
            ),
            Semantics(
              button: true,
              label: context.l10n.walletToggleBalance,
              child: GestureDetector(
                onTap: () => setState(() => _hidden = !_hidden),
                child: RallyChip(label: _hidden ? context.l10n.walletShow : context.l10n.walletHide, icon: _hidden ? Symbols.visibility_off_rounded : Symbols.visibility_rounded, tone: ChipTone.glass),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _money(Canon.fundTotal, AppText.num(38, color: Colors.white, height: 42 / 38)),
        const SizedBox(height: 4),
        Row(
          children: [
            const TightLiveDot(),
            const SizedBox(width: 6),
            Expanded(
              child: Text(context.l10n.walletReconciledAt('VietinBank', '09:12'), style: AppText.small.copyWith(color: white60)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label: context.l10n.walletSplitSemantics('81%', '19%'),
          child: const FundSplitBar(available: Canon.fundAvailable, held: Canon.fundHeld),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _legend(context.l10n.walletAvailable, AppColors.lime400, white60),
                  _money(Canon.fundAvailable, AppText.num(18, color: AppColors.lime400)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _legend(context.l10n.walletHeldTonight, AppColors.gold400, white60),
                  _money(Canon.fundHeld, AppText.num(18, color: AppColors.gold400)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _HeroAction(icon: Symbols.qr_code_2_rounded, label: context.l10n.walletTopup, lime: true, onTap: () => context.push('/clubs/${widget.clubId}/fund/topup')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HeroAction(icon: Symbols.outbox_rounded, label: context.l10n.walletRequestExpense, onTap: () => context.push('/clubs/${widget.clubId}/fund/expenses/new')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HeroAction(icon: Symbols.fact_check_rounded, label: context.l10n.walletApproveExpenses, badge: widget.pendingCount, onTap: () => context.push('/clubs/${widget.clubId}/fund/approvals')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _legend(String text, Color dot, Color fg) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.label, required this.onTap, this.lime = false, this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool lime;
  final int badge;
  @override
  Widget build(BuildContext context) {
    final fg = lime ? AppColors.ink900 : Colors.white;
    // `.btn:active` → scale .97 (iOS press-dim feel), spring back.
    return Semantics(
      button: true,
      label: label,
      child: PressScale(
        scale: .97,
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: lime ? AppColors.lime400 : Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(AppRadius.buttonSm),
            border: lime ? null : Border.all(color: Colors.white.withValues(alpha: .14)),
            boxShadow: lime ? AppShadows.lime : null,
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: fg),
                    const SizedBox(height: 2),
                    Text(label, style: AppText.button.copyWith(fontSize: 12, color: fg)),
                  ],
                ),
              ),
              if (badge > 0)
                Positioned(
                  top: 6,
                  right: 8,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.coral500, borderRadius: BorderRadius.circular(99)),
                    child: Text('$badge', style: AppText.smallStrong.copyWith(fontSize: 10.5, height: 1, color: Colors.white)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.expenses, required this.onTap});
  final List<ExpenseSummary> expenses;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final total = expenses.fold<int>(0, (s, e) => s + e.amount);
    return RallyCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          const IconTile(icon: Symbols.pending_actions_rounded, bg: AppColors.gold100, fg: AppColors.goldText, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.walletPendingCount(expenses.length), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                Text.rich(
                  TextSpan(
                    style: AppText.small,
                    children: [
                      const TextSpan(text: '#EXP-1042 cầu AS40 · #EXP-1043 sân giải T12 '),
                      TextSpan(text: context.l10n.walletNeedsTwo, style: AppText.smallStrong),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmtMoney(total), style: AppText.num(15)),
              Row(
                children: [
                  Text('Xem', style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court600)),
                  const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FlowCard extends StatefulWidget {
  const _FlowCard({required this.months});
  final List<FundMonth> months;
  @override
  State<_FlowCard> createState() => _FlowCardState();
}

class _FlowCardState extends State<_FlowCard> {
  late int _sel = widget.months.length - 1;

  @override
  Widget build(BuildContext context) {
    final m = widget.months[_sel];
    final last = _sel == widget.months.length - 1;
    final up = m.net >= 0;
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: context.l10n.walletCashflowTitle,
            icon: Symbols.bar_chart_rounded,
            trailing: Row(children: [_key(context.l10n.walletIncome, AppColors.court600), const SizedBox(width: 12), _key(context.l10n.walletExpense, AppColors.coral500)]),
          ),
          RallyCard(
            tone: CardTone.soft,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Column(
                      key: ValueKey(_sel),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(last ? context.l10n.walletMonthToDate(11, '19/11') : context.l10n.walletMonthYear(m.label.substring(1), 2026), style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                        Text.rich(
                          TextSpan(
                            style: AppText.smallStrong.copyWith(fontSize: 12.5),
                            children: [
                              TextSpan(text: context.l10n.walletIncomePrefix),
                              TextSpan(
                                text: fmtMoney(m.income),
                                style: AppText.num(12.5, color: AppColors.court600),
                              ),
                              TextSpan(text: context.l10n.walletExpensePrefix),
                              TextSpan(
                                text: fmtMoney(m.expense),
                                style: AppText.num(12.5, color: AppColors.coral600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                RallyChip(label: '${up ? '+' : '−'}${fmtInt(m.net.abs())}', icon: up ? Symbols.trending_up_rounded : Symbols.trending_down_rounded, tone: up ? ChipTone.limeSoft : ChipTone.coral),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: context.l10n.walletCashflowSemantics,
            child: CashflowChart(months: widget.months, selected: _sel, onSelect: (i) => setState(() => _sel = i)),
          ),
        ],
      ),
    );
  }

  Widget _key(String label, Color c) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 4),
      Text(label, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
    ],
  );
}

class _MixCard extends StatelessWidget {
  const _MixCard({required this.slices});
  final List<ExpenseSlice> slices;
  @override
  Widget build(BuildContext context) => RallyCard(
    child: Column(
      children: [
        SectionHeader(
          title: context.l10n.walletMixTitle(11),
          icon: Symbols.donut_large_rounded,
          trailing: Text(context.l10n.walletCategoryCount(slices.length), style: AppText.small),
        ),
        Row(
          children: [
            ExpenseDonut(slices: slices),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                children: [
                  for (final s in slices)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: Color(s.colorValue), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(s.name, style: AppText.label.copyWith(fontWeight: FontWeight.w600)),
                          ),
                          Text(fmtMoney(s.amount), style: AppText.num(13)),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '${s.percent}%',
                              textAlign: TextAlign.right,
                              style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.clubId, required this.debtor});
  final String clubId;
  final Player debtor;
  @override
  Widget build(BuildContext context) => RallyCard(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              const Icon(Symbols.running_with_errors_rounded, size: 20, color: AppColors.coral500),
              const SizedBox(width: 6),
              Expanded(child: Text(context.l10n.walletDebtTitle, style: AppText.section)),
              GestureDetector(
                onTap: () => showRallyToast(context, context.l10n.walletRemindDuesToast('T11', 5), icon: Symbols.send_rounded),
                child: Text(context.l10n.walletRemindDues, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
              ),
            ],
          ),
        ),
        RallyCard(
          tone: CardTone.soft,
          color: AppColors.coral100.withValues(alpha: .6),
          onTap: () => context.push('/clubs/$clubId/members/${debtor.id}/grace'),
          child: Row(
            children: [
              RallyAvatar(initials: debtor.initials, tint: 2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(debtor.name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 6),
                        MiniChip(label: context.l10n.debtGraceRestricted, tone: ChipTone.coral),
                      ],
                    ),
                    Text('Quỹ T10 + T11 · buổi 12/11', style: AppText.small),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmtMoney(debtor.debt), style: AppText.num(16, color: AppColors.coral600)),
                  Row(
                    children: [
                      Text(context.l10n.walletExtend, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court600)),
                      const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(context.l10n.walletDuesPerPerson(11, fmtMoney(Canon.monthlyDues)), style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            ),
            Text('19/24', style: AppText.num(12)),
          ],
        ),
        const SizedBox(height: 6),
        const SizedBox(
          width: double.infinity,
          child: RallyProgressBar(value: .79, color: AppColors.lime500, track: AppColors.ink100),
        ),
      ],
    ),
  );
}

class _Ledger extends StatefulWidget {
  const _Ledger({required this.groups});
  final List<FundTxGroup> groups;
  @override
  State<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends State<_Ledger> {
  String _filter = 'all';

  bool _show(FundTx t) => _filter == 'all' || (_filter == 'in' && t.type == TxType.income) || (_filter == 'out' && t.type == TxType.expense);

  @override
  Widget build(BuildContext context) {
    final groups = [
      for (final g in widget.groups)
        if (g.items.any(_show)) g,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.walletLedger,
          icon: Symbols.receipt_long_rounded,
          linkLabel: context.l10n.walletExport,
          onLink: () => showRallyToast(context, context.l10n.walletExportingToast(11), icon: Symbols.download_rounded),
        ),
        WalletSeg<String>(
          items: {
            'all': WalletSegItem(context.l10n.commonAll),
            'in': WalletSegItem(context.l10n.walletIncome, icon: Symbols.south_west_rounded),
            'out': WalletSegItem(context.l10n.walletExpense, icon: Symbols.north_east_rounded),
          },
          value: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 12),
        RallyCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: AnimatedSize(
            duration: AppMotion.base,
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var gi = 0; gi < groups.length; gi++) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 4), // `.tx-group-label:first-child` → 2px top
                    child: Row(
                      children: [
                        Expanded(child: Text(groups[gi].label.toUpperCase(), style: AppText.micro.copyWith(fontSize: 11, letterSpacing: .66))),
                        Text(fmtSigned(groups[gi].net), style: AppText.num(11, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  for (final (i, t) in groups[gi].items.where(_show).indexed) FundTxRow(tx: t, divider: i > 0, onTap: () => showTxSheet(context, t)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BankNote extends StatelessWidget {
  const _BankNote();
  @override
  Widget build(BuildContext context) => RallyCard(
    tone: CardTone.flat,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconTile(icon: Symbols.verified_user_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.walletBankNoteTitle, style: AppText.label.copyWith(fontSize: 13.5)),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(
                  style: AppText.small.copyWith(height: 1.5),
                  children: [
                    const TextSpan(text: 'VietinBank '),
                    TextSpan(text: '•••• 8012', style: AppText.num(12)),
                    TextSpan(text: context.l10n.walletBankHolderPrefix),
                    TextSpan(text: Canon.bankHolder, style: AppText.smallStrong),
                    TextSpan(text: context.l10n.walletBankNoteBody),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
