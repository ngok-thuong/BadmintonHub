import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/profile_mock.dart';

/// Lime progress ring around the avatar (`.ring-wrap`): r=50/112, stroke 8, lime glow; draws in to [value]
/// over 1.8s after a .35s delay (stroke-dashoffset transition), with a static "79%" tip chip bottom-right.
class EloRing extends StatelessWidget {
  const EloRing({super.key, required this.value, required this.child, this.size = 112, this.stroke = 8, this.radius = 50, this.showTip = true});
  final double value;
  final Widget child;
  final double size, stroke, radius;
  final bool showTip;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: context.l10n.profileRankProgressSemantics(fmtPercent(value)),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: reduced ? Duration.zero : const Duration(milliseconds: 2150),
              curve: const Interval(350 / 2150, 1, curve: AppMotion.easeOut),
              builder: (_, v, _) => CustomPaint(painter: _RingPainter(v, stroke, radius / size)),
            ),
          ),
          child,
          if (showTip) Positioned(right: -4, bottom: 6, child: RallyChip(label: fmtPercent(value), tone: ChipTone.lime)),
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.rk);
  final double v, stroke, rk;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * rk;
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = Colors.white.withValues(alpha: .1));
    if (v <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r);
    // filter: drop-shadow(0 0 6px rgba(212,255,58,.6))
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.lime400.withValues(alpha: .6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, p..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

/// Maps an Elo series to [EloLineChart] coordinates: lowest value at y=118, highest at y=30 (a flat series
/// sits at 70), plus the y of a tier threshold when it is close enough to fit above the line.
class EloChartScale {
  EloChartScale(List<int> series)
    : _lo = series.reduce(math.min),
      _hi = series.reduce(math.max),
      points = [] {
    final v = series.length < 2 ? [series.first, series.first] : series;
    points.addAll([for (final e in v) y(e)]);
  }
  final int _lo, _hi;
  final List<double> points;

  double y(int elo) => _hi == _lo ? 70 : 118 - (elo - _lo) * 88 / (_hi - _lo);

  /// Null when [elo] would fall off the top of the chart (or the series is flat).
  double? tierY(int? elo) {
    if (elo == null || _hi == _lo) return null;
    final v = y(elo);
    return v >= 12 && v <= 118 ? v : null;
  }
}

/// Elo line chart (viewBox 320×140): gold tier line, gradient fill, line draws in over 1.6s.
class EloLineChart extends StatelessWidget {
  const EloLineChart({super.key, required this.points, this.tierLabel, this.tierY, this.height = 144});

  /// y of each point in the 320×140 viewBox (at least two); see [EloChartScale].
  final List<double> points;

  /// Dashed gold line of the next tier; left out when either is null (out of the chart's range).
  final String? tierLabel;
  final double? tierY;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          // #pf-line: stroke-dashoffset 1.6s cubic(.16,1,.3,1) .2s
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1800),
          curve: const Interval(200 / 1800, 1, curve: AppMotion.easeOut),
          builder: (_, t, _) => ClipRect(child: CustomPaint(painter: _EloPainter(points, t, tierLabel, tierY))),
        ),
      );
}

class _EloPainter extends CustomPainter {
  _EloPainter(this.pts, this.t, this.tierLabel, this.tierY);
  final List<double> pts;
  final double t;
  final String? tierLabel;
  final double? tierY;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 320, sy = size.height / 140;
    final grid = Paint()..color = AppColors.ink100;
    for (final y in [35.0, 70, 105]) {
      canvas.drawLine(Offset(0, y * sy), Offset(size.width, y * sy), grid);
    }
    final tierY = this.tierY, tierLabel = this.tierLabel;
    if (tierY != null && tierLabel != null) {
      final gold = Paint()
        ..color = AppColors.gold400
        ..strokeWidth = 1.5;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, tierY * sy), Offset(x + 4, tierY * sy), gold);
      }
      final tp = TextPainter(text: TextSpan(text: tierLabel, style: AppText.smallStrong.copyWith(fontSize: 9, height: 1, fontWeight: FontWeight.w700, color: AppColors.goldText)), textDirection: TextDirection.ltr)..layout();
      // SVG <text y=10> is the baseline; the label sits just above the line.
      tp.paint(canvas, Offset(4 * sx, (tierY - 4) * sy - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    }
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
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court600.withValues(alpha: .22), AppColors.court600.withValues(alpha: 0)]).createShader(Offset.zero & size));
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
    // end dot: r=5, lime fill, 2px ink stroke (half clipped by the svg edge, like the prototype)
    final last = Rect.fromCenter(center: p(pts.length - 1), width: 10 * sx, height: 10 * sy);
    canvas.drawOval(last, Paint()..color = AppColors.lime400);
    canvas.drawOval(last, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.ink900);
  }

  @override
  bool shouldRepaint(_EloPainter old) => old.t != t || old.pts != pts || old.tierY != tierY || old.tierLabel != tierLabel;
}

/// `.section-head` with custom title size (`h2.!text-[15px]`) and icon colour/fill (e.g. gold filled
/// military_tech). Core SectionHeader always uses a 17px title and an outlined court-blue icon.
class SectionHead extends StatelessWidget {
  const SectionHead({super.key, required this.title, this.icon, this.iconColor = AppColors.court600, this.iconFill = false, this.size = 17, this.subtitle, this.trailing, this.linkLabel, this.onLink});
  final String title;
  final IconData? icon;
  final Color iconColor;
  final bool iconFill;
  final double size;
  final String? subtitle;
  final Widget? trailing;
  final String? linkLabel;
  final VoidCallback? onLink;
  @override
  Widget build(BuildContext context) {
    final head = Row(children: [
      if (icon != null) ...[Icon(icon, size: 20, fill: iconFill ? 1 : 0, color: iconColor), const SizedBox(width: 6)],
      Flexible(child: Text(title, style: AppText.section.copyWith(fontSize: size, height: 22 / 17))),
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: subtitle == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        Expanded(
          child: subtitle == null
              ? head
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head, const SizedBox(height: 2), Text(subtitle!, style: AppText.small)]),
        ),
        const SizedBox(width: 8),
        ?trailing,
        if (linkLabel != null)
          GestureDetector(
            onTap: onLink,
            child: Row(children: [
              Text(linkLabel!, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
              const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
            ]),
          ),
      ]),
    );
  }
}

