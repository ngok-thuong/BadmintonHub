import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import 'tokens.dart';
import 'typography.dart';

/// Segmented control with a sliding thumb (`.seg`): thumb transform .45s spring, labels 13px w700 muted → ink (.25s).
/// Optional per-segment [icons] (ms-sm 18, 5px gap), [trailing] widgets (badges / "Sắp có" chips) and [disabled]
/// segments (opacity .55, tap → [onDisabledTap]). `dark` = lime thumb on a translucent track.
class RallySegmented<T> extends StatelessWidget {
  const RallySegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.dark = false,
    this.icons,
    this.trailing,
    this.disabled = const {},
    this.onDisabledTap,
    this.height = 44,
  });
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final bool dark;
  final Map<T, IconData>? icons;
  final Map<T, Widget>? trailing;
  final Set<T> disabled;
  final ValueChanged<T>? onDisabledTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final keys = segments.keys.toList();
    final idx = keys.indexOf(value).clamp(0, keys.length - 1);
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 8) / keys.length;
      return Container(
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .08) : const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 450),
            curve: AppMotion.spring,
            left: idx * w,
            top: 0,
            bottom: 0,
            width: w,
            child: Container(
              decoration: BoxDecoration(
                color: dark ? AppColors.lime400 : Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: dark ? null : const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
              ),
            ),
          ),
          Row(children: [
            for (final k in keys)
              Expanded(
                child: MouseRegion(
                  cursor: disabled.contains(k) ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => disabled.contains(k) ? onDisabledTap?.call(k) : onChanged(k),
                    child: Opacity(
                      opacity: disabled.contains(k) ? .55 : 1,
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: k == value ? AppColors.ink900 : (dark ? Colors.white.withValues(alpha: .65) : AppColors.muted)),
                        duration: const Duration(milliseconds: 250),
                        builder: (_, col, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          if (icons?[k] != null) ...[Icon(icons![k], size: 18, color: col), const SizedBox(width: 5)],
                          Flexible(
                            child: Text(
                              segments[k]!,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.label.copyWith(fontSize: 13, color: col),
                            ),
                          ),
                          if (trailing?[k] != null) ...[const SizedBox(width: 5), trailing![k]!],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      );
    });
  }
}

/// CLB sub-tabs (Tổng quan · Bảng tin · Quỹ · Xếp hạng · Thành viên) exactly like the prototype's `data-club-tabs`
/// (app.js `renderClubTabs`): the strip scrolls with the page (place it as the first page child, bleeding 16px each
/// side — [bleed] does that), the active tab is centred on load (`scrollIntoView({inline:'center'})`), tabs have a 4px
/// gap and 10/10/12 padding, and the 3px court bar slides in from the left edge (transform .5s spring, width .3s).
enum ClubTab { overview, feed, fund, ranking, members }

class ClubTabBar extends StatefulWidget {
  const ClubTabBar({super.key, required this.active, this.clubId = 'smashers-q7', this.bleed = false});
  final ClubTab active;
  final String clubId;

  /// Extend 16px past the page padding on both sides (`.club-tabs { margin: 0 -16px }`).
  final bool bleed;

  @override
  State<ClubTabBar> createState() => _ClubTabBarState();
}

class _ClubTabBarState extends State<ClubTabBar> {
  String _label(AppLocalizations l, ClubTab t) => switch (t) {
        ClubTab.overview => l.clubTabOverview,
        ClubTab.feed => l.clubTabFeed,
        ClubTab.fund => l.clubTabFund,
        ClubTab.ranking => l.clubTabRanking,
        ClubTab.members => l.clubTabMembers,
      };
  final _scroll = ScrollController();
  final _keys = {for (final t in ClubTab.values) t: GlobalKey()};
  final _rowKey = GlobalKey();
  double _left = 0, _width = 0;

  String _path(ClubTab t) => switch (t) {
        ClubTab.overview => '/clubs/${widget.clubId}',
        ClubTab.feed => '/clubs/${widget.clubId}/feed',
        ClubTab.fund => '/clubs/${widget.clubId}/fund',
        ClubTab.ranking => '/clubs/${widget.clubId}/leaderboard',
        ClubTab.members => '/clubs/${widget.clubId}/members',
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    // Bundled fonts finish loading after the first frame → tab widths change; measure again then.
    PaintingBinding.instance.systemFonts.addListener(_remeasure);
  }

  void _remeasure() => WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

  void _measure() {
    if (!mounted) return;
    final tab = _keys[widget.active]!.currentContext?.findRenderObject() as RenderBox?;
    final row = _rowKey.currentContext?.findRenderObject() as RenderBox?;
    if (tab == null || row == null) return;
    final x = tab.localToGlobal(Offset.zero, ancestor: row).dx;
    if (_scroll.hasClients) {
      final vp = _scroll.position.viewportDimension;
      _scroll.jumpTo((x + 12 + tab.size.width / 2 - vp / 2).clamp(0, _scroll.position.maxScrollExtent));
    }
    setState(() {
      _left = x;
      _width = tab.size.width;
    });
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_remeasure);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strip = Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Stack(clipBehavior: Clip.none, children: [
          Row(key: _rowKey, children: [
            for (final t in ClubTab.values) ...[
              if (t != ClubTab.overview) const SizedBox(width: 4),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: _keys[t],
                  behavior: HitTestBehavior.opaque,
                  onTap: t == widget.active ? null : () => context.go(_path(t)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 250),
                      style: AppText.label.copyWith(fontSize: 13.5, height: 20 / 13.5, color: t == widget.active ? AppColors.ink900 : AppColors.muted),
                      child: Text(_label(context.l10n, t)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
          TweenAnimationBuilder<double>(
            tween: Tween(end: _left),
            duration: const Duration(milliseconds: 500),
            curve: AppMotion.spring,
            builder: (_, left, _) => TweenAnimationBuilder<double>(
              tween: Tween(end: _width),
              duration: const Duration(milliseconds: 300),
              curve: Curves.ease,
              builder: (_, w, _) => Positioned(
                left: left,
                bottom: -1,
                width: w,
                height: 3,
                child: const DecoratedBox(decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.vertical(top: Radius.circular(3)))),
              ),
            ),
          ),
        ]),
      ),
    );
    if (!widget.bleed) return strip;
    return LayoutBuilder(
      builder: (context, c) => OverflowBox(
        fit: OverflowBoxFit.deferToChild,
        maxWidth: c.maxWidth + 32,
        minWidth: c.maxWidth + 32,
        child: strip,
      ),
    );
  }
}
