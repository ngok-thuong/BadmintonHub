// Tổng quan CLB — mirrors prototype/pages/club/club.html (ClubTabBar `overview`).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import 'widgets/club_controls.dart';

class ClubOverviewScreen extends ConsumerWidget {
  const ClubOverviewScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final club = ref.watch(myClubsProvider).firstWhere((c) => c.id == id, orElse: () => Canon.smashers);
    final session = ref.watch(tonightSessionProvider);
    final members = ref.watch(membersProvider);
    final expenses = ref.watch(pendingExpensesProvider);
    final sections = <Widget>[
      ClubTabBar(active: ClubTab.overview, clubId: club.id, bleed: true),
      RallyTilt(maxDeg: 5, child: _Hero(club: club)),
      _ProCard(onTap: () => context.push('/clubs/${club.id}/upgrade'), members: club.members),
      _Tonight(session: session),
      _Shortcuts(clubId: club.id),
      const _PinnedPost(),
      _TopElo(members: members),
      _Admin(clubId: club.id, expenses: expenses),
    ];
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.clubOverviewKicker('03/2024'),
        title: club.name,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs'),
        actions: [
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: context.l10n.commonShare, onPressed: () => context.push('/clubs/${club.id}/invite')),
          RallyIconButton(icon: Symbols.notifications_rounded, tooltip: context.l10n.commonNotifications, badge: true, onPressed: () => context.go('/notifications')),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.club});
  final ClubSummary club;
  @override
  Widget build(BuildContext context) => RallyHeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.lime400, AppColors.lime500]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Color(0x8CD4FF3A), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 10))],
              ),
              child: Stack(children: [
                // inset 0 -3px 0 rgba(11,16,38,.12)
                Positioned(left: 0, right: 0, bottom: 0, height: 3, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .12), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20))))),
                const Positioned.fill(child: CustomPaint(painter: _ShieldPainter())),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  ClubChip(label: context.l10n.clubOverviewMainClub, tone: ChipTone.glass, leading: const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: AppColors.lime400)),
                  ClubChip(label: context.l10n.clubOverviewYouRole('Ban chuyên môn'), tone: ChipTone.glass),
                ]),
                const SizedBox(height: 6),
                Text(club.name.replaceFirst('CLB ', ''), style: AppText.h2.copyWith(color: Colors.white)),
                Row(children: [
                  const Icon(Symbols.location_on_rounded, size: 15, color: AppColors.lime400),
                  const SizedBox(width: 3),
                  Expanded(child: Text('Sân Tân Phong · 12 Nguyễn Thị Thập, Q7', style: AppText.body.copyWith(fontSize: 12.5, height: 18 / 12.5, color: Colors.white.withValues(alpha: .65)))),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: ClubGlassStat(icon: Symbols.groups_rounded, label: context.l10n.commonMembers, value: CountUpText(value: club.members, style: AppText.num(24, color: Colors.white)))),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => context.go('/clubs/${club.id}/fund'),
                child: ClubGlassStat(icon: Symbols.account_balance_wallet_rounded, label: context.l10n.clubOverviewClubFund, value: CountUpText(value: club.fund, money: true, style: AppText.num(20, color: AppColors.lime400))),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: ClubGlassStat(
                icon: Symbols.event_repeat_rounded,
                label: context.l10n.clubJoinSchedule,
                value: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  CountUpText(value: 4, style: AppText.num(24, color: Colors.white)),
                  const SizedBox(width: 4),
                  Text(context.l10n.clubJoinPerWeek, style: AppText.small.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white60)),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClubGlassStat(
                icon: Symbols.equalizer_rounded,
                label: context.l10n.clubDiscoverAvgElo,
                value: Row(mainAxisSize: MainAxisSize.min, children: [
                  CountUpText(value: 1398, style: AppText.num(24, color: Colors.white)),
                  const SizedBox(width: 6),
                  const RallyChip(label: 'Vàng II', tone: ChipTone.gold),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Semantics(label: context.l10n.clubCreateScheduleLabel, child: const ClubDayPills(days: {'T3': '19:30', 'T5': '19:30', 'T7': '19:30', 'CN': '08:00'}, today: 'T5')),
        ]),
      );
}

/// Club crest: ink shield + SQ7 + court smile (prototype SVG).
class _ShieldPainter extends CustomPainter {
  const _ShieldPainter();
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
          ..strokeWidth = u);
    final tp = TextPainter(
      text: TextSpan(text: 'SQ7', style: AppText.num(11 * u, color: AppColors.lime400)),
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
          ..strokeCap = StrokeCap.round);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
          ..strokeWidth = 1.2 * u);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.onTap, required this.members});
  final VoidCallback onTap;
  final int members;
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: onTap,
        child: Row(children: [
          const IconTile(icon: Symbols.workspace_premium_rounded, bg: AppColors.gold100, fg: AppColors.goldText, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('CLB Pro', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                ClubChip(label: context.l10n.clubOverviewMemberCap(members, 20), tone: ChipTone.coral),
              ]),
              Text(context.l10n.clubOverviewProPitch, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: 8),
          RallyButton(label: context.l10n.clubOverviewUpgrade, size: ButtonSize.sm, onPressed: onTap),
        ]),
      );
}

