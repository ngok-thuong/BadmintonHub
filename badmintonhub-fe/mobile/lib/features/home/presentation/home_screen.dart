// Reference screen for the Flutter port — mirrors prototype/pages/home/home.html.
// Pattern to copy: ConsumerWidget + providers (no direct API/mock imports in widgets), RallyPage, shared Rally widgets,
// staggered entrance via flutter_animate, Vietnamese copy, numbers via AppText.num / fmt*.
import '../../notifications/presentation/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/areas.dart';
import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../auth/data/auth_providers.dart' show authControllerProvider;
import '../../club/data/club_models.dart' show MyClub, scheduleText;
import '../../club/data/club_providers.dart' show myClubListProvider;
import '../../matches/presentation/widgets/score_shortcut_action.dart' show openScoreShortcut;
import '../../profile/data/player_models.dart';
import '../../profile/data/profile_providers.dart';
import '../data/home_providers.dart';
import '../../sessions/data/session_models.dart';
import '../../sessions/data/sessions_providers.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import 'widgets/home_widgets.dart';
import '../../../l10n/l10n.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    final me = profile.value;
    final next = ref.watch(nextSessionProvider);
    final clubs = ref.watch(myClubListProvider).value?.clubs;
    final homeClub = clubs?.where((c) => c.isPrimary).firstOrNull ?? clubs?.firstOrNull;
    final stats = ref.watch(myMonthStatsProvider).value;
    final trend = ref.watch(myEloTrendProvider).value;
    final lastMatch = ref.watch(myLastMatchProvider).value;
    final today = ref.watch(sessionsTodayProvider);
    final now = ref.watch(profileTodayProvider).value ?? today;
    final userName = ref.watch(authControllerProvider.select((s) => s.user?.displayName));
    // Null while loading, on error, or when the user has no club / no visible fund: the pill is left out.
    final fund = ref.watch(homeFundProvider).value;
    final Widget hero = switch (next) {
      AsyncValue(value: final n?) => _TonightHero(session: n.session, roster: n.roster),
      AsyncValue(hasValue: true) => const _NoSession(),
      AsyncValue(:final error?) => SessionsError(error: error, onRetry: () => ref.invalidate(nextSessionProvider)),
      _ => const Skeleton(key: Key('home_next_loading'), height: 260, radius: AppRadius.card),
    };
    final sections = <Widget>[
      if (me != null)
        _EloCard(me: me, club: homeClub, trend: trend, today: now)
      else if (profile.isLoading)
        const Skeleton(key: Key('home_elo_loading'), height: 112, radius: AppRadius.card),
      hero,
      if (fund != null)
        _FundPill(fund: fund, onTopup: () => context.push('/clubs/${fund.clubId}/fund/topup'), onOpen: () => context.go('/clubs/${fund.clubId}/fund')),
      _QuickActions(topupRoute: homeClub == null ? '/clubs' : '/clubs/${homeClub.id}/fund/topup'),
      if (stats != null) _FormCard(stats: stats, trend: trend, month: now.month, leaderboardRoute: homeClub == null ? null : '/clubs/${homeClub.id}/leaderboard'),
      if (clubs != null) _MyClubs(clubs: clubs),
      if (lastMatch != null) _LastMatch(match: lastMatch, meId: me?.id, today: now),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: '${fmtWeekday(today)} · ${fmtDate(today)}',
        title: context.l10n.homeGreetingEvening(userName?.split(' ').last ?? 'Kiệt'),
        actions: [
          RallyIconButton(icon: Symbols.qr_code_scanner_rounded, tooltip: context.l10n.homeScanQr, onPressed: () => context.push('/scan')),
          const NotificationBell(),
          GestureDetector(
            onTap: () => context.go('/me'),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: RallyAvatar(initials: me?.initials ?? '', me: true, size: AvatarSize.sm),
            ),
          ),
        ],
      ),
      children: [
        // .reveal on every direct child of .app-main: on-screen ones stagger 60ms, later ones reveal when scrolled in.
        for (var i = 0; i < sections.length; i++) RevealOnVisible(delay: AppMotion.stagger * (i < 4 ? i : 0), child: sections[i]),
      ],
    );
  }
}

