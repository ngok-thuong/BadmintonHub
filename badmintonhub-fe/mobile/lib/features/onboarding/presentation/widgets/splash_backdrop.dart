// Splash stage backdrop: court-blue/lime glows, perspective court floor (scrolling lines), net, orbit ring.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

class SplashBackdrop extends StatefulWidget {
  const SplashBackdrop({super.key});
  @override
  State<SplashBackdrop> createState() => _SplashBackdropState();
}

class _SplashBackdropState extends State<SplashBackdrop> with TickerProviderStateMixin {
  late final AnimationController _floor = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final AnimationController _orbit = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _floor.stop();
      _orbit.stop();
    } else {
      if (!_floor.isAnimating) _floor.repeat();
      if (!_orbit.isAnimating) _orbit.repeat();
    }
  }

  @override
  void dispose() {
    _floor.dispose();
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        return Stack(clipBehavior: Clip.hardEdge, children: [
          // Glows
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.ink950,
                gradient: RadialGradient(center: const Alignment(0, -.42), radius: .85, colors: [AppColors.court600.withValues(alpha: .55), AppColors.ink950.withValues(alpha: 0)], stops: const [0, .7]),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: const Alignment(0, .72), radius: .7, colors: [AppColors.lime400.withValues(alpha: .18), Colors.transparent], stops: const [0, .7]),
              ),
            ),
          ),
          // 3D court floor
          Positioned(
            left: -w * .4,
            right: -w * .4,
            bottom: -h * .08,
            height: h * .62,
            child: IgnorePointer(
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 520)
                  ..rotateX(-64 * math.pi / 180),
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black, Colors.black, Colors.transparent],
                    stops: [0, .3, .92],
                  ).createShader(r),
                  child: CustomPaint(painter: _FloorPainter(_floor), size: Size.infinite),
                ),
              ),
            ),
          ),
          // Net
          Positioned(
            left: w * .06,
            right: w * .06,
            bottom: h * .31,
            height: 54,
            child: IgnorePointer(
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 500)
                  ..rotateX(-8 * math.pi / 180),
                child: const CustomPaint(painter: _NetPainter()),
              ),
            ).animate(delay: 500.ms).fadeIn(duration: 800.ms),
          ),
          // Orbit ring
          Positioned(
            left: w / 2 - 150,
            top: h * .38 - 150,
            width: 300,
            height: 300,
            child: IgnorePointer(child: RotationTransition(turns: _orbit, child: const CustomPaint(painter: _OrbitPainter()))),
          ),
        ]);
      });
}

class _FloorPainter extends CustomPainter {
  _FloorPainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .32)
      ..strokeWidth = 2;
    final step = h * .25;
    for (var i = -1; i <= 4; i++) {
      final y = i * step + anim.value * step;
      if (y < 0 || y > h) continue;
      canvas.drawLine(Offset(0, y), Offset(w, y), line);
    }
    for (var i = 0; i <= 4; i++) {
      canvas.drawLine(Offset(w * i * .25, 0), Offset(w * i * .25, h), line);
    }
    // Lime centre line with glow
    canvas.drawLine(
      Offset(w / 2, 0),
      Offset(w / 2, h),
      Paint()
        ..color = AppColors.lime400.withValues(alpha: .8)
        ..strokeWidth = 10
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawLine(Offset(w / 2, 0), Offset(w / 2, h), Paint()
      ..color = AppColors.lime400.withValues(alpha: .75)
      ..strokeWidth = 3);
    // Dashed short-service band
    final dash = Paint()..color = Colors.white.withValues(alpha: .55);
    for (var x = w * .12; x < w * .88; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, h * .46, 2, 10), dash);
    }
    canvas.drawLine(Offset(w * .12, h * .46 - 40), Offset(w * .88, h * .46 - 40), Paint()
      ..color = Colors.white.withValues(alpha: .1)
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_FloorPainter old) => false;
}

class _NetPainter extends CustomPainter {
  const _NetPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    final mesh = Paint()
      ..color = Colors.white.withValues(alpha: .18)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), mesh);
    }
    for (var y = 0.0; y < size.height; y += 9) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), mesh);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 3), Paint()..color = Colors.white.withValues(alpha: .85));
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black, Colors.transparent]).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final dash = Paint()
      ..color = AppColors.lime400.withValues(alpha: .25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const n = 90;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n, false, dash);
    }
    final dot = Offset(c.dx, c.dy - r);
    canvas.drawCircle(dot, 9, Paint()
      ..color = AppColors.lime400.withValues(alpha: .6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawCircle(dot, 5, Paint()..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
