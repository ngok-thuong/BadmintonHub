// Stylised (non-tile) map of central HCMC: districts, Saigon river, roads, labels — all drawn with CustomPainter.
// Price pins drop in one after another with a bounce; the active pin is lime and scaled up.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

class MapPinData {
  const MapPinData({required this.x, required this.y, required this.label, required this.full, required this.semantic});
  final double x, y;
  final String label;
  final bool full;
  final String semantic;
}

class ExploreMap extends StatefulWidget {
  const ExploreMap({super.key, required this.pins, required this.active, required this.onPinTap, required this.me, this.panTo, this.badge});
  final List<MapPinData> pins;
  final int active;
  final ValueChanged<int> onPinTap;
  final Offset me;

  /// Pin index the map should gently pan toward; null = centred on "me".
  final int? panTo;
  /// Defaults to “4 sân · giá cao điểm”.
  final String? badge;

  @override
  State<ExploreMap> createState() => _ExploreMapState();
}

class _ExploreMapState extends State<ExploreMap> with TickerProviderStateMixin {
  late final AnimationController _meBump = AnimationController(vsync: this, duration: 600.ms);
  bool _centred = false;

  @override
  void didUpdateWidget(ExploreMap old) {
    super.didUpdateWidget(old);
    if (old.panTo != widget.panTo && widget.panTo != null) _centred = false;
  }

  @override
  void dispose() {
    _meBump.dispose();
    super.dispose();
  }

  Offset get _pan {
    final i = widget.panTo;
    if (_centred || i == null) return Offset.zero;
    final p = widget.pins[i];
    final x = p.x * 100 - 50, y = p.y * 100 - 55;
    return Offset((-x * .1).clamp(-4, 4) / 100, (-y * .08).clamp(-4, 4) / 100);
  }

  void _locate() {
    setState(() => _centred = true);
    _meBump.forward(from: 0);
    showRallyToast(context, context.l10n.exploreMapLocated('Nguyễn Thị Thập, Quận 7'), icon: Symbols.my_location_rounded);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 400 / 320,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0E1430),
          borderRadius: BorderRadius.circular(AppRadius.hero),
          boxShadow: const [BoxShadow(color: Color(0xBF0B1026), blurRadius: 44, spreadRadius: -22, offset: Offset(0, 20))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedSlide(
              offset: _pan,
              duration: 900.ms,
              curve: AppMotion.easeOut,
              child: LayoutBuilder(builder: (context, c) {
                final w = c.maxWidth, h = c.maxHeight;
                // Inactive pins first, active pin last so it paints on top.
                final order = [for (var i = 0; i < widget.pins.length; i++) if (i != widget.active) i, widget.active];
                return Stack(clipBehavior: Clip.none, children: [
                  const Positioned.fill(child: CustomPaint(painter: StylisedMapPainter())),
                  Positioned(
                    left: widget.me.dx * w - 9,
                    top: widget.me.dy * h - 9,
                    child: _MeMarker(bump: _meBump),
                  ),
                  for (final i in order)
                    Positioned(
                      left: widget.pins[i].x * w,
                      top: widget.pins[i].y * h,
                      child: FractionalTranslation(
                        translation: const Offset(-.5, -1),
                        child: _PriceDropPin(
                          key: ValueKey('pin$i'),
                          data: widget.pins[i],
                          active: i == widget.active,
                          delay: Duration(milliseconds: 150 + 180 * i),
                          onTap: () => widget.onPinTap(i),
                        ),
                      ),
                    ),
                ]);
              }),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              height: 32,
              padding: const EdgeInsets.only(left: 4, right: 12),
              decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.pill), border: Border.all(color: Colors.white.withValues(alpha: .1))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const LiveDot(size: 6),
                Text(widget.badge ?? context.l10n.exploreMapBadge(4), style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 12.5)),
              ]),
            ),
          ),
          Positioned(
            right: 12,
            top: 12,
            child: Container(
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withValues(alpha: .12))),
              child: Column(children: [
                _ZoomBtn(icon: Symbols.add_rounded, tooltip: context.l10n.exploreMapZoomIn, onTap: () => showRallyToast(context, context.l10n.exploreMapZoomInToast, icon: Symbols.zoom_in_rounded)),
                Container(width: 36, height: 1, color: Colors.white.withValues(alpha: .12)),
                _ZoomBtn(icon: Symbols.remove_rounded, tooltip: context.l10n.exploreMapZoomOut, onTap: () => showRallyToast(context, context.l10n.exploreMapZoomOut, icon: Symbols.zoom_out_rounded)),
              ]),
            ),
          ),
          Positioned(right: 12, bottom: 12, child: _LocateButton(onTap: _locate)),
        ]),
      ),
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  const _ZoomBtn({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(onTap: onTap, child: SizedBox(width: 36, height: 34, child: Icon(icon, size: 18, color: Colors.white))),
      );
}

