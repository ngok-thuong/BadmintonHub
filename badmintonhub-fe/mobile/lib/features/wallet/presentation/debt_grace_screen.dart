// Gia hạn nợ 7 ngày — mirrors prototype/pages/wallet/debt-grace.html (route /clubs/:id/members/:mid/grace).
// Signed in: the debtor row from GET /funds/{fid}/debts (by member id), open charges from …/charges?user_id=,
// grace length from the finance policy. Confirm → POST /clubs/{id}/members/{mid}/grace-periods {commit: true}
// with the OTP step-up (`fund.grace.grant`); the commitment box is never pre-ticked (BR). Waive a charge →
// POST /charges/{id}/waive (`fund.charge.waive`), remind → POST /funds/{fid}/reminders. Signed out: CANON preview.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubDetailProvider, clubLiveModeProvider;
import '../data/fund_api.dart' show newFundKey;
import '../data/fund_mock.dart';
import '../data/fund_models.dart';
import '../data/fund_providers.dart';
import 'widgets/fund_common.dart';
import 'widgets/fund_sheets.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class DebtGraceScreen extends ConsumerStatefulWidget {
  const DebtGraceScreen({super.key, required this.id, required this.mid});
  final String id;
  final String mid;

  @override
  ConsumerState<DebtGraceScreen> createState() => _DebtGraceScreenState();
}

/// What the screen shows, from the mock or the API.
class _Vm {
  const _Vm({
    required this.debtor,
    required this.chairman,
    required this.chairmanRole,
    required this.items,
    required this.total,
    required this.start,
    required this.end,
    required this.days,
    required this.bank,
    required this.bankMasked,
    required this.restricted,
    this.sub,
    this.grace,
    this.caps = FundCaps.all,
    this.userId,
  });
  final Player debtor, chairman;
  final String chairmanRole, bank, bankMasked;
  final List<FundCharge> items;
  final int total, days;
  final DateTime start, end;
  final bool restricted;
  final String? sub, userId;
  final GraceBrief? grace;
  final FundCaps caps;
}

class _DebtGraceScreenState extends ConsumerState<DebtGraceScreen> {
  bool _agree = false; // guarantee is NOT pre-ticked
  int _agreeTick = 0;

