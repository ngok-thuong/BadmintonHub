// Mirrors prototype/pages/club/leaderboard.html: season hero, period segment, my position, 3D podium,
// detailed list with a sticky "Bạn #4" row, Elo tier ladder and rules sheet.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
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
      showRallyToast(context, 'Hồ sơ ${p.name} sẽ có ở bản sau', icon: Symbols.person_rounded);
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
      _SeasonHero(period: _period),
      RallySegmented<LbPeriod>(
        segments: {for (final p in LbPeriod.values) p: p.tab},
        value: _period,
        onChanged: (p) => setState(() => _period = p),
      ),
      _MyPosition(me: _me, rank: _myRank, period: _period, onTap: () => context.go('/me')),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'Top 3', icon: Symbols.workspace_premium_rounded, trailing: Text('theo Elo hiện tại', style: AppText.small)),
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
            title: 'Bảng xếp hạng Elo',
            showBack: true,
            onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}'),
            actions: [
              RallyIconButton(icon: Symbols.search_rounded, tooltip: 'Tìm kiếm', onPressed: () => context.push('/search')),
              RallyIconButton(icon: Symbols.notifications_rounded, tooltip: 'Thông báo', badge: true, onPressed: () => context.push('/notifications')),
            ],
          ),
          top: KeyedSubtree(key: _tabKey, child: ClubTabBar(active: ClubTab.ranking, clubId: widget.id)),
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
      SectionHeader(title: 'Bảng chi tiết', icon: Symbols.format_list_numbered_rounded, trailing: Text(_period.head, style: AppText.small)),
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
        label: _limit < _all.length ? 'Xem thêm thành viên' : 'Thu gọn',
        trailingIcon: _limit < _all.length ? Symbols.expand_more_rounded : Symbols.expand_less_rounded,
        variant: ButtonVariant.ghost,
        expand: true,
        onPressed: () {
          final expand = _limit < _all.length;
          setState(() => _limit = expand ? _all.length : 10);
          if (expand) showRallyToast(context, 'Hiện ${_all.length}/24 thành viên đã có trận xếp hạng', icon: Symbols.groups_rounded);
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
      title: 'Quy tắc Elo CLB',
      subtitle: 'Áp dụng cho mọi trận xếp hạng trong CLB Smashers Q7',
      child: Builder(
        builder: (ctx) => Column(children: [
          block('Khả năng thắng', ['E = 1 / (1 + 10^((Elo TB đối thủ − Elo TB đội) / 400))']),
          const SizedBox(height: 8),
          block('Điểm thay đổi', ['Δ = 32 × (kết quả − E) · thắng = 1, thua = 0', 'Ví dụ 18/11: đội Tuấn Kiệt (TB 1.396) thắng đội TB 1.443 → E ≈ 0,43 → +18.']),
          const SizedBox(height: 8),
          block('Ghi nhận', ['Kết quả chỉ tính khi đội trưởng hai bên xác nhận hoặc quét mã QR. Trận giao hữu không tính Elo.']),
          const SizedBox(height: 16),
          RallyButton(label: 'Đã hiểu', variant: ButtonVariant.ink, expand: true, onPressed: () => Navigator.of(ctx).pop()),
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
                  child: RallyChip(key: ValueKey(period), label: period.label, tone: ChipTone.lime, leading: const LiveDot(color: AppColors.ink900, size: 5)),
                ),
                const SizedBox(height: 10),
                Text('Smashers Q7 · Xếp hạng Elo', style: AppText.h2.copyWith(color: Colors.white)),
                const SizedBox(height: 2),
                Text('24 thành viên · cập nhật 15 phút trước', style: AppText.small.copyWith(color: Colors.white60)),
              ]),
            ),
            IconTile(icon: Symbols.military_tech_rounded, bg: AppColors.lime400.withValues(alpha: .14), fg: AppColors.lime400, size: 48, filled: true),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            RallyChip(
              label: 'Hệ số K = 32 mọi trận xếp hạng',
              icon: Symbols.bolt_rounded,
              tone: ChipTone.glass,
              large: true,
            ),
            RallyChip(label: period.ends, icon: Symbols.hourglass_top_rounded, tone: ChipTone.glass, large: true),
          ]),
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
          width: 60,
          height: 60,
          child: Stack(clipBehavior: Clip.none, children: [
            const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.lg),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
                child: Text('#$rank', style: AppText.num(11.5, color: AppColors.ink900)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(me.name, style: AppText.h3),
              const SizedBox(width: 6),
              LbTierPill(me.tier),
            ]),
            Text('${s.played} trận · ${s.wins}T – ${s.played - s.wins}B · thắng ${(s.wins / s.played * 100).round()}%', style: AppText.small),
            const SizedBox(height: 6),
            const Wrap(spacing: 6, runSpacing: 4, children: [
              RallyChip(label: '+18 hôm qua', icon: Symbols.trending_up_rounded, tone: ChipTone.limeSoft),
              RallyChip(label: 'Chuỗi 4', icon: Symbols.local_fire_department_rounded, tone: ChipTone.coral),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          CountUpText(value: me.elo, style: AppText.num(26, color: AppColors.court600)),
          Text('Elo', style: AppText.smallStrong.copyWith(color: AppColors.muted)),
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
    const tiers = <(IconData, Color, String, String)>[
      (Symbols.shield_rounded, Color(0xFFB9733C), 'Đồng', '< 1.100'),
      (Symbols.shield_rounded, AppColors.ink400, 'Bạc', '1.100–1.299'),
      (Symbols.shield_rounded, AppColors.gold500, 'Vàng', '1.300–1.499'),
      (Symbols.shield_rounded, AppColors.court600, 'Bạch Kim', '1.500–1.699'),
      (Symbols.diamond_rounded, Color(0xFF5B3FD1), 'Kim Cương', '≥ 1.700'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: 'Thang hạng Elo', icon: Symbols.stairs_rounded, trailing: Text('liên tục · III → I', style: AppText.small)),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Vàng II → Vàng I', style: AppText.label)),
            Text.rich(TextSpan(style: AppText.smallStrong, children: [
              const TextSpan(text: 'còn '),
              TextSpan(text: '14', style: AppText.num(13, color: AppColors.court600)),
              const TextSpan(text: ' Elo'),
            ])),
          ]),
          const SizedBox(height: 8),
          const RallyProgressBar(value: .79),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('1.367', style: AppText.num(11, color: AppColors.muted)),
            Text('1.420', style: AppText.num(11, color: AppColors.court600)),
            Text('1.434', style: AppText.num(11, color: AppColors.muted)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            for (final t in tiers)
              Expanded(
                child: Column(children: [
                  Icon(t.$1, fill: 1, size: 24, color: t.$2),
                  const SizedBox(height: 2),
                  Text(t.$3, style: AppText.smallStrong.copyWith(fontSize: 11), textAlign: TextAlign.center),
                  Text(t.$4, style: AppText.small.copyWith(fontSize: 9.5), textAlign: TextAlign.center),
                ]),
              ),
          ]),
          const SizedBox(height: 12),
          Text('Mỗi hạng chia 3 bậc đều nhau, III thấp → I cao (ví dụ Vàng III 1.300–1.366 · II 1.367–1.433 · I 1.434–1.499).', style: AppText.small.copyWith(height: 1.45)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: RallyButton(label: 'Quy tắc Elo', icon: Symbols.menu_book_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: onRules)),
            const SizedBox(width: 8),
            Expanded(child: RallyButton(label: 'Lịch sử điểm', icon: Symbols.history_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: onHistory)),
          ]),
        ]),
      ),
    ]);
  }
}