class _LocateButton extends StatelessWidget {
  const _LocateButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: const SizedBox().animate(onPlay: (c) => c.repeat()).custom(
                  duration: 2.seconds,
                  builder: (_, t, _) {
                    final k = (t / .8).clamp(0.0, 1.0);
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .65 * (1 - k)), spreadRadius: 14 * k)],
                      ),
                    );
                  },
                ),
          ),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            elevation: 6,
            shadowColor: Colors.black54,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: const SizedBox(width: 44, height: 44, child: Icon(Symbols.my_location_rounded, fill: 1, color: AppColors.court600)),
            ),
          ),
        ]),
      );
}

class _MeMarker extends StatelessWidget {
  const _MeMarker({required this.bump});
  final Animation<double> bump;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 18,
        height: 18,
        child: Stack(clipBehavior: Clip.none, children: [
          for (var k = 0; k < 3; k++)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.court400.withValues(alpha: .9), width: 2)),
              )
                  .animate(delay: (800 * k).ms, onPlay: (c) => c.repeat())
                  .scaleXY(begin: 1, end: 6, duration: 2400.ms, curve: const Cubic(.2, .6, .3, 1))
                  .fadeOut(begin: .9, duration: 2400.ms, curve: const Cubic(.2, .6, .3, 1)),
            ),
          AnimatedBuilder(
            animation: bump,
            builder: (_, child) {
              final t = bump.value;
              final s = t == 0 ? 1.0 : 1 + .8 * math.sin(math.pi * AppMotion.spring.transform(t).clamp(0, 1));
              return Transform.scale(scale: s, child: child);
            },
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.court600,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [BoxShadow(color: AppColors.court600.withValues(alpha: .6), blurRadius: 14, offset: const Offset(0, 6))],
              ),
            ),
          ),
        ]),
      );
}

/// Price pin: drops from above, squashes on landing, settles. Active = lime + 1.22× scale.
class _PriceDropPin extends StatefulWidget {
  const _PriceDropPin({super.key, required this.data, required this.active, required this.delay, required this.onTap});
  final MapPinData data;
  final bool active;
  final Duration delay;
  final VoidCallback onTap;
  @override
  State<_PriceDropPin> createState() => _PriceDropPinState();
}

