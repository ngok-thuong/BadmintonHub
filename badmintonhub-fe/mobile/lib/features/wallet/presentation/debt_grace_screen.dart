// Gia hạn nợ 7 ngày — mirrors prototype/pages/wallet/debt-grace.html (route /clubs/:id/members/:mid/grace).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/fund_mock.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class DebtGraceScreen extends ConsumerStatefulWidget {
  const DebtGraceScreen({super.key, required this.id, required this.mid});
  final String id;
  final String mid;

  @override
  ConsumerState<DebtGraceScreen> createState() => _DebtGraceScreenState();
}

class _DebtGraceScreenState extends ConsumerState<DebtGraceScreen> {
  bool _agree = false; // guarantee is NOT pre-ticked
  int _agreeTick = 0;

  void _toggle() => setState(() {
    _agree = !_agree;
    if (_agree) _agreeTick++;
  });
  bool _sending = false;
  final _note = TextEditingController(text: 'Quốc Anh báo có việc gia đình, hẹn chuyển khoản trước 26/11.');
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

  String _remaining() {
    final ms = FundMock.graceDeadline.difference(DateTime.now());
    if (ms.isNegative || ms.inDays > 7) return context.l10n.debtGraceRemainingFull;
    final h = (ms.inHours % 24).toString().padLeft(2, '0'), m = (ms.inMinutes % 60).toString().padLeft(2, '0');
    return context.l10n.debtGraceRemaining(ms.inDays, '$h:$m');
  }

