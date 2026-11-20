import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/profile_mock.dart';

/// Lime progress ring around the avatar, draws in to [value] (0..1) with a "79%" tip chip.
class EloRing extends StatelessWidget {
  const EloRing({super.key, required this.value, required this.child, this.size = 104});
  final double value;
  final Widget child;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Tiến độ lên hạng tiếp theo: ${fmtPercent(value)}',
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1400),
            curve: AppMotion.easeOut,
            builder: (_, v, _) => Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Positioned.fill(child: CustomPaint(painter: _RingPainter(v))),
              child,
              Positioned(bottom: -6, child: RallyChip(label: fmtPercent(v), tone: ChipTone.lime)),
            ]),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 4;
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = Colors.white.withValues(alpha: .1));
    if (v > 0) canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi * 2 * v, false, p..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

/// 2D shuttlecock (replaces the 3D one): floats gently, tap = smash (dives, spins, bounces back).
class SmashShuttle extends StatefulWidget {
  const SmashShuttle({super.key, this.size = 112});
  final double size;
  @override
  State<SmashShuttle> createState() => _SmashShuttleState();
}

class _SmashShuttleState extends State<SmashShuttle> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _smash = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    _smash.dispose();
    super.dispose();
  }

  void _hit() {
    HapticFeedback.lightImpact();
    _smash.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Quả cầu, chạm để smash',
        child: GestureDetector(
          onTap: _hit,
          child: AnimatedBuilder(
            animation: Listenable.merge([_float, _smash]),
            builder: (_, _) {
              final f = Curves.easeInOut.transform(_float.value);
              final s = _smash.value;
              // smash: quick dive down-left (0..0.35), then spring back
              final dive = s < .35 ? Curves.easeIn.transform(s / .35) : 1 - AppMotion.spring.transform(((s - .35) / .65).clamp(0, 1));
              final dx = -26 * dive, dy = -4 + 8 * f + 34 * dive;
              final angle = -.35 + .06 * f + (s > 0 && s < 1 ? math.pi * 2 * Curves.easeOut.transform(s) : 0);
              return SizedBox(
                width: widget.size,
                height: widget.size,
                child: Stack(clipBehavior: Clip.none, children: [
                  if (s > 0 && s < .5)
                    Positioned.fill(child: CustomPaint(painter: _TrailPainter(1 - s * 2))),
                  Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(angle: angle, child: CustomPaint(size: Size.square(widget.size), painter: const _ShuttlePainter())),
                  ),
                ]),
              );
            },
          ),
        ),
      );
}

class _ShuttlePainter extends CustomPainter {
  const _ShuttlePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100;
    // feathers (skirt)
    final skirt = Path()
      ..moveTo(38 * u, 62 * u)
      ..lineTo(20 * u, 14 * u)
      ..quadraticBezierTo(50 * u, 4 * u, 80 * u, 14 * u)
      ..lineTo(62 * u, 62 * u)
      ..close();
    canvas.drawPath(skirt, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFDDE3F2)]).createShader(Offset.zero & size));
    final rib = Paint()
      ..color = AppColors.ink300
      ..strokeWidth = 1.4 * u
      ..style = PaintingStyle.stroke;
    for (final x in [28.0, 39, 50, 61, 72]) {
      canvas.drawLine(Offset(x * u, 11 * u), Offset((44 + (x - 50) * .25) * u, 62 * u), rib);
    }
    // court-blue band
    canvas.drawLine(Offset(28 * u, 34 * u), Offset(72 * u, 34 * u), Paint()
      ..color = AppColors.court600
      ..strokeWidth = 3.4 * u
      ..strokeCap = StrokeCap.round);
    canvas.drawLine(Offset(36 * u, 56 * u), Offset(64 * u, 56 * u), Paint()
      ..color = AppColors.court400
      ..strokeWidth = 2.4 * u
      ..strokeCap = StrokeCap.round);
    // cork (lime base)
    final cork = Rect.fromCenter(center: Offset(50 * u, 72 * u), width: 30 * u, height: 26 * u);
    canvas.drawOval(cork, Paint()..shader = const RadialGradient(center: Alignment(-.3, -.4), colors: [AppColors.lime200, AppColors.lime400, AppColors.lime600]).createShader(cork));
    canvas.drawRect(Rect.fromLTWH(36 * u, 60 * u, 28 * u, 4 * u), Paint()..color = Colors.white.withValues(alpha: .9));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.a);
  final double a;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      p.color = AppColors.lime400.withValues(alpha: a * (.7 - i * .2));
      final o = i * 10.0;
      canvas.drawLine(Offset(size.width * .7 + o, size.height * .1 + o * .4), Offset(size.width * .35 + o, size.height * .55 + o * .4), p);
    }
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.a != a;
}

