// Mirrors prototype/pages/club/leaderboard.html: season hero, period segment, my position, 3D podium,
// detailed list with a sticky "Bạn #4" row, Elo tier ladder and rules sheet.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import 'widgets/leaderboard_data.dart';
import 'widgets/leaderboard_podium.dart';
import 'widgets/leaderboard_row.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, required this.id});
  final String id;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final _tabKey = GlobalKey();
  final _meRowKey = GlobalKey();
  LbPeriod _period = LbPeriod.month;
  int _limit = 10;
  bool _sticky = false;
  double _stickyTop = 0;
  double? _meRowScrollOffset;

  List<LbEntry> get _all => leaderboardMock;
  LbEntry get _me => _all.firstWhere((e) => e.me);
  int get _myRank => _all.indexOf(_me) + 1;

  void _openPlayer(LbEntry p) {
    if (p.me) {
      context.go('/me');
    } else if (p.hasProfile) {
      context.push('/players/${p.id}');
    } else {
      showRallyToast(context, context.l10n.leaderboardProfileComingSoon(p.name), icon: Symbols.person_rounded);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final stackBox = context.findRenderObject() as RenderBox?;
    final tabBox = _tabKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || tabBox == null) return false;
    final barBottom = stackBox.globalToLocal(tabBox.localToGlobal(Offset(0, tabBox.size.height))).dy;
    final rowBox = _meRowKey.currentContext?.findRenderObject() as RenderBox?;
    if (rowBox != null && rowBox.attached) {
      final rowTop = stackBox.globalToLocal(rowBox.localToGlobal(Offset.zero)).dy;
      _meRowScrollOffset = n.metrics.pixels + rowTop - barBottom;
    }
    final stick = _meRowScrollOffset != null && n.metrics.pixels > _meRowScrollOffset! - 6;
    if (stick != _sticky || barBottom + 6 != _stickyTop) {
      setState(() {
        _sticky = stick;
        _stickyTop = barBottom + 6;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top3 = _all.take(3).toList();
    final sections = <Widget>[
      // `data-club-tabs` lives inside <main> → scrolls with the page.
      ClubTabBar(active: ClubTab.ranking, clubId: widget.id, bleed: true),
      _SeasonHero(period: _period),
      RallySegmented<LbPeriod>(
        segments: {for (final p in LbPeriod.values) p: p.tab(context.l10n)},
        value: _period,
        onChanged: (p) => setState(() => _period = p),
      ),
      _MyPosition(me: _me, rank: _myRank, period: _period, onTap: () => context.go('/me')),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Head(title: 'Top 3', icon: Symbols.workspace_premium_rounded, iconColor: AppColors.gold500, filled: true, trailing: Text(context.l10n.leaderboardByCurrentElo, style: AppText.small.copyWith(fontWeight: FontWeight.w600))),
        RallyCard(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
          child: LeaderboardPodium(top3: top3, period: _period, onTap: _openPlayer),
        ),
      ]),
      _list(),
      _Ladder(onRules: () => _showRules(context), onHistory: () => context.go('/me')),
    ];
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(children: [
        RallyPage(
          appBar: RallyAppBar(
            kicker: 'CLB Smashers Q7',
            title: context.l10n.leaderboardTitle,
            showBack: true,
            onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}'),
            actions: [
              RallyIconButton(icon: Symbols.search_rounded, tooltip: context.l10n.commonSearch, onPressed: () => context.push('/search')),
              RallyIconButton(icon: Symbols.notifications_rounded, tooltip: context.l10n.commonNotifications, badge: true, onPressed: () => context.push('/notifications')),
            ],
          ),
          // Zero-height anchor under the header: the sticky "me" row pins right below it.
          top: SizedBox(key: _tabKey, width: double.infinity, height: 0),
          children: [
            for (var i = 0; i < sections.length; i++)
              sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          top: _stickyTop,
          child: IgnorePointer(
            ignoring: !_sticky,
            child: AnimatedSlide(
              offset: _sticky ? Offset.zero : const Offset(0, -.3),
              duration: AppMotion.fast,
              curve: AppMotion.easeOut,
              child: AnimatedOpacity(
                opacity: _sticky ? 1 : 0,
                duration: AppMotion.fast,
                child: LeaderboardRow(entry: _me, rank: _myRank, period: _period, elevated: true, onTap: () => _openPlayer(_me)),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _list() {
    final rows = _all.sublist(3, _limit.clamp(3, _all.length));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Head(title: context.l10n.leaderboardDetailTable, icon: Symbols.format_list_numbered_rounded, trailing: Text(_period.head(context.l10n), style: AppText.small.copyWith(fontWeight: FontWeight.w600))),
      for (var j = 0; j < rows.length; j++) ...[
        if (j > 0) const SizedBox(height: 8),
        KeyedSubtree(
          key: ValueKey('${_period.name}-${rows[j].id}'),
          child: Opacity(
            opacity: rows[j].me && _sticky ? 0 : 1,
            child: KeyedSubtree(
              key: rows[j].me ? _meRowKey : null,
              child: LeaderboardRow(entry: rows[j], rank: j + 4, period: _period, onTap: () => _openPlayer(rows[j])),
            ),
          ).animate(delay: (55 * (j < 6 ? j : j - 6)).ms).fadeIn(duration: 550.ms, curve: AppMotion.easeOut).slideX(begin: -.04, end: 0, duration: 550.ms, curve: AppMotion.easeOut),
        ),
      ],
      const SizedBox(height: 10),
      RallyButton(
        label: _limit < _all.length ? context.l10n.leaderboardShowMore : context.l10n.leaderboardCollapse,
        trailingIcon: _limit < _all.length ? Symbols.expand_more_rounded : Symbols.expand_less_rounded,
        variant: ButtonVariant.ghost,
        expand: true,
        onPressed: () {
          final expand = _limit < _all.length;
          setState(() => _limit = expand ? _all.length : 10);
          if (expand) showRallyToast(context, context.l10n.leaderboardShowingToast(_all.length, 24), icon: Symbols.groups_rounded);
        },
      ),
    ]);
  }

  void _showRules(BuildContext context) {
    Widget block(String title, List<String> lines) => RallyCard(
          tone: CardTone.soft,
          child: SizedBox(
            width: double.infinity,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.label),
              const SizedBox(height: 4),
              for (final l in lines) Padding(padding: const EdgeInsets.only(top: 2), child: Text(l, style: AppText.body.copyWith(fontSize: 13, color: AppColors.ink700))),
            ]),
          ),
        );
    showRallySheet<void>(
      context,
      title: context.l10n.leaderboardRulesTitle,
      subtitle: context.l10n.leaderboardRulesSubtitle('Smashers Q7'),
      child: Builder(
        builder: (ctx) => Column(children: [
          block(context.l10n.leaderboardRulesWinChance, [context.l10n.leaderboardRulesWinChanceFormula]),
          const SizedBox(height: 8),
          block(context.l10n.leaderboardRulesDelta, [context.l10n.leaderboardRulesDeltaFormula, context.l10n.leaderboardRulesDeltaExample]),
          const SizedBox(height: 8),
          block(context.l10n.leaderboardRulesRecord, [context.l10n.leaderboardRulesRecordBody]),
          const SizedBox(height: 16),
          RallyButton(label: context.l10n.leaderboardGotIt, variant: ButtonVariant.ink, expand: true, onPressed: () => Navigator.of(ctx).pop()),
        ]),
      ),
    );
  }
}

class _SeasonHero extends StatelessWidget {
  const _SeasonHero({required this.period});
  final LbPeriod period;
  @override
  Widget build(BuildContext context) => RallyHeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AnimatedSwitcher(
                  duration: AppMotion.fast,
                  child: RallyChip(key: ValueKey(period), label: period.label, tone: ChipTone.glass, leading: const LiveDot(color: AppColors.lime400, size: 8)),
                ),
                const SizedBox(height: 8),
                Text(context.l10n.leaderboardHeroTitle('Smashers Q7'), style: AppText.h2.copyWith(color: Colors.white)),
                Text(context.l10n.leaderboardHeroMeta(24, 15), style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
              ]),
            ),
            IconTile(icon: Symbols.military_tech_rounded, bg: AppColors.lime400.withValues(alpha: .14), fg: AppColors.lime400, size: 48, filled: true),
          ]),
          const SizedBox(height: 12),
          // `.glass px-3 py-2`: one bar, K-factor left, countdown right.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .1)),
            ),
            child: Row(children: [
              const Icon(Symbols.bolt_rounded, size: 18, color: AppColors.lime400),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 12, color: Colors.white), children: [
                  TextSpan(text: context.l10n.leaderboardKFactorPrefix),
                  TextSpan(text: 'K = 32', style: AppText.num(12, color: Colors.white)),
                  TextSpan(text: context.l10n.leaderboardKFactorSuffix),
                ])),
              ),
              Icon(Symbols.hourglass_top_rounded, size: 18, color: Colors.white.withValues(alpha: .7)),
              const SizedBox(width: 4),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text(period.ends(context.l10n), key: ValueKey(period), style: AppText.body.copyWith(fontSize: 12, color: Colors.white.withValues(alpha: .7))),
              ),
            ]),
          ),
        ]),
      );
}

