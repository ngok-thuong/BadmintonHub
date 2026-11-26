// Quỹ CLB — mirrors prototype/pages/wallet/wallet.html (route /clubs/:id/fund).
// Data: GET /clubs/{id}/fund (+ /funds/{fid}/summary, /ledger, /debts) via fund_providers.dart; signed out →
// the CANON preview. Buttons follow FundOverview.caps (F04 §2.2 permission matrix).
import '../../notifications/presentation/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubDetailProvider, clubLiveModeProvider;
import '../data/fund_errors.dart';
import '../data/fund_mock.dart';
import '../data/fund_models.dart';
import '../data/fund_providers.dart';
import 'widgets/fund_charts.dart';
import 'widgets/fund_common.dart';
import 'widgets/fund_sheets.dart';
import 'widgets/fund_tx.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(clubLiveModeProvider) == true;
    final async = ref.watch(fundOverviewProvider(id));
    final f = async.value;
    final clubName = live ? ref.watch(clubDetailProvider(id)).value?.name ?? '' : Canon.smashers.name;
    final List<Widget> sections;
    if (f == null) {
      sections = [async.hasError ? FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(fundOverviewProvider(id))) : const FundLoading()];
    } else {
      sections = [
        if (f.bankLinked) _BalanceHero(clubId: id, fund: f, live: live) else _BankNotLinked(clubId: id, fund: f),
        if (live && f.bankLinked && !f.openingBalanceSet && f.caps.updateAccount) _OpeningRow(onTap: () => showOpeningBalanceSheet(context, id)),
        if (f.pendingApprovals != null) _PendingCard(count: f.pendingApprovals!, live: live, onTap: () => context.push('/clubs/$id/fund/approvals')),
        if (live && f.unmatched != null && f.caps.confirmPayments) _UnmatchedRow(count: f.unmatched!, onTap: () => showUnmatchedSheet(context, id)),
        if (live && (f.me.debt > 0 || f.me.credit > 0)) _MyFundCard(clubId: id, me: f.me),
        _SummarySection(clubId: id, live: live),
        if (f.caps.viewDebts)
          _DebtCard(clubId: id, fund: f, live: live)
        else if (f.dues != null)
          RallyCard(
            child: _DuesProgress(dues: f.dues!, monthlyDues: f.monthlyDues),
          ),
        _Ledger(clubId: id, fund: f, live: live),
        if (f.bank != null) _BankNote(bank: f.bank!, live: live),
      ];
    }
    return RallyPage(
      appBar: RallyAppBar(
        kicker: clubName,
        title: context.l10n.walletTitle,
        showBack: true,
        onBack: () => context.go('/clubs/$id'),
        actions: [
          const NotificationBell(),
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: context.l10n.commonMore, onPressed: () => _moreSheet(context, f, live)),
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

  void _moreSheet(BuildContext context, FundOverview? f, bool live) {
    final l = context.l10n;
    final bank = live ? f?.bank?.masked ?? '—' : Canon.bankMasked;
    final month = live ? DateTime.now().month : 11;
    showRallySheet<void>(
      context,
      title: l.walletTitle,
      child: Column(
        children: [
          RallyListRow(
            divider: false,
            leading: const IconTile(icon: Symbols.download_rounded, bg: AppColors.court100, fg: AppColors.court600),
            title: l.walletExportStatement(month),
            subtitle: l.walletExportStatementSub(bank),
            onTap: () {
              Navigator.pop(context);
              // Exports are Pro (UC-08-14) and not wired yet.
              live
                  ? comingSoon(context, l.walletExportStatement(month))
                  : showRallyToast(context, l.walletExportingToast(month), icon: Symbols.download_rounded);
            },
          ),
          if (live && f != null) ...[
            RallyListRow(
              leading: const IconTile(icon: Symbols.gavel_rounded, bg: AppColors.ink100, fg: AppColors.ink900),
              title: l.fundPolicyTitle,
              subtitle: f.caps.updatePolicy ? l.fundPolicyEditHint : l.fundPolicyViewHint,
              onTap: () {
                Navigator.pop(context);
                showPolicySheet(context, id, canEdit: f.caps.updatePolicy);
              },
            ),
            if (f.caps.updateAccount)
              RallyListRow(
                leading: const IconTile(icon: Symbols.account_balance_rounded, bg: AppColors.court100, fg: AppColors.court600),
                title: f.bankLinked ? l.fundRelinkBank : l.fundLinkBank,
                subtitle: f.bank?.masked ?? l.fundBankNotLinkedTitle,
                onTap: () {
                  Navigator.pop(context);
                  showLinkBankSheet(context, id, current: f.bank);
                },
              ),
            if (f.caps.updateAccount && f.bankLinked && !f.openingBalanceSet)
              RallyListRow(
                leading: const IconTile(icon: Symbols.savings_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
                title: l.fundOpeningTitle,
                subtitle: l.fundOpeningSubtitle,
                onTap: () {
                  Navigator.pop(context);
                  showOpeningBalanceSheet(context, id);
                },
              ),
          ],
          RallyListRow(
            leading: const IconTile(icon: Symbols.workspace_premium_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
            title: l.walletUpgradePro,
            subtitle: l.walletUpgradeProSub,
            onTap: () {
              Navigator.pop(context);
              context.push('/clubs/$id/upgrade');
            },
          ),
        ],
      ),
    );
  }
}

class _BalanceHero extends StatefulWidget {
  const _BalanceHero({required this.clubId, required this.fund, required this.live});
  final String clubId;
  final FundOverview fund;
  final bool live;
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

  String _reconciled(AppLocalizations l) {
    final f = widget.fund;
    final bank = f.bank?.label ?? '';
    final t = f.lastReconciledAt;
    if (t == null) return l.fundNotReconciledYet;
    if (!widget.live) return l.walletReconciledAt(bank, fmtTime(t));
    final now = DateTime.now();
    final today = t.year == now.year && t.month == now.month && t.day == now.day;
    return today ? l.walletReconciledAt(bank, fmtTime(t)) : l.fundReconciledAtDate(bank, fmtTime(t), fmtDate(t));
  }

  Widget _content(Color white60) {
    final l = context.l10n;
    final f = widget.fund;
    final caps = f.caps;
    final total = f.available + f.held;
    final availPct = total <= 0 ? 100 : (f.available * 100 / total).round();
    final actions = <Widget>[
      if (caps.topup)
        _HeroAction(icon: Symbols.qr_code_2_rounded, label: l.walletTopup, lime: true, onTap: () => context.push('/clubs/${widget.clubId}/fund/topup')),
      if (caps.createExpense)
        _HeroAction(icon: Symbols.outbox_rounded, label: l.walletRequestExpense, onTap: () => context.push('/clubs/${widget.clubId}/fund/expenses/new')),
      if (caps.handlesExpenses || caps.createExpense)
        _HeroAction(
          icon: Symbols.fact_check_rounded,
          label: caps.handlesExpenses ? l.walletApproveExpenses : l.fundMyExpenses,
          badge: caps.handlesExpenses ? f.pendingApprovals?.count ?? 0 : 0,
          onTap: () => context.push('/clubs/${widget.clubId}/fund/approvals'),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Symbols.account_balance_rounded, size: 18, color: AppColors.lime400),
            const SizedBox(width: 6),
            Expanded(
              child: Text(l.walletTotalBooked, style: AppText.micro.copyWith(color: white60, letterSpacing: .8)),
            ),
            Semantics(
              button: true,
              label: l.walletToggleBalance,
              child: GestureDetector(
                onTap: () => setState(() => _hidden = !_hidden),
                child: RallyChip(
                  label: _hidden ? l.walletShow : l.walletHide,
                  icon: _hidden ? Symbols.visibility_off_rounded : Symbols.visibility_rounded,
                  tone: ChipTone.glass,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // One readable value for screen readers instead of the count-up's moving digits (T-6).
        Semantics(
          key: const Key('wallet_balance'),
          container: true,
          label: _hidden ? l.walletBalanceHiddenSemantics : l.walletBalanceSemantics(fmtMoney(f.balance)),
          excludeSemantics: true,
          child: _money(f.balance, AppText.num(38, color: Colors.white, height: 42 / 38)),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            f.reconcileDelayed ? const Icon(Symbols.schedule_rounded, size: 14, color: AppColors.gold400) : const TightLiveDot(),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                f.reconcileDelayed ? l.fundReconcileDelayed : _reconciled(l),
                style: AppText.small.copyWith(color: f.reconcileDelayed ? AppColors.gold400 : white60),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label: l.walletSplitSemantics('$availPct%', '${100 - availPct}%'),
          child: FundSplitBar(available: f.available, held: f.held),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _legend(l.walletAvailable, AppColors.lime400, white60),
                  _money(f.available, AppText.num(18, color: AppColors.lime400)),
                ],
              ),
            ),
            Expanded(
              child: Semantics(
                button: widget.live,
                child: GestureDetector(
                  onTap: widget.live ? () => showHoldsSheet(context, widget.clubId) : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _legend(widget.live ? l.fundHeldLabel : l.walletHeldTonight, AppColors.gold400, white60),
                      _money(f.held, AppText.num(18, color: AppColors.gold400)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: actions[i])],
            ],
          ),
        ],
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

/// `bank_linked == false`: the fund cannot take VietQR top-ups yet. Chairman (fund.account.update) links it here.
class _BankNotLinked extends StatelessWidget {
  const _BankNotLinked({required this.clubId, required this.fund});
  final String clubId;
  final FundOverview fund;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final can = fund.caps.updateAccount;
    return RallyCard(
      key: const Key('fund_bank_not_linked'),
      child: RallyStateView(
        icon: Symbols.account_balance_rounded,
        title: l.fundBankNotLinkedTitle,
        message: can ? l.fundBankNotLinkedChair : l.fundBankNotLinkedMember,
        primaryLabel: can ? l.fundLinkBank : null,
        onPrimary: can ? () => showLinkBankSheet(context, clubId) : null,
      ),
    );
  }
}

class _OpeningRow extends StatelessWidget {
  const _OpeningRow({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => RallyCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        const IconTile(icon: Symbols.savings_rounded, bg: AppColors.gold100, fg: AppColors.goldText, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.fundOpeningTitle, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text(context.l10n.fundOpeningSubtitle, style: AppText.small),
            ],
          ),
        ),
        const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
      ],
    ),
  );
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.count, required this.live, required this.onTap});
  final CountAmount count;
  final bool live;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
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
                Text(l.walletPendingCount(count.count), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                if (live)
                  Text(l.fundPendingHint, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis)
                else
                  Text.rich(
                    TextSpan(
                      style: AppText.small,
                      children: [
                        const TextSpan(text: '#EXP-1042 cầu AS40 · #EXP-1043 sân giải T12 '),
                        TextSpan(text: l.walletNeedsTwo, style: AppText.smallStrong),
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
              Text(fmtMoney(count.amount), style: AppText.num(15)),
              Row(
                children: [
                  Text(l.fundView, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court600)),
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

/// Money that reached the club account but matched no top-up code (Thủ quỹ assigns or ignores it).
class _UnmatchedRow extends StatelessWidget {
  const _UnmatchedRow({required this.count, required this.onTap});
  final CountAmount count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => RallyCard(
    key: const Key('fund_unmatched'),
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        const IconTile(icon: Symbols.help_rounded, bg: AppColors.coral100, fg: AppColors.coral600, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.fundUnmatchedCount(count.count), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text(context.l10n.fundUnmatchedHint, style: AppText.small),
            ],
          ),
        ),
        Text(fmtMoney(count.amount), style: AppText.num(15)),
        const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
      ],
    ),
  );
}

/// "Của bạn": my debt (coral) or prepaid credit, tap → my open charges.
class _MyFundCard extends StatelessWidget {
  const _MyFundCard({required this.clubId, required this.me});
  final String clubId;
  final MyFund me;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final debt = me.debt > 0;
    return RallyCard(
      key: const Key('fund_me'),
      onTap: () => showMyChargesSheet(context, clubId),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          IconTile(
            icon: debt ? Symbols.running_with_errors_rounded : Symbols.savings_rounded,
            bg: debt ? AppColors.coral100 : AppColors.lime100,
            fg: debt ? AppColors.coral600 : AppColors.limeText,
            filled: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(debt ? l.fundMyDebt : l.fundMyCredit, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    if (me.restricted) ...[const SizedBox(width: 6), MiniChip(label: l.debtGraceRestricted, tone: ChipTone.coral)],
                  ],
                ),
                Text(debt ? l.fundMyDebtSub(me.openCharges) : l.fundMyCreditSub, style: AppText.small),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmtMoney(debt ? me.debt : me.credit), style: AppText.num(16, color: debt ? AppColors.coral600 : AppColors.text)),
              if (me.credit > 0 && debt) Text(l.fundCreditLine(fmtMoney(me.credit)), style: AppText.small.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 6-month cash flow + expense mix from GET /funds/{id}/summary.
class _SummarySection extends ConsumerWidget {
  const _SummarySection({required this.clubId, required this.live});
  final String clubId;
  final bool live;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(fundSummaryProvider(clubId));
    final s = async.value;
    if (s == null) {
      if (async.hasError) return FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(fundSummaryProvider(clubId)));
      return const FundLoading(cards: 1, hero: false);
    }
    final mixTotal = s.categories.fold(0, (a, c) => a + c.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.months.isNotEmpty) _FlowCard(months: s.months, today: live ? DateTime.now() : Canon.today),
        if (mixTotal > 0) ...[
          const SizedBox(height: AppSpace.sectionGap),
          _MixCard(month: s.months.isEmpty ? DateTime.now().month : periodMonth(s.months.last.period), slices: _slices(context.l10n, s.categories, mixTotal)),
        ],
      ],
    );
  }

  static List<ExpenseSlice> _slices(AppLocalizations l, List<CategoryAmount> cats, int total) => [
    for (final c in cats)
      if (c.amount > 0) ExpenseSlice(fundCategoryLabel(l, c.category), c.amount, (c.amount * 100 / total).round(), fundCategoryColor(c.category)),
  ];
}