class _PriceDropPinState extends State<_PriceDropPin> with TickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(vsync: this, duration: 900.ms);
  late final AnimationController _pulse = AnimationController(vsync: this, duration: 420.ms);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _drop.forward();
    });
  }

  @override
  void dispose() {
    _drop.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // Keyframes: 0% y-90 op0 → 55% y0 squash → 75% y-10 → 100% y0.
  (double dy, double sx, double sy, double op) _frame(double t) {
    double seg(double a, double b) => Curves.easeOut.transform(((t - a) / (b - a)).clamp(0, 1));
    if (t <= .55) {
      final k = Curves.easeIn.transform((t / .55).clamp(0, 1));
      return (-90 * (1 - k), 1 + .08 * k, 1 - .18 * k, k);
    }
    if (t <= .75) {
      final k = seg(.55, .75);
      return (-10 * k, 1.08 - .08 * k, .82 + .18 * k, 1);
    }
    final k = seg(.75, 1);
    return (-10 * (1 - k), 1, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.active;
    final labelBg = on ? AppColors.lime400 : Colors.white;
    return Semantics(
      button: true,
      label: widget.data.semantic,
      child: GestureDetector(
        onTap: () {
          _pulse.forward(from: 0);
          widget.onTap();
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_drop, _pulse]),
          builder: (context, child) {
            final (dy, sx, sy, op) = _frame(_drop.value);
            final pulse = _pulse.isAnimating ? .23 * math.sin(math.pi * _pulse.value) : 0.0;
            return Opacity(
              opacity: op,
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(sx, sy, 1),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedScale(
                      scale: (on ? 1.22 : 1) + pulse,
                      duration: 450.ms,
                      curve: AppMotion.spring,
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: 300.ms,
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: on ? AppColors.lime400 : Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: (on ? AppColors.lime400 : Colors.white).withValues(alpha: on ? .25 : .18), spreadRadius: on ? 4 : 3)],
                      ),
                    ),
                  ]),
                ),
              ),
            );
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: 300.ms,
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: labelBg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 16, spreadRadius: -6, offset: Offset(0, 6))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: widget.data.full ? AppColors.coral500 : const Color(0xFF22C55E), shape: BoxShape.circle)),
                const SizedBox(width: 4),
                Text(widget.data.label, style: AppText.num(11.5, color: AppColors.ink900)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Transform.rotate(
                angle: math.pi / 4,
                child: AnimatedContainer(duration: 300.ms, width: 10, height: 10, decoration: BoxDecoration(color: labelBg, borderRadius: BorderRadius.circular(2))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Paints the 400×320 stylised map (scaled uniformly to the box).
class StylisedMapPainter extends CustomPainter {
  const StylisedMapPainter();

  static Path _poly(List<double> xy) {
    final p = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i], xy[i + 1]);
    }
    return p..close();
  }

  static void _dashed(Canvas c, Path path, Paint paint, {double dash = 3, double gap = 4}) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        c.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  void _label(Canvas c, String text, double x, double y, {Color color = const Color(0x61FFFFFF), bool street = false, double angle = 0}) {
    final tp = TextPainter(
      text: TextSpan(
        text: street ? text : text.toUpperCase(),
        style: TextStyle(
          fontSize: street ? 6.5 : 8.5,
          fontWeight: street ? FontWeight.w600 : FontWeight.w700,
          letterSpacing: (street ? .04 : .14) * (street ? 6.5 : 8.5),
          color: street ? const Color(0x4DFFFFFF) : color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(x, y);
    if (angle != 0) c.rotate(angle * math.pi / 180);
    tp.paint(c, Offset(0, -tp.height * .78));
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 400, size.height / 320);
    const box = Rect.fromLTWH(0, 0, 400, 320);

    // City blocks grid
    final grid = Paint()
      ..color = const Color(0x09FFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x <= 400; x += 14) {
      canvas.drawLine(Offset(x, 0), Offset(x, 320), grid);
    }
    for (double y = 0; y <= 320; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(400, y), grid);
    }

    // Districts
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x14FFFFFF);
    final districts = <(List<double>, Color, Color?)>[
      ([10, 10, 150, 6, 150, 92, 60, 104, 8, 86], const Color(0x09FFFFFF), null),
      ([156, 8, 262, 6, 258, 88, 156, 92], const Color(0x06FFFFFF), null),
      ([62, 112, 178, 98, 186, 196, 72, 206], const Color(0x08FFFFFF), null),
      ([188, 98, 292, 92, 300, 178, 196, 192], const Color(0x05FFFFFF), null),
      ([118, 236, 330, 222, 360, 316, 120, 318], AppColors.lime400.withValues(alpha: .05), AppColors.lime400.withValues(alpha: .25)),
    ];
    for (final (pts, fill, stroke) in districts) {
      final p = _poly(pts);
      canvas.drawPath(p, Paint()..color = fill);
      _dashed(canvas, p, stroke == null ? edge : (Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = stroke));
    }

    // Glow around "me"
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.08, .72),
          radius: .45,
          colors: [AppColors.court600.withValues(alpha: .35), AppColors.court600.withValues(alpha: 0)],
        ).createShader(box),
    );

    // Saigon river + Kênh Tẻ
    final river = Path()
      ..moveTo(400, 30)
      ..cubicTo(350, 60, 330, 110, 352, 150)
      ..cubicTo(372, 190, 330, 214, 300, 212)
      ..cubicTo(250, 210, 214, 218, 170, 220)
      ..cubicTo(130, 222, 96, 226, 60, 248)
      ..cubicTo(40, 260, 20, 262, 0, 262);
    canvas.drawPath(
      river,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round
        ..color = AppColors.court600.withValues(alpha: .55),
    );
    _dashed(
      canvas,
      river,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.court400.withValues(alpha: .35),
      dash: 2,
      gap: 7,
    );
    canvas.drawPath(
      Path()
        ..moveTo(352, 150)
        ..cubicTo(380, 200, 372, 260, 400, 300),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = AppColors.court600.withValues(alpha: .45),
    );

    // Roads
    Paint road(bool main) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = main ? 3.2 : 2
      ..color = Colors.white.withValues(alpha: main ? .22 : .13);
    Path line(List<double> xy) {
      final p = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        p.lineTo(xy[i], xy[i + 1]);
      }
      return p;
    }

    for (final r in const <List<double>>[
      [0.0, 70, 400, 52],
      [0.0, 150, 330, 128],
      [150.0, 0, 170, 320],
      [90.0, 320, 110, 210, 60, 110],
      [196.0, 320, 214, 236],
      [300.0, 320, 330, 240],
      [0.0, 200, 120, 190],
    ]) {
      canvas.drawPath(line(r), road(false));
    }
    for (final r in const <List<double>>[
      [0.0, 292, 400, 280],
      [262.0, 320, 262, 214, 250, 140, 236, 0],
      [30.0, 0, 120, 110, 210, 200],
    ]) {
      canvas.drawPath(line(r), road(true));
    }

    // Labels
    _label(canvas, 'Tân Bình', 34, 34);
    _label(canvas, 'Phú Nhuận', 176, 30);
    _label(canvas, 'Quận 10', 88, 136);
    _label(canvas, 'Quận 1', 236, 118);
    _label(canvas, 'Q4', 300, 200, color: const Color(0x47FFFFFF));
    _label(canvas, 'Quận 7', 300, 308, color: AppColors.lime400.withValues(alpha: .55));
    _label(canvas, 'Nguyễn Văn Linh', 292, 276, street: true);
    _label(canvas, 'Nguyễn Hữu Thọ', 268, 250, street: true, angle: -88);
    _label(canvas, 'Sông Sài Gòn', 356, 100, street: true, angle: 70);
    canvas.restore();
  }

  @override
  bool shouldRepaint(StylisedMapPainter oldDelegate) => false;
}
