// Port of prototype/pages/sessions/session-detail.html (route /sessions/:id).
// Hero + countdown, slot grid with check-in ticks, QR invite CTA, roster / waitlist, venue map,
// transparent cost split (ERD §12), organiser entry to match setup, status dock with check-in & cancel.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/sessions_mock.dart';
import 'widgets/session_widgets.dart';

class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  bool _checking = false, _checkedIn = false;
  String _roster = 'reg';
  Timer? _tick;
  // Raw countdown: 'hh:mm:ss' before start, or the sentinels 'live' / 'ended' (rendered via l10n in build).
  String _countdown = '';
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _updateCountdown();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _updateCountdown() {
    final now = DateTime.now();
    final s = DateTime(now.year, now.month, now.day, 19, 30), e = DateTime(now.year, now.month, now.day, 21, 30);
    String l;
    if (now.isBefore(s)) {
      final x = s.difference(now).inSeconds;
      String p(int n) => n.toString().padLeft(2, '0');
      l = '${p(x ~/ 3600)}:${p(x % 3600 ~/ 60)}:${p(x % 60)}';
    } else if (now.isBefore(e)) {
      l = 'live';
    } else {
      l = 'ended';
    }
    if (mounted && l != _countdown) setState(() => _countdown = l);
  }

  void _checkIn() {
    if (_checkedIn) return showRallyToast(context, context.l10n.sessionDetailAlreadyCheckedIn, icon: Symbols.where_to_vote_rounded);
    if (_checking) return;
    setState(() => _checking = true);
    Future.delayed(1100.ms, () {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _checkedIn = true;
      });
      showConfetti(context, count: 70);
      showRallyToast(context, context.l10n.sessionDetailCheckInSuccess, icon: Symbols.where_to_vote_rounded);
    });
  }

  void _cancel() {
    final l = context.l10n;
    showRallySheet<void>(
      context,
      title: l.sessionDetailCancelTitle('4'),
      child: Builder(
        builder: (ctx) => Column(children: [
          const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600, size: 56),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 13, height: 1.45), children: [
              TextSpan(text: l.sessionDetailCancelBodyPrefix),
              TextSpan(text: l.sessionDetailCancelBodyFree, style: AppText.smallStrong.copyWith(fontSize: 13)),
              TextSpan(text: l.sessionDetailCancelBodySuffix),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: RallyButton(label: l.sessionDetailKeepSpot, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: l.sessionDetailConfirmCancel,
                variant: ButtonVariant.danger,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showRallyToast(context, l.sessionDetailCancelled('4'), icon: Symbols.event_busy_rounded);
                  context.go('/sessions');
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(tonightSessionProvider);
    final l = context.l10n;
    final countdown = switch (_countdown) {
      'live' => l.sessionDetailLive,
      'ended' => l.sessionDetailEnded,
      final t => l.sessionDetailCountdown(t),
    };
    final roster = [
      for (final r in ref.watch(tonightRosterProvider)) RosterEntry(r.player, checkedIn: r.checkedIn || (r.player.isMe && _checkedIn)),
    ];
    final inCount = roster.where((r) => r.checkedIn).length;
    final n = session.registered.length;
    final sections = <Widget>[
      _Hero(session: session, countdown: countdown),
      _Slots(roster: roster, capacity: session.capacity, inCount: inCount),
      const _QrCta(),
      _Roster(roster: roster, tab: _roster, n: n, cap: session.capacity, onTab: (v) => setState(() => _roster = v)),
      _Venue(),
      _Cost(session: session),
      RallyCard(
        onTap: () => context.push('/sessions/${widget.id}/matches/new'),
        child: Row(children: [
          const IconTile(icon: Symbols.shuffle_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.sessionDetailPairing, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              Text(l.sessionDetailPairingHint, style: AppText.small),
            ]),
          ),
          const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
        ]),
      ),
      RallyCard(
        tone: CardTone.flat,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader(title: l.sessionDetailRules, icon: Symbols.rule_rounded),
          InfoLine(icon: Symbols.sports_rounded, child: Text.rich(TextSpan(children: [TextSpan(text: l.sessionDetailRuleWarmUpPrefix), TextSpan(text: '19:20', style: AppText.num(12.5, color: AppColors.ink900)), TextSpan(text: l.sessionDetailRuleWarmUpSuffix)]))),
          InfoLine(icon: Symbols.sports_tennis_rounded, child: Text.rich(TextSpan(children: [TextSpan(text: l.sessionDetailRuleShuttlePrefix), TextSpan(text: session.shuttle, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: l.sessionDetailRuleShuttleSuffix)]))),
          InfoLine(icon: Symbols.steps_rounded, child: Text.rich(TextSpan(children: [TextSpan(text: l.sessionDetailRuleShoesPrefix), const TextSpan(text: 'non-marking', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: l.sessionDetailRuleShoesSuffix)]))),
        ]),
      ),
    ];
    // In the iOS shell the nav bar is extendBody → its height arrives here as bottom padding.
    final safeB = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: RallyAppBar(
        kicker: 'CLB Smashers Q7',
        title: l.sessionDetailTitle,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/sessions'),
        actions: [
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: l.commonShare, onPressed: () => context.push('/sessions/${widget.id}/invite')),
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: l.commonOptions, onPressed: () => comingSoon(context, l.sessionDetailEditSession)),
        ],
      ),
      body: Stack(children: [
        ListView.separated(
          controller: _scroll,
          // .app-main bottom padding (nav + 24) + the sticky dock (~68 + 8).
          padding: EdgeInsets.fromLTRB(16, 8, 16, safeB + 24 + 76),
          itemCount: sections.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sectionGap),
          itemBuilder: (_, i) => sections[i]
              .animate(delay: AppMotion.stagger * (i < 4 ? i : 0))
              .fadeIn(duration: 600.ms, curve: AppMotion.easeOut)
              .moveY(begin: 14, end: 0, duration: 700.ms, curve: AppMotion.easeOut),
        ),
        // .dock { position: sticky; bottom: nav + 8px } — drags on it still scroll the page.
        Positioned(
          left: 16,
          right: 16,
          bottom: safeB + 8,
          child: DragToScroll(
            controller: _scroll,
            child: _Dock(checking: _checking, checkedIn: _checkedIn, onCancel: _cancel, onCheckIn: _checkIn),
          ),
        ),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.session, required this.countdown});
  final SessionSummary session;
  final String countdown;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return RallyTilt(
        maxDeg: 4,
        child: RallyHeroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            RallyChip(label: l.sessionDetailOpenRegistration, tone: ChipTone.stripe, leading: LiveDot(color: AppColors.ink900, size: 8)),
            const SizedBox(width: 8),
            Flexible(child: GlassNumChip(label: countdown, icon: Symbols.schedule_rounded)),
          ]),
          const SizedBox(height: 12),
          Text(session.title, style: AppText.h1.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          Row(children: [
            const SizedBox(width: 24, height: 24, child: FittedBox(child: RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm))),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(TextSpan(style: AppText.small.copyWith(color: Colors.white70, fontSize: 12.5, height: 1.5), children: [
                TextSpan(text: l.sessionDetailCreatedBy),
                TextSpan(text: 'Minh Hoàng', style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 12.5)),
                TextSpan(text: l.sessionDetailChairmanSuffix),
              ])),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: GlassInfo(label: l.sessionDetailTime, value: '${fmtWeekday(session.start)}, ${fmtDate(session.start)}', sub: fmtTimeRange(session.start, session.end), subLime: true)),
            const SizedBox(width: 8),
            Expanded(child: GlassInfo(label: l.sessionDetailCourt, value: l.sessionDetailCourts('3 & 4'), sub: l.sessionDetailShuttle(session.shuttle))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: GlassInfo(label: l.sessionDetailMatch, value: l.sessionDetailRanked, sub: 'K = 32', subNum: true)),
            const SizedBox(width: 8),
            Expanded(child: GlassInfo(label: l.sessionDetailGuests, value: 'Elo 1.250 – 1.650', sub: l.sessionDetailRegistrationOpen)),
          ]),
        ]),
        ),
      );
  }
}