class _Tonight extends StatelessWidget {
  const _Tonight({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.clubOverviewTonightSession, icon: Symbols.sports_tennis_rounded, linkLabel: context.l10n.clubDiscoverSchedule, onLink: () => context.go('/sessions')),
      RallyCard(
        onTap: () => context.go('/sessions/${session.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ClubChip(label: context.l10n.clubOverviewTonightChip, tone: ChipTone.stripe, leading: const LiveDot(color: AppColors.ink900, size: 6)),
            ClubChip(label: fmtTimeRange(session.start, session.end), icon: Symbols.alarm_rounded, tone: ChipTone.court),
            Text(session.courts, style: AppText.small),
          ]),
          const SizedBox(height: 10),
          Text(session.title, style: AppText.h3),
          const SizedBox(height: 12),
          Row(children: [
            const AvatarStack(avatars: [
              RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
              RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
              RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
              RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
              RallyAvatar(initials: 'LN', tint: 4, size: AvatarSize.sm),
              RallyAvatar(initials: '+2', tint: 3, size: AvatarSize.sm),
            ]),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(18, color: AppColors.court600))),
                Text(context.l10n.clubOverviewPerPersonSettle, textAlign: TextAlign.right, style: AppText.small.copyWith(fontSize: 11)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: RallyProgressBar(value: n / session.capacity)),
            const SizedBox(width: 8),
            Text('$n/${session.capacity}', style: AppText.num(12)),
            const SizedBox(width: 8),
            Flexible(child: ClubChip(label: context.l10n.clubOverviewSlotsLeft(session.capacity - n), tone: ChipTone.limeSoft)),
          ]),
        ]),
      ),
    ]);
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, Color, String, int)>[
      (Symbols.forum_rounded, context.l10n.clubTabFeed, AppColors.court100, AppColors.court600, '/clubs/$clubId/feed', 3),
      (Symbols.account_balance_wallet_rounded, context.l10n.clubTabFund, AppColors.gold100, AppColors.goldText, '/clubs/$clubId/fund', 0),
      (Symbols.leaderboard_rounded, context.l10n.clubTabRanking, AppColors.lime100, AppColors.limeText, '/clubs/$clubId/leaderboard', 0),
      (Symbols.group_rounded, context.l10n.clubTabMembers, AppColors.ink900, AppColors.lime400, '/clubs/$clubId/members', 0),
    ];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Reveal(
            index: i,
            child: ClubPressable(
            onTap: () => context.go(items[i].$5),
            child: RallyCard(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Stack(clipBehavior: Clip.none, children: [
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
                ]),
                const SizedBox(height: 8),
                Text(items[i].$2, textAlign: TextAlign.center, style: AppText.label.copyWith(fontSize: 12, height: 16 / 12)),
              ]),
            ),
          ),
          ),
        ),
      ],
    ]),
    );
  }
}

class _PinnedPost extends StatelessWidget {
  const _PinnedPost();
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.clubOverviewPinnedPost, icon: Symbols.push_pin_rounded, iconColor: AppColors.coral500, filled: true, linkLabel: context.l10n.clubTabFeed, onLink: () => context.go('/clubs/smashers-q7/feed')),
        RallyCard(
          onTap: () => context.push('/posts/giai-noi-bo-t12'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const RallyAvatar(initials: 'MH', tint: 0),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('Minh Hoàng', style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ClubChip(label: context.l10n.clubJoinOwner, tone: ChipTone.gold),
                  ]),
                  Text('Thông báo · 2 ngày trước', style: AppText.small),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.ink900, Color(0xFF1E2C66)])),
                child: Stack(children: [
                  const Positioned(right: -6, top: -6, child: Opacity(opacity: .25, child: SizedBox(width: 56, height: 56, child: CustomPaint(painter: _ShuttleOutlinePainter())))),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const ClubChip(label: 'GIẢI NỘI BỘ', tone: ChipTone.stripe),
                    const SizedBox(height: 8),
                    Text('Giải nội bộ tháng 12: đăng ký trước 30/11', style: AppText.h3.copyWith(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, height: 24 / 17)),
                    const SizedBox(height: 2),
                    Text('Đôi nam · Đôi nữ · Đôi nam nữ · chia bảng theo Elo', style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Wrap(spacing: 12, runSpacing: 4, children: [
                  Text('👍 🔥 🏸 18', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                  Text(context.l10n.clubOverviewComments(9), style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 8),
              RallyButton(
                label: context.l10n.clubOverviewRegister,
                icon: Symbols.how_to_reg_rounded,
                size: ButtonSize.sm,
                onPressed: () => showRallyToast(context, context.l10n.clubOverviewRegisteredToast('Giải nội bộ tháng 12'), icon: Symbols.emoji_events_rounded),
              ),
            ]),
          ]),
        ),
      ]);
}

