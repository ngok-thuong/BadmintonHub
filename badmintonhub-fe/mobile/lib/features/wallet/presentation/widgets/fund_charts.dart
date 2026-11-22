import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/fund_mock.dart';
import '../../../../l10n/l10n.dart';

/// 6-month income/expense bar chart. Bars grow one after another (90ms stagger, spring);
/// tapping a month selects it.
class CashflowChart extends StatefulWidget {
  const CashflowChart({super.key, required this.months, required this.selected, required this.onSelect});
  final List<FundMonth> months;
  final int selected;
  final ValueChanged<int> onSelect;

  /// Axis top used for [months] (exposed for tests).
  static double niceMaxOf(Iterable<FundMonth> months) => _BarsPainter.niceMax(months);

  @override
  State<CashflowChart> createState() => _CashflowChartState();
}

class _CashflowChartState extends State<CashflowChart> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) _c.value = 1;
    return AspectRatio(
      aspectRatio: 320 / 150,
      child: LayoutBuilder(
        builder: (context, box) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final gw = box.maxWidth * (296 / 320) / widget.months.length;
              final i = (d.localPosition.dx / gw).floor();
              if (i >= 0 && i < widget.months.length) widget.onSelect(i);
            },
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(
                size: Size(box.maxWidth, box.maxHeight),
                painter: _BarsPainter(months: widget.months, selected: widget.selected, t: _c.value),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.months, required this.selected, required this.t});
  final List<FundMonth> months;
  final int selected;
  final double t;

  /// Axis top: 2 × a 1/2/5·10ⁿ step that covers the biggest bar (4.000.000 for the CANON months).
  static double niceMax(Iterable<FundMonth> months) {
    final top = months.fold<int>(0, (m, x) => math.max(m, math.max(x.income, x.expense)));
    if (top <= 0) return 2000000;
    final half = top / 2;
    final mag = math.pow(10, (math.log(half) / math.ln10).floor()).toDouble();
    final step = [1, 2, 5, 10].map((k) => k * mag).firstWhere((v) => v >= half);
    return step * 2;
  }

  static String _axis(double v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(v % 1000000 == 0 ? 0 : 1)}tr' : '${(v / 1000).round()}k';

  @override
  void paint(Canvas canvas, Size size) {
    final max = niceMax(months);
    final s = size.width / 320; // viewBox scale
    final base = 122 * s, h = 104 * s, gw = 296 * s / months.length;
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    for (final v in [0.0, max / 2, max]) {
      final y = base - v / max * h;
      if (v == 0) {
        canvas.drawLine(Offset(0, y), Offset(300 * s, y), grid);
      } else {
        for (double x = 0; x < 300 * s; x += 7 * s) {
          canvas.drawLine(Offset(x, y), Offset(math.min(x + 3 * s, 300 * s), y), grid);
        }
        _text(canvas, _axis(v), Offset(320 * s, y - 6 * s), AppText.num(8.5 * s, color: AppColors.ink400, weight: FontWeight.w500), right: true);
      }
    }
    final spring = AppMotion.spring;
    final total = 1600.0;
    for (var i = 0; i < months.length; i++) {
      final m = months[i];
      final x = i * gw + gw / 2;
      if (i == selected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - 22 * s, 6 * s, 44 * s, base - 2 * s), Radius.circular(10 * s)),
          Paint()..color = AppColors.ink100,
        );
      }
      double grow(int delayMs) {
        final local = ((t * total - delayMs) / 900).clamp(0.0, 1.0);
        return spring.transform(local);
      }

      final hi = m.income / max * h * grow(i * 90);
      final ho = m.expense / max * h * grow(i * 90 + 60);
      // SVG rect rx=4 rounds all four corners; scaleY from the bottom edge (transform-origin 50% 100%).
      RRect bar(double left, double hh) => RRect.fromRectAndRadius(Rect.fromLTWH(left, base - hh, 13 * s, hh), Radius.circular(math.min(4 * s, hh.abs() / 2)));
      if (hi > 0) canvas.drawRRect(bar(x - 15 * s, hi), Paint()..color = AppColors.court600);
      if (ho > 0) canvas.drawRRect(bar(x + 2 * s, ho), Paint()..color = AppColors.coral500);
      _text(
        canvas,
        m.label,
        Offset(x, base + 6 * s),
        AppText.smallStrong.copyWith(fontSize: 10.5 * s, color: i == selected ? AppColors.ink900 : AppColors.muted),
        center: true,
      );
    }
  }

  void _text(Canvas c, String s, Offset at, TextStyle style, {bool right = false, bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = right ? at.dx - tp.width : (center ? at.dx - tp.width / 2 : at.dx);
    tp.paint(c, Offset(dx, at.dy));
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.t != t || old.selected != selected || !identical(old.months, months);
}

/// Expense-mix donut: segments draw in one after another (220ms stagger).
class ExpenseDonut extends StatelessWidget {
  const ExpenseDonut({super.key, required this.slices, this.size = 132});
  final List<ExpenseSlice> slices;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1900),
      builder: (_, t, child) => CustomPaint(painter: _DonutPainter(slices, t), child: child),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('1,64tr', style: AppText.num(17)),
            Text(context.l10n.fundTotalSpent, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.t);
  final List<ExpenseSlice> slices;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .12;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width * .4);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.ink100,
    );
    const total = 1900.0;
    var acc = 0.0;
    for (var i = 0; i < slices.length; i++) {
      final p = slices[i].percent.toDouble();
      final local = ((t * total - i * 220) / 1100).clamp(0.0, 1.0);
      final len = (p - 1.4) * AppMotion.easeOut.transform(local);
      if (len > 0) {
        canvas.drawArc(
          rect,
          -math.pi / 2 + acc / 100 * math.pi * 2,
          len / 100 * math.pi * 2,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = Color(slices[i].colorValue),
        );
      }
      acc += p;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.t != t;
}

/// Available / held split bar in the balance hero (widths animate, held starts 0.5s later).
class FundSplitBar extends StatelessWidget {
  const FundSplitBar({super.key, required this.available, required this.held});
  final int available;
  final int held;

  @override
  Widget build(BuildContext context) {
    final total = available + held;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: 8,
        color: Colors.white.withValues(alpha: .1),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1700),
          builder: (_, t, _) {
            final a = AppMotion.easeOut.transform((t * 1700 / 1200).clamp(0, 1));
            final b = AppMotion.easeOut.transform(((t * 1700 - 500) / 1200).clamp(0, 1));
            return LayoutBuilder(
              builder: (_, c) {
                final w = c.maxWidth - 3;
                return Row(
                  children: [
                    Container(
                      width: w * available / total * a,
                      decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99)),
                    ),
                    const SizedBox(width: 3),
                    Container(
                      width: w * held / total * b,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment(-.7, -.2),
                          colors: [AppColors.gold400, AppColors.gold400, Color(0xFFE8AE1C), Color(0xFFE8AE1C)],
                          stops: [0, .5, .5, 1],
                          tileMode: TileMode.repeated,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
