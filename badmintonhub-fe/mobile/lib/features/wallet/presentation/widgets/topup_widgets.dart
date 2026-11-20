import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/ui/ui.dart';

/// VietQR card (`.qr-wrap`): ink modules on white, brand mark in the centre, lime scan beam sweeping up and down.
class VietQrBox extends StatelessWidget {
  const VietQrBox({super.key, required this.data, this.expired = false, this.size = 232});
  final String data;
  final bool expired;
  final double size;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final qr = QrImageView(
      key: ValueKey(data),
      data: data,
      size: size - 24,
      padding: EdgeInsets.zero,
      errorCorrectionLevel: QrErrorCorrectLevel.H,
      backgroundColor: Colors.white,
      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.ink900),
      dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.ink900),
      semanticsLabel: 'Mã VietQR nạp quỹ',
    );
    return Center(
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.line, width: 1.5),
          boxShadow: AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(alignment: Alignment.center, children: [
            AnimatedOpacity(
              duration: AppMotion.base,
              opacity: expired ? .15 : 1,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: AppMotion.spring)), child: c)),
                child: qr,
              ),
            ),
            Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), boxShadow: const [BoxShadow(color: Colors.white, spreadRadius: 5)]),
              child: const BrandMark(size: 44),
            ),
            if (!reduced && !expired)
              Positioned.fill(
                child: const SizedBox.expand()
                      .animate(onPlay: (ctl) => ctl.repeat(reverse: true))
                      .custom(
                        duration: 2200.ms,
                        curve: Curves.easeInOut,
                        builder: (_, v, _) => Align(
                          alignment: Alignment(0, -1 + 2 * v),
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [AppColors.lime400.withValues(alpha: 0), AppColors.lime400, AppColors.lime400.withValues(alpha: 0)]),
                              boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .7), blurRadius: 12, spreadRadius: 1)],
                            ),
                          ),
                        ),
                      ),
              ),
          ]),
        ),
      ),
    );
  }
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
          duration: const Duration(milliseconds: 900),
          builder: (_, f, child) => CustomPaint(painter: _RingPainter(f, warn ? AppColors.coral500 : AppColors.court600), child: child),
          child: Center(child: Icon(Symbols.timer_rounded, size: 18, color: warn ? AppColors.coral500 : AppColors.court600)),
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
