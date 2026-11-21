// Scanner visuals: simulated camera backdrop (blurred court, hand-held sway) and the viewfinder frame
// (dimmed surround, lime corners that breathe, running laser, lock tick). No camera package (yet).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Blurred green court seen "through the camera" — stands in for the camera preview.
class FakeCameraBackdrop extends StatefulWidget {
  const FakeCameraBackdrop({super.key, this.bright = false});
  final bool bright;
  @override
  State<FakeCameraBackdrop> createState() => _FakeCameraBackdropState();
}

class _FakeCameraBackdropState extends State<FakeCameraBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sway.stop();
    } else if (!_sway.isAnimating) {
      _sway.repeat();
    }
  }

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          AnimatedBuilder(
            animation: _sway,
            builder: (_, child) {
              final a = _sway.value * 2 * math.pi;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.translationValues(6 * math.sin(a), -4 * math.sin(2 * a) + 3 * math.cos(a), 0)..rotateZ(.006 * math.sin(a)),
                child: child,
              );
            },
            child: Transform.scale(
              scale: 1.24,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: const CustomPaint(painter: _CourtFloorPainter()),
              ),
            ),
          ),
          Positioned(
            top: -60,
            right: -40,
            width: 220,
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [const Color(0xFFFFF7C8).withValues(alpha: .55), Colors.transparent], stops: const [0, .65]),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -.2), radius: 1.1, colors: [Colors.transparent, Color(0xA6000000)], stops: [.4, 1]),
            ),
          ),
          AnimatedOpacity(
            duration: AppMotion.base,
            opacity: widget.bright ? 1 : 0,
            child: const ColoredBox(color: Color(0x26FFFFFF)),
          ),
        ]),
      );
}

class _CourtFloorPainter extends CustomPainter {
  const _CourtFloorPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -.4),
          radius: .9,
          colors: [Color(0xFF2E7D5B), Color(0xFF1C5A43), Color(0xFF0E2E26)],
          stops: [0, .55, 1],
        ).createShader(r),
    );
    final w = size.width, h = size.height;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .5)
      ..strokeWidth = 4;
    canvas.drawLine(Offset(w * .19, 0), Offset(w * .19, h), line);
    canvas.drawLine(Offset(w * .81, 0), Offset(w * .81, h), line);
    canvas.drawLine(Offset(0, h * .52), Offset(w, h * .52), line);
    canvas.drawLine(Offset(0, h * .225), Offset(w, h * .225), line..color = Colors.white.withValues(alpha: .4));
    canvas.drawLine(Offset(0, h * .775), Offset(w, h * .775), line);
    canvas.drawLine(Offset(w * .5, 0), Offset(w * .5, h), line..color = Colors.white.withValues(alpha: .45));
    // net
    final net = Paint()
      ..color = Colors.white.withValues(alpha: .3)
      ..strokeWidth = 2;
    for (var x = -w * .1; x < w * 1.1; x += 9) {
      canvas.drawLine(Offset(x, h * .44), Offset(x, h * .44 + 34), net);
    }
    canvas.drawRect(Rect.fromLTWH(-w * .1, h * .44, w * 1.2, 3), Paint()..color = Colors.white.withValues(alpha: .65));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Viewfinder: dims everything outside a rounded square of [size] centred in the parent.
class ScanFrame extends StatefulWidget {
  const ScanFrame({super.key, required this.size, required this.locked, required this.error, this.child});
  final double size;
  final bool locked;
  final bool error;
  final Widget? child; // drawn below the dim layer (e.g. the simulated QR)