class _Slots extends StatelessWidget {
  const _Slots({required this.roster, required this.capacity, required this.inCount});
  final List<RosterEntry> roster;
  final int capacity, inCount;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return RallyHeroCard( // .card-dark !p-4 (court-line motif + glows)
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            const Icon(Symbols.grid_view_rounded, color: AppColors.lime400, size: 20),
            const SizedBox(width: 6),
            Expanded(child: Text(l.sessionDetailSlots, style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
            RallyChip(label: l.sessionDetailSlotsChip(roster.length, capacity, inCount), tone: ChipTone.glass),
          ]),
          const SizedBox(height: 12),
          SlotGrid(children: [
            for (var k = 0; k < roster.length; k++)
              SlotTile(
                no: k + 1,
                initials: roster[k].player.initials,
                name: roster[k].player.isMe ? l.sessionDetailYou : roster[k].player.name.split(' ').last,
                elo: roster[k].player.elo!,
                tint: roster[k].player.tint,
                me: roster[k].player.isMe,
                checkedIn: roster[k].checkedIn,
                star: roster[k].player.role == ClubRole.chairman,
                onTap: () {
                  final p = roster[k].player;
                  showRallyToast(context, '${p.name} · ${p.tier} · ${fmtElo(p.elo!)} Elo${roster[k].checkedIn ? l.sessionDetailCheckedInSuffix : ''}', icon: Symbols.person_rounded);
                },
              ),
            for (var k = roster.length; k < capacity; k++)
              EmptySlotTile(no: k + 1, label: l.sessionDetailInviteFriend, onTap: () => showRallyToast(context, l.sessionDetailSlotInviteCopied('${k + 1}'), icon: Symbols.person_add_rounded)),
          ]),
          const SizedBox(height: 12),
          DefaultTextStyle.merge(
            style: AppText.small.copyWith(color: Colors.white54, fontSize: 11, height: 1.5),
            child: Wrap(spacing: 12, runSpacing: 4, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 12, height: 12, decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle)), const SizedBox(width: 4), Text(l.sessionDetailCheckedIn)]),
              Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Symbols.star_rounded, size: 14, color: AppColors.gold400, fill: 1), const SizedBox(width: 4), Text(l.sessionDetailChairman)]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: 12, height: 12, child: CustomPaint(painter: DashedRRectPainter(color: AppColors.lime400, radius: 6, strokeWidth: 1, dash: 2, gap: 2))),
                const SizedBox(width: 4),
                Text(l.sessionDetailEmptySlot),
              ]),
            ]),
          ),
        ]),
      );
  }
}