/// "+18 hôm qua" for a day-precise date relative to [today].
String _relativeDay(BuildContext context, DateTime at, DateTime today, {required String Function(String) onToday, required String Function(String) onYesterday, required String Function(String) other}) {
  final days = DateTime(today.year, today.month, today.day).difference(DateTime(at.year, at.month, at.day)).inDays;
  return days <= 0 ? onToday(fmtTime(at)) : (days == 1 ? onYesterday(fmtTime(at)) : other(fmtDate(at)));
}

/// Elo, tier and progress from GET /me; the role line is my role in the primary club.
class _EloCard extends StatelessWidget {
  const _EloCard({required this.me, required this.club, required this.trend, required this.today});
  final MyProfile me;
  final MyClub? club;
  final EloTrend? trend;
  final DateTime today;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = me.rating;
    final club = this.club;
    final d = trend?.lastDelta, at = trend?.lastDeltaAt;
    final signed = d == null ? '' : fmtSigned(d);
    return RallyCard(
      key: const Key('home_elo_card'),
      child: Row(
        children: [
          RallyAvatar(initials: me.initials, me: true, size: AvatarSize.lg, online: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // chip-gold with a filled (ms-fill) badge icon
                    if (r != null) ...[
                      _Chip(
                        label: r.provisional ? l.homeProvisional(r.provisionalLeft) : r.tierName,
                        icon: Symbols.workspace_premium_rounded,
                        bg: AppColors.gold100,
                        fg: AppColors.goldText,
                        fill: true,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        club == null ? me.name : '${club.roleLabel} · ${club.name.replaceFirst(RegExp(r'^CLB\s+', caseSensitive: false), '')}',
                        style: AppText.small,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (r != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUpText(value: r.elo, style: AppText.num(26, height: 32 / 26)),
                      const SizedBox(width: 4),
                      Text('Elo', style: AppText.smallStrong.copyWith(color: AppColors.muted)),
                      const Spacer(),
                      if (d != null && d != 0 && at != null)
                        RallyChip(
                          label: _relativeDay(
                            context,
                            at,
                            today,
                            onToday: (_) => l.homeEloDeltaToday(signed),
                            onYesterday: (_) => l.homeEloDeltaYesterday(signed),
                            other: (date) => l.homeEloDeltaOn(signed, date),
                          ),
                          icon: d > 0 ? Symbols.trending_up_rounded : Symbols.trending_down_rounded,
                          tone: d > 0 ? ChipTone.limeSoft : ChipTone.neutral,
                        ),
                    ],
                  ),
                  if (r.tierProgress != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, child: RallyProgressBar(value: r.tierProgress!)),
                  ],
                  if (r.toNextTier != null && r.nextTierName != null) ...[
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        style: AppText.small,
                        children: [
                          TextSpan(text: l.homeEloToNextPrefix),
                          TextSpan(text: '${r.toNextTier} Elo', style: AppText.smallStrong),
                          TextSpan(text: l.homeEloToNextSuffix(r.nextTierName!)),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// No upcoming registered session → "Tìm kèo" / "Tạo buổi".
class _NoSession extends StatelessWidget {
  const _NoSession();
  @override
  Widget build(BuildContext context) => RallyCard(
        key: const Key('home_no_session'),
        child: RallyStateView(
          icon: Symbols.sports_tennis_rounded,
          title: context.l10n.homeNoSessionTitle,
          message: context.l10n.homeNoSessionBody,
          primaryLabel: context.l10n.homeFindSession,
          onPrimary: () => context.go('/explore'),
          secondaryLabel: context.l10n.homeCreateSession,
          onSecondary: () => context.push('/new/session'),
        ),
      );
}

/// Next session I hold a slot in (`GET /me/sessions?filter=registered`).
class _TonightHero extends StatelessWidget {
  const _TonightHero({required this.session, required this.roster});
  final SessionDto session;
  final List<Registration> roster;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final n = session.registeredCount;
    final today = dayOf(session.start) == dayOf(DateTime.now()) || session.id == Canon.tonight.id;
    final holders = [...roster.where((r) => r.holdsSlot)]..sort((a, b) => (a.slotNo ?? 99).compareTo(b.slotNo ?? 99));
    final shown = holders.take(4).toList();
    final more = n - shown.length;
    final venueLine = [
      session.venue?.shortName ?? '',
      if (session.courtNumbers.isNotEmpty) l.homeCourtsLower(session.courtNumbers),
      ?areaName(session.venue?.districtCode),
    ].where((x) => x.isNotEmpty).join(' · ');
    final timeLine = [fmtTimeRange(session.start, session.end), if (!today) '${fmtWeekdayShort(session.start)} ${fmtDate(session.start)}', ?session.shuttleType].join(' · ');
    final mine = session.myRegistration;
    return RallyTilt(
      maxDeg: 5,
      child: RallyHeroCard(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // data-shuttle3d data-variant="mini" · absolute -right-6 -top-8 w-40 h-40 (relative to the card's padding box)
            const Positioned(
              right: -24 - 18,
              top: -32 - 18,
              width: 160,
              height: 160,
              child: IgnorePointer(child: Shuttle3D(variant: ShuttleVariant.mini)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RallyChip(
                      label: mine?.status == RegStatus.waitlisted ? l.sessionWaitlistPos(mine!.waitlistPos ?? 1).toUpperCase() : (today ? l.homeTonight : l.homeNextSessionChip),
                      tone: ChipTone.stripe,
                      leading: const PingDot(),
                    ),
                    const SizedBox(width: 8),
                    if (session.id == Canon.tonight.id)
                      LiveCountdown(startHour: session.start.hour, startMinute: session.start.minute, endHour: session.end.hour, endMinute: session.end.minute)
                    else
                      LiveCountdown(startAt: session.start, endAt: session.end),
                  ],
                ),
                const SizedBox(height: 12),
                FractionallySizedBox(
                  widthFactor: .78,
                  child: Text(session.title, style: AppText.h2.copyWith(color: Colors.white)),
                ),
                const SizedBox(height: 8),
                _line(Symbols.location_on_rounded, venueLine),
                const SizedBox(height: 4),
                _line(Symbols.alarm_rounded, timeLine),
                const SizedBox(height: 16),
                GlassPanel(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          InkRingStack(
                            children: [
                              for (final r in shown) RallyAvatar(initials: r.initials, tint: r.tint, me: r.me, size: AvatarSize.sm),
                              if (more > 0) RallyAvatar(initials: '+$more', tint: 3, size: AvatarSize.sm),
                              if (session.slotsLeft > 0) const DashedAddAvatar(),
                            ],
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                fmtMoney(session.feeEstimate),
                                style: AppText.num(20, color: AppColors.lime400, height: 24 / 20).copyWith(letterSpacing: -.6),
                              ),
                              Text(
                                session.fundSubsidy > 0 ? l.homePerPersonFundCovers('${session.fundSubsidy ~/ 1000}k') : l.homePerPersonEstimate,
                                style: AppText.small.copyWith(color: Colors.white60, fontSize: 11, height: 1.5),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: RallyProgressBar(value: session.capacity == 0 ? 0 : (n / session.capacity).clamp(0, 1), color: AppColors.lime400, track: Colors.white.withValues(alpha: .12)),
                          ),
                          const SizedBox(width: 8),
                          Text('$n/${session.capacity}', style: AppText.num(12, color: Colors.white)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: RallyButton(
                        label: context.l10n.homeDetailsCheckin,
                        icon: Symbols.how_to_reg_rounded,
                        variant: ButtonVariant.lime,
                        onPressed: () => context.go('/sessions/${session.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: Symbols.ios_share_rounded,
                      tooltip: context.l10n.commonShare,
                      onTap: () => showRallyToast(context, context.l10n.homeInviteLinkCopied, icon: Symbols.link_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.lime400),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .75), fontSize: 13, height: 1.5)),
          ),
        ],
      );
}

class _FundPill extends StatelessWidget {
  const _FundPill({required this.fund, required this.onTopup, required this.onOpen});
  final HomeFund fund;
  final VoidCallback onTopup;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => RallyCard(
        key: const Key('home_fund_pill'),
        onTap: onOpen,
        child: Row(
          children: [
            const IconTile(icon: Symbols.account_balance_wallet_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.homeClubFund(fund.clubName), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                  CountWhenVisible(value: fund.balance, format: fmtMoney, style: _money(19)),
                  Text(context.l10n.homeFundAvailableHeld(fmtInt(fund.available), fmtInt(fund.held)), style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
                ],
              ),
            ),
            RallyButton(label: context.l10n.homeTopUp, icon: Symbols.qr_code_2_rounded, size: ButtonSize.sm, onPressed: onTopup),
          ],
        ),
      );
}

/// `.money` — Space Grotesk 700, tabular, −0.03em.
TextStyle _money(double size, {Color color = AppColors.text, double? height}) =>
    AppText.num(size, color: color, height: height ?? 24 / size).copyWith(letterSpacing: -.03 * size);

class _QuickActions extends ConsumerStatefulWidget {
  const _QuickActions({required this.topupRoute});
  final String topupRoute;
  @override
  ConsumerState<_QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends ConsumerState<_QuickActions> {
  bool _resolving = false;

  /// "Ghi điểm": the live / scheduled match I score or play in my next session, else that session, else a toast
  /// (signed out: the CANON sample match).
  Future<void> _score() async {
    if (_resolving) return;
    _resolving = true;
    try {
      await openScoreShortcut(context, ref);
    } finally {
      _resolving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final topupRoute = widget.topupRoute;
    final items = <(IconData, String, Color, Color, String?)>[
      (Symbols.add_circle_rounded, context.l10n.homeQuickCreateSession, AppColors.ink900, AppColors.lime400, '/new/session'),
      (Symbols.scoreboard_rounded, context.l10n.homeQuickScore, AppColors.lime100, AppColors.limeText, null),
      (Symbols.map_rounded, context.l10n.homeQuickFindCourt, AppColors.court100, AppColors.court600, '/explore'),
      (Symbols.payments_rounded, context.l10n.homeQuickTopUpFund, AppColors.gold100, AppColors.goldText, topupRoute),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: context.l10n.homeQuickActions),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                // data-reveal-children: each tile reveals with its own 60ms step; active:scale-95.
                child: RevealOnVisible(
                  delay: AppMotion.stagger * i,
                  child: PressScale(
                    scale: .95,
                    onTap: () {
                      final route = items[i].$5;
                      if (route == null) {
                        _score();
                      } else if (route == '/explore' || route == '/clubs') {
                        context.go(route);
                      } else {
                        context.push(route);
                      }
                    },
                    child: RallyCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          IconTile(icon: items[i].$1, bg: items[i].$3, fg: items[i].$4),
                          const SizedBox(height: 8),
                          Text(
                            items[i].$2,
                            style: AppText.label.copyWith(fontSize: 12, height: 16 / 12),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _FormStat extends StatelessWidget {
  const _FormStat({required this.value, required this.label, this.format, this.color = AppColors.text, this.fire = false});
  final int value;
  final String label;
  final String Function(double)? format;
  final Color color;
  final bool fire;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
        child: Column(
          children: [
            SizedBox(
              height: 32,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (fire) ...[const Icon(Symbols.local_fire_department_rounded, size: 22, color: AppColors.coral500, fill: 1), const SizedBox(width: 2)],
                  CountWhenVisible(
                    value: value,
                    format: format,
                    style: AppText.num(26, color: color, height: 32 / 26),
                  ),
                ],
              ),
            ),
            Text(
              label,
              style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
}

/// "Phong độ tháng": GET /me/stats?period=month and the 30-day Elo line (GET /me/rating-events).
class _FormCard extends StatelessWidget {
  const _FormCard({required this.stats, required this.trend, required this.month, required this.leaderboardRoute});
  final PlayerStats stats;
  final EloTrend? trend;
  final int month;
  final String? leaderboardRoute;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final trend = this.trend;
    final route = leaderboardRoute;
    return RallyCard(
      key: const Key('home_form_card'),
      child: Column(
        children: [
          SectionHeader(
            title: l.homeFormMonth(month),
            icon: Symbols.insights_rounded,
            linkLabel: route == null ? null : l.homeLeaderboardShort,
            onLink: route == null ? null : () => context.go(route),
          ),
          if (stats.isEmpty)
            // UC-02-01 A2
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l.homeFormEmpty, key: const Key('home_form_empty'), style: AppText.small, textAlign: TextAlign.center),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _FormStat(value: stats.winPct, label: l.homeWinRate, color: AppColors.court600, format: (v) => '${v.round()}%'),
                ),
                const SizedBox(width: 8),
                Expanded(child: _FormStat(value: stats.winStreak, label: l.homeWinStreak, fire: stats.winStreak > 0)),
                const SizedBox(width: 8),
                Expanded(child: _FormStat(value: stats.matches, label: l.homeMatches)),
              ],
            ),
          if (trend != null && trend.series.length > 1) ...[
            const SizedBox(height: 12),
            EloSparkline(series: trend.series),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${fmtDate(trend.start)} · ${fmtElo(trend.from)}',
                  style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.5),
                ),
                Text(
                  l.homeTodayElo(fmtElo(trend.to)),
                  style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.5),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MyClubs extends StatelessWidget {
  const _MyClubs({required this.clubs});
  final List<MyClub> clubs;

  Widget _clubCard(BuildContext context, MyClub c) => SizedBox(
        width: 264,
        child: RallyTilt(
          maxDeg: 6,
          borderRadius: AppRadius.card,
          child: RallyCard(
            onTap: () => context.go('/clubs/${c.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                          // The chairman's name only comes with the preview data; the API gives my own role.
                          Text(c.chairman == null ? c.roleLabel : context.l10n.homeChairman(c.chairman!), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    if (c.isPrimary) RallyChip(label: context.l10n.homePrimaryClub, tone: ChipTone.court),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // GET /me/clubs carries no fund balance: show the home venue instead.
                            Text(c.fund == null ? context.l10n.homeVenue : context.l10n.homeFund, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
                            if (c.fund != null)
                              Text(
                                fmtMoney(c.fund!),
                                style: _money(15, color: c.isPrimary ? AppColors.court600 : AppColors.text, height: 1.5),
                              )
                            else
                              Text(c.venue.isEmpty ? '—' : c.venue, style: AppText.label.copyWith(height: 1.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(context.l10n.homeSchedule, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
                          Text(scheduleText(c.days).$1, style: AppText.label.copyWith(height: 1.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Symbols.person_rounded, size: 18, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text(context.l10n.homeMemberCount(c.memberCount), style: AppText.small),
                    const Spacer(),
                    Text(context.l10n.homeEnterClub, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // The primary club first, then one more, then the "join" tile (UC-02-01 A3: only the tile without a club).
    final shown = [...clubs.where((c) => c.isPrimary), ...clubs.where((c) => !c.isPrimary)].take(2).toList();
    final bleed = MediaQuery.sizeOf(context).width.clamp(0, AppSpace.maxAppWidth).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: context.l10n.homeMyClubs, icon: Symbols.groups_3_rounded, linkLabel: context.l10n.homeAllCount(clubs.length), onLink: () => context.go('/clubs')),
        SizedBox(
          height: 182,
          child: OverflowBox(
            // -mx-4 px-4: the strip bleeds to the screen edges.
            minWidth: bleed,
            maxWidth: bleed,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: ScrollController(initialScrollOffset: 16), // snap-start aligns the first card to the scrollport edge
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              // Fixed strip height (= card content height): RallyTilt uses LayoutBuilder, so no IntrinsicHeight here.
              child: SizedBox(
                height: 174,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final c in shown) ...[_clubCard(context, c), const SizedBox(width: 12)],
                    PressScale(
                      scale: .97,
                      onTap: () => context.push('/discover/clubs'),
                      child: CustomPaint(
                        painter: const _DashedRRectPainter(),
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const IconTile(icon: Symbols.group_add_rounded, bg: Colors.white, fg: AppColors.court600),
                              const SizedBox(height: 8),
                              Text(
                                context.l10n.homeJoinNewClub,
                                style: AppText.label.copyWith(height: 16 / 13),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `border-2 border-dashed border-line rounded-card`.
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius((Offset.zero & size).deflate(1), const Radius.circular(AppRadius.card));
    final paint = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String _eventLabel(BuildContext context, String code) {
  final l = context.l10n;
  return switch (code) { 'MS' => l.matchKindMs, 'WS' => l.matchKindWs, 'WD' => l.matchKindWd, 'XD' => l.matchKindXd, _ => l.matchKindMd };
}

/// My latest confirmed match (GET /me/matches?limit=1), from my side of the net.
class _LastMatch extends StatelessWidget {
  const _LastMatch({required this.match, required this.meId, required this.today});
  final MatchHistory match;
  final String? meId;
  final DateTime today;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final m = match;
    final games = AppText.small;
    final b = AppText.smallStrong.copyWith(fontFamily: AppText.num(12).fontFamily);
    // Me first on my side.
    final mine = [...m.mine.where((p) => p.id == meId), ...m.mine.where((p) => p.id != meId)];
    final delta = m.delta;
    final scores = m.myGames;
    Widget side(List<Person> team, {required bool won, required bool left}) => Column(
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        for (final (i, p) in team.indexed)
          if (i == 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (left) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    p.name,
                    style: left ? AppText.label.copyWith(fontWeight: FontWeight.w800) : AppText.label.copyWith(color: AppColors.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: EdgeInsets.only(left: left ? 12 : 0),
              child: Text(p.name, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        Padding(
          padding: EdgeInsets.only(left: left ? 12 : 0, top: 2),
          child: Text(won ? l.homeWin : l.homeLoss, style: AppText.micro.copyWith(color: won ? AppColors.court600 : AppColors.ink400)),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l.homeLastMatch,
          icon: Symbols.history_rounded,
          trailing: Text(
            _relativeDay(context, m.playedAt, today, onToday: l.homeTodayAt, onYesterday: l.homeYesterdayAt, other: (date) => '$date · ${fmtTime(m.playedAt)}'),
            style: AppText.small,
          ),
        ),
        RallyCard(
          key: const Key('home_last_match'),
          onTap: () => context.go('/clubs/${m.clubId}/leaderboard'),
          child: Column(
            children: [
              Row(
                children: [
                  RallyChip(label: l.homeMatchKind(_eventLabel(context, m.eventType), m.ranked ? l.matchSetupRated : l.matchSetupFriendly), tone: ChipTone.court),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(m.venueName ?? '', style: AppText.small, overflow: TextOverflow.ellipsis),
                  ),
                  if (delta != null)
                    RallyChip(
                      label: '${fmtSigned(delta)} Elo',
                      icon: delta >= 0 ? Symbols.arrow_upward_rounded : Symbols.arrow_downward_rounded,
                      tone: delta >= 0 ? ChipTone.lime : ChipTone.neutral,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
                child: Row(
                  children: [
                    Expanded(child: side(mine, won: m.won, left: true)),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        style: AppText.num(30, height: 32 / 30),
                        children: [
                          TextSpan(text: '${m.gamesWon}'),
                          TextSpan(
                            text: ' – ',
                            style: AppText.num(30, height: 32 / 30, color: AppColors.muted),
                          ),
                          TextSpan(text: '${m.gamesLost}'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: side(m.theirs, won: !m.won, left: false)),
                  ],
                ),
              ),
              if (scores.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: scores.length == 1 ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (i, g) in scores.indexed)
                        Text.rich(
                          TextSpan(
                            style: games.copyWith(fontFamily: b.fontFamily),
                            children: [
                              TextSpan(text: 'G${i + 1} '),
                              TextSpan(
                                text: '${g.$1}–${g.$2}',
                                style: b.copyWith(color: i == scores.length - 1 && m.won ? AppColors.court600 : AppColors.ink900),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// `.chip` with an optionally filled icon (RallyChip renders outline icons only).
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.icon, required this.bg, required this.fg, this.fill = false});
  final String label;
  final IconData icon;
  final Color bg, fg;
  final bool fill;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: fg, fill: fill ? 1 : 0),
          const SizedBox(width: 4),
          Text(label, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: fg)),
        ]),
      );
}
