// Tổng quan CLB — mirrors prototype/pages/club/club.html (ClubTabBar `overview`).
// Signed in: club card GET /clubs/{id}, next session GET /clubs/{id}/sessions, top Elo GET /clubs/{id}/leaderboard,
// admin rows from permissions; the pinned post waits for F09 ("sắp ra mắt"). Signed out: CANON preview.
import '../../notifications/presentation/notification_bell.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/areas.dart';
import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../matches/data/match_api.dart' show leaderboardProvider;
import '../../matches/data/match_models.dart' show LeaderboardPeriodCode;
import '../../sessions/data/session_models.dart' show SessionDto;
import '../../wallet/data/fund_providers.dart' show fundOverviewProvider;
import '../data/club_models.dart';
import '../data/club_providers.dart';
import '../data/feed_providers.dart' show clubFeedProvider, feedMeIdProvider;
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/feed_parts.dart' show FeedAuthorRow, feedTimeAgo, feedTypeLabel;

class ClubOverviewScreen extends ConsumerWidget {
  const ClubOverviewScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(clubDetailProvider(id));
    final club = async.value;
    final live = ref.watch(clubLiveModeProvider) == true;
    // Preview data (signed out only).
    final session = ref.watch(tonightSessionProvider);
    final members = ref.watch(membersProvider);
    final expenses = ref.watch(pendingExpensesProvider);
    final sections = <Widget>[
      ClubTabBar(active: ClubTab.overview, clubId: id, bleed: true),
      if (club == null && async.hasError)
        ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(clubDetailProvider(id)))
      else if (club == null)
        const ClubSkeleton(cards: 2)
      else ...[
        RallyTilt(
          maxDeg: 5,
          child: _Hero(club: club, today: fmtWeekdayShort(live ? DateTime.now() : Canon.today)),
        ),
        if (club.plan == 'free' && club.memberLimit != null)
          _ProCard(onTap: () => context.push('/clubs/${club.id}/upgrade'), members: club.memberCount, max: club.memberLimit!),
        if (live) _NextSession(clubId: club.id) else _Tonight(session: session),
        _Shortcuts(clubId: club.id, feedBadge: live ? 0 : 3),
        if (live) _PinnedLive(clubId: club.id) else _PinnedPost(clubId: club.id),
        if (live) _LiveTopElo(clubId: club.id) else _TopElo(entries: _previewElo(members), clubId: club.id, me: _previewMe(members)),
        if (club.isAdmin) _Admin(club: club, expenses: live ? const [] : expenses, live: live),
      ],
    ];
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
        appBar: RallyAppBar(
          kicker: club?.createdAt == null ? null : context.l10n.clubOverviewKicker(DateFormat('MM/yyyy').format(club!.createdAt!)),
          title: club?.name ?? context.l10n.clubsTitle,
          showBack: true,
          onBack: () => context.canPop() ? context.pop() : context.go('/clubs'),
          actions: [
            if (ref.watch(clubCanProvider((id, 'members.invite'))))
              RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: context.l10n.commonShare, onPressed: () => context.push('/clubs/$id/invite')),
            const NotificationBell(),
          ],
        ),
        children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
      ),
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero({required this.club, required this.today});
  final ClubDetail club;
  final String today;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Q-5: signed in → the fund balance from GET /clubs/{id}/fund (same source as the Home card); preview → CANON.
    final live = ref.watch(clubLiveModeProvider) == true;
    final fund = live ? (club.can('fund.view') ? ref.watch(fundOverviewProvider(club.id)).value?.balance : null) : club.fund;
    final place = [?club.venueName, club.venueAddress ?? areaName(club.areaCode)].whereType<String>().join(' · ');
    return RallyHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.lime400, AppColors.lime500]),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [BoxShadow(color: Color(0x8CD4FF3A), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 10))],
                ),
                child: Stack(
                  children: [
                    // inset 0 -3px 0 rgba(11,16,38,.12)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 3,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.ink900.withValues(alpha: .12),
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                        ),
                      ),
                    ),
                    Positioned.fill(child: CustomPaint(painter: _ShieldPainter(club.monogram))),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (club.isPrimary)
                          ClubChip(
                            label: context.l10n.clubOverviewMainClub,
                            tone: ChipTone.glass,
                            leading: const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: AppColors.lime400),
                          ),
                        if (club.myRoleLabel != null) ClubChip(label: context.l10n.clubOverviewYouRole(club.myRoleLabel!), tone: ChipTone.glass),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(club.name.replaceFirst('CLB ', ''), style: AppText.h2.copyWith(color: Colors.white)),
                    if (place.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Symbols.location_on_rounded, size: 15, color: AppColors.lime400),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              place,
                              style: AppText.body.copyWith(fontSize: 12.5, height: 18 / 12.5, color: Colors.white.withValues(alpha: .65)),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClubGlassStat(
                  icon: Symbols.groups_rounded,
                  label: context.l10n.commonMembers,
                  value: CountUpText(
                    value: club.memberCount,
                    style: AppText.num(24, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => context.go('/clubs/${club.id}/fund'),
                  child: ClubGlassStat(
                    icon: Symbols.account_balance_wallet_rounded,
                    label: context.l10n.clubOverviewClubFund,
                    value: fund == null
                        ? Text('—', style: AppText.num(20, color: AppColors.lime400))
                        : CountUpText(
                            value: fund,
                            money: true,
                            style: AppText.num(20, color: AppColors.lime400),
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ClubGlassStat(
                  icon: Symbols.event_repeat_rounded,
                  label: context.l10n.clubJoinSchedule,
                  value: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUpText(
                        value: club.sessionsPerWeek,
                        style: AppText.num(24, color: Colors.white),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.l10n.clubJoinPerWeek,
                        style: AppText.small.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClubGlassStat(
                  icon: Symbols.equalizer_rounded,
                  label: context.l10n.clubDiscoverAvgElo,
                  value: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (club.avgElo == null)
                        Text('—', style: AppText.num(24, color: Colors.white))
                      else ...[
                        CountUpText(
                          value: club.avgElo!,
                          style: AppText.num(24, color: Colors.white),
                        ),
                        const SizedBox(width: 6),
                        RallyChip(label: tierOf(club.avgElo), tone: ChipTone.gold),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: context.l10n.clubCreateScheduleLabel,
            child: ClubDayPills(days: club.days, today: today),
          ),
        ],
      ),
    );
  }
}

/// Club crest: ink shield + SQ7 + court smile (prototype SVG).
class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.text);
  final String text;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.save();
    canvas.translate(10 * s, 10 * s);
    final u = s; // 44-unit viewBox inside 64px tile
    final shield = Path()
      ..moveTo(22 * u, 3 * u)
      ..lineTo(38 * u, 9 * u)
      ..lineTo(38 * u, 21 * u)
      ..cubicTo(38 * u, 31 * u, 31 * u, 38 * u, 22 * u, 41 * u)
      ..cubicTo(13 * u, 38 * u, 6 * u, 31 * u, 6 * u, 21 * u)
      ..lineTo(6 * u, 9 * u)
      ..close();
    canvas.drawPath(shield, Paint()..color = AppColors.ink900);
    final inner = Path()
      ..moveTo(22 * u, 7.5 * u)
      ..lineTo(34.5 * u, 12 * u)
      ..lineTo(34.5 * u, 21 * u)
      ..cubicTo(34.5 * u, 28.8 * u, 29.2 * u, 34.4 * u, 22 * u, 36.9 * u)
      ..cubicTo(14.8 * u, 34.4 * u, 9.5 * u, 28.8 * u, 9.5 * u, 21 * u)
      ..lineTo(9.5 * u, 12 * u)
      ..close();
    canvas.drawPath(
      inner,
      Paint()
        ..color = AppColors.lime400.withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = u,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppText.num(11 * u, color: AppColors.lime400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(22 * u - tp.width / 2, 25.5 * u - tp.height * .8));
    final smile = Path()
      ..moveTo(15 * u, 30.5 * u)
      ..quadraticBezierTo(22 * u, 33 * u, 29 * u, 30.5 * u);
    canvas.drawPath(
      smile,
      Paint()
        ..color = AppColors.court600
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * u
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter oldDelegate) => oldDelegate.text != text;
}

/// Watermark shuttlecock of the pinned-post banner (lime cork + white feather outline, 24-unit viewBox).
class _ShuttleOutlinePainter extends CustomPainter {
  const _ShuttleOutlinePainter();
  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 24;
    c.drawCircle(Offset(12 * u, 18.6 * u), 2.65 * u, Paint()..color = AppColors.lime400);
    final feather = Path()
      ..moveTo(9.6 * u, 16.4 * u)
      ..lineTo(5 * u, 4.2 * u)
      ..lineTo(8.4 * u, 5.4 * u)
      ..lineTo(12 * u, 3 * u)
      ..lineTo(15.6 * u, 5.4 * u)
      ..lineTo(19 * u, 4.2 * u)
      ..lineTo(14.4 * u, 16.4 * u);
    c.drawPath(
      feather,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * u,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.onTap, required this.members, required this.max});
  final VoidCallback onTap;
  final int members, max;
  @override
  Widget build(BuildContext context) => RallyCard(
    onTap: onTap,
    child: Row(
      children: [
        const IconTile(icon: Symbols.workspace_premium_rounded, bg: AppColors.gold100, fg: AppColors.goldText, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('CLB Pro', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  ClubChip(label: context.l10n.clubOverviewMemberCap(members, max), tone: ChipTone.coral),
                ],
              ),
              Text(context.l10n.clubOverviewProPitch, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RallyButton(label: context.l10n.clubOverviewUpgrade, size: ButtonSize.sm, onPressed: onTap),
      ],
    ),
  );
}

class _Tonight extends StatelessWidget {
  const _Tonight({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.clubOverviewTonightSession,
          icon: Symbols.sports_tennis_rounded,
          linkLabel: context.l10n.clubDiscoverSchedule,
          onLink: () => context.go('/sessions'),
        ),
        RallyCard(
          onTap: () => context.go('/sessions/${session.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ClubChip(
                    label: context.l10n.clubOverviewTonightChip,
                    tone: ChipTone.stripe,
                    leading: const LiveDot(color: AppColors.ink900, size: 6),
                  ),
                  ClubChip(label: fmtTimeRange(session.start, session.end), icon: Symbols.alarm_rounded, tone: ChipTone.court),
                  Text(session.courts, style: AppText.small),
                ],
              ),
              const SizedBox(height: 10),
              Text(session.title, style: AppText.h3),
              const SizedBox(height: 12),
              Row(
                children: [
                  const AvatarStack(
                    avatars: [
                      RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                      RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                      RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                      RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
                      RallyAvatar(initials: 'LN', tint: 4, size: AvatarSize.sm),
                      RallyAvatar(initials: '+2', tint: 3, size: AvatarSize.sm),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(18, color: AppColors.court600)),
                        ),
                        Text(context.l10n.clubOverviewPerPersonSettle, textAlign: TextAlign.right, style: AppText.small.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: RallyProgressBar(value: n / session.capacity)),
                  const SizedBox(width: 8),
                  Text('$n/${session.capacity}', style: AppText.num(12)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: ClubChip(label: context.l10n.clubOverviewSlotsLeft(session.capacity - n), tone: ChipTone.limeSoft),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.clubId, required this.feedBadge});
  final String clubId;
  final int feedBadge;
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, Color, String, int)>[
      (Symbols.forum_rounded, context.l10n.clubTabFeed, AppColors.court100, AppColors.court600, '/clubs/$clubId/feed', feedBadge),
      (Symbols.account_balance_wallet_rounded, context.l10n.clubTabFund, AppColors.gold100, AppColors.goldText, '/clubs/$clubId/fund', 0),
      (Symbols.leaderboard_rounded, context.l10n.clubTabRanking, AppColors.lime100, AppColors.limeText, '/clubs/$clubId/leaderboard', 0),
      (Symbols.group_rounded, context.l10n.clubTabMembers, AppColors.ink900, AppColors.lime400, '/clubs/$clubId/members', 0),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Reveal(
                index: i,
                child: ClubPressable(
                  onTap: () => context.go(items[i].$5),
                  child: RallyCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            IconTile(icon: items[i].$1, bg: items[i].$3, fg: items[i].$4),
                            if (items[i].$6 > 0)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle),
                                  child: Text('${items[i].$6}', style: AppText.num(9, color: Colors.white)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          items[i].$2,
                          textAlign: TextAlign.center,
                          style: AppText.label.copyWith(fontSize: 12, height: 16 / 12),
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
    );
  }
}

/// TODO(api): pinned announcement comes with the feed (F09); preview content.
class _PinnedPost extends StatelessWidget {
  const _PinnedPost({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: context.l10n.clubOverviewPinnedPost,
        icon: Symbols.push_pin_rounded,
        iconColor: AppColors.coral500,
        filled: true,
        linkLabel: context.l10n.clubTabFeed,
        onLink: () => context.go('/clubs/$clubId/feed'),
      ),
      RallyCard(
        onTap: () => context.push('/posts/giai-noi-bo-t12'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const RallyAvatar(initials: 'MH', tint: 0),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Minh Hoàng', style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ClubChip(label: context.l10n.clubJoinOwner, tone: ChipTone.gold),
                        ],
                      ),
                      Text('Thông báo · 2 ngày trước', style: AppText.small),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.ink900, Color(0xFF1E2C66)])),
                child: Stack(
                  children: [
                    const Positioned(
                      right: -6,
                      top: -6,
                      child: Opacity(
                        opacity: .25,
                        child: SizedBox(width: 56, height: 56, child: CustomPaint(painter: _ShuttleOutlinePainter())),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ClubChip(label: 'GIẢI NỘI BỘ', tone: ChipTone.stripe),
                        const SizedBox(height: 8),
                        Text(
                          'Giải nội bộ tháng 12: đăng ký trước 30/11',
                          style: AppText.h3.copyWith(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, height: 24 / 17),
                        ),
                        const SizedBox(height: 2),
                        Text('Đôi nam · Đôi nữ · Đôi nam nữ · chia bảng theo Elo', style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text('👍 🔥 🏸 18', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                      Text(context.l10n.clubOverviewComments(9), style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                RallyButton(
                  label: context.l10n.clubOverviewRegister,
                  icon: Symbols.how_to_reg_rounded,
                  size: ButtonSize.sm,
                  onPressed: () =>
                      showRallyToast(context, context.l10n.clubOverviewRegisteredToast('Giải nội bộ tháng 12'), icon: Symbols.emoji_events_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

/// One podium step of "Top Elo CLB".
typedef _EloEntry = ({String initials, int tint, String name, int elo});

/// "Bạn đang hạng N · name elo" line under the podium.
typedef _EloMe = ({int rank, String name, int elo});

List<_EloEntry> _previewElo(List<Player> members) => [
  for (final p in [...members]..sort((a, b) => (b.elo ?? 0).compareTo(a.elo ?? 0))) (initials: p.initials, tint: p.tint, name: p.name, elo: p.elo ?? 0),
];

_EloMe? _previewMe(List<Player> members) {
  final sorted = [...members]..sort((a, b) => (b.elo ?? 0).compareTo(a.elo ?? 0));
  final i = sorted.indexWhere((p) => p.isMe);
  return i < 0 ? null : (rank: i + 1, name: sorted[i].name, elo: sorted[i].elo ?? 0);
}

/// Signed in: month leaderboard GET /clubs/{id}/leaderboard?period=month (hidden while loading or on error; the
/// "Xếp hạng" tab shows the full board with retry).
class _LiveTopElo extends ConsumerWidget {
  const _LiveTopElo({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(leaderboardProvider((clubId: clubId, period: LeaderboardPeriodCode.month))).value;
    if (data == null) return const SizedBox.shrink();
    final rows = data.items.where((r) => !r.ratingHidden && r.rating != null).toList();
    final meRow = data.me?.row;
    final rank = data.me?.rank;
    return _TopElo(
      clubId: clubId,
      entries: [for (final r in rows) (initials: initialsOf(r.name), tint: tintOf(r.userId), name: r.name, elo: r.rating!)],
      me: meRow == null || rank == null || meRow.rating == null ? null : (rank: rank, name: meRow.name, elo: meRow.rating!),
    );
  }
}

class _TopElo extends StatelessWidget {
  const _TopElo({required this.entries, required this.clubId, this.me});

  /// Highest Elo first.
  final List<_EloEntry> entries;
  final String clubId;
  final _EloMe? me;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget step(_EloEntry? p, int place, double h, Color c, {bool first = false}) => p == null
        ? const SizedBox.shrink()
        : Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (first) const Icon(Symbols.workspace_premium_rounded, fill: 1, color: AppColors.gold500, size: 24),
              RallyAvatar(initials: p.initials, tint: p.tint, size: first ? AvatarSize.lg : AvatarSize.md),
              const SizedBox(height: 4),
              Text(
                p.name,
                style: AppText.smallStrong.copyWith(fontSize: first ? 12.5 : 12, fontWeight: first ? FontWeight.w800 : FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                first ? '${fmtElo(p.elo)} · ${tierOf(p.elo)}' : fmtElo(p.elo),
                style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: h),
                duration: Duration(milliseconds: 700 + place * 120),
                curve: AppMotion.spring,
                builder: (_, v, _) => Container(
                  height: v,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14), bottom: Radius.circular(6)),
                  ),
                  child: v > 20 ? Text('$place', style: AppText.num(16)) : null,
                ),
              ),
            ],
          );
    _EloEntry? at(int i) => i < entries.length ? entries[i] : null;
    final m = me;
    return RallyCard(
      child: Column(
        children: [
          SectionHeader(
            title: l.clubOverviewTopElo,
            icon: Symbols.military_tech_rounded,
            linkLabel: l.clubOverviewTopEloLink,
            onLink: () => context.go('/clubs/$clubId/leaderboard'),
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l.clubOverviewTopEloEmpty, style: AppText.small, textAlign: TextAlign.center),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 20, child: step(at(1), 2, 48, AppColors.ink200)),
                const SizedBox(width: 8),
                Expanded(flex: 23, child: step(at(0), 1, 64, AppColors.lime400, first: true)),
                const SizedBox(width: 8),
                Expanded(flex: 20, child: step(at(2), 3, 36, AppColors.gold100)),
              ],
            ),
          if (m != null) ...[
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                style: AppText.small,
                children: [
                  TextSpan(text: l.clubOverviewYourRankPrefix),
                  TextSpan(text: '${m.rank}', style: AppText.smallStrong),
                  TextSpan(text: l.clubOverviewYourRankName(m.name)),
                  TextSpan(text: fmtElo(m.elo), style: AppText.num(12)),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Signed in: the club's next session from GET /clubs/{id}/sessions (empty card when there is none).
class _NextSession extends ConsumerWidget {
  const _NextSession({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(clubNextSessionProvider(clubId));
    if (async.hasError && !async.hasValue) return const SizedBox.shrink();
    if (!async.hasValue) return const Skeleton(height: 120, radius: AppRadius.card);
    final s = async.value;
    final today = s != null && DateUtils.isSameDay(s.start, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: today && s.start.hour >= 17 ? l.clubOverviewTonightSession : l.clubOverviewNextSession,
          icon: Symbols.sports_tennis_rounded,
          linkLabel: l.clubDiscoverSchedule,
          onLink: () => context.go('/sessions'),
        ),
        if (s == null)
          RallyCard(
            tone: CardTone.flat,
            onTap: () => context.go('/sessions'),
            child: Row(
              children: [
                const Icon(Symbols.event_busy_rounded, size: 22, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(child: Text(l.clubOverviewNoUpcoming, style: AppText.small)),
              ],
            ),
          )
        else
          _SessionCard(session: s, today: today),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.today});
  final SessionDto session;
  final bool today;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = session;
    final taken = (s.capacity - s.slotsLeft).clamp(0, s.capacity);
    final venue = [?s.venue?.name, areaName(s.venue?.districtCode)].whereType<String>().join(' · ');
    final fee = s.feeEstimate;
    return RallyCard(
      onTap: () => context.go('/sessions/${s.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (today)
                ClubChip(
                  label: l.clubOverviewTonightChip,
                  tone: ChipTone.stripe,
                  leading: const LiveDot(color: AppColors.ink900, size: 6),
                )
              else
                ClubChip(label: '${fmtWeekdayShort(s.start)} ${fmtDate(s.start)}', icon: Symbols.calendar_month_rounded, tone: ChipTone.court),
              ClubChip(label: fmtTimeRange(s.start, s.end), icon: Symbols.alarm_rounded, tone: ChipTone.court),
              if (venue.isNotEmpty) Text(venue, style: AppText.small),
            ],
          ),
          const SizedBox(height: 10),
          Text(s.title, style: AppText.h3),
          if (fee > 0) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(fmtMoney(fee), style: AppText.num(18, color: AppColors.court600)),
                const SizedBox(width: 6),
                Flexible(child: Text(l.clubOverviewPerPersonSettle, style: AppText.small.copyWith(fontSize: 11))),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: RallyProgressBar(value: s.capacity == 0 ? 0 : taken / s.capacity)),
              const SizedBox(width: 8),
              Text('$taken/${s.capacity}', style: AppText.num(12)),
              const SizedBox(width: 8),
              Flexible(
                child: ClubChip(label: l.clubOverviewSlotsLeft(s.slotsLeft), tone: ChipTone.limeSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Signed in: the newest pinned post of the club feed (GET /clubs/{id}/feed, pinned first); hidden when the feed
/// cannot be read (not a member / error), a quiet card when nothing is pinned.
class _PinnedLive extends ConsumerWidget {
  const _PinnedLive({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final page = ref.watch(clubFeedProvider((clubId, null, null))).value;
    if (page == null) return const SizedBox.shrink();
    final p = page.items.where((x) => x.pinned).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l.clubOverviewPinnedPost,
          icon: Symbols.push_pin_rounded,
          iconColor: AppColors.coral500,
          filled: true,
          linkLabel: l.clubTabFeed,
          onLink: () => context.go('/clubs/$clubId/feed'),
        ),
        if (p == null)
          RallyCard(
            key: const Key('overview_no_pinned'),
            tone: CardTone.flat,
            child: Row(
              children: [
                const IconTile(icon: Symbols.campaign_rounded, bg: AppColors.court100, fg: AppColors.court600),
                const SizedBox(width: 12),
                Expanded(child: Text(l.clubOverviewNoPinned, style: AppText.small)),
              ],
            ),
          )
        else
          RallyCard(
            key: Key('overview_pinned_${p.id}'),
            onTap: () => context.push('/posts/${p.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FeedAuthorRow(
                  author: p.author,
                  isMe: p.author.id != null && p.author.id == ref.watch(feedMeIdProvider),
                  meta: [feedTypeLabel(context, p.type), feedTimeAgo(context, p.createdAt)].join(' · '),
                ),
                if (p.body != null) ...[const SizedBox(height: 10), Text(p.body!, style: AppText.body, maxLines: 3, overflow: TextOverflow.ellipsis)],
              ],
            ),
          ),
      ],
    );
  }
}

class _Admin extends ConsumerWidget {
  const _Admin({required this.club, required this.expenses, required this.live});
  final ClubDetail club;
  final List<ExpenseSummary> expenses;
  final bool live;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubId = club.id;
    final l = context.l10n;
    Widget chevron() => const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink400);
    final invite = club.can('members.invite') ? ref.watch(clubInviteProvider(clubId)).value : null;
    final reqs = club.can('members.approve') ? ref.watch(clubJoinRequestsProvider(clubId)).value : null;
    final first = reqs?.firstOrNull;
    final rows = <ClubListRow Function(bool divider)>[
      // TODO(api): expense approvals arrive with F08 (Sprint 4); preview only.
      if (expenses.isNotEmpty)
        (d) => ClubListRow(
          divider: d,
          leading: const IconTile(icon: Symbols.fact_check_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
          title: l.clubOverviewExpenseApprovals,
          subtitle: l.clubOverviewExpensesPending(expenses.map((e) => '#${e.code}').join(' · ')),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClubChip(label: l.clubOverviewPendingCount(expenses.length), tone: ChipTone.coral),
              const SizedBox(width: 12),
              chevron(),
            ],
          ),
          onTap: () => context.push('/clubs/$clubId/fund/approvals'),
        ),
      if (club.can('members.approve'))
        (d) => ClubListRow(
          divider: d,
          leading: const IconTile(icon: Symbols.person_add_rounded, bg: AppColors.court100, fg: AppColors.court600),
          title: l.clubOverviewJoinRequests,
          subtitle: first == null
              ? l.clubOverviewNoJoinRequests
              : (live ? l.clubOverviewRequestsFrom(first.player.name, reqs!.length) : 'Lê Mai Trang · gửi sáng nay'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (first != null) RallyAvatar(initials: first.player.initials, tint: live ? first.player.tint : 5, size: AvatarSize.sm),
              const SizedBox(width: 12),
              chevron(),
            ],
          ),
          onTap: () => context.go('/clubs/$clubId/members'),
        ),
      if (club.can('members.invite'))
        (d) => ClubListRow(
          divider: d,
          leading: const IconTile(icon: Symbols.qr_code_2_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
          title: l.clubOverviewInviteMembers,
          subtitle: l.clubOverviewInviteSub(invite?.info.uses ?? 0),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (invite != null) ClubChip(label: invite.info.code, tone: ChipTone.limeSoft),
              const SizedBox(width: 12),
              chevron(),
            ],
          ),
          onTap: () => context.push('/clubs/$clubId/invite'),
        ),
      if (live && club.can('venue.hold.manage'))
        (d) => ClubListRow(
          key: const Key('club_court_holds'),
          divider: d,
          leading: const IconTile(icon: Symbols.event_repeat_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
          title: l.courtHoldsTitle,
          subtitle: l.profileCourtHoldsSubtitle,
          trailing: chevron(),
          onTap: () => context.push('/clubs/$clubId/court-holds'),
        ),
      if (club.can('audit.view'))
        (d) => ClubListRow(
          divider: d,
          leading: const IconTile(icon: Symbols.shield_lock_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
          title: l.clubOverviewSecurityLog,
          subtitle: live ? l.clubOverviewSecurityLogSub : 'Mới nhất: #AUD-88219 · 10:24 hôm nay',
          trailing: chevron(),
          onTap: () => context.push('/clubs/$clubId/audit'),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l.clubOverviewAdmin,
          icon: Symbols.shield_person_rounded,
          iconColor: AppColors.gold600,
          trailing: ClubChip(
            label: club.myRoleLabel ?? '',
            tone: ChipTone.gold,
            leading: const Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText),
          ),
        ),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [for (var i = 0; i < rows.length; i++) rows[i](i > 0)]),
        ),
      ],
    );
  }
}