  void _toggle() => setState(() {
    _agree = !_agree;
    if (_agree) _agreeTick++;
  });
  bool _sending = false;
  bool _reminding = false;
  late final bool _live = ref.read(clubLiveModeProvider) == true;
  late final _note = TextEditingController(text: _live ? '' : 'Quốc Anh báo có việc gia đình, hẹn chuyển khoản trước 26/11.');
  final _idemKey = newFundKey();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _note.dispose();
    super.dispose();
  }

  String _remaining(_Vm vm) {
    final ms = vm.end.difference(DateTime.now());
    if (ms.isNegative || ms.inDays >= vm.days) return context.l10n.fundGraceRemainingFull(vm.days);
    final h = (ms.inHours % 24).toString().padLeft(2, '0'), m = (ms.inMinutes % 60).toString().padLeft(2, '0');
    return context.l10n.debtGraceRemaining(ms.inDays, '$h:$m');
  }

  Future<void> _confirm(_Vm vm) async {
    if (!_live) {
      setState(() => _sending = true);
      HapticFeedback.mediumImpact();
      showConfetti(context, count: 40);
      showRallyToast(context, context.l10n.debtGraceExtendedToast(vm.debtor.name, '23:59 · 26/11/2026'), icon: Symbols.verified_user_rounded);
      await Future<void>.delayed(const Duration(milliseconds: 1300));
      if (mounted) context.go('/clubs/${widget.id}/members');
      return;
    }
    setState(() => _sending = true);
    final note = _note.text.trim();
    final g = await fundStepUp(
      context,
      clubId: widget.id,
      subtitle: context.l10n.fundGraceStepUp(vm.debtor.name, fmtMoney(vm.total)),
      action: (t) =>
          ref.read(fundActionsProvider).grantGrace(widget.id, widget.mid, note: note.isEmpty ? null : note, stepUpToken: t, idempotencyKey: _idemKey),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (g == null) return;
    HapticFeedback.mediumImpact();
    showConfetti(context, count: 40);
    showRallyToast(
      context,
      context.l10n.debtGraceExtendedToast(vm.debtor.name, '${fmtTime(g.endsAt)} · ${fmtDateFull(g.endsAt)}'),
      icon: Symbols.verified_user_rounded,
    );
    context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/fund');
  }

  Future<void> _cancelGrace(_Vm vm) async {
    final g = vm.grace;
    if (g == null) return;
    setState(() => _sending = true);
    try {
      await ref.read(fundActionsProvider).cancelGrace(widget.id, g.id);
      if (mounted) showRallyToast(context, context.l10n.fundGraceCancelled(vm.debtor.name), icon: Symbols.cancel_rounded);
    } catch (e) {
      if (mounted) showFundError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _remind(_Vm vm) async {
    final l = context.l10n;
    if (!_live || vm.userId == null) {
      showRallyToast(context, l.debtGraceRemindToast(vm.debtor.name), icon: Symbols.send_rounded);
      return;
    }
    setState(() => _reminding = true);
    try {
      final r = await ref.read(fundActionsProvider).remind(widget.id, [vm.userId!]);
      if (!mounted) return;
      showRallyToast(
        context,
        r.sent.isNotEmpty ? l.debtGraceRemindToast(vm.debtor.name) : (r.rateLimited ? l.fundErrRemindLimited : l.fundNoDebt),
        icon: Symbols.send_rounded,
      );
    } catch (e) {
      if (mounted) showFundError(context, e);
    } finally {
      if (mounted) setState(() => _reminding = false);
    }
  }

  Future<void> _waive(_Vm vm, FundCharge c) async {
    final ok = await showWaiveSheet(context, clubId: widget.id, charge: c, memberName: vm.debtor.name);
    if (ok && mounted) showRallyToast(context, context.l10n.fundWaived(c.title), icon: Symbols.money_off_rounded);
  }

  _Vm _preview() {
    final debtor = Canon.byId(widget.mid);
    final chairman = ref.watch(membersProvider).firstWhere((p) => p.role == ClubRole.chairman);
    final items = FundPreview.charges(debtor.id);
    return _Vm(
      debtor: debtor,
      chairman: chairman,
      chairmanRole: chairman.role.label,
      items: items,
      total: debtor.debt > 0 ? debtor.debt : items.fold(0, (s, e) => s + e.outstanding),
      start: Canon.today,
      end: FundMock.graceDeadline,
      days: 7,
      bank: 'VietinBank',
      bankMasked: '•••• 8012',
      restricted: true,
      sub: context.l10n.debtGraceMemberSince('05/2024'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!_live) return _page(_preview());
    final debts = ref.watch(fundDebtsProvider(widget.id));
    final f = ref.watch(fundOverviewProvider(widget.id)).value;
    final policy = ref.watch(financePolicyProvider(widget.id)).value;
    final row = debts.value?.where((d) => d.memberId == widget.mid).firstOrNull;
    if (debts.value == null || f == null || policy == null || (row != null && ref.watch(memberChargesProvider((widget.id, row.userId))).value == null)) {
      final err = debts.error ?? (row == null ? null : ref.watch(memberChargesProvider((widget.id, row.userId))).error);
      return RallyPage(
        appBar: RallyAppBar(kicker: l.debtGraceKicker, title: l.fundGraceTitle(policy?.graceDays ?? 7), showBack: true),
        children: [
          err != null
              ? FundErrorCard(
                  error: err,
                  onRetry: () {
                    ref.invalidate(fundDebtsProvider(widget.id));
                    if (row != null) ref.invalidate(memberChargesProvider((widget.id, row.userId)));
                  },
                )
              : const FundLoading(cards: 2, hero: false),
        ],
      );
    }
    if (row == null) {
      return RallyPage(
        appBar: RallyAppBar(kicker: l.debtGraceKicker, title: l.fundGraceTitle(policy.graceDays), showBack: true),
        children: [
          RallyCard(
            child: RallyStateView(
              icon: Symbols.task_alt_rounded,
              tint: AppColors.lime100,
              iconColor: AppColors.limeText,
              title: f.caps.viewDebts ? l.fundNoDebt : l.fundErrPermission,
              message: f.caps.viewDebts ? l.fundGraceNoDebtBody : l.fundGraceNoPermission,
            ),
          ),
        ],
      );
    }
    final charges = ref.watch(memberChargesProvider((widget.id, row.userId))).value!;
    final myName = ref.watch(fundMeNameProvider) ?? '';
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final vm = _Vm(
      debtor: Player(id: row.userId, name: row.name, initials: fundInitials(row.name), tint: 2, debt: row.debt),
      chairman: Player(id: 'me', name: myName, initials: fundInitials(myName), isMe: true),
      chairmanRole: ref.watch(clubDetailProvider(widget.id)).value?.myRoleLabel ?? l.sessionDetailChairman,
      items: charges.where((c) => c.open).toList(),
      total: row.debt,
      start: start,
      end: row.grace?.endsAt ?? DateTime(start.year, start.month, start.day + policy.graceDays, 23, 59),
      days: policy.graceDays,
      bank: f.bank?.label ?? '',
      bankMasked: f.bank?.accountMasked ?? '',
      restricted: row.restricted,
      sub: l.fundDebtSub(row.openCharges, row.oldestDue == null ? '' : fmtDate(row.oldestDue!)),
      grace: row.grace,
      caps: f.caps,
      userId: row.userId,
    );
    return _page(vm);
  }

  Widget _page(_Vm vm) {
    final l = context.l10n;
    final active = vm.grace != null;
    final sections = <Widget>[
      _roleBar(vm),
      _debtCard(vm),
      _timeline(vm),
      _privileges(vm.total),
      if (!active)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(l.debtGraceReasonLabel, hint: Text(l.debtGraceReasonHint)),
            FocusRing(
              child: TextField(
                key: const ValueKey('grace-note'),
                controller: _note,
                minLines: 3,
                maxLines: 6,
                style: WalletInput.text,
                decoration: WalletInput.area(),
              ),
            ),
          ],
        ),
      if (!active) _commit(vm),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            const Icon(Symbols.history_edu_rounded, size: 15, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(l.debtGraceAuditNote(vm.debtor.name), style: AppText.small)),
          ],
        ),
      ),
    ];
    final canGrant = vm.caps.grantGrace;
    return RallyPage(
      appBar: RallyAppBar(kicker: l.debtGraceKicker, title: _live ? l.fundGraceTitle(vm.days) : l.debtGraceTitle, showBack: true),
      bottomBar: ActionBar(
        children: [
          RallyButton(
            label: l.commonCancel,
            variant: ButtonVariant.ghost,
            onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/members'),
          ),
          Expanded(
            child: active
                ? RallyButton(
                    label: l.fundGraceCancel,
                    icon: Symbols.cancel_rounded,
                    variant: ButtonVariant.dangerSoft,
                    size: ButtonSize.lg,
                    loading: _sending,
                    onPressed: canGrant && !_sending ? () => _cancelGrace(vm) : null,
                  )
                : PopOnChange(
                    trigger: _agree ? _agreeTick : 0,
                    peak: 1.06,
                    child: RallyButton(
                      key: const Key('grace_confirm'),
                      label: l.debtGraceConfirm,
                      icon: Symbols.shield_with_heart_rounded,
                      size: ButtonSize.lg,
                      loading: _sending,
                      onPressed: _agree && canGrant && !_sending ? () => _confirm(vm) : null,
                    ),
                  ),
          ),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _roleBar(_Vm vm) => RallyCard(
    tone: CardTone.soft,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        RallyAvatar(initials: vm.chairman.initials, tint: vm.chairman.tint, me: vm.chairman.isMe, size: AvatarSize.sm),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _live ? context.l10n.fundGraceActing : context.l10n.debtGraceActingDemo,
                style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              Text('${vm.chairman.name} · ${vm.chairmanRole}', style: AppText.label.copyWith(fontSize: 13.5)),
            ],
          ),
        ),
        RallyChip(label: context.l10n.debtGraceGuarantor, icon: Symbols.shield_person_rounded, tone: ChipTone.gold),
      ],
    ),
  );

  Widget _debtCard(_Vm vm) {
    final l = context.l10n;
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyAvatar(initials: vm.debtor.initials, tint: 2, size: AvatarSize.lg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vm.debtor.name, style: AppText.h3),
                    if (vm.sub != null) Text(vm.sub!, style: AppText.small),
                  ],
                ),
              ),
              if (vm.grace != null)
                RallyChip(label: l.fundGraceChip, icon: Symbols.hourglass_top_rounded, tone: ChipTone.gold)
              else if (vm.restricted)
                RallyChip(label: l.debtGraceRestricted, icon: Symbols.lock_rounded, tone: ChipTone.coral),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.debtGraceTotalDebt, style: AppText.micro.copyWith(letterSpacing: .84)),
                    CountUpText(
                      value: vm.total,
                      money: true,
                      style: AppText.money.copyWith(color: AppColors.coral600),
                    ),
                  ],
                ),
              ),
              if (vm.caps.remind)
                RallyButton(
                  label: l.debtGraceRemind,
                  icon: Symbols.notifications_rounded,
                  size: ButtonSize.sm,
                  variant: ButtonVariant.ghost,
                  loading: _reminding,
                  onPressed: _reminding ? null : () => _remind(vm),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (i, c) in vm.items.indexed)
            chargeRow(
              l,
              c,
              divider: i > 0,
              action: _live && vm.caps.waive
                  ? IconButton(
                      key: ValueKey('waive_${c.id}'),
                      tooltip: l.fundWaiveTitle,
                      onPressed: () => _waive(vm, c),
                      icon: const Icon(Symbols.money_off_rounded, size: 18, color: AppColors.court600),
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _timeline(_Vm vm) {
    final l = context.l10n;
    final white60 = Colors.white.withValues(alpha: .6);
    return RallyHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: _live ? l.fundGraceChipDays(vm.days) : l.debtGraceGraceChip, icon: Symbols.hourglass_top_rounded, tone: ChipTone.stripe),
              const Spacer(),
              RallyChip(label: _remaining(vm), icon: Symbols.schedule_rounded, tone: ChipTone.glass),
            ],
          ),
          const SizedBox(height: 16),
          _GraceDays(start: vm.grace?.startsAt ?? vm.start, days: vm.days),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.debtGraceStart,
                        style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: .55)),
                      ),
                      Text(
                        l.debtGraceStartDate(fmtDate(vm.grace?.startsAt ?? vm.start)),
                        style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                      Text(l.debtGraceStartNote(fmtWeekday(vm.start)), style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.gold400.withValues(alpha: .35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.debtGraceDeadline,
                        style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.gold400),
                      ),
                      Text('${fmtTime(vm.end)} · ${fmtDateFull(vm.end)}', style: AppText.num(14, color: Colors.white)),
                      Text(l.debtGraceDeadlineNote(fmtWeekday(vm.end)), style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _privileges(int total) {
    Widget row(IconData ic, bool open, String t, String s, {bool divider = true}) => RallyListRow(
      divider: divider,
      leading: IconTile(icon: ic, bg: open ? AppColors.lime100 : AppColors.coral100, fg: open ? AppColors.limeText : AppColors.coral600),
      title: t,
      subtitle: s,
      trailing: RallyChip(label: open ? context.l10n.commonOpen : context.l10n.debtGraceLocked, tone: open ? ChipTone.limeSoft : ChipTone.coral),
    );
    final month = _live ? DateTime.now().month : 12;
    return RallyCard(
      child: Column(
        children: [
          SectionHeader(title: context.l10n.debtGracePrivilegesTitle, icon: Symbols.rule_rounded),
          row(Symbols.event_available_rounded, true, context.l10n.debtGracePrivSessions, context.l10n.debtGracePrivSessionsDesc, divider: false),
          row(Symbols.forum_rounded, true, context.l10n.debtGracePrivFeed, context.l10n.debtGracePrivFeedDesc),
          row(Symbols.emoji_events_rounded, false, context.l10n.debtGracePrivTournament(month), context.l10n.debtGracePrivTournamentDesc(fmtMoney(total))),
        ],
      ),
    );
  }

  // `.commit`: white card; `.is-on` → court50 fill + inset 2px court ring (.25s).
  Widget _commit(_Vm vm) => AnimatedContainer(
    key: const Key('grace_commit'),
    duration: const Duration(milliseconds: 250),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: _agree ? AppColors.court600 : Colors.transparent, width: 2),
    ),
    decoration: BoxDecoration(
      color: _agree ? AppColors.court50 : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      boxShadow: AppShadows.card,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: _toggle,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _Check(checked: _agree),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.debtGraceCommitTitle(vm.chairman.name, vm.chairmanRole, fmtMoney(vm.total)),
                      style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        style: AppText.small.copyWith(height: 18 / 12),
                        children: [
                          TextSpan(text: context.l10n.debtGraceCommitIf),
                          TextSpan(
                            text: context.l10n.debtGraceCommitDeadline(fmtDateFull(vm.end)),
                            style: AppText.smallStrong.copyWith(height: 18 / 12),
                          ),
                          TextSpan(text: context.l10n.debtGraceCommitBody(vm.debtor.name, fmtMoney(vm.total), vm.bank)),
                          TextSpan(
                            text: vm.bankMasked,
                            style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500, height: 18 / 12),
                          ),
                          TextSpan(text: context.l10n.debtGraceCommitTail(_live ? vm.debtor.name : 'Quốc Anh')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// `.check`: 22px, radius 7, 2px ink300 border → court fill with a white tick (.2s).
class _Check extends StatelessWidget {
  const _Check({required this.checked});
  final bool checked;
  @override
  Widget build(BuildContext context) => Semantics(
    checked: checked,
    child: AnimatedContainer(
      duration: AppMotion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: checked ? AppColors.court600 : Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: checked ? AppColors.court600 : AppColors.ink300, width: 2),
      ),
      child: checked ? const Icon(Symbols.check_rounded, size: 16, weight: 700, color: Colors.white) : null,
    ),
  );
}

/// `.days`: [days]+1 nodes (19/11 → 26/11 for 7 days) on a 4px rail. 150ms after entering, the lime→gold fill grows to the last
/// node (1.6s ease-out, +.3s) while each dot springs from scale .4 / opacity .4 (delay 300 + i·170ms, .45s).
class _GraceDays extends StatefulWidget {
  const _GraceDays({required this.start, this.days = 7});
  final DateTime start;
  final int days;
  @override
  State<_GraceDays> createState() => _GraceDaysState();
}

class _GraceDaysState extends State<_GraceDays> with SingleTickerProviderStateMixin {
  static const _wd = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static const _total = 2100.0;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  bool _on = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => _on = true);
      _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _on = true;
      _c.value = 1;
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final ms = _c.value * _total;
        double seg(double start, double dur) => ((ms - start) / dur).clamp(0.0, 1.0);
        return LayoutBuilder(
          builder: (_, c) {
            final w = c.maxWidth;
            final n = (widget.days + 1).clamp(2, 15);
            final col = w / n;
            final fill = AppMotion.easeOut.transform(seg(300, 1600));
            return SizedBox(
              height: 4 + 26 + 6 + 14 + 6 + 18,
              child: Stack(
                children: [
                  Positioned(
                    left: col / 2,
                    right: col / 2,
                    top: 17,
                    height: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                  Positioned(
                    left: col / 2,
                    top: 17,
                    height: 4,
                    width: (w - col) * fill,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: const LinearGradient(colors: [AppColors.lime400, AppColors.gold400]),
                      ),
                    ),
                  ),
                  for (var i = 0; i < n; i++) Positioned(left: i * col, width: col, top: 4, child: _day(i, n, seg(300 + i * 170.0 * 7 / (n - 1), 450))),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _day(int i, int n, double k) {
    final d = DateTime(widget.start.year, widget.start.month, widget.start.day + i);
    final first = i == 0, last = i == n - 1;
    final big = _on && (first || last);
    final scale = _on ? .4 + .6 * AppMotion.spring.transform(k) : .4;
    final opacity = _on ? .4 + .6 * (k / .67).clamp(0.0, 1.0) : .4;
    final onColor = first ? AppColors.lime400 : (last ? AppColors.gold400 : AppColors.ink600);
    final bg = Color.lerp(AppColors.ink700, onColor, _on ? (k / .67).clamp(0.0, 1.0) : 0)!;
    final size = big ? 18.0 : 14.0;
    return Column(
      children: [
        SizedBox(height: big ? 6 : 8),
        Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                boxShadow: [
                  const BoxShadow(color: AppColors.ink900, spreadRadius: 3),
                  if (last && _on) BoxShadow(color: AppColors.gold400.withValues(alpha: .7 * k), blurRadius: 16),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          first ? context.l10n.fundToday : _wd[d.weekday - 1],
          style: AppText.small.copyWith(fontSize: 10, height: 14 / 10, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: .5)),
        ),
        const SizedBox(height: 6),
        Text(
          '${d.day}',
          style: AppText.num(13, height: 18 / 13, color: first ? AppColors.lime400 : (last ? AppColors.gold400 : Colors.white.withValues(alpha: .85))),
        ),
      ],
    );
  }
}