/// Elo line chart (viewBox 320×140): gold tier line, gradient fill, line draws in over 1.6s.
class EloLineChart extends StatelessWidget {
  const EloLineChart({super.key, required this.points, this.tierLabel = 'Vàng I · 1.434', this.tierY = 14, this.height = 144});
  final List<double> points;
  final String tierLabel;
  final double tierY;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1800),
          curve: AppMotion.easeOut,
          builder: (_, t, _) => CustomPaint(painter: _EloPainter(points, t, tierLabel, tierY)),
        ),
      );
}

class _EloPainter extends CustomPainter {
  _EloPainter(this.pts, this.t, this.tierLabel, this.tierY);
  final List<double> pts;
  final double t;
  final String tierLabel;
  final double tierY;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 320, sy = size.height / 140;
    final grid = Paint()..color = AppColors.ink100;
    for (final y in [35.0, 70, 105]) {
      canvas.drawLine(Offset(0, y * sy), Offset(size.width, y * sy), grid);
    }
    final gold = Paint()
      ..color = AppColors.gold400
      ..strokeWidth = 1.5;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, tierY * sy), Offset(x + 4, tierY * sy), gold);
    }
    final tp = TextPainter(text: TextSpan(text: tierLabel, style: AppText.smallStrong.copyWith(fontSize: 9, color: AppColors.goldText)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, Offset(4, tierY * sy - tp.height - 1));
    final dx = 320 / (pts.length - 1);
    Offset p(int i) => Offset(i * dx * sx, pts[i] * sy);
    final line = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < pts.length; i++) {
      line.lineTo(p(i).dx, p(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court600.withValues(alpha: .22 * t), AppColors.court600.withValues(alpha: 0)]).createShader(Offset.zero & size));
    final m = line.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..color = AppColors.court600
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (t > .97) {
      final last = p(pts.length - 1) - const Offset(5, 0);
      canvas.drawCircle(last, 6, Paint()..color = AppColors.ink900);
      canvas.drawCircle(last, 4, Paint()..color = AppColors.lime400);
    }
  }

  @override
  bool shouldRepaint(_EloPainter old) => old.t != t;
}

IconData badgeIcon(String key) => switch (key) {
      'fire' => Symbols.local_fire_department_rounded,
      'calendar' => Symbols.calendar_month_rounded,
      'bolt' => Symbols.bolt_rounded,
      'premium' => Symbols.workspace_premium_rounded,
      'whistle' => Symbols.sports_rounded,
      _ => Symbols.lock_rounded,
    };

/// Badge card that flips in 3D (rotateY) on tap: front = medal, back = ink description.
class FlipBadge extends StatefulWidget {
  const FlipBadge({super.key, required this.badge});
  final ProfileBadge badge;
  @override
  State<FlipBadge> createState() => _FlipBadgeState();
}

class _FlipBadgeState extends State<FlipBadge> {
  bool _flipped = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.badge;
    return Semantics(
      button: true,
      label: 'Huy hiệu ${b.title}${b.locked ? ' (chưa mở)' : ''}',
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _flipped = !_flipped);
        },
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _flipped ? 1 : 0),
          duration: const Duration(milliseconds: 650),
          curve: AppMotion.spring,
          builder: (_, v, _) {
            final angle = v * math.pi;
            final showBack = angle > math.pi / 2;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0015)
                ..rotateY(angle),
              child: showBack ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: _back(b)) : _front(b),
            );
          },
        ),
      ),
    );
  }

  Widget _shell(Widget child, {bool dark = false}) => Container(
        height: 132,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: dark ? AppColors.ink900 : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.card,
        ),
        child: child,
      );

  Widget _front(ProfileBadge b) => _shell(Opacity(
        opacity: b.locked ? .7 : 1,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [for (final c in b.colors) Color(c)]),
              boxShadow: b.locked ? null : [BoxShadow(color: Color(b.colors.last).withValues(alpha: .45), blurRadius: 14, spreadRadius: -4, offset: const Offset(0, 6))],
            ),
            child: Icon(badgeIcon(b.icon), color: Color(b.fg), size: 24),
          ),
          const SizedBox(height: 8),
          Text(b.title, textAlign: TextAlign.center, maxLines: 2, style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w800, color: b.locked ? AppColors.muted : AppColors.text)),
          Text(b.sub, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 10.5)),
        ]),
      ));

  Widget _back(ProfileBadge b) {
    final parts = b.back.split('{h}');
    return _shell(
      dark: true,
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(badgeIcon(b.icon), fill: b.locked ? 0 : 1, size: 20, color: b.locked ? Colors.white54 : Color(b.colors.last == 0xFF0B1026 ? 0xFFD4FF3A : b.colors.last)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(style: AppText.small.copyWith(fontSize: 10.5, height: 1.35, color: Colors.white.withValues(alpha: .82)), children: [
            TextSpan(text: parts.first),
            TextSpan(text: b.highlight, style: const TextStyle(color: AppColors.lime400, fontWeight: FontWeight.w700)),
            if (parts.length > 1) TextSpan(text: parts[1]),
          ]),
          textAlign: TextAlign.center,
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
        ),
      ]),
    );
  }
}
