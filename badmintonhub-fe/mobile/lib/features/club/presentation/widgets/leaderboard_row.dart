import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import 'leaderboard_data.dart';

/// Tier pill colours (Bạch Kim = court, Vàng = gold, Bạc/Đồng = ink).
(Color, Color) lbTierColors(String tier, {bool dark = false}) {
  if (tier.startsWith('Bạch')) return (AppColors.court100, AppColors.court700);
  if (tier.startsWith('Vàng')) return dark ? (AppColors.gold400.withValues(alpha: .2), AppColors.gold400) : (AppColors.gold100, AppColors.goldText);
  return (AppColors.ink100, AppColors.ink600);
}

class LbTierPill extends StatelessWidget {
  const LbTierPill(this.tier, {super.key, this.dark = false});
  final String tier;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = lbTierColors(tier, dark: dark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(tier, style: AppText.smallStrong.copyWith(fontSize: 10, color: fg)),
    );
  }
}

/// `.lb-row` — rank + movement, avatar, name/tier, record, Elo + delta. `me` rows are ink (sticky style).
class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({super.key, required this.entry, required this.rank, required this.period, required this.onTap, this.elevated = false});
  final LbEntry entry;
  final int rank;
  final LbPeriod period;
  final VoidCallback onTap;

  /// Floating copy pinned under the tab bar.
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final me = entry.me;
    final s = entry.stat(period);
    final fg = me ? Colors.white : AppColors.text;
    final sub = me ? Colors.white60 : AppColors.muted;
    final rate = s.played == 0 ? 0 : (s.wins / s.played * 100).round();
    Widget move;
    if (period == LbPeriod.all) {
      move = const SizedBox.shrink();
    } else if (s.move > 0) {
      move = Text('▲${s.move}', style: AppText.smallStrong.copyWith(fontSize: 10, fontWeight: FontWeight.w800, color: me ? AppColors.lime400 : AppColors.limeText));
    } else if (s.move < 0) {
      move = Text('▼${-s.move}', style: AppText.smallStrong.copyWith(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.coral500));
    } else {
      move = Text('–', style: AppText.smallStrong.copyWith(fontSize: 10, color: sub));
    }
    final right = period == LbPeriod.all
        ? Text(context.l10n.leaderboardMatches(s.played), style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: sub))
        : Text(fmtSigned(s.delta),
            style: AppText.num(11.5, color: s.delta >= 0 ? (me ? AppColors.lime400 : AppColors.limeText) : AppColors.coral500));
    return Container(
      decoration: BoxDecoration(
        color: me ? AppColors.ink900 : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: me
            ? [BoxShadow(color: AppColors.ink900.withValues(alpha: elevated ? .6 : .45), blurRadius: 30, spreadRadius: -14, offset: const Offset(0, 16))]
            : const [BoxShadow(color: Color(0x0A0B1026), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x2E0B1026), blurRadius: 16, spreadRadius: -12, offset: Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            SizedBox(
              width: 28,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$rank', style: AppText.num(15, color: fg, height: 1)),
                const SizedBox(height: 3),
                move,
              ]),
            ),
            const SizedBox(width: 10),
            RallyAvatar(initials: entry.initials, tint: entry.tint, me: me, ring: me ? AppColors.lime400 : null),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(me ? context.l10n.leaderboardYouName(entry.name) : entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(color: fg, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 6),
                  LbTierPill(entry.tier, dark: me),
                ]),
                Text(context.l10n.leaderboardRecord(s.played, s.wins, s.played - s.wins, rate), style: AppText.small.copyWith(fontSize: 11.5, color: sub)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              Text(fmtElo(entry.elo), style: AppText.num(16, color: fg)),
              right,
            ]),
          ]),
        ),
      ),
      ),
    );
  }
}