class _MyPosition extends StatelessWidget {
  const _MyPosition({required this.me, required this.rank, required this.period, required this.onTap});
  final LbEntry me;
  final int rank;
  final LbPeriod period;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = me.stat(period);
    return RallyCard(
      onTap: onTap,
      child: Row(children: [
        SizedBox(
          width: 56,
          height: 56,
          child: Stack(clipBehavior: Clip.none, children: [
            const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.lg),
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99)),
                child: Text('#$rank', style: AppText.num(11.5, color: AppColors.ink900, height: 1)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(me.name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(width: 6),
              LbTierPill(me.tier),
            ]),
            Text(context.l10n.leaderboardRecordLong(s.played, s.wins, s.played - s.wins, (s.wins / s.played * 100).round()), style: AppText.small),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, children: [
              RallyChip(label: context.l10n.leaderboardDeltaYesterday('+18'), icon: Symbols.trending_up_rounded, tone: ChipTone.limeSoft),
              _FilledChip(label: context.l10n.leaderboardStreak(4), icon: Symbols.local_fire_department_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          CountUpText(value: me.elo, style: AppText.num(26, color: AppColors.ink900, height: 28 / 26)),
          Text('Elo', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }
}

class _Ladder extends StatelessWidget {
  const _Ladder({required this.onRules, required this.onHistory});
  final VoidCallback onRules;
  final VoidCallback onHistory;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tiers = <(IconData, Color, String, String)>[
      (Symbols.shield_rounded, const Color(0xFFB9733C), l.leaderboardTierBronze, '< 1.100'),
      (Symbols.shield_rounded, AppColors.ink400, l.leaderboardTierSilver, '1.100–1.299'),
      (Symbols.shield_rounded, AppColors.gold500, l.leaderboardTierGold, '1.300–1.499'),
      (Symbols.shield_rounded, AppColors.court600, l.leaderboardTierPlatinum, '1.500–1.699'),
      (Symbols.diamond_rounded, const Color(0xFF5B3FD1), l.leaderboardTierDiamond, '≥ 1.700'),
    ];
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Head(title: l.leaderboardLadderTitle, icon: Symbols.stairs_rounded, trailing: RallyChip(label: l.leaderboardLadderContinuous)),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Vàng II → Vàng I', style: AppText.label)),
              Text.rich(TextSpan(style: AppText.label.copyWith(color: AppColors.court600), children: [
                TextSpan(text: l.leaderboardRemainingPrefix),
                TextSpan(text: '14', style: AppText.num(13, color: AppColors.court600)),
                const TextSpan(text: ' Elo'),
              ])),
            ]),
            const SizedBox(height: 8),
            const RallyProgressBar(value: .79),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('1.367', style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
              Text('1.420', style: AppText.num(11, color: AppColors.ink900)),
              Text('1.434', style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < tiers.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(child: _TierBox(tier: tiers[i], current: i == 2)),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Text(l.leaderboardLadderNote, style: AppText.small.copyWith(fontSize: 11)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _GhostSm(label: l.leaderboardRulesShort, icon: Symbols.menu_book_rounded, onTap: onRules)),
          const SizedBox(width: 8),
          Expanded(child: _GhostSm(label: l.leaderboardHistory, icon: Symbols.history_rounded, onTap: onHistory)),
        ]),
      ]),
    );
  }
}


