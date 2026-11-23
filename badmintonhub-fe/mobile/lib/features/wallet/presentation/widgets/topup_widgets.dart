import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// VietQR card (`.qr-wrap`, 224px): real VietQR matrix drawn in the prototype style — rounded ink modules,
/// ringed finders with court-blue centres, a hole for the brand mark — plus the court-blue scan beam
/// (`@keyframes scan`, 2.4s alternate) and the blur-in redraw whenever the amount changes.
class VietQrBox extends StatelessWidget {
  const VietQrBox({super.key, required this.data, this.expired = false, this.size = 224});
  final String data;
  final bool expired;
  final double size;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final inner = size - 24;
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(color: AppColors.line, spreadRadius: 1),
            BoxShadow(color: Color(0x590B1026), blurRadius: 40, spreadRadius: -18, offset: Offset(0, 18)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: expired ? .15 : 1,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(data),
                    tween: Tween(begin: reduced ? 1 : 0, end: 1),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    builder: (_, t, child) => Opacity(
                      opacity: .2 + .8 * t,
                      child: t >= 1
                          ? child
                          : ImageFiltered(
                              imageFilter: ImageFilter.blur(sigmaX: 2 * (1 - t), sigmaY: 2 * (1 - t)),
                              child: child,
                            ),
                    ),
                    child: Semantics(
                      label: context.l10n.topupQrSemantics,
                      image: true,
                      child: CustomPaint(size: Size.square(inner), painter: _QrPainter(_matrix(data))),
                    ),
                  ),
                ),
              ),
              Center(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: const [BoxShadow(color: Colors.white, spreadRadius: 5)],
                  ),
                  child: const BrandMark(size: 44),
                ),
              ),
              if (!reduced && !expired)
                Positioned(
                  left: 6,
                  right: 6,
                  top: 0,
                  height: 46,
                  child: const _ScanBeam()
                      .animate(onPlay: (ctl) => ctl.repeat(reverse: true))
                      .moveY(begin: -30, end: 206, duration: 2400.ms, curve: const Cubic(.45, 0, .55, 1)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static final _cache = <String, List<List<bool>>>{};
  static List<List<bool>> _matrix(String data) => _cache.putIfAbsent(data, () {
    final code = QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.H);
    final img = QrImage(code);
    return [
      for (var y = 0; y < img.moduleCount; y++) [for (var x = 0; x < img.moduleCount; x++) img.isDark(y, x)],
    ];
  });
}

class _ScanBeam extends StatelessWidget {
  const _ScanBeam();
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.court600.withValues(alpha: 0), AppColors.court600.withValues(alpha: .18), AppColors.court600.withValues(alpha: 0)],
          stops: const [0, .75, 1],
        ),
        border: const Border(bottom: BorderSide(color: AppColors.court600, width: 2)),
        boxShadow: [BoxShadow(color: AppColors.court600.withValues(alpha: .6), blurRadius: 16, spreadRadius: -4, offset: const Offset(0, 6))],
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.m);
  final List<List<bool>> m;

  @override
  void paint(Canvas canvas, Size size) {
    final n = m.length;
    final u = size.width / n;
    final ink = Paint()..color = AppColors.ink900;
    bool finder(int x, int y) => (x < 8 && y < 8) || (x > n - 9 && y < 8) || (x < 8 && y > n - 9);
    final lo = (n / 2 - 4.5).floor(), hi = (n / 2 + 4.5).ceil() - 1; // centre hole under the brand mark
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!m[y][x] || finder(x, y) || (x >= lo && x <= hi && y >= lo && y <= hi)) continue;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * u, y * u, u * 1.02, u * 1.02), Radius.circular(u * .18)), ink);
      }
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u
      ..color = AppColors.ink900;
    final eye = Paint()..color = AppColors.court600;
    for (final (fx, fy) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH((fx + .5) * u, (fy + .5) * u, 6 * u, 6 * u), Radius.circular(1.6 * u)), ring);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH((fx + 2) * u, (fy + 2) * u, 3 * u, 3 * u), Radius.circular(.8 * u)), eye);
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => !identical(old.m, m);
}

/// Countdown ring (60px). `fraction` 1 → full, 0 → empty; turns coral in the last minute.
class CountdownRing extends StatelessWidget {
  const CountdownRing({super.key, required this.fraction, required this.warn});
  final double fraction;
  final bool warn;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 60,
    height: 60,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: fraction),
      duration: const Duration(seconds: 1),
      builder: (_, f, child) => CustomPaint(painter: _RingPainter(f, warn ? AppColors.coral500 : AppColors.court600), child: child),
      child: const Center(child: Icon(Symbols.timer_rounded, size: 18, color: AppColors.court600)),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.f, this.color);
  final double f;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width * 26 / 60);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = AppColors.ink100);
    if (f > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * f, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.f != f || old.color != color;
}

/// Success tick: lime ring draws, then the ink check stroke draws in.
class DrawnCheck extends StatelessWidget {
  const DrawnCheck({super.key, this.size = 92});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1100),
      builder: (_, t, _) => CustomPaint(painter: _CheckPainter(t)),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 64;
    final ring = AppMotion.easeOut.transform((t / .6).clamp(0, 1));
    final tick = AppMotion.easeOut.transform(((t - .45) / .55).clamp(0, 1));
    canvas.drawArc(
      Rect.fromCircle(center: Offset(32 * u, 32 * u), radius: 29 * u),
      -math.pi / 2,
      math.pi * 2 * ring,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * u
        ..color = AppColors.lime500,
    );
    final path = Path()
      ..moveTo(19 * u, 33.5 * u)
      ..lineTo(28 * u, 42 * u)
      ..lineTo(45 * u, 23 * u);
    final m = path.computeMetrics().first;
    if (tick > 0) {
      canvas.drawPath(
        m.extractPath(0, m.length * tick),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5 * u
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = AppColors.ink900,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}