class _QrCta extends StatefulWidget {
  const _QrCta();
  @override
  State<_QrCta> createState() => _QrCtaState();
}

class _QrCtaState extends State<_QrCta> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.court600.withValues(alpha: .18), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x240B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8))],
        ),
        child: RallyCard(
          onTap: () => context.push('/sessions/tonight/invite'),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(14)),
              clipBehavior: Clip.antiAlias,
              child: Stack(alignment: Alignment.center, children: [
                const Icon(Symbols.qr_code_2_rounded, color: AppColors.lime400, size: 30),
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => Positioned(
                    left: 6,
                    right: 6,
                    top: 8 + 30 * Curves.easeInOut.transform(_c.value),
                    child: Container(height: 2, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(2), boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .6), blurRadius: 8, spreadRadius: 2)])),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(context.l10n.sessionDetailInviteQr, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  RallyChip(label: context.l10n.sessionDetailOneSlotLeft, tone: ChipTone.limeSoft),
                ]),
                Text.rich(TextSpan(style: AppText.small, children: [
                  TextSpan(text: context.l10n.sessionDetailCodePrefix),
                  TextSpan(text: Canon.tonight.inviteCode, style: AppText.num(12, color: AppColors.ink900)),
                  TextSpan(text: context.l10n.sessionDetailCodeSuffix),
                ])),
              ]),
            ),
            const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
          ]),
        ),
      );
}