class _Head extends StatelessWidget {
  const _Head({required this.title, required this.icon, this.iconColor = AppColors.court600, this.filled = false, this.trailing});
  final String title;
  final IconData icon;
  final Color iconColor;
  final bool filled;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 24, color: iconColor, fill: filled ? 1 : 0),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: AppText.section)),
          ?trailing,
        ]),
      );
}

class _FilledChip extends StatelessWidget {
  const _FilledChip({required this.label, required this.icon, required this.bg, required this.fg});
  final String label;
  final IconData icon;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, fill: 1, color: fg),
          const SizedBox(width: 4),
          Text(label, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: fg)),
        ]),
      );
}

/// `.ladder > div`: grey tile per tier; the current tier is ink with a 2px lime ring.
class _TierBox extends StatelessWidget {
  const _TierBox({required this.tier, required this.current});
  final (IconData, Color, String, String) tier;
  final bool current;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          color: current ? AppColors.ink900 : AppColors.ink100,
          borderRadius: BorderRadius.circular(12),
          boxShadow: current ? const [BoxShadow(color: AppColors.lime400, spreadRadius: 2)] : null,
        ),
        child: Column(children: [
          Icon(tier.$1, fill: 1, size: 24, color: current ? AppColors.gold400 : tier.$2),
          Text(tier.$3, textAlign: TextAlign.center, style: AppText.smallStrong.copyWith(fontSize: 11.5, fontWeight: FontWeight.w800, color: current ? Colors.white : AppColors.ink900)),
          Text(tier.$4, textAlign: TextAlign.center, style: AppText.num(9.5, weight: FontWeight.w500, color: current ? AppColors.lime400 : AppColors.muted)),
        ]),
      );
}

class _GhostSm extends StatelessWidget {
  const _GhostSm({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Container(
          height: 36,
          decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(11)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Text(label, style: AppText.button.copyWith(fontSize: 13)),
          ]),
        ),
      );
}
