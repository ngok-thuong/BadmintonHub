import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'tokens.dart';
import 'typography.dart';

/// Segmented control with a sliding white thumb (`.seg`). `dark` = lime thumb on ink.
class RallySegmented<T> extends StatelessWidget {
  const RallySegmented({super.key, required this.segments, required this.value, required this.onChanged, this.dark = false});
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final keys = segments.keys.toList();
    final idx = keys.indexOf(value).clamp(0, keys.length - 1);
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 8) / keys.length;
      return Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .08) : const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(children: [
          AnimatedPositioned(
            duration: AppMotion.base,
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
          Row(
            children: [
              for (final k in keys)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(k),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: AppMotion.fast,
                        style: AppText.label.copyWith(
                          color: k == value ? AppColors.ink900 : (dark ? Colors.white.withValues(alpha: .65) : AppColors.muted),
                        ),
                        child: Text(segments[k]!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ]),
      );
    });
  }
}

/// CLB sub-tabs (Tổng quan · Bảng tin · Quỹ · Xếp hạng · Thành viên) with sliding court-blue underline.
enum ClubTab { overview, feed, fund, ranking, members }

class ClubTabBar extends StatelessWidget {
  const ClubTabBar({super.key, required this.active, this.clubId = 'smashers-q7'});
  final ClubTab active;
  final String clubId;

  static const _labels = {
    ClubTab.overview: 'Tổng quan',
    ClubTab.feed: 'Bảng tin',
    ClubTab.fund: 'Quỹ',
    ClubTab.ranking: 'Xếp hạng',
    ClubTab.members: 'Thành viên',
  };

  String _path(ClubTab t) => switch (t) {
        ClubTab.overview => '/clubs/$clubId',
        ClubTab.feed => '/clubs/$clubId/feed',
        ClubTab.fund => '/clubs/$clubId/fund',
        ClubTab.ranking => '/clubs/$clubId/leaderboard',
        ClubTab.members => '/clubs/$clubId/members',
      };

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            for (final t in ClubTab.values)
              InkWell(
                onTap: t == active ? null : () => context.go(_path(t)),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: t == active ? AppColors.court600 : Colors.transparent, width: 3)),
                  ),
                  child: Text(_labels[t]!, style: AppText.label.copyWith(fontSize: 13.5, color: t == active ? AppColors.ink900 : AppColors.muted)),
                ),
              ),
          ]),
        ),
      );
}