class _Roster extends StatelessWidget {
  const _Roster({required this.roster, required this.tab, required this.n, required this.cap, required this.onTab});
  final List<RosterEntry> roster;
  final String tab;
  final int n, cap;
  final ValueChanged<String> onTab;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return RallyCard(
        child: Column(children: [
          RichSegmented<String>(
            segments: [
              ('reg', null, l.sessionDetailRegistered, _CountChip('$n/$cap', court: true)),
              ('wait', null, l.sessionDetailWaitlist, const _CountChip('0')),
            ],
            value: tab,
            onChanged: onTab,
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: AppMotion.base,
            curve: AppMotion.easeOut,
            child: tab == 'reg'
                ? Column(children: [
                    for (var i = 0; i < roster.length; i++) _RosterRow(entry: roster[i], divider: i > 0),
                  ])
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(children: [
                      const IconTile(icon: Symbols.hourglass_empty_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 56),
                      const SizedBox(height: 8),
                      Text(l.sessionDetailWaitlistEmpty, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(l.sessionDetailWaitlistEmptyHint, style: AppText.small, textAlign: TextAlign.center),
                      ),
                      const SizedBox(height: 10),
                      RallyButton(
                        label: l.sessionDetailNotifyMe,
                        icon: Symbols.notifications_rounded,
                        variant: ButtonVariant.ghost,
                        size: ButtonSize.sm,
                        onPressed: () => showRallyToast(context, l.sessionDetailNotifyMeToast, icon: Symbols.notifications_active_rounded),
                      ),
                    ]),
                  ),
          ),
        ]),
      );
  }
}

class _Venue extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: () => context.push('/venues/tan-phong'),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sân Cầu Lông Tân Phong', style: AppText.h3),
                Text('12 Nguyễn Thị Thập, Q7, TP.HCM', style: AppText.small),
                const SizedBox(height: 2),
                Row(children: [
                  const Icon(Symbols.star_rounded, size: 14, color: AppColors.gold500, fill: 1),
                  Text(' 4,7 (312) · 6 sân', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
                ]),
              ]),
            ),
            const RallyChip(label: '1,2 km', tone: ChipTone.court),
          ]),
          const SizedBox(height: 12),
          MiniMap(
            action: RallyButton(
              label: context.l10n.sessionDetailDirections,
              icon: Symbols.near_me_rounded,
              variant: ButtonVariant.ink,
              size: ButtonSize.sm,
              onPressed: () => showRallyToast(context, context.l10n.sessionDetailOpenMaps('Sân Tân Phong'), icon: Symbols.near_me_rounded),
            ),
          ),
        ]),
      );
}