  @override
  State<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<ScanFrame> with TickerProviderStateMixin {
  late final AnimationController _laser = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150)); // 2.3s down+up
  late final AnimationController _breathe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _laser.stop();
      _breathe.stop();
    } else {
      if (!_laser.isAnimating) _laser.repeat(reverse: true);
      if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _laser.dispose();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: widget.size),
        duration: 550.ms,
        curve: AppMotion.spring,
        builder: (context, fs, _) => TweenAnimationBuilder<double>(
          tween: Tween(end: widget.locked ? 1 : 0),
          duration: 450.ms,
          curve: AppMotion.easeOut,
          builder: (context, lock, _) {
            final radius = 30 - 8 * lock;
            return Stack(fit: StackFit.expand, children: [
              if (widget.child != null) Center(child: widget.child),
              IgnorePointer(child: CustomPaint(painter: _DimPainter(fs, radius, .5 + .12 * lock, lock))),
              Center(
                child: SizedBox(
                  width: fs,
                  height: fs,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _breathe,
                        builder: (_, _) => CustomPaint(
                          painter: _CornersPainter(
                            radius: radius,
                            arm: 46 - 12 * lock,
                            scale: widget.locked ? 1 : 1 - .06 * Curves.easeInOut.transform(_breathe.value),
                            color: widget.error ? AppColors.coral500 : AppColors.lime400,
                          ),
                        ),
                      ),
                    ),
                    if (lock < 1)
                      AnimatedBuilder(
                        animation: _laser,
                        builder: (_, _) => Positioned(
                          left: 16,
                          right: 16,
                          // CSS .laser: the 3px line sits at top 12px and travels fs-30 (glow ::after extends 60px above it).
                          top: 12 - 60 + const Cubic(.45, 0, .55, 1).transform(_laser.value) * (fs - 30),
                          child: Opacity(opacity: 1 - lock, child: const _Laser()),
                        ),
                      ),
                    Center(
                      child: AnimatedScale(
                        scale: widget.locked ? 1 : 0,
                        duration: 600.ms,
                        curve: widget.locked ? const Interval(.4, 1, curve: AppMotion.spring) : Curves.easeOut,
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.lime400,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: AppColors.lime400.withValues(alpha: .25), spreadRadius: 10),
                              const BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 10)),
                            ],
                          ),
                          child: const Icon(Symbols.check_rounded, size: 46, fill: 1, weight: 800, color: AppColors.ink900),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]);
          },
        ),
      );
}

class _Laser extends StatelessWidget {
  const _Laser();
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 63,
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Container(
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [AppColors.lime400.withValues(alpha: .18), Colors.transparent]),
            ),
          ),
          Container(
            height: 3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: const LinearGradient(colors: [Colors.transparent, AppColors.lime400, Colors.transparent]),
              boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .55), blurRadius: 16, spreadRadius: 4)],
            ),
          ),
        ]),
      );
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.fs, this.radius, this.alpha, this.lock);
  final double fs, radius, alpha, lock;
  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(Rect.fromCenter(center: size.center(Offset.zero), width: fs, height: fs), Radius.circular(radius));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hole);
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: alpha));
    if (lock > 0) {
      canvas.drawRRect(hole, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.lime400.withValues(alpha: .5 * lock));
      canvas.drawRRect(hole, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 20)
        ..color = AppColors.lime400.withValues(alpha: .35 * lock));
    }
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.fs != fs || old.radius != radius || old.alpha != alpha || old.lock != lock;
}

class _CornersPainter extends CustomPainter {
  _CornersPainter({required this.radius, required this.arm, required this.scale, required this.color});
  final double radius, arm, scale;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final glow = Paint()
      ..color = color.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final w = size.width, h = size.height;
    final r = math.min(radius, arm - 4);
    final a = arm * scale;
    // Each corner path drawn in local coordinates and placed at its corner, shrinking towards the centre.
    void corner(Offset origin, double sx, double sy) {
      final path = Path()
        ..moveTo(0, a)
        ..lineTo(0, r)
        ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
        ..lineTo(a, 0);
      final m = Matrix4.identity()
        ..translateByDouble(origin.dx, origin.dy, 0, 1)
        ..scaleByDouble(sx, sy, 1, 1);
      final t = path.transform(m.storage);
      canvas.drawPath(t, glow);
      canvas.drawPath(t, p);
    }

    const o = -0.5;
    corner(const Offset(o, o), 1, 1);
    corner(Offset(w - o, o), -1, 1);
    corner(Offset(o, h - o), 1, -1);
    corner(Offset(w - o, h - o), -1, -1);
  }

  @override
  bool shouldRepaint(_CornersPainter old) => old.radius != radius || old.arm != arm || old.scale != scale || old.color != color;
}