class _FlowCard extends StatefulWidget {
  const _FlowCard({required this.months, required this.today});
  final List<MonthSummary> months;
  final DateTime today;
  @override
  State<_FlowCard> createState() => _FlowCardState();
}

class _FlowCardState extends State<_FlowCard> {
  late int _sel = widget.months.length - 1;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sel = _sel.clamp(0, widget.months.length - 1);
    final m = widget.months[sel];
    final last = sel == widget.months.length - 1;
    final up = m.net >= 0;
    final bars = [for (final x in widget.months) FundMonth('T${periodMonth(x.period)}', x.income, x.expense)];
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: l.walletCashflowTitle,
            icon: Symbols.bar_chart_rounded,
            trailing: Row(children: [_key(l.walletIncome, AppColors.court600), const SizedBox(width: 12), _key(l.walletExpense, AppColors.coral500)]),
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
                      key: ValueKey(sel),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          last
                              ? l.walletMonthToDate(periodMonth(m.period), fmtDate(widget.today))
                              : l.walletMonthYear('${periodMonth(m.period)}', periodYear(m.period)),
                          style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                        Text.rich(
                          TextSpan(
                            style: AppText.smallStrong.copyWith(fontSize: 12.5),
                            children: [
                              TextSpan(text: l.walletIncomePrefix),
                              TextSpan(
                                text: fmtMoney(m.income),
                                style: AppText.num(12.5, color: AppColors.court600),
                              ),
                              TextSpan(text: l.walletExpensePrefix),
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
                RallyChip(
                  label: '${up ? '+' : '−'}${fmtInt(m.net.abs())}',
                  icon: up ? Symbols.trending_up_rounded : Symbols.trending_down_rounded,
                  tone: up ? ChipTone.limeSoft : ChipTone.coral,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: l.walletCashflowSemantics,
            child: CashflowChart(months: bars, selected: sel, onSelect: (i) => setState(() => _sel = i)),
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
  const _MixCard({required this.month, required this.slices});
  final int month;
  final List<ExpenseSlice> slices;
  @override
  Widget build(BuildContext context) => RallyCard(
    child: Column(
      children: [
        SectionHeader(
          title: context.l10n.walletMixTitle(month),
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

class _DuesProgress extends StatelessWidget {
  const _DuesProgress({required this.dues, required this.monthlyDues});
  final DuesProgress dues;
  final int monthlyDues;
  @override
  Widget build(BuildContext context) => Column(
    key: const Key('fund_dues'),
    children: [
      Row(
        children: [
          Expanded(
            child: Text(context.l10n.walletDuesPerPerson(dues.month, fmtMoney(monthlyDues)), style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
          ),
          Text('${dues.paid}/${dues.total}', style: AppText.num(12)),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: double.infinity,
        child: RallyProgressBar(value: dues.ratio, color: AppColors.lime500, track: AppColors.ink100),
      ),
    ],
  );
}

/// Debts list (members.view_debt) + monthly dues progress.
class _DebtCard extends ConsumerStatefulWidget {
  const _DebtCard({required this.clubId, required this.fund, required this.live});
  final String clubId;
  final FundOverview fund;
  final bool live;
  @override
  ConsumerState<_DebtCard> createState() => _DebtCardState();
}

class _DebtCardState extends ConsumerState<_DebtCard> {
  bool _reminding = false;

  Future<void> _remind(List<DebtRow> debts) async {
    final l = context.l10n;
    if (!widget.live) {
      showRallyToast(context, l.walletRemindDuesToast('T11', 5), icon: Symbols.send_rounded);
      return;
    }
    if (debts.isEmpty || _reminding) return;
    setState(() => _reminding = true);
    try {
      final r = await ref.read(fundActionsProvider).remind(widget.clubId, [for (final d in debts) d.userId]);
      if (!mounted) return;
      showRallyToast(
        context,
        r.sent.isEmpty && r.rateLimited ? l.fundErrRemindLimited : l.fundRemindSent(r.sent.length, r.skipped.length),
        icon: Symbols.send_rounded,
      );
    } catch (e) {
      if (mounted) showFundError(context, e);
    } finally {
      if (mounted) setState(() => _reminding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(fundDebtsProvider(widget.clubId));
    final debts = async.value;
    final f = widget.fund;
    return RallyCard(
      key: const Key('fund_debts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                const Icon(Symbols.running_with_errors_rounded, size: 20, color: AppColors.coral500),
                const SizedBox(width: 6),
                Expanded(child: Text(l.walletDebtTitle, style: AppText.section)),
                if (debts != null && debts.isNotEmpty && widget.fund.caps.remind)
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      onTap: () => _remind(debts),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l.walletRemindDues,
                          style: AppText.smallStrong.copyWith(color: _reminding ? AppColors.muted : AppColors.court600, fontSize: 12.5),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (debts == null)
            async.hasError
                ? Text(fundErrorText(l, async.error!), style: AppText.small.copyWith(color: AppColors.coral600))
                : const Skeleton(height: 56, radius: 16)
          else if (debts.isEmpty)
            Text(l.fundNoDebtors, style: AppText.small)
          else
            for (final (i, d) in debts.take(3).indexed) ...[if (i > 0) const SizedBox(height: 8), _debtRow(d)],
          if (debts != null && debts.length > 3)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(l.fundMoreDebtors(debts.length - 3), style: AppText.small),
            ),
          if (f.dues != null) ...[const SizedBox(height: 12), _DuesProgress(dues: f.dues!, monthlyDues: f.monthlyDues)],
        ],
      ),
    );
  }

  Widget _debtRow(DebtRow d) {
    final l = context.l10n;
    final canGrace = f.caps.grantGrace && d.memberId != null && d.grace == null;
    final sub = widget.live ? l.fundDebtSub(d.openCharges, d.oldestDue == null ? '' : fmtDate(d.oldestDue!)) : 'Quỹ T10 + T11 · buổi 12/11';
    return RallyCard(
      tone: CardTone.soft,
      color: AppColors.coral100.withValues(alpha: .6),
      onTap: d.memberId == null ? null : () => context.push('/clubs/${widget.clubId}/members/${d.memberId}/grace'),
      child: Row(
        children: [
          RallyAvatar(initials: widget.live ? fundInitials(d.name) : Canon.byId(d.userId).initials, tint: 2),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        d.name,
                        style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (d.grace != null)
                      MiniChip(label: l.fundGraceChip, tone: ChipTone.gold)
                    else if (d.restricted)
                      MiniChip(label: l.debtGraceRestricted, tone: ChipTone.coral),
                  ],
                ),
                Text(d.grace != null ? l.fundGraceUntilShort(fmtDate(d.grace!.endsAt)) : sub, style: AppText.small),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmtMoney(d.debt), style: AppText.num(16, color: AppColors.coral600)),
              if (canGrace)
                Row(
                  children: [
                    Text(l.walletExtend, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court600)),
                    const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  FundOverview get f => widget.fund;
}

class _Ledger extends ConsumerStatefulWidget {
  const _Ledger({required this.clubId, required this.fund, required this.live});
  final String clubId;
  final FundOverview fund;
  final bool live;
  @override
  ConsumerState<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends ConsumerState<_Ledger> {
  String _filter = 'all';

  bool _show(FundTx t) => _filter == 'all' || (_filter == 'in' && t.type == TxType.income) || (_filter == 'out' && t.type == TxType.expense);

  String _dayLabel(AppLocalizations l, DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(d).inDays;
    final name = diff == 0 ? l.commonToday : (diff == 1 ? l.fundYesterday : fmtWeekday(d));
    return '$name · ${fmtDate(d)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final List<Widget> body;
    Widget? more;
    if (!widget.live) {
      final groups = [
        for (final g in FundMock.ledger)
          if (g.items.any(_show)) g,
      ];
      body = [
        for (var gi = 0; gi < groups.length; gi++) ...[
          _groupHeader(groups[gi].label, groups[gi].net),
          for (final (i, t) in groups[gi].items.where(_show).indexed) FundTxRow(tx: t, divider: i > 0, onTap: () => showTxSheet(context, t)),
        ],
      ];
    } else {
      final key = (widget.clubId, _filter);
      final async = ref.watch(fundLedgerStateProvider(key));
      final st = async.value;
      if (st == null) {
        body = [
          async.hasError
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: FundErrorCard(error: async.error!, onRetry: () => ref.invalidate(fundLedgerStateProvider(key))),
                )
              : const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Skeleton(height: 120, radius: 16)),
        ];
      } else if (st.rows.isEmpty) {
        body = [RallyStateView(icon: Symbols.receipt_long_rounded, title: l.fundLedgerEmpty, message: l.fundLedgerEmptyBody)];
      } else {
        final groups = groupLedgerByDay(st.rows);
        body = [
          for (final g in groups) ...[
            _groupHeader(_dayLabel(l, g.$1), g.$2.where((r) => !r.reversed).fold(0, (s, r) => s + r.amount)),
            for (final (i, r) in g.$2.indexed)
              Builder(
                builder: (_) {
                  final t = txFromRow(l, r);
                  return FundTxRow(
                    tx: t,
                    divider: i > 0,
                    onTap: () => showEntrySheet(context, clubId: widget.clubId, tx: t, fund: widget.fund),
                  );
                },
              ),
          ],
        ];
        if (st.hasMore) {
          more = Padding(
            padding: const EdgeInsets.only(top: 8),
            child: RallyButton(
              label: l.fundLoadMore,
              variant: ButtonVariant.ghost,
              size: ButtonSize.sm,
              loading: st.loadingMore,
              expand: true,
              onPressed: () => ref.read(fundLedgerStateProvider(key).notifier).loadMore().catchError((Object e) {
                if (context.mounted) showFundError(context, e);
              }),
            ),
          );
        }
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l.walletLedger,
          icon: Symbols.receipt_long_rounded,
          linkLabel: l.walletExport,
          onLink: () => widget.live ? comingSoon(context, l.walletExport) : showRallyToast(context, l.walletExportingToast(11), icon: Symbols.download_rounded),
        ),
        WalletSeg<String>(
          items: {
            'all': WalletSegItem(l.commonAll),
            'in': WalletSegItem(l.walletIncome, icon: Symbols.south_west_rounded),
            'out': WalletSegItem(l.walletExpense, icon: Symbols.north_east_rounded),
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...body, ?more]),
          ),
        ),
      ],
    );
  }

  Widget _groupHeader(String label, int net) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 4), // `.tx-group-label:first-child` → 2px top
    child: Row(
      children: [
        Expanded(child: Text(label.toUpperCase(), style: AppText.micro.copyWith(fontSize: 11, letterSpacing: .66))),
        Text(fmtSigned(net), style: AppText.num(11, color: AppColors.muted)),
      ],
    ),
  );
}

class _BankNote extends StatelessWidget {
  const _BankNote({required this.bank, required this.live});
  final FundBank bank;
  final bool live;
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
                    TextSpan(text: '${bank.label} '),
                    TextSpan(text: bank.accountMasked, style: AppText.num(12)),
                    TextSpan(text: context.l10n.walletBankHolderPrefix),
                    TextSpan(text: bank.accountHolder, style: AppText.smallStrong),
                    TextSpan(text: live ? context.l10n.fundBankNoteBody : context.l10n.walletBankNoteBody),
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