class _TopElo extends StatelessWidget {
  const _TopElo({required this.members});
  final List<Player> members;
  @override
  Widget build(BuildContext context) {
    final sorted = [...members]..sort((a, b) => (b.elo ?? 0).compareTo(a.elo ?? 0));
    final myRank = sorted.indexWhere((p) => p.isMe) + 1;
    Widget step(Player p, int place, double h, Color c, {bool first = false}) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (first) const Icon(Symbols.workspace_premium_rounded, fill: 1, color: AppColors.gold500, size: 24),
          RallyAvatar(initials: p.initials, tint: p.tint, size: first ? AvatarSize.lg : AvatarSize.md),
          const SizedBox(height: 4),
          Text(p.name, style: AppText.smallStrong.copyWith(fontSize: first ? 12.5 : 12, fontWeight: first ? FontWeight.w800 : FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(first ? '${fmtElo(p.elo!)} · ${p.tier}' : fmtElo(p.elo!), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: h),
            duration: Duration(milliseconds: 700 + place * 120),
            curve: AppMotion.spring,
            builder: (_, v, _) => Container(
              height: v,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.vertical(top: Radius.circular(14), bottom: Radius.circular(6))),
              child: v > 20 ? Text('$place', style: AppText.num(16)) : null,
            ),
          ),
        ]);
    return RallyCard(
      child: Column(children: [
        SectionHeader(title: 'Top Elo CLB', icon: Symbols.military_tech_rounded, linkLabel: 'BXH', onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(flex: 20, child: step(sorted[1], 2, 48, AppColors.ink200)),
          const SizedBox(width: 8),
          Expanded(flex: 23, child: step(sorted[0], 1, 64, AppColors.lime400, first: true)),
          const SizedBox(width: 8),
          Expanded(flex: 20, child: step(sorted[2], 3, 36, AppColors.gold100)),
        ]),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(style: AppText.small, children: [
            TextSpan(text: context.l10n.clubOverviewYourRankPrefix),
            TextSpan(text: '$myRank', style: AppText.smallStrong),
            const TextSpan(text: ' · Tuấn Kiệt '),
            TextSpan(text: fmtElo(Canon.me.elo!), style: AppText.num(12)),
          ]),
          textAlign: TextAlign.center,
        ),
      ]),
    );
  }
}

class _Admin extends StatelessWidget {
  const _Admin({required this.clubId, required this.expenses});
  final String clubId;
  final List<ExpenseSummary> expenses;
  @override
  Widget build(BuildContext context) {
    Widget chevron() => const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink400);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(
        title: context.l10n.clubOverviewAdmin,
        icon: Symbols.shield_person_rounded,
        iconColor: AppColors.gold600,
        trailing: const ClubChip(label: 'Ban chuyên môn', tone: ChipTone.gold, leading: Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText)),
      ),
      RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          ClubListRow(
            divider: false,
            leading: const IconTile(icon: Symbols.fact_check_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
            title: context.l10n.clubOverviewExpenseApprovals,
            subtitle: context.l10n.clubOverviewExpensesPending(expenses.map((e) => '#${e.code}').join(' · ')),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [ClubChip(label: context.l10n.clubOverviewPendingCount(expenses.length), tone: ChipTone.coral), const SizedBox(width: 12), chevron()]),
            onTap: () => context.push('/clubs/$clubId/fund/approvals'),
          ),
          ClubListRow(
            leading: const IconTile(icon: Symbols.person_add_rounded, bg: AppColors.court100, fg: AppColors.court600),
            title: context.l10n.clubOverviewJoinRequests,
            subtitle: 'Lê Mai Trang · gửi sáng nay',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [const RallyAvatar(initials: 'MT', tint: 5, size: AvatarSize.sm), const SizedBox(width: 12), chevron()]),
            onTap: () => context.go('/clubs/$clubId/members'),
          ),
          ClubListRow(
            leading: const IconTile(icon: Symbols.qr_code_2_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
            title: context.l10n.clubOverviewInviteMembers,
            subtitle: context.l10n.clubOverviewInviteSub(5),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [ClubChip(label: 'Q7SMSH', tone: ChipTone.limeSoft), const SizedBox(width: 12), chevron()]),
            onTap: () => context.push('/clubs/$clubId/invite'),
          ),
          ClubListRow(
            leading: const IconTile(icon: Symbols.shield_lock_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
            title: context.l10n.clubOverviewSecurityLog,
            subtitle: 'Mới nhất: #AUD-88219 · 10:24 hôm nay',
            trailing: chevron(),
            onTap: () => context.push('/clubs/$clubId/audit'),
          ),
        ]),
      ),
    ]);
  }
}
