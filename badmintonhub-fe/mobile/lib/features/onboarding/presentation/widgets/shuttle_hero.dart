// 2D stand-in for the prototype's Three.js shuttle (assets/js/shuttle3d.js, DESIGN-SYSTEM §7.5).
// Lime cork, white feather skirt, court-blue thread rings. Flies in on an arc, floats, spins slowly;
// drag to spin/tilt, double-tap (or `smash()`) to smash. Static when the OS asks for reduced motion.
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

class ShuttleHero extends StatefulWidget {
  const ShuttleHero({super.key, this.interactive = true, this.trail = true});
  final bool interactive;
  final bool trail;

  @override
  State<ShuttleHero> createState() => ShuttleHeroState();
}

class ShuttleHeroState extends State<ShuttleHero> with SingleTickerProviderStateMixin {
  static const _baseSpin = .75; // rad/s
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;
  bool _reduced = false;

  // Pose
  double t = 0, spin = .4, vy = _baseSpin, tilt = 0, vx = 0;
  double intro = 0, smashT = 1;
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      intro = 1;
      _ticker.stop();
      _frame.value++;
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  /// Quick spin + lunge towards the top-left, like the 3D version's smash.
  void smash() {
    if (_reduced) return;
    smashT = 0;
    vy = 21;
    HapticFeedback.mediumImpact();
  }

  void _tick(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, .05);
    _last = elapsed;
    t += dt;
    if (intro < 1) {
      intro = math.min(1, intro + dt / 1.4);
      spin += dt * 10 * (1 - intro);
    }
    if (smashT < 1) smashT = math.min(1, smashT + dt / .9);
    if (!_dragging) {
      vy += (_baseSpin - vy) * (1 - math.pow(.98, dt * 60));
      vx *= math.pow(.94, dt * 60);
    }
    spin += vy * dt;
    tilt = (tilt + vx * dt * 30).clamp(-.6, .6);
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = RepaintBoundary(child: CustomPaint(painter: _ShuttlePainter(this, _frame, trail: widget.trail), size: Size.infinite));
    if (!widget.interactive) return paint;
    return Semantics(
      label: 'Quả cầu cầu lông, kéo để xoay, chạm đúp để smash',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: smash,
        onPanStart: (_) => _dragging = true,
        onPanUpdate: (d) {
          spin += d.delta.dx * .012;
          vy = d.delta.dx * .36;
          vx = d.delta.dy * .004;
        },
        onPanEnd: (d) {
          _dragging = false;
          vy = (d.velocity.pixelsPerSecond.dx * .006).clamp(-14, 14);
        },
        onPanCancel: () => _dragging = false,
        child: paint,
      ),
    );
  }
}

class _ShuttlePainter extends CustomPainter {
  _ShuttlePainter(this.s, Listenable repaint, {required this.trail}) : super(repaint: repaint);
  final ShuttleHeroState s;
  final bool trail;