class _Cost extends StatelessWidget {
  const _Cost({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final total = session.totalCost;
    final l = context.l10n;
    final parts = [
      (AppColors.court600, AppColors.court600, l.sessionDetailCourtFee, l.sessionDetailCourtFormula(2, 2, '120.000'), session.costCourt),
      (AppColors.lime400, AppColors.lime500, l.sessionDetailShuttle(session.shuttle), null, session.costShuttle),
      (AppColors.gold400, AppColors.gold400, l.sessionDetailWater, null, session.costWater),
    ];
    final maxPart = session.costCourt;
    final n = session.capacity;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: l.sessionDetailCostTransparency, icon: Symbols.receipt_long_rounded, trailing: RallyChip(label: l.sessionDetailSettleAfter, tone: ChipTone.limeSoft)),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 14,
            color: const Color(0xFFE9ECF3),
            child: LayoutBuilder(
              builder: (_, c) => OverflowBox(
                maxWidth: double.infinity,
                alignment: Alignment.centerLeft,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var k = 0; k < parts.length; k++) ...[
                    if (k > 0) const SizedBox(width: 2),
                    DelayedFill(delay: 150 + k * 120, ms: 1200, builder: (t) => Container(width: c.maxWidth * parts[k].$5 / total * t, color: parts[k].$1)),
                  ],
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < parts.length; i++) ...[
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: parts[i].$1, shape: BoxShape.circle, border: i == 1 ? Border.all(color: AppColors.lime600) : null)),
            const SizedBox(width: 8),
            Text(parts[i].$3, style: AppText.body.copyWith(fontSize: 13, height: 1.5)),
            if (parts[i].$4 != null) ...[const SizedBox(width: 6), Flexible(child: Text(parts[i].$4!, style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted), overflow: TextOverflow.ellipsis))],
            const Spacer(),
            Text(fmtMoney(parts[i].$5), style: AppText.num(13)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Container(
              height: 6,
              color: AppColors.ink100,
              alignment: Alignment.centerLeft,
              child: DelayedFill(
                delay: 150 + (3 + i) * 120,
                ms: 1100,
                builder: (t) => FractionallySizedBox(widthFactor: parts[i].$5 / maxPart * t, child: Container(decoration: BoxDecoration(color: parts[i].$2, borderRadius: BorderRadius.circular(9)))),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        RallyCard(
          tone: CardTone.soft,
          child: Column(children: [
            _line(l.sessionDetailTotalCost, Text(fmtMoney(total), style: AppText.num(13))),
            const SizedBox(height: 6),
            _line(l.sessionDetailClubSubsidy, Text('− ${fmtMoney(session.subsidy)}', style: AppText.num(13, color: AppColors.limeText))),
            const Divider(height: 16, color: AppColors.line),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.sessionDetailPerPerson, style: AppText.bodyStrong.copyWith(fontSize: 13, fontWeight: FontWeight.w700, height: 1.5)),
                  Text(l.sessionDetailPerSlot(fmtInt(total - session.subsidy), n), style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
                ]),
              ),
              CountUpText(value: session.feePerPerson(n), money: true, style: AppText.num(24, color: AppColors.court600)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Text.rich(TextSpan(style: AppText.small, children: [
          TextSpan(text: l.sessionDetailSplitPrefix),
          TextSpan(text: l.sessionDetailSplitDeadline, style: AppText.smallStrong),
          TextSpan(text: l.sessionDetailSplitSuffix),
        ])),
        const SizedBox(height: 12),
        RallyButton(label: l.sessionDetailTopUp, icon: Symbols.qr_code_2_rounded, variant: ButtonVariant.outline, expand: true, onPressed: () => context.push('/clubs/smashers-q7/fund/topup')),
      ]),
    );
  }

  Widget _line(String label, Widget v) => Row(children: [Expanded(child: Text(label, style: AppText.small.copyWith(fontSize: 13, height: 1.5))), v]);
}