  Future<void> _confirm(Player debtor) async {
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    showConfetti(context, count: 40);
    showRallyToast(context, context.l10n.debtGraceExtendedToast(debtor.name, '23:59 · 26/11/2026'), icon: Symbols.verified_user_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (mounted) context.go('/clubs/${widget.id}/members');
  }

  @override
  Widget build(BuildContext context) {
    final debtor = Canon.byId(widget.mid);
    final members = ref.watch(membersProvider);
    final chairman = members.firstWhere((p) => p.role == ClubRole.chairman);
    final items = ref.watch(debtItemsProvider);
    final total = debtor.debt > 0 ? debtor.debt : items.fold<int>(0, (s, e) => s + e.$2);
    final sections = <Widget>[
      _roleBar(chairman),
      _debtCard(debtor, items, total),
      _timeline(),
      _privileges(total),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(context.l10n.debtGraceReasonLabel, hint: Text(context.l10n.debtGraceReasonHint)),
          FocusRing(
            child: TextField(controller: _note, minLines: 3, maxLines: 6, style: WalletInput.text, decoration: WalletInput.area()),
          ),
        ],
      ),
      _commit(chairman, debtor, total),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            const Icon(Symbols.history_edu_rounded, size: 15, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.debtGraceAuditNote(debtor.name), style: AppText.small)),
          ],
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(kicker: context.l10n.debtGraceKicker, title: context.l10n.debtGraceTitle, showBack: true),
      bottomBar: ActionBar(
        children: [
          RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/members')),
          Expanded(
            child: PopOnChange(
              trigger: _agree ? _agreeTick : 0,
              peak: 1.06,
              child: RallyButton(label: context.l10n.debtGraceConfirm, icon: Symbols.shield_with_heart_rounded, size: ButtonSize.lg, loading: _sending, onPressed: _agree ? () => _confirm(debtor) : null),
            ),
          ),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _roleBar(Player chairman) => RallyCard(
    tone: CardTone.soft,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        RallyAvatar(initials: chairman.initials, tint: chairman.tint, size: AvatarSize.sm),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.debtGraceActingDemo, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
              Text('${chairman.name} · ${chairman.role.label}', style: AppText.label.copyWith(fontSize: 13.5)),
            ],
          ),
        ),
        RallyChip(label: context.l10n.debtGraceGuarantor, icon: Symbols.shield_person_rounded, tone: ChipTone.gold),
      ],
    ),
  );

  Widget _debtCard(Player debtor, List<(String, int, bool)> items, int total) => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            RallyAvatar(initials: debtor.initials, tint: 2, size: AvatarSize.lg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(debtor.name, style: AppText.h3),
                  Text(context.l10n.debtGraceMemberSince('05/2024'), style: AppText.small),
                ],
              ),
            ),
            RallyChip(label: context.l10n.debtGraceRestricted, icon: Symbols.lock_rounded, tone: ChipTone.coral),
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
                  Text(context.l10n.debtGraceTotalDebt, style: AppText.micro.copyWith(letterSpacing: .84)),
                  CountUpText(
                    value: total,
                    money: true,
                    style: AppText.money.copyWith(color: AppColors.coral600),
                  ),
                ],
              ),
            ),
            RallyButton(
              label: context.l10n.debtGraceRemind,
              icon: Symbols.notifications_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, context.l10n.debtGraceRemindToast(debtor.name), icon: Symbols.send_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (i, it) in items.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100)),
            ),
            child: Row(
              children: [
                Icon(it.$3 ? Symbols.calendar_month_rounded : Symbols.sports_rounded, size: 18, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(it.$1, style: AppText.label.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
                it.$3 ? MiniChip(label: context.l10n.debtGraceOverdue, tone: ChipTone.coral) : MiniChip(label: context.l10n.debtGraceUnpaid),
                const SizedBox(width: 10),
                SizedBox(
                  width: 84,
                  child: Text(fmtMoney(it.$2), textAlign: TextAlign.right, style: AppText.num(13)),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _timeline() {
    final white60 = Colors.white.withValues(alpha: .6);
    return RallyHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: context.l10n.debtGraceGraceChip, icon: Symbols.hourglass_top_rounded, tone: ChipTone.stripe),
              const Spacer(),
              RallyChip(label: _remaining(), icon: Symbols.schedule_rounded, tone: ChipTone.glass),
            ],
          ),
          const SizedBox(height: 16),
          const _GraceDays(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.debtGraceStart,
                        style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: .55)),
                      ),
                      Text(
                        context.l10n.debtGraceStartDate('19/11'),
                        style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                      Text(context.l10n.debtGraceStartNote('Thứ Năm'), style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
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
                        context.l10n.debtGraceDeadline,
                        style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.gold400),
                      ),
                      Text('23:59 · 26/11/2026', style: AppText.num(14, color: Colors.white)),
                      Text(context.l10n.debtGraceDeadlineNote('Thứ Năm'), style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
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
    return RallyCard(
      child: Column(
        children: [
          SectionHeader(title: context.l10n.debtGracePrivilegesTitle, icon: Symbols.rule_rounded),
          row(Symbols.event_available_rounded, true, context.l10n.debtGracePrivSessions, context.l10n.debtGracePrivSessionsDesc, divider: false),
          row(Symbols.forum_rounded, true, context.l10n.debtGracePrivFeed, context.l10n.debtGracePrivFeedDesc),
          row(Symbols.emoji_events_rounded, false, context.l10n.debtGracePrivTournament(12), context.l10n.debtGracePrivTournamentDesc(fmtMoney(total))),
        ],
      ),
    );
  }

  // `.commit`: white card; `.is-on` → court50 fill + inset 2px court ring (.25s).
  Widget _commit(Player chairman, Player debtor, int total) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: _agree ? AppColors.court600 : Colors.transparent, width: 2),
    ),
    decoration: BoxDecoration(color: _agree ? AppColors.court50 : AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card), boxShadow: AppShadows.card),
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
                    Text(context.l10n.debtGraceCommitTitle(chairman.name, chairman.role.label, fmtMoney(total)), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        style: AppText.small.copyWith(height: 18 / 12),
                        children: [
                          TextSpan(text: context.l10n.debtGraceCommitIf),
                          TextSpan(
                            text: context.l10n.debtGraceCommitDeadline('26/11/2026'),
                            style: AppText.smallStrong.copyWith(height: 18 / 12),
                          ),
                          TextSpan(text: context.l10n.debtGraceCommitBody(debtor.name, fmtMoney(total), 'VietinBank')),
                          TextSpan(
                            text: '•••• 8012',
                            style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500, height: 18 / 12),
                          ),
                          TextSpan(text: context.l10n.debtGraceCommitTail('Quốc Anh')),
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

/// `.days`: 8 nodes (19/11 → 26/11) on a 4px rail. 150ms after entering, the lime→gold fill grows to the last
/// node (1.6s ease-out, +.3s) while each dot springs from scale .4 / opacity .4 (delay 300 + i·170ms, .45s).
class _GraceDays extends StatefulWidget {
  const _GraceDays();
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
            final col = w / 8;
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
                    width: w * .875 * fill,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: const LinearGradient(colors: [AppColors.lime400, AppColors.gold400]),
                      ),
                    ),
                  ),
                  for (var i = 0; i < 8; i++) Positioned(left: i * col, width: col, top: 4, child: _day(i, seg(300 + i * 170.0, 450))),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _day(int i, double k) {
    final d = DateTime(2026, 11, 19 + i);
    final first = i == 0, last = i == 7;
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
          first ? 'Nay' : _wd[d.weekday - 1],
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