  static const _feathers = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height);
    if (unit <= 0) return;
    final u = unit * .18; // world unit used by the motion curves
    final L = unit * .62; // shuttle length
    final c = size.center(Offset.zero);

    // Motion: intro arc → float; smash lunge.
    final k = 1 - math.pow(1 - s.intro, 3).toDouble();
    var dx = (1 - k) * 3.2 * u;
    var dy = -(math.sin(k * math.pi) * .8 + (1 - k) * 1.5) * u;
    var scale = .55 + .45 * k;
    if (s.intro >= 1 && s.smashT >= 1) dy += -math.sin(s.t * 1.4) * .12 * u;
    if (s.smashT < 1) {
      final sm = math.sin(s.smashT * math.pi);
      dx += -sm * 1.2 * u;
      dy += -sm * .6 * u;
      scale *= 1 + sm * .18;
    }
    final opacity = k.clamp(0.0, 1.0);

    // Soft lime glow behind.
    canvas.drawCircle(
      c,
      unit * .42,
      Paint()..shader = RadialGradient(colors: [AppColors.lime400.withValues(alpha: .16 * opacity), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: unit * .42)),
    );

    canvas.save();
    canvas.translate(c.dx + dx, c.dy + dy);
    canvas.rotate(-.35 + math.sin(s.t * .9) * .04);
    canvas.scale(scale);
    canvas.translate(0, L * .36); // centre the shuttle on its middle

    final e = (.3 + s.tilt * .45 + math.sin(s.t * .9) * .03).clamp(.08, .62); // ellipse ratio (view pitch)
    final rimY = -L * .78, rimR = L * .36, baseR = L * .085;
    double radiusAt(double y) => baseR + (rimR - baseR) * (y / rimY);
    Offset ring(double y, double r, double a) => Offset(r * math.cos(a), y + r * math.sin(a) * e);

    if (trail) _drawTrail(canvas, L, rimY, rimR, opacity);

    // Feathers, back to front.
    final order = List.generate(_feathers, (i) => s.spin + i * 2 * math.pi / _feathers)..sort((a, b) => math.sin(a).compareTo(math.sin(b)));
    final back = order.where((a) => math.sin(a) < 0).toList();
    final front = order.where((a) => math.sin(a) >= 0).toList();
    void feather(double a) {
      final depth = math.sin(a); // -1 back … 1 front
      final light = (.5 + .5 * math.cos(a - 2.4)).clamp(0.0, 1.0);
      final shade = (.55 + .25 * (depth + 1) / 2 + .2 * light).clamp(0.0, 1.0);
      const dB = .12, dT = math.pi / _feathers * .98;
      final b1 = ring(0, baseR, a - dB), b2 = ring(0, baseR, a + dB);
      final t1 = ring(rimY, rimR, a - dT), t2 = ring(rimY, rimR, a + dT);
      final tip = ring(rimY - L * .05, rimR * 1.02, a);
      final path = Path()
        ..moveTo(b1.dx, b1.dy)
        ..lineTo(t1.dx, t1.dy)
        ..quadraticBezierTo(tip.dx, tip.dy, t2.dx, t2.dy)
        ..lineTo(b2.dx, b2.dy)
        ..close();
      final fill = Color.lerp(const Color(0xFFAEB4C8), Colors.white, shade)!;
      canvas.drawPath(path, Paint()..color = fill.withValues(alpha: opacity * (depth < 0 ? .92 : .97)));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = L * .006
          ..color = AppColors.ink900.withValues(alpha: .14 * opacity),
      );
      final shaftTop = ring(rimY - L * .02, rimR, a);
      canvas.drawLine(
        ring(0, baseR * .8, a),
        shaftTop,
        Paint()
          ..strokeWidth = L * .008
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF9AA0B8).withValues(alpha: .55 * opacity),
      );
    }

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = L * .028
      ..strokeCap = StrokeCap.round
      ..color = AppColors.court600.withValues(alpha: opacity);
    Rect ringRect(double y) {
      final r = radiusAt(y) * 1.02;
      return Rect.fromCenter(center: Offset(0, y), width: 2 * r, height: 2 * r * e);
    }

    final ringYs = [rimY * .38, rimY * .54];
    for (final a in back) {
      feather(a);
    }
    for (final y in ringYs) {
      canvas.drawArc(ringRect(y), math.pi, math.pi, false, ringPaint..color = AppColors.court700.withValues(alpha: .8 * opacity));
    }
    for (final a in front) {
      feather(a);
    }
    for (final y in ringYs) {
      canvas.drawArc(ringRect(y), 0, math.pi, false, ringPaint..color = AppColors.court600.withValues(alpha: opacity));
    }

    // Cork: lime dome + white collar.
    final rc = L * .125;
    final corkC = Offset(0, rc * .45);
    canvas.drawCircle(
      corkC,
      rc,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.5),
          radius: .9,
          colors: [AppColors.lime200.withValues(alpha: opacity), AppColors.lime400.withValues(alpha: opacity), AppColors.lime600.withValues(alpha: opacity)],
          stops: const [0, .45, 1],
        ).createShader(Rect.fromCircle(center: corkC, radius: rc)),
    );
    final collar = Rect.fromCenter(center: Offset(0, -rc * .05), width: rc * 2.05, height: rc * .7);
    canvas.drawRRect(RRect.fromRectAndRadius(collar, Radius.circular(rc * .35)), Paint()..color = Colors.white.withValues(alpha: opacity));
    canvas.drawLine(
      Offset(-rc * .95, rc * .12),
      Offset(rc * .95, rc * .12),
      Paint()
        ..strokeWidth = L * .018
        ..strokeCap = StrokeCap.round
        ..color = AppColors.court600.withValues(alpha: opacity),
    );
    canvas.restore();
  }

  void _drawTrail(Canvas canvas, double L, double rimY, double rimR, double opacity) {
    for (var i = 0; i < 6; i++) {
      final x = (i - 2.5) / 2.5 * rimR * .85 + math.sin(s.t * .4 + i) * L * .02;
      final y0 = rimY - L * .12;
      final len = L * (.35 + .25 * ((i * 37) % 5) / 5);
      final rect = Rect.fromPoints(Offset(x, y0), Offset(x, y0 - len));
      canvas.drawLine(
        Offset(x, y0),
        Offset(x, y0 - len),
        Paint()
          ..strokeWidth = L * .012
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [(i.isEven ? AppColors.lime400 : Colors.white).withValues(alpha: .35 * opacity), Colors.transparent],
          ).createShader(rect.inflate(1)),
      );
    }
  }

  @override
  bool shouldRepaint(_ShuttlePainter old) => old.s != s || old.trail != trail;
}
