// Cá nhân (tab) — mirrors prototype/pages/profile/profile.html (route /me). F02 UC-02-01.
// Data: GET /me, /me/stats?period=month, /me/rating-events, /me/clubs (signed in) or the CANON preview.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/data/club_models.dart' show MyClub, scheduleText;
import '../../club/data/club_providers.dart' show clubCanProvider, clubLiveModeProvider, myClubListProvider;
import '../../club/presentation/widgets/club_async.dart';
import '../data/player_models.dart';
import '../data/profile_mock.dart';
import '../data/profile_providers.dart';
import '../data/settings_providers.dart';
import '../../auth/data/auth_api.dart' show toApiException;
import 'widgets/account_sheets.dart';
import 'widgets/profile_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _shuttle = Shuttle3DController();
  Offset? _shuttleDown;

  @override
  void dispose() {
    _shuttle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final profile = ref.watch(myProfileProvider);
    final me = profile.value;
    final preview = ref.watch(clubLiveModeProvider) == false;
    if (me == null) {
      return RallyPage(
        appBar: RallyAppBar(kicker: l.profileKicker, title: l.profileKicker),
        children: [
          if (profile.hasError)
            ClubErrorView(key: const Key('profile_error'), error: profile.error!, onRetry: () => ref.invalidate(myProfileProvider))
          else
            const ClubSkeleton(key: Key('profile_loading')),
        ],
      );
    }
    final stats = ref.watch(myMonthStatsProvider).value;
    final trend = ref.watch(myEloTrendProvider).value;
    final clubs = ref.watch(myClubListProvider).value?.clubs;
    final today = ref.watch(profileTodayProvider).value ?? DateTime.now();
    final primary = clubs?.where((c) => c.isPrimary).firstOrNull ?? clubs?.firstOrNull;
    final managed = clubs?.where((c) => c.manages && c.isPrimary).firstOrNull ?? clubs?.where((c) => c.manages).firstOrNull;
    final sections = <Widget>[
      _hero(me, stats, primary, today),
      if (trend != null) _eloCard(me, trend, primary, today),
      if (stats != null) _statsGrid(stats, today),
      // Badges are not served by the API yet (F02 UC-02-09, P1): preview only, never someone else's badges.
      if (preview) _badges(ref.watch(myBadgesProvider)),
      if (clubs != null) _clubs(clubs),
      if (managed != null) _admin(managed),
      if (ref.watch(clubLiveModeProvider) == true) _booking(),
      _settings(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.profileKicker,
        title: me.name,
        actions: [
          RallyIconButton(icon: Symbols.settings_rounded, tooltip: l.profileSettingsTooltip, onPressed: () => context.push('/me/settings')),
          // No public profile link exists yet: only the preview pretends to copy one.
          if (preview) RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: l.profileShareTooltip, onPressed: () => showRallyToast(context, l.profileLinkCopied, icon: Symbols.link_rounded)),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  static String _short(String club) => club.replaceFirst(RegExp(r'^CLB\s+', caseSensitive: false), '');

  Widget _hero(MyProfile me, PlayerStats? s, MyClub? club, DateTime today) {
    final l = context.l10n;
    final r = me.rating;
    final joined = me.joinedAt;
    final white60 = Colors.white.withValues(alpha: .6);
    Widget glassStat(Widget value, String label) => Expanded(
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(children: [value, Text(label, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: white60))]),
          ),
        );
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
      key: const Key('profile_hero'),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Stack(clipBehavior: Clip.none, children: [
        // `data-shuttle3d data-variant="mini" data-interactive` at -right-4 -top-6 (w/h 128); tap = smash.
        Positioned(
          right: -16 - 18,
          top: -24 - 18,
          width: 128,
          height: 128,
          child: Semantics(
            button: true,
            label: l.profileShuttleSemantics,
            child: Listener(
              onPointerDown: (e) => _shuttleDown = e.position,
              onPointerUp: (e) {
                final d = _shuttleDown;
                _shuttleDown = null;
                if (d != null && (e.position - d).distance < 8) {
                  HapticFeedback.lightImpact();
                  _shuttle.smash();
                }
              },
              child: Shuttle3D(variant: ShuttleVariant.mini, interactive: true, controller: _shuttle),
            ),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            EloRing(
              // Đồng / Kim Cương have no progress ring (BR-02-08): the ring stays empty / full.
              value: r?.tierProgress ?? (r?.nextTierName == null && r != null ? 1 : 0),
              child: Container(
                foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.lime400.withValues(alpha: .25), width: 2)),
                child: RallyAvatar(initials: me.initials, me: true, size: AvatarSize.xl),
              ),
            ),
            const SizedBox(width: 16),
            if (r != null)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 56),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // UC-02-01 A1: provisional Elo
                    RallyChip(label: r.provisional ? l.profileProvisional(r.provisionalLeft) : r.tierName, icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
                    const SizedBox(height: 6),
                    Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      CountUpText(value: r.elo, style: AppText.num(34, color: Colors.white, height: 36 / 34)),
                      const SizedBox(width: 4),
                      Text('Elo', style: AppText.smallStrong.copyWith(color: white60)),
                    ]),
                    if (r.toNextTier != null && r.nextTierName != null)
                      Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white70), children: [
                        TextSpan(text: l.profileToNextTierPrefix),
                        TextSpan(text: '${r.toNextTier} Elo', style: const TextStyle(color: AppColors.lime400, fontWeight: FontWeight.w700)),
                        TextSpan(text: l.profileToNextTierSuffix(r.nextTierName!)),
                      ]))
                    else if (r.peakElo != null)
                      // A4: top tier
                      Text(l.profilePeakElo(fmtElo(r.peakElo!)), style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white70)),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          // flex-wrap gap-1.5; "Sửa hồ sơ" is ml-auto (pushed to the right end of the last line)
          if (club != null) ...[
            Align(alignment: Alignment.centerLeft, child: RallyChip(label: '${club.roleLabel} · ${_short(club.name)}', icon: Symbols.sports_rounded, tone: ChipTone.glass)),
            const SizedBox(height: 6),
          ],
          Row(children: [
            if (joined != null) RallyChip(label: l.profileJoined('${joined.month.toString().padLeft(2, '0')}/${joined.year}'), icon: Symbols.calendar_today_rounded, tone: ChipTone.glass),
            const Spacer(),
            PressScale(onTap: () => context.push('/me/edit'), child: RallyChip(label: l.profileEdit, icon: Symbols.edit_rounded, tone: ChipTone.glass, large: true)),
          ]),
          if (s != null) ...[
            const SizedBox(height: 16),
            Row(children: [
              glassStat(CountUpText(value: s.matches, style: AppText.num(22, color: Colors.white, height: 28 / 22)), l.profileStatMatchesMonth(today.month)),
              const SizedBox(width: 8),
              glassStat(CountUpText(value: s.winPct, suffix: '%', style: AppText.num(22, color: AppColors.lime400, height: 28 / 22)), l.profileStatWinRate),
              const SizedBox(width: 8),
              glassStat(
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Symbols.local_fire_department_rounded, fill: 1, size: 18, color: AppColors.coral500),
                  CountUpText(value: s.winStreak, style: AppText.num(22, color: Colors.white, height: 28 / 22)),
                ]),
                l.profileStatStreak,
              ),
            ]),
          ],
        ]),
      ]),
      ),
    );
  }

  /// "Elo 30 ngày" from GET /me/rating-events; the gold line is the next tier when it fits the chart.
  Widget _eloCard(MyProfile me, EloTrend t, MyClub? club, DateTime today) {
    final l = context.l10n;
    final r = me.rating;
    final scale = EloChartScale(t.series);
    final nextAt = r?.toNextTier == null ? null : r!.elo + r.toNextTier!;
    final tierY = scale.tierY(nextAt);
    final mid = t.start.add(today.difference(t.start) ~/ 2);
    final axis = AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600);
    return RallyCard(
      key: const Key('profile_elo_card'),
      child: Column(children: [
        SectionHeader(
          title: l.profileElo30d,
          icon: Symbols.show_chart_rounded,
          linkLabel: club == null ? null : l.profileClubLeaderboard,
          onLink: club == null ? null : () => context.go('/clubs/${club.id}/leaderboard'),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(fmtElo(t.to), style: AppText.num(26)),
          const SizedBox(width: 8),
          RallyChip(
            label: t.delta == 0 ? l.profileEloNoChange : '${fmtSigned(t.delta)} Elo',
            icon: t.delta > 0 ? Symbols.trending_up_rounded : (t.delta < 0 ? Symbols.trending_down_rounded : Symbols.trending_flat_rounded),
            tone: t.delta > 0 ? ChipTone.limeSoft : ChipTone.neutral,
          ),
          const Spacer(),
          if (t.delta != 0) Text(l.profileEloFrom(fmtElo(t.from)), style: AppText.small),
        ]),
        const SizedBox(height: 12),
        Semantics(
          label: t.delta == 0 ? l.profileEloChartSemanticsFlat(fmtElo(t.to)) : l.profileEloChartSemantics(fmtElo(t.from), fmtElo(t.to)),
          child: EloLineChart(points: scale.points, tierY: tierY, tierLabel: tierY == null ? null : '${r!.nextTierName} · ${fmtElo(nextAt!)}'),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final x in [fmtDate(t.start), fmtDate(mid), l.commonToday]) Text(x, style: axis),
        ]),
      ]),
    );
  }

  /// "Thống kê tháng" from GET /me/stats?period=month (BR-02-07).
  Widget _statsGrid(PlayerStats s, DateTime today) {
    final l = context.l10n;
    final header = SectionHeader(title: l.profileMonthStatsOf(today.month), icon: Symbols.insights_rounded);
    if (s.isEmpty) {
      // UC-02-01 A2
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        header,
        RallyCard(
          key: const Key('profile_stats_empty'),
          child: RallyStateView(icon: Symbols.sports_tennis_rounded, title: l.profileStatsEmptyTitle, message: l.profileStatsEmptyBody),
        ),
      ]);
    }
    Widget tile(String label, Widget body) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: AppText.small.copyWith(fontWeight: FontWeight.w600)), const SizedBox(height: 4), body]),
          ),
        );
    final avg = s.eloDeltaAvg;
    final sub = AppText.small.copyWith(fontSize: 11);
    final partner = s.partner;
    return Column(key: const Key('profile_stats'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      header,
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile(
            l.profileWinLoss,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CountUpText(value: s.wins, style: AppText.num(22, color: AppColors.court600)),
                Text(' / ', style: AppText.num(22, color: AppColors.muted)),
                CountUpText(value: s.losses, style: AppText.num(22)),
              ]),
              const SizedBox(height: 8),
              RallyProgressBar(value: s.winRate, track: AppColors.ink200),
            ]),
          ),
          const SizedBox(width: 10),
          tile(
            l.profileEloPerMatch,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // "+5,1": Vietnamese decimal comma, one digit.
              Text(
                avg == null ? '—' : '${avg > 0 ? '+' : (avg < 0 ? '−' : '')}${avg.abs().toStringAsFixed(1).replaceFirst('.', ',')}',
                style: AppText.num(22, color: (avg ?? 0) >= 0 ? AppColors.limeText : AppColors.coral600),
              ),
              if (s.bestDelta != null && s.bestDeltaAt != null) Text(l.profileBestDelta(fmtSigned(s.bestDelta!), fmtDate(s.bestDeltaAt!)), style: sub),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile(
            l.profileBestPartner,
            partner == null
                ? Text(l.profileNoPartner, style: sub)
                : Row(children: [
                    RallyAvatar(initials: partner.initials, tint: partner.tint, size: AvatarSize.sm),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(partner.name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(l.profilePartnerRecord(s.partnerWins, s.partnerMatches), style: sub),
                      ]),
                    ),
                  ]),
          ),
          const SizedBox(width: 10),
          tile(
            l.profileFavCourt,
            s.venueName == null
                ? Text(l.profileNoVenue, style: sub)
                : Row(children: [
                    const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 32),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.venueName!, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(l.profileVenueSessions(s.venueSessions), style: sub),
                      ]),
                    ),
                  ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _badges(List<ProfileBadge> badges) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead(
          title: context.l10n.profileBadges,
          icon: Symbols.military_tech_rounded,
          iconColor: AppColors.gold500,
          iconFill: true,
          trailing: Text(context.l10n.profileBadgesHint(badges.where((b) => !b.locked).length, badges.length), style: AppText.small),
        ),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 132,
          children: [
            for (var i = 0; i < badges.length; i++)
              Reveal(index: i, child: FlipBadge(badge: badges[i])),
          ],
        ),
      ]);

  /// Up to three of my clubs, the primary one first (GET /me/clubs).
  Widget _clubs(List<MyClub> clubs) {
    final l = context.l10n;
    Widget mono(MyClub c) => Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.isPrimary ? AppColors.lime400 : AppColors.ink900, borderRadius: BorderRadius.circular(16)),
          child: Text(c.monogram, style: AppText.num(13, color: c.isPrimary ? AppColors.ink900 : Colors.white)),
        );
    final list = [...clubs.where((c) => c.isPrimary), ...clubs.where((c) => !c.isPrimary)].take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: l.profileMyClubs, icon: Symbols.groups_3_rounded, linkLabel: l.commonAll, onLink: () => context.go('/clubs')),
      if (list.isEmpty)
        // UC-02-01 A3
        RallyCard(
          key: const Key('profile_no_club'),
          child: RallyStateView(
            icon: Symbols.groups_3_rounded,
            title: l.profileNoClubTitle,
            message: l.profileNoClubBody,
            primaryLabel: l.profileFindClub,
            onPrimary: () => context.push('/discover/clubs'),
            secondaryLabel: l.profileScanQr,
            onSecondary: () => context.push('/scan'),
          ),
        )
      else
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (final (i, c) in list.indexed)
              RallyListRow(
                divider: i > 0,
                leading: mono(c),
                title: c.name,
                subtitle: l.profileClubSubtitle(c.memberCount, scheduleText(c.days).$1),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (c.isPrimary) RallyChip(label: l.profileMainClub, tone: ChipTone.court),
                  const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
                ]),
                onTap: () => context.go('/clubs/${c.id}'),
              ),
          ]),
        ),
    ]);
  }

  /// Shown only when I hold a role other than member somewhere (UC-02-01 step 7).
  Widget _admin(MyClub club) {
    final l = context.l10n;
    final pending = club.pendingJoinRequests;
    return Column(key: const Key('profile_admin'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            const Icon(Symbols.shield_person_rounded, size: 20, color: AppColors.gold600),
            const SizedBox(width: 6),
            Expanded(child: Text(l.profileClubAdmin, style: AppText.section)),
            RallyChip(label: club.roleLabel, icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
          ]),
        ),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            SettingRow(
              divider: false,
              icon: Symbols.manage_accounts_rounded,
              bg: AppColors.ink900,
              fg: AppColors.lime400,
              title: l.profileMembersRoles,
              subtitle: pending > 0 ? l.profileJoinRequestsCount(pending) : l.profileNoJoinRequests,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (pending > 0) RallyChip(label: '$pending', tone: ChipTone.court),
                const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
              ]),
              onTap: () => context.go('/clubs/${club.id}/members'),
            ),
            if (ref.watch(clubCanProvider((club.id, 'venue.hold.manage'))))
            SettingRow(
              key: const Key('profile_court_holds'),
              icon: Symbols.event_repeat_rounded,
              bg: AppColors.lime100,
              fg: AppColors.limeText,
              title: l.courtHoldsTitle,
              subtitle: l.profileCourtHoldsSubtitle,
              onTap: () => context.push('/clubs/${club.id}/court-holds'),
            ),
            if (ref.watch(clubCanProvider((club.id, 'audit.view'))))
            SettingRow(
              icon: Symbols.shield_lock_rounded,
              bg: AppColors.ink100,
              fg: AppColors.ink700,
              title: l.profileSecurityLog,
              subtitle: l.profileSecurityLogSubtitle,
              onTap: () => context.push('/clubs/${club.id}/audit'),
            ),
          ]),
        ),
      ]);
  }

  /// F07: my court bookings and saved venues.
  Widget _booking() {
    final l = context.l10n;
    return RallyCard(
      key: const Key('profile_booking'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(children: [
        SettingRow(
          key: const Key('profile_my_bookings'),
          divider: false,
          icon: Symbols.calendar_month_rounded,
          bg: AppColors.court100,
          fg: AppColors.court600,
          title: l.bookingMineTitle,
          subtitle: l.profileMyBookingsSubtitle,
          onTap: () => context.push('/me/bookings'),
        ),
        SettingRow(
          key: const Key('profile_saved_venues'),
          icon: Symbols.bookmark_rounded,
          bg: AppColors.gold100,
          fg: AppColors.goldText,
          title: l.bookingSavedTitle,
          subtitle: l.profileSavedVenuesSubtitle,
          onTap: () => context.push('/me/saved-venues'),
        ),
      ]),
    );
  }

  Widget _settings() {
    final settings = ref.watch(mySettingsProvider).value;
    final noti = settings?.notify.anyOn ?? false;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.profileSettings, icon: Symbols.settings_rounded, linkLabel: context.l10n.profileAllSettings, onLink: () => context.push('/me/settings')),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            // UC-02-05 A1: one switch for the three push groups (GET / PATCH /me/settings, optimistic).
            SettingRow(
              key: const Key('profile_noti'),
              divider: false,
              icon: Symbols.notifications_rounded,
              bg: AppColors.court100,
              fg: AppColors.court600,
              title: context.l10n.commonNotifications,
              subtitle: noti ? context.l10n.profileNotiOnSubtitle : context.l10n.profileNotiOffSubtitle,
              onTap: settings == null ? null : () => _toggleNoti(!noti),
              trailing: RallyToggle(value: noti, onChanged: settings == null ? null : _toggleNoti),
            ),
            SettingRow(
              key: const Key('profile_language'),
              icon: Symbols.translate_rounded,
              bg: AppColors.lime100,
              fg: AppColors.limeText,
              title: context.l10n.profileLanguage,
              // Stored `language` is only `vi` in the MVP; English answers "sắp có" from the sheet.
              subtitle: context.l10n.settingsLanguageValue,
              onTap: () => showLanguageSheet(context, context.l10n.settingsLanguageValue),
            ),
            SettingRow(icon: Symbols.lock_rounded, bg: AppColors.ink100, fg: AppColors.ink700, title: context.l10n.profilePrivacy, subtitle: context.l10n.profilePrivacySubtitle, onTap: () => context.push('/me/settings')),
            SettingRow(icon: Symbols.logout_rounded, bg: AppColors.coral100, fg: AppColors.coral600, title: context.l10n.profileLogout, titleColor: AppColors.coral600, trailing: const SizedBox.shrink(), onTap: () => showLogoutSheet(context, subtitle: ref.read(clubLiveModeProvider) == true ? context.l10n.settingsLogoutSubtitleLive : null)),
          ]),
        ),
        const SizedBox(height: 12),
        Center(child: Text(context.l10n.profileVersion, style: AppText.small.copyWith(fontSize: 11))),
      ]);
  }

  Future<void> _toggleNoti(bool v) async {
    final l = context.l10n;
    showRallyToast(context, v ? l.profileNotiOn : l.profileNotiOff, icon: v ? Symbols.notifications_active_rounded : Symbols.notifications_off_rounded);
    try {
      await ref.read(mySettingsProvider.notifier).setAllPush(v);
    } catch (e) {
      if (mounted) showRallyToast(context, l.settingsSaveFailed(toApiException(e).message), icon: Symbols.error_rounded);
    }
  }
}
