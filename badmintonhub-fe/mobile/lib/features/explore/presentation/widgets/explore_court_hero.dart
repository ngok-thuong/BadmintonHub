// Venue hero: a badminton court seen at an angle (Matrix4 perspective + rotateX/rotateZ) whose lines draw themselves,
// then the net flips up. Lives inside the screen's single dark hero card.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

class ExploreCourtHero extends StatefulWidget {
  const ExploreCourtHero({super.key, required this.courts, required this.rating, required this.reviews, required this.onPhotos});
  final int courts;
  final String rating;
  final int reviews;
  final VoidCallback onPhotos;

  @override
  State<ExploreCourtHero> createState() => _ExploreCourtHeroState();
}

class _ExploreCourtHeroState extends State<ExploreCourtHero> with SingleTickerProviderStateMixin {
  // 0 → 2.4 s timeline: court flies in (0–1.4 s), lines draw (0.2–2.15 s), net flips up (1.2–1.8 s).
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _deg = math.pi / 180;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 248,
      decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.hero), boxShadow: AppShadows.hero),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(center: const Alignment(1.1, -1.2), radius: 1.2, colors: [AppColors.court600.withValues(alpha: .55), Colors.transparent]),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(center: const Alignment(-1.1, 1.2), radius: 1.0, colors: [AppColors.lime400.withValues(alpha: .16), Colors.transparent]),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final ms = _c.value * 2400;
              final k = AppMotion.easeOut.transform((ms / 1400).clamp(0, 1));
              double lerp(double a, double b) => a + (b - a) * k;
              // Perspective 720px with origin at 50% / 20% of the stage (≈ 74px above centre).
              const originDy = -74.0;
              final m = Matrix4.identity()
                ..translateByDouble(0, originDy, 0, 1)
                ..setEntry(3, 2, -1 / 720)
                ..translateByDouble(0, -originDy, 0, 1)
                ..translateByDouble(0, lerp(40, 18), 0, 1)
                ..rotateX(lerp(75, 62) * _deg)
                ..rotateZ(lerp(-60, -28) * _deg)
                ..scaleByDouble(lerp(.8, 1), lerp(.8, 1), 1, 1);
              final netK = ((ms - 1200) / 600).clamp(0.0, 1.0);
              return Opacity(
                opacity: k.clamp(0, 1),
                child: Center(
                  child: OverflowBox(
                    maxHeight: 320,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: m,
                      child: SizedBox(
                        width: 132,
                        height: 132 * 134 / 61,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned(
                            left: -10,
                            top: -10,
                            right: -10,
                            bottom: -10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [Color(0xFF1B7A55), Color(0xFF0F5A3E)]),
                                boxShadow: const [BoxShadow(color: Color(0xB3000000), blurRadius: 60, spreadRadius: -10, offset: Offset(0, 40))],
                              ),
                            ),
                          ),
                          Positioned.fill(child: CustomPaint(painter: _CourtLinesDrawPainter(ms))),
                          // Net: hinged on the centre line, flips up to stand vertical (rotateX −90°).
                          Positioned(
                            left: -6,
                            right: -6,
                            top: 132 * 134 / 61 / 2,
                            height: 22,
                            child: Opacity(
                              opacity: .9 * netK,
                              child: Transform(
                                alignment: Alignment.topCenter,
                                transform: Matrix4.rotationX(-90 * _deg * AppMotion.spring.transform(netK)),
                                child: const CustomPaint(painter: _NetPainter()),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // Floating shuttle (right 22%, top 26%)
        Align(
          alignment: const Alignment(.56, -.48),
          child: const SizedBox(width: 44, height: 44, child: CustomPaint(painter: _ShuttleIconPainter()))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 2200.ms, curve: Curves.easeInOut)
              .rotate(begin: -.015, end: .015, duration: 2200.ms, curve: Curves.easeInOut),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 16,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            // Scales down instead of overflowing on narrow screens / wide fallback fonts.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RallyChip(label: context.l10n.venueOpenNow('05:00 – 23:00'), tone: ChipTone.lime, leading: const LiveDot(color: AppColors.ink900, size: 5)),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Symbols.star_rounded, size: 14, fill: 1, color: AppColors.gold400),
                const SizedBox(width: 4),
                Text(context.l10n.venueRatingReviews(widget.rating, widget.reviews), style: AppText.smallStrong.copyWith(fontSize: 11.5, color: Colors.white)),
              ]),
            ),
          ]),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('THẢM PVC · TRẦN 10 M', style: AppText.micro.copyWith(color: Colors.white60)),
                Text(context.l10n.venueCompetitionCourts(widget.courts), style: AppText.h2.copyWith(color: Colors.white)),
              ]),
            ),
            RallyButton(label: context.l10n.venueViewPhotos, icon: Symbols.photo_library_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: widget.onPhotos),
          ]),
        ),
      ]),
    );
  }
}

/// Court markings in the 61×134 court space; each line draws over 1.1 s after its own delay.
class _CourtLinesDrawPainter extends CustomPainter {
  _CourtLinesDrawPainter(this.ms);
  final double ms;

  static const _lines = <(double, double, double, double, int)>[
    (4.6, 0, 4.6, 134, 450),
    (56.4, 0, 56.4, 134, 450),
    (0, 7.6, 61, 7.6, 650),
    (0, 126.4, 61, 126.4, 650),
    (0, 47.2, 61, 47.2, 800),
    (0, 86.8, 61, 86.8, 800),
    (30.5, 0, 30.5, 47.2, 950),
    (30.5, 86.8, 30.5, 134, 950),
  ];

  double _p(int delay) => AppMotion.easeOut.transform(((ms - delay) / 1100).clamp(0, 1));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 61, size.height / 134);
    final white = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = Colors.white;
    // Outer boundary
    final outer = Path()..addRect(const Rect.fromLTWH(0, 0, 61, 134));
    final m = outer.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * _p(200)), white);
    for (final (x1, y1, x2, y2, d) in _lines) {
      final t = _p(d);
      if (t <= 0) continue;
      canvas.drawLine(Offset(x1, y1), Offset(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t), white);
    }
    // Net line (lime)
    final t = _p(1050);
    if (t > 0) {
      canvas.drawLine(
        const Offset(-4, 67),
        Offset(-4 + 69 * t, 67),
        Paint()
          ..strokeWidth = 1.4
          ..color = AppColors.lime400,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CourtLinesDrawPainter old) => old.ms != ms;
}

class _NetPainter extends CustomPainter {
  const _NetPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final v = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..strokeWidth = 1;
    final h = Paint()
      ..color = Colors.white.withValues(alpha: .4)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 5) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), v);
    }
    for (double y = 0; y <= size.height; y += 5) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), h);
    }
    canvas.drawLine(Offset.zero, Offset(size.width, 0), Paint()
      ..color = Colors.white
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ShuttleIconPainter extends CustomPainter {
  const _ShuttleIconPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48);
    canvas.drawCircle(const Offset(16, 34), 7, Paint()..color = AppColors.lime400);
    canvas.drawPath(
      Path()
        ..moveTo(20, 29)
        ..lineTo(36, 9)
        ..lineTo(40, 13)
        ..lineTo(24, 33)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: .9),
    );
    final s = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.ink900.withValues(alpha: .25);
    canvas.drawLine(const Offset(24, 31), const Offset(38, 12), s);
    canvas.drawLine(const Offset(21, 30), const Offset(33, 8), s);
    canvas.drawLine(const Offset(25, 33), const Offset(41, 16), s);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
