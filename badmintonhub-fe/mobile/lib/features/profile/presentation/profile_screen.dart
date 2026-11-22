// Cá nhân (tab) — mirrors prototype/pages/profile/profile.html (route /me).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/profile_mock.dart';
import 'widgets/account_sheets.dart';
import 'widgets/profile_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _noti = true;
  String _lang = 'Tiếng Việt';
  final _shuttle = Shuttle3DController();
  Offset? _shuttleDown;

  @override
  void dispose() {
    _shuttle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final stats = ref.watch(myStatsProvider);
    final clubs = ref.watch(myClubsProvider);
    final sections = <Widget>[
      _hero(me, stats),
      _eloCard(stats),
      _statsGrid(stats),
      _badges(ref.watch(myBadgesProvider)),
      _clubs(clubs),
      _admin(),
      _settings(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.profileKicker,
        title: me.name,
        actions: [
          RallyIconButton(icon: Symbols.settings_rounded, tooltip: context.l10n.profileSettingsTooltip, onPressed: () => context.push('/me/settings')),
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: context.l10n.profileShareTooltip, onPressed: () => showRallyToast(context, context.l10n.profileLinkCopied, icon: Symbols.link_rounded)),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _hero(Player me, MyStats s) {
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
            label: context.l10n.profileShuttleSemantics,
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
              value: s.tierProgress,
              child: Container(
                foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.lime400.withValues(alpha: .25), width: 2)),
                child: RallyAvatar(initials: me.initials, me: true, size: AvatarSize.xl),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 56),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RallyChip(label: me.tier, icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    CountUpText(value: s.elo, style: AppText.num(34, color: Colors.white, height: 36 / 34)),
                    const SizedBox(width: 4),
                    Text('Elo', style: AppText.smallStrong.copyWith(color: white60)),
                  ]),
                  Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white70), children: [
                    TextSpan(text: context.l10n.profileToNextTierPrefix),
                    TextSpan(text: '${s.toNextTier} Elo', style: const TextStyle(color: AppColors.lime400, fontWeight: FontWeight.w700)),
                    TextSpan(text: context.l10n.profileToNextTierSuffix(s.nextTier)),
                  ])),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          // flex-wrap gap-1.5; "Sửa hồ sơ" is ml-auto (pushed to the right end of the last line)
          Align(alignment: Alignment.centerLeft, child: RallyChip(label: '${me.role.label} · Smashers Q7', icon: Symbols.sports_rounded, tone: ChipTone.glass)),
          const SizedBox(height: 6),
          Row(children: [
            RallyChip(label: context.l10n.profileJoined(s.joined), icon: Symbols.calendar_today_rounded, tone: ChipTone.glass),
            const Spacer(),
            PressScale(onTap: () => context.push('/me/edit'), child: RallyChip(label: context.l10n.profileEdit, icon: Symbols.edit_rounded, tone: ChipTone.glass, large: true)),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            glassStat(CountUpText(value: s.matches, style: AppText.num(22, color: Colors.white, height: 28 / 22)), context.l10n.profileStatMatches),
            const SizedBox(width: 8),
            glassStat(CountUpText(value: (s.winRate * 100).round(), suffix: '%', style: AppText.num(22, color: AppColors.lime400, height: 28 / 22)), context.l10n.profileStatWinRate),
            const SizedBox(width: 8),
            glassStat(
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Symbols.local_fire_department_rounded, fill: 1, size: 18, color: AppColors.coral500),
                CountUpText(value: s.streak, style: AppText.num(22, color: Colors.white, height: 28 / 22)),
              ]),
              context.l10n.profileStatStreak,
            ),
          ]),
        ]),
      ]),
      ),
    );
  }

  Widget _eloCard(MyStats s) => RallyCard(
        child: Column(children: [
          SectionHeader(title: context.l10n.profileElo30d, icon: Symbols.show_chart_rounded, linkLabel: context.l10n.profileClubLeaderboard, onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Text(fmtElo(s.elo), style: AppText.num(26)),
            const SizedBox(width: 8),
            RallyChip(label: '${fmtSigned(s.elo - s.eloFrom)} Elo', icon: Symbols.trending_up_rounded, tone: ChipTone.limeSoft),
            const Spacer(),
            Text(context.l10n.profileEloFrom(fmtElo(s.eloFrom)), style: AppText.small),
          ]),
          const SizedBox(height: 12),
          Semantics(label: context.l10n.profileEloChartSemantics(fmtElo(s.eloFrom), fmtElo(s.elo)), child: const EloLineChart(points: ProfileMock.eloPath)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final l in ['20/10', '03/11', context.l10n.commonToday]) Text(l, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
          ]),
        ]),
      );

  Widget _statsGrid(MyStats s) {
    Widget tile(String label, Widget body) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: AppText.small.copyWith(fontWeight: FontWeight.w600)), const SizedBox(height: 4), body]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.profileMonthStats, icon: Symbols.insights_rounded),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile(
            context.l10n.profileWinLoss,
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
            context.l10n.profileEloPerMatch,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('+5,1', style: AppText.num(22, color: AppColors.limeText)),
              Text('cao nhất +18 (18/11)', style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile(
            context.l10n.profileBestPartner,
            Row(children: [
              const RallyAvatar(initials: 'MQ', tint: 4, size: AvatarSize.sm),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Minh Quân', style: AppText.label), Text('thắng 5/6 trận', style: AppText.small.copyWith(fontSize: 11))])),
            ]),
          ),
          const SizedBox(width: 10),
          tile(
            context.l10n.profileFavCourt,
            Row(children: [
              const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 32),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Tân Phong', style: AppText.label), Text('12 buổi · Q7', style: AppText.small.copyWith(fontSize: 11))])),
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

  Widget _clubs(List<ClubSummary> clubs) {
    Widget mono(ClubSummary c) => Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.primary ? AppColors.lime400 : AppColors.ink900, borderRadius: BorderRadius.circular(16)),
          child: Text(c.monogram, style: AppText.num(13, color: c.primary ? AppColors.ink900 : Colors.white)),
        );
    final list = [Canon.smashers, Canon.itSaigon];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.profileMyClubs, icon: Symbols.groups_3_rounded, linkLabel: context.l10n.commonAll, onLink: () => context.go('/clubs')),
      RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          for (final (i, c) in list.indexed)
            RallyListRow(
              divider: i > 0,
              leading: mono(c),
              title: c.name,
              subtitle: context.l10n.profileClubSubtitle(c.members, c.schedule),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (c.primary) RallyChip(label: context.l10n.profileMainClub, tone: ChipTone.court),
                const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
              ]),
              onTap: () => c.primary ? context.go('/clubs/${c.id}') : showRallyToast(context, context.l10n.profileSwitchClubLater(c.name), icon: Symbols.swap_horiz_rounded),
            ),
        ]),
      ),
    ]);
  }

  Widget _admin() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            const Icon(Symbols.shield_person_rounded, size: 20, color: AppColors.gold600),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.profileClubAdmin, style: AppText.section)),
            const RallyChip(label: 'Ban chuyên môn', icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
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
              title: context.l10n.profileMembersRoles,
              subtitle: context.l10n.profileJoinRequestsPending,
              trailing: const Row(mainAxisSize: MainAxisSize.min, children: [RallyChip(label: '1', tone: ChipTone.court), Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300)]),
              onTap: () => context.go('/clubs/smashers-q7/members'),
            ),
            SettingRow(
              icon: Symbols.shield_lock_rounded,
              bg: AppColors.ink100,
              fg: AppColors.ink700,
              title: context.l10n.profileSecurityLog,
              subtitle: context.l10n.profileSecurityLogSubtitle,
              onTap: () => context.push('/clubs/smashers-q7/audit'),
            ),
          ]),
        ),
      ]);

  Widget _settings() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.profileSettings, icon: Symbols.settings_rounded, linkLabel: context.l10n.profileAllSettings, onLink: () => context.push('/me/settings')),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            SettingRow(
              divider: false,
              icon: Symbols.notifications_rounded,
              bg: AppColors.court100,
              fg: AppColors.court600,
              title: context.l10n.commonNotifications,
              subtitle: _noti ? context.l10n.profileNotiOnSubtitle : context.l10n.profileNotiOffSubtitle,
              onTap: () => _toggleNoti(!_noti),
              trailing: RallyToggle(value: _noti, onChanged: _toggleNoti),
            ),
            SettingRow(
              icon: Symbols.translate_rounded,
              bg: AppColors.lime100,
              fg: AppColors.limeText,
              title: context.l10n.profileLanguage,
              subtitle: _lang,
              onTap: () async {
                final v = await showLanguageSheet(context, _lang);
                if (v != null && mounted) setState(() => _lang = v);
              },
            ),
            SettingRow(icon: Symbols.lock_rounded, bg: AppColors.ink100, fg: AppColors.ink700, title: context.l10n.profilePrivacy, subtitle: context.l10n.profilePrivacySubtitle, onTap: () => context.push('/me/settings')),
            SettingRow(icon: Symbols.logout_rounded, bg: AppColors.coral100, fg: AppColors.coral600, title: context.l10n.profileLogout, titleColor: AppColors.coral600, trailing: const SizedBox.shrink(), onTap: () => showLogoutSheet(context)),
          ]),
        ),
        const SizedBox(height: 12),
        Center(child: Text(context.l10n.profileVersion, style: AppText.small.copyWith(fontSize: 11))),
      ]);

  void _toggleNoti(bool v) {
    setState(() => _noti = v);
    showRallyToast(context, v ? context.l10n.profileNotiOn : context.l10n.profileNotiOff, icon: v ? Symbols.notifications_active_rounded : Symbols.notifications_off_rounded);
  }
}
