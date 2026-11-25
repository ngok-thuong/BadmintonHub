// 3D podium (top 3): perspective-tilted stage, blocks grow one after another (#3 → #2 → #1),
// players bounce in on top, then lime/gold/court sparks burst over the winner.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import 'leaderboard_data.dart';

class LeaderboardPodium extends StatefulWidget {
  const LeaderboardPodium({super.key, required this.top3, required this.period, required this.onTap});

  /// [#1, #2, #3]
  final List<LbEntry> top3;
  final LbPeriod period;
  final ValueChanged<LbEntry> onTap;

  @override
  State<LeaderboardPodium> createState() => _LeaderboardPodiumState();
}

class _LeaderboardPodiumState extends State<LeaderboardPodium> with SingleTickerProviderStateMixin {
  static const _totalMs = 3000.0;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double startMs, double durMs, [Curve curve = Curves.linear]) {
    final t = ((_c.value * _totalMs - startMs) / durMs).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final [first, second, third] = widget.top3;
    // column order on stage: #2 · #1 · #3 ; delays: #3 0s, #2 .25s, #1 .5s
    final cols = <(LbEntry, int, double, double)>[
      (second, 2, 96, 250),
      (first, 1, 132, 500),
      (third, 3, 72, 0),
    ];
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
        Column(children: [
          Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0013)
              ..rotateX(-0.14),
            // The base below is 6 px wider on each side (was a negative margin, which asserts in debug builds).
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < cols.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(flex: cols[i].$2 == 1 ? 115 : 100, child: _column(cols[i])),
                ],
              ]),
            ),
          ),
          Container(
            height: 14,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDE1EC), AppColors.ink100]),
            ),
          ),
        ]),
        ..._sparks(),
      ]),
    );
  }

  Widget _column((LbEntry, int, double, double) c) {
    final (p, rank, height, delay) = c;
    final grow = _seg(delay, 900, AppMotion.spring);
    final pop = _seg(delay + 450, 800);
    // bounce-in: 0 → 55% overshoot down, 75% small lift, 100% rest
    final dy = pop < .55 ? -46 + 52 * Curves.easeOut.transform(pop / .55) : pop < .75 ? 6 - 10 * ((pop - .55) / .2) : -4 + 4 * ((pop - .75) / .25);
    final sc = pop < .55 ? .6 + .45 * (pop / .55) : pop < .75 ? 1.05 - .07 * ((pop - .55) / .2) : .98 + .02 * ((pop - .75) / .25);
    final stat = p.stat(widget.period);
    final ringColors = switch (rank) {
      1 => const [AppColors.gold400, AppColors.gold500],
      2 => const [AppColors.ink300, AppColors.ink400],
      _ => const [Color(0xFFE8A66A), Color(0xFFB9733C)],
    };
    final (front, top) = switch (rank) {
      1 => (const [AppColors.court600, AppColors.court700], AppColors.court400),
      2 => (const [AppColors.ink700, AppColors.ink800], AppColors.ink600),
      _ => (const [AppColors.ink600, AppColors.ink700], AppColors.ink500),
    };
    final avatarSize = rank == 1 ? 64.0 : 56.0;
    return GestureDetector(
      onTap: () => widget.onTap(p),
      behavior: HitTestBehavior.opaque,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Opacity(
          opacity: pop.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: sc,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (rank == 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 0),
                    child: Icon(Symbols.emoji_events_rounded, fill: 1, size: 28, color: AppColors.gold500, shadows: [Shadow(color: AppColors.gold500.withValues(alpha: .45), blurRadius: 6, offset: const Offset(0, 4))]),
                  ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: ringColors)),
                  child: SizedBox(
                    width: avatarSize,
                    height: avatarSize,
                    child: FittedBox(child: RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.xl, ring: Colors.white)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(fontWeight: FontWeight.w800, height: 16 / 13)),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: p.tier),
                    if (rank == 1) TextSpan(text: context.l10n.leaderboardLeading, style: TextStyle(color: AppColors.goldText, fontWeight: FontWeight.w800)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(1, math.max(grow, 0.0), 1),
            child: SizedBox(
              height: height + 12,
              child: Column(children: [
                // top face: trapezoid seen from above
                SizedBox(height: 12, width: double.infinity, child: CustomPaint(painter: _TopFacePainter(top))),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: front),
                    ),
                    foregroundDecoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .18), Colors.transparent], stops: const [0, .4]),
                    ),
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(children: [
                      Text('$rank', style: AppText.num(34, color: Colors.white, height: 1).copyWith(shadows: const [Shadow(color: Color(0x26000000), offset: Offset(0, 2))])),
                      const SizedBox(height: 4),
                      Text(fmtElo(p.elo), style: AppText.num(13, color: Colors.white.withValues(alpha: .9), height: 1)),
                      if (rank == 1) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15), borderRadius: BorderRadius.circular(99)),
                          child: Text('${stat.wins}T – ${stat.played - stat.wins}B', style: AppText.small.copyWith(fontSize: 10, height: 14 / 10, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  List<Widget> _sparks() {
    const specs = <(double, double, double, double, Color)>[
      (0, 40, -60, -30, AppColors.lime400),
      (6, 46, 50, -40, AppColors.gold400),
      (-6, 60, -30, -60, AppColors.court600),
      (3, 56, 70, -10, AppColors.lime400),
    ];
    const delays = <double>[1200, 1300, 1350, 1250];
    return [
      for (var i = 0; i < specs.length; i++)
        Builder(builder: (context) {
          final t = _seg(delays[i].toDouble(), 1600, Curves.easeOut);
          final (x, y, sx, sy, color) = specs[i];
          final op = t <= 0 ? 0.0 : (t < .2 ? t / .2 : 1 - (t - .2) / .8);
          return Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.topCenter,
                child: Transform.translate(
                  offset: Offset(x + sx * t, y + sy * t),
                  child: Transform.scale(
                    scale: .4 + .6 * t,
                    child: Opacity(
                      opacity: op.clamp(0.0, 1.0),
                      child: Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
    ];
  }
}

class _TopFacePainter extends CustomPainter {
  _TopFacePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * .06;
    final path = Path()
      ..moveTo(inset, 0)
      ..lineTo(size.width - inset, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TopFacePainter old) => old.color != color;
}
