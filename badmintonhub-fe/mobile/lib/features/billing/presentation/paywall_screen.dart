// Nâng cấp CLB Pro — mirrors prototype/pages/billing/paywall.html (route /clubs/:id/upgrade).
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubDetailProvider, clubLiveModeProvider;
import '../../club/presentation/widgets/club_async.dart' show ClubComingSoon;
import '../data/plans_mock.dart';
import '../../../l10n/l10n.dart';

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  BillingCycle _cycle = BillingCycle.year;
  bool _pro = true;
  int _popTick = 0; // `.pop` on #price after a cycle change

  ClubSummary get _club => ref.read(myClubsProvider).firstWhere((c) => c.id == widget.id, orElse: () => Canon.smashers);

  String _legal(ProPlan p) => _pro
      ? context.l10n.paywallLegalPro(fmtMoney(p.price(_cycle)), _cycle == BillingCycle.year ? context.l10n.billingUnitYear : context.l10n.billingUnitMonth)
      : context.l10n.paywallLegalFree(p.freeMemberLimit);

  Future<void> _cta(ProPlan p) async {
    if (!_pro) {
      showRallyToast(context, context.l10n.paywallStayFreeToast(p.freeMemberLimit), icon: Symbols.info_rounded);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) context.go('/clubs/${widget.id}');
      return;
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _GooglePlaySheet(plan: p, cycle: _cycle, clubName: _club.name),
    );
    if (ok != true || !mounted) return;
    showConfetti(context);
    showRallyToast(context, context.l10n.paywallActivatedToast(p.trialDays), icon: Symbols.workspace_premium_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) context.go('/clubs/${widget.id}');
  }

  /// Signed in: Pro billing (F12) has no backend yet → no sample plan / Google Play sheet, an honest "sắp ra mắt"
  /// with the club's real free-plan usage.
  Widget _comingSoon() {
    final l = context.l10n;
    final club = ref.watch(clubDetailProvider(widget.id)).value;
    final limit = club?.memberLimit;
    void back() => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}');
    return RallyPage(
      appBar: RallyAppBar(
        kicker: club?.name,
        title: l.paywallTitle,
        actions: [RallyIconButton(icon: Symbols.close_rounded, tooltip: l.commonClose, onPressed: back)],
      ),
      children: [
        ClubComingSoon(
          icon: Symbols.workspace_premium_rounded,
          title: l.paywallComingSoonTitle,
          message: [l.paywallComingSoonBody, if (club != null && limit != null) l.paywallComingSoonLimit(club.memberCount, limit)].join('\n'),
          actionLabel: l.paywallComingSoonCta,
          onAction: () => context.go('/clubs/${widget.id}'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(clubLiveModeProvider) != false) return _comingSoon();
    final p = ref.watch(proPlanProvider);
    final club = _club;
    final sections = <Widget>[
      _hero(p, club),
      RallySegmented<BillingCycle>(
        segments: {BillingCycle.month: context.l10n.paywallCycleMonth, BillingCycle.year: context.l10n.paywallCycleYear},
        trailing: {
          BillingCycle.year: Container(
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(99)),
            child: Text(context.l10n.paywallYearDiscount, style: AppText.smallStrong.copyWith(fontSize: 10, height: 1, color: AppColors.limeText)),
          ),
        },
        value: _cycle,
        onChanged: (v) {
          if (v == _cycle) return;
          setState(() => _cycle = v);
          _popTick++;
        },
      ),
      _plans(p),
      _comparison(),
      _testimonial(),
    ];
    final items = [
      for (var i = 0; i < sections.length; i++)
        sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
    ];
    // Like the prototype's fixed `.action-bar`: the page scrolls *behind* the bar (body.no-nav padding-bottom 170px),
    // and a vertical drag that starts on the bar still scrolls the page.
    return Scaffold(
      appBar: RallyAppBar(
        kicker: 'SmashClub Pro',
        title: context.l10n.paywallTitle,
        actions: [RallyIconButton(icon: Symbols.close_rounded, tooltip: context.l10n.commonClose, onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}'))],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: ListView.separated(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(16, 8, 16, 170 + MediaQuery.paddingOf(context).bottom),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sectionGap),
              itemBuilder: (_, i) => items[i],
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: _dragToScroll(_actionBar(p))),
        ],
      ),
    );
  }

  final _scroll = ScrollController();
  Drag? _drag;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _dragToScroll(Widget child) => GestureDetector(
    onVerticalDragStart: (d) => _drag = _scroll.hasClients ? _scroll.position.drag(d, () => _drag = null) : null,
    onVerticalDragUpdate: (d) => _drag?.update(d),
    onVerticalDragEnd: (d) => _drag?.end(d),
    onVerticalDragCancel: () => _drag?.cancel(),
    child: child,
  );

  Widget _actionBar(ProPlan p) => Container(
    padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)], stops: const [0, .7, 1]),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RallyButton(
          label: _pro ? context.l10n.paywallCtaTrial(p.trialDays) : context.l10n.paywallCtaFree,
          icon: Symbols.workspace_premium_rounded,
          size: ButtonSize.lg,
          expand: true,
          onPressed: () => _cta(p),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: AppMotion.fast,
          child: Text(
            _legal(p),
            key: ValueKey('$_pro$_cycle'),
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(fontSize: 11, height: 16 / 11),
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () => showRallyToast(context, context.l10n.paywallRestoreNone, icon: Symbols.restore_rounded),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              context.l10n.paywallRestore,
              style: AppText.small.copyWith(fontSize: 12, fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: AppColors.muted),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _hero(ProPlan p, ClubSummary club) {
    final over = club.members - p.freeMemberLimit;
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
        child: Column(
          children: [
            Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withValues(alpha: .1)),
                      ),
                      child: const Icon(Symbols.crown_rounded, fill: 1, size: 34, color: AppColors.gold400),
                    ),
                    Positioned(
                      right: -6,
                      bottom: -6,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                        child: const Icon(Symbols.bolt_rounded, fill: 1, size: 15, color: AppColors.ink900),
                      ),
                    ),
                  ],
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .custom(
                  duration: 2500.ms,
                  curve: Curves.easeInOut,
                  builder: (_, v, child) => Transform.translate(
                    offset: Offset(0, -8 * v),
                    child: Transform.rotate(angle: 2 * math.pi / 180 * v, child: child),
                  ),
                ),
            const SizedBox(height: 16),
            RallyChip(label: club.name.toUpperCase(), tone: ChipTone.glass, leading: const LiveDot(size: 6)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                style: AppText.h2.copyWith(fontSize: 23, height: 28 / 23, color: Colors.white),
                children: [
                  TextSpan(text: context.l10n.paywallHeroTitle),
                  const TextSpan(
                    text: 'SmashClub Pro',
                    style: TextStyle(color: AppColors.lime400),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: .1)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.savings_rounded, size: 18, color: AppColors.lime400),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .85)),
                        children: [
                          TextSpan(text: context.l10n.paywallHeroMembersOnly(club.members)),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: p.perHead(_cycle, club.members).toDouble()),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutQuart,
                              builder: (_, v, _) => Text('~${fmtMoney(v)}', style: AppText.num(14, color: AppColors.lime400)),
                            ),
                          ),
                          TextSpan(text: context.l10n.paywallPerHeadMonth),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(context.l10n.paywallFreeCurrent, style: AppText.small.copyWith(color: Colors.white70)),
                      ),
                      Text.rich(
                        TextSpan(
                          style: AppText.num(12, color: Colors.white),
                          children: [
                            TextSpan(
                              text: '${club.members}',
                              style: const TextStyle(color: AppColors.coral500),
                            ),
                            TextSpan(text: context.l10n.paywallMemberLimitSuffix(p.freeMemberLimit)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RallyProgressBar(value: 1, color: AppColors.coral500, track: Colors.white.withValues(alpha: .12)),
                  const SizedBox(height: 6),
                  Text(context.l10n.paywallOverLimit(over), style: AppText.small.copyWith(fontSize: 11, color: Colors.white60)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plans(ProPlan p) {
    // `.plan`: white, inset 1.5px line; is-active → inset 2px court + 0 14 30 -16 court/.55; :active scale(.985) spring
    Widget shell({required bool active, required VoidCallback onTap, required Widget child}) => PressScale(
      scale: .985,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(16),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? AppColors.court600 : AppColors.line, width: active ? 2 : 1.5),
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.court600.withValues(alpha: active ? .55 : 0),
              blurRadius: 30,
              spreadRadius: -16,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: child,
      ),
    );
    final year = _cycle == BillingCycle.year;
    return Column(
      children: [
        shell(
          active: _pro,
          onTap: () => setState(() => _pro = true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RallyChip(label: context.l10n.paywallRecommended, icon: Symbols.local_fire_department_rounded, tone: ChipTone.stripe),
                  const Spacer(),
                  _radio(_pro),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.paywallProPlan, style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                        Text(context.l10n.paywallProTrial(p.trialDays), style: AppText.small),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      TweenAnimationBuilder<double>(
                            tween: Tween(end: p.price(_cycle).toDouble()),
                            duration: const Duration(milliseconds: 700),
                            curve: Curves.easeOutQuart,
                            builder: (_, v, _) => Text(
                              fmtMoney(v),
                              style: AppText.num(24, height: 28 / 24, color: AppColors.court600, weight: FontWeight.w700).copyWith(letterSpacing: -.72),
                            ),
                          )
                          .animate(key: ValueKey(_popTick), autoPlay: _popTick > 0)
                          .custom(
                            duration: 450.ms,
                            builder: (_, t, child) => Transform.scale(
                              scale: 1 + .18 * (t < .4 ? AppMotion.spring.transform(t / .4) : 1 - AppMotion.spring.transform((t - .4) / .6)),
                              alignment: Alignment.centerRight,
                              child: child,
                            ),
                          ),
                      Text(
                        year ? context.l10n.paywallPriceYearSub(fmtMoney(p.yearlyPerMonth)) : context.l10n.paywallPriceMonthSub,
                        style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, thickness: 1, color: AppColors.ink100),
              const SizedBox(height: 12),
              for (final f in [
                (Symbols.group_add_rounded, context.l10n.paywallProFeatureMembers, true),
                (Symbols.qr_code_2_rounded, context.l10n.paywallProFeatureFund, false),
                (Symbols.emoji_events_rounded, context.l10n.paywallProFeatureTournament, false),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(f.$1, size: 18, color: AppColors.court600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(f.$2, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: f.$3 ? FontWeight.w700 : FontWeight.w400)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        shell(
          active: !_pro,
          onTap: () => setState(() => _pro = false),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(context.l10n.paywallFreePlan, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 6),
                        RallyChip(label: context.l10n.paywallInUse),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(context.l10n.paywallFreeDesc(p.freeMemberLimit), style: AppText.small),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmtMoney(0), style: AppText.num(19, weight: FontWeight.w700).copyWith(letterSpacing: -.57)),
                  Text(context.l10n.paywallForever, style: AppText.small.copyWith(fontSize: 10.5)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _radio(bool on) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? AppColors.court600 : Colors.transparent,
      border: on ? null : Border.all(color: const Color(0xFFC5C9D8), width: 2),
    ),
    child: AnimatedOpacity(
      opacity: on ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: const Icon(Symbols.check_rounded, size: 18, color: Colors.white),
    ),
  );

  Widget _comparison() {
    Widget cell(String v, {required bool pro}) => switch (v) {
      '✓' => Icon(pro ? Symbols.check_circle_rounded : Symbols.check_rounded, fill: pro ? 1 : 0, size: 18, color: pro ? AppColors.court600 : AppColors.ink400),
      '✗' => const Icon(Symbols.close_rounded, size: 18, color: AppColors.ink300),
      _ => Text(
        v,
        textAlign: TextAlign.center,
        style: pro
            ? AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.court600)
            : (int.tryParse(v) != null ? AppText.num(12.5, color: AppColors.muted, weight: FontWeight.w500) : AppText.small.copyWith(fontSize: 12.5)),
      ),
    };
    Widget row(Widget a, Widget b, Widget c, {Color? bg, bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          Expanded(child: a),
          SizedBox(width: 70, child: Center(child: b)),
          SizedBox(width: 100, child: Center(child: c)),
        ],
      ),
    );
    final head = AppText.micro.copyWith(fontSize: 10, height: 14 / 10, fontWeight: FontWeight.w700, letterSpacing: .8, color: AppColors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: context.l10n.paywallCompareTitle, icon: Symbols.table_chart_rounded),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: RallyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                row(
                  Text(context.l10n.paywallCompareFeature, style: head),
                  Text(context.l10n.paywallCompareFree, style: head),
                  Text('PRO', style: head.copyWith(color: AppColors.court600)),
                  bg: AppColors.ink50,
                  divider: false,
                ),
                for (final f in proComparison) row(Text(f.$1, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)), cell(f.$2, pro: false), cell(f.$3, pro: true)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _testimonial() => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                const RallyAvatar(initials: 'MH', tint: 0),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: AppColors.court600,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Symbols.verified_rounded, size: 9, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Minh Hoàng', style: AppText.label.copyWith(fontSize: 13.5)),
                  Text('Chủ nhiệm CLB Smashers Q7', style: AppText.small),
                ],
              ),
            ),
            Row(children: [for (var i = 0; i < 5; i++) const Icon(Symbols.star_rounded, fill: 1, size: 15, color: AppColors.gold500)]),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '“CLB vừa lên 24 người, vượt mốc 20. Với Pro, mình tự đối soát quỹ VietQR và mở giải nội bộ tháng 12 mà không còn ghi sổ tay cuối tháng.”',
          style: AppText.body.copyWith(fontSize: 13, fontStyle: FontStyle.italic, color: AppColors.ink700),
        ),
      ],
    ),
  );
}

/// Simulated Google Play Billing sheet (light, Play-like). Pops `true` after "Đăng ký".
class _GooglePlaySheet extends StatefulWidget {
  const _GooglePlaySheet({required this.plan, required this.cycle, required this.clubName});
  final ProPlan plan;
  final BillingCycle cycle;
  final String clubName;
  @override
  State<_GooglePlaySheet> createState() => _GooglePlaySheetState();
}

class _GooglePlaySheetState extends State<_GooglePlaySheet> {
  bool _busy = false;

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.cycle == BillingCycle.year;
    final unit = year ? context.l10n.billingUnitYear : context.l10n.billingUnitMonth;
    Widget row(String k, Widget v, {bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.line)) : null,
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CustomPaint(size: Size(22, 22), painter: _PlayLogoPainter()),
              const SizedBox(width: 8),
              Text(
                'Google Play',
                style: AppText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.ink700),
              ),
              const Spacer(),
              RallyChip(label: context.l10n.paywallSimulated),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Symbols.crown_rounded, fill: 1, color: AppColors.gold400),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.paywallSheetProduct(year ? context.l10n.paywallSheetYear : context.l10n.paywallSheetMonth), style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text('${widget.clubName} · SmashClub', style: AppText.small),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                row(context.l10n.paywallSheetTrial, Text(context.l10n.paywallSheetTrialValue(widget.plan.trialDays), style: AppText.label), divider: false),
                row(context.l10n.paywallSheetThen, Text(context.l10n.paywallSheetThenValue(fmtMoney(widget.plan.price(widget.cycle)), unit, widget.plan.renewDate), style: AppText.num(13))),
                row(
                  context.l10n.paywallSheetPayment,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.account_balance_wallet_rounded, size: 18, color: AppColors.court600),
                      const SizedBox(width: 4),
                      Text(context.l10n.paywallSheetPlayBalance, style: AppText.label),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.l10n.paywallSheetDisclaimer(widget.plan.renewDate),
            style: AppText.small.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 16),
          // `.gp-btn`: 44px pill #01875F, 14.5 w700, :active scale(.97) spring; busy = opacity .8 + spinning icon
          PressScale(
            scale: .97,
            onTap: _busy ? null : _subscribe,
            child: AnimatedOpacity(
              opacity: _busy ? .8 : 1,
              duration: const Duration(milliseconds: 200),
              child: Container(
                height: 44,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFF01875F), borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_busy) ...[
                      const Icon(Symbols.progress_activity_rounded, size: 18, color: Colors.white).animate(onPlay: (c) => c.repeat()).rotate(duration: 1.seconds),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _busy ? context.l10n.paywallSheetProcessing : context.l10n.paywallSheetSubscribe,
                      style: AppText.button.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Google Play mark (4-colour triangle) from the prototype's inline SVG (viewBox 24).
class _PlayLogoPainter extends CustomPainter {
  const _PlayLogoPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    void fill(Path p, int c) => canvas.drawPath(p, Paint()..color = Color(c));
    fill(
      Path()
        ..moveTo(4, 2.5)
        ..lineTo(14, 12)
        ..lineTo(4, 21.5)
        ..quadraticBezierTo(3.4, 21.2, 3.4, 20.4)
        ..lineTo(3.4, 3.6)
        ..quadraticBezierTo(3.4, 2.8, 4, 2.5)
        ..close(),
      0xFF00A0FF,
    );
    fill(
      Path()
        ..moveTo(17.4, 8.6)
        ..lineTo(14, 12)
        ..lineTo(4, 2.5)
        ..quadraticBezierTo(4.4, 2.35, 4.8, 2.5)
        ..close(),
      0xFF00D26A,
    );
    fill(
      Path()
        ..moveTo(17.4, 15.4)
        ..lineTo(4.8, 21.5)
        ..quadraticBezierTo(4.4, 21.65, 4, 21.5)
        ..lineTo(14, 12)
        ..close(),
      0xFFFF3A44,
    );
    fill(
      Path()
        ..moveTo(20.6, 12)
        ..quadraticBezierTo(20.6, 12.8, 19.8, 13.2)
        ..lineTo(17.4, 14.4)
        ..lineTo(14, 12)
        ..lineTo(17.4, 8.6)
        ..lineTo(19.8, 9.8)
        ..quadraticBezierTo(20.6, 10.2, 20.6, 12)
        ..close(),
      0xFFFFD500,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