class _Dock extends StatelessWidget {
  const _Dock({required this.checking, required this.checkedIn, required this.onCancel, required this.onCheckIn});
  final bool checking, checkedIn;
  final VoidCallback onCancel, onCheckIn;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
        padding: EdgeInsets.zero,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: const [BoxShadow(color: Color(0x0F0B1026), blurRadius: 4, offset: Offset(0, 2)), BoxShadow(color: Color(0x660B1026), blurRadius: 40, spreadRadius: -16, offset: Offset(0, 18))],
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Kicker(l.sessionDetailYourStatus),
                AnimatedSwitcher(
                  duration: AppMotion.base,
                  child: Row(key: ValueKey(checkedIn), children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: checkedIn ? AppColors.lime500 : AppColors.court600, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Flexible(child: Text(checkedIn ? l.sessionDetailPresent('4') : l.sessionDetailHeld('4'), style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.5), overflow: TextOverflow.ellipsis)),
                  ]),
                ),
              ]),
            ),
            RallyButton(label: l.sessionDetailCancelTicket, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: onCancel),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: AppMotion.base,
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.spring), child: c),
              child: checkedIn
                  ? RallyButton(key: const ValueKey('done'), label: l.sessionDetailCheckedIn, icon: Symbols.where_to_vote_rounded, variant: ButtonVariant.lime, size: ButtonSize.sm, onPressed: onCheckIn)
                  : RallyButton(key: const ValueKey('ci'), label: checking ? l.sessionDetailLocating : l.sessionDetailCheckIn, icon: Symbols.near_me_rounded, size: ButtonSize.sm, loading: checking, onPressed: onCheckIn),
            ),
          ]),
        ),
      );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.text, {this.court = false});
  final String text;
  final bool court;
  @override
  Widget build(BuildContext context) => Container(
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: court ? AppColors.court100 : AppColors.ink100, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: AppText.num(11.5, color: court ? AppColors.court700 : AppColors.ink700)),
      );
}

/// Roster `.list-row`: name + "Bạn" chip + "· role" on one line, tier · Elo below, status chip on the right.
class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.entry, required this.divider});
  final RosterEntry entry;
  final bool divider;
  @override
  Widget build(BuildContext context) {
    final p = entry.player;
    return InkWell(
      onTap: () => context.push('/players/${p.id}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
        child: Row(children: [
          RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, online: entry.checkedIn),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // CSS flex-shrink: name and "· role" shrink in proportion to their natural width (name wraps, role truncates).
              LayoutBuilder(builder: (context, c) {
                final nameStyle = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700);
                final roleStyle = AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5);
                final role = p.role != ClubRole.member ? '· ${p.role.label}' : null;
                double w(String t, TextStyle st) => (TextPainter(text: TextSpan(text: t, style: st), textDirection: TextDirection.ltr, maxLines: 1)..layout()).width;
                final nameW = w(p.name, nameStyle), roleW = role == null ? 0.0 : w(role, roleStyle);
                final fixed = (p.isMe ? 6 + 40.0 : 0) + (role != null ? 6 : 0);
                final k = ((c.maxWidth - fixed) / (nameW + roleW)).clamp(0.0, 1.0);
                final minName = p.name.split(' ').map((x) => w(x, nameStyle)).reduce((a, b) => a > b ? a : b);
                final nW = (nameW * k).clamp(minName, nameW) + .5;
                return Row(children: [
                  SizedBox(width: nW, child: Text(p.name, style: nameStyle)),
                  if (p.isMe) ...[
                    const SizedBox(width: 6),
                    Container(
                      height: 20,
                      width: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                      child: Text(context.l10n.sessionDetailYou, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court700)),
                    ),
                  ],
                  if (role != null) ...[
                    const SizedBox(width: 6),
                    Flexible(child: Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, style: roleStyle)),
                  ],
                ]);
              }),
              Text.rich(TextSpan(style: AppText.small, children: [
                TextSpan(text: p.tier, style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink700)),
                const TextSpan(text: ' · '),
                TextSpan(text: fmtElo(p.elo!), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted)),
              ])),
            ]),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: AppMotion.base,
            transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.spring), child: c),
            child: entry.checkedIn
                ? FlatChip(key: const ValueKey('in'), label: context.l10n.sessionDetailCheckedIn, icon: Symbols.where_to_vote_rounded, filledIcon: true, bg: AppColors.lime100, fg: AppColors.limeText)
                : FlatChip(key: const ValueKey('reg'), label: context.l10n.sessionDetailRegistered),
          ),
        ]),
      ),
    );
  }
}