IconData badgeIcon(String key) => switch (key) {
      'fire' => Symbols.local_fire_department_rounded,
      'calendar' => Symbols.calendar_month_rounded,
      'bolt' => Symbols.bolt_rounded,
      'premium' => Symbols.workspace_premium_rounded,
      'whistle' => Symbols.sports_rounded,
      _ => Symbols.lock_rounded,
    };

/// Badge card (`.badge-card`) that flips in 3D (rotateY 180°, .7s cubic(.34,1.3,.64,1)) on tap/Enter/Space.
/// Hover (not flipped) leans it: rotateY(-8°) rotateX(4°). Front = medal, back = ink description.
class FlipBadge extends StatefulWidget {
  const FlipBadge({super.key, required this.badge});
  final ProfileBadge badge;
  @override
  State<FlipBadge> createState() => _FlipBadgeState();
}

class _FlipBadgeState extends State<FlipBadge> {
  bool _flipped = false;
  bool _hover = false;
  static const _flipCurve = Cubic(.34, 1.3, .64, 1);

  void _flip() {
    HapticFeedback.selectionClick();
    setState(() => _flipped = !_flipped);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.badge;
    final lean = _hover && !_flipped;
    return Semantics(
      button: true,
      label: b.locked ? context.l10n.profileBadgeSemanticsLocked(b.title) : context.l10n.profileBadgeSemantics(b.title),
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        shortcuts: const {SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(), SingleActivator(LogicalKeyboardKey.space): ActivateIntent()},
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _flip())},
        child: GestureDetector(
          onTap: _flip,
          child: TweenAnimationBuilder<Offset>(
            // dx = flip progress (0..1), dy = hover lean (0..1)
            tween: Tween(end: Offset(_flipped ? 1 : 0, lean ? 1 : 0)),
            duration: const Duration(milliseconds: 700),
            curve: _flipCurve,
            builder: (_, v, _) {
              final angle = v.dx * math.pi - v.dy * 8 * math.pi / 180;
              final showBack = v.dx > .5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 700) // perspective: 700px
                  ..rotateY(angle)
                  ..rotateX(v.dy * 4 * math.pi / 180),
                child: showBack ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: _back(b)) : _front(b),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _shell(Widget child, {bool dark = false, bool locked = false}) => Container(
        height: 132,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: dark ? AppColors.ink900 : (locked ? AppColors.ink100 : AppColors.surface),
          borderRadius: BorderRadius.circular(18),
          boxShadow: dark || locked
              ? null
              : const [
                  BoxShadow(color: Color(0x0A0B1026), blurRadius: 2, offset: Offset(0, 1)),
                  BoxShadow(color: Color(0x240B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8)),
                ],
        ),
        child: child,
      );

  Widget _medal(ProfileBadge b) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: b.locked ? const Color(0xFFD6DAE6) : null,
          gradient: b.locked ? null : LinearGradient(begin: const Alignment(-.6, -1), end: const Alignment(.6, 1), colors: [for (final c in b.colors) Color(c)]),
          boxShadow: b.locked ? null : const [BoxShadow(color: Color(0x800B1026), blurRadius: 16, spreadRadius: -8, offset: Offset(0, 8))],
        ),
        child: Stack(alignment: Alignment.center, children: [
          if (!b.locked) ...[
            // box-shadow: inset 0 -4px 0 rgba(0,0,0,.12)
            Positioned.fill(child: CustomPaint(painter: _MedalInsetPainter())),
            // ::after — dashed ring at inset 4px
            Positioned.fill(child: Padding(padding: const EdgeInsets.all(4), child: CustomPaint(painter: _DashedCirclePainter()))),
          ],
          Icon(badgeIcon(b.icon), size: 28, weight: 600, fill: 1, color: b.locked ? const Color(0xFF9AA0B8) : Color(b.fg)),
        ]),
      );

  Widget _front(ProfileBadge b) => _shell(
        locked: b.locked,
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _medal(b),
          const SizedBox(height: 8),
          Text(b.title, textAlign: TextAlign.center, maxLines: 2, style: AppText.smallStrong.copyWith(fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w800, color: b.locked ? AppColors.muted : AppColors.text)),
          Text(b.sub, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 10.5)),
        ]),
      );

  Widget _back(ProfileBadge b) {
    final parts = b.back.split('{h}');
    return _shell(
      dark: true,
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(badgeIcon(b.icon), fill: b.locked ? 0 : 1, size: 24, color: Color(b.backIcon)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(style: AppText.small.copyWith(fontSize: 11.5, height: 15 / 11.5, color: Colors.white), children: [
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

class _MedalInsetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = size.center(Offset.zero);
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final inner = Path()..addOval(Rect.fromCircle(center: c.translate(0, -4), radius: r));
    canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), Paint()..color = const Color(0x1F000000));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashedCirclePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - .75;
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: .45);
    final n = (2 * math.pi * r / 6).floor(); // CSS dashed ≈ 3×width dash + gap
    final step = 2 * math.pi / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * step, step * .55, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
