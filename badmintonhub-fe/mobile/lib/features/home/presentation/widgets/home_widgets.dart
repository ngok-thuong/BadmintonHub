// Home-only helpers that mirror prototype behaviours not covered by core/ui:
//   WhenVisible     ← IntersectionObserver (start an effect the first time the widget scrolls into view)
//   LiveCountdown   ← home.html inline script: "Còn HH:MM:SS" to 19:30, ticking every second
//   DashedAddAvatar ← dashed lime "+" slot at the end of the tonight avatar stack
//   EloSparkline    ← SVG path with stroke-dashoffset draw (1.6s, ease-out, .2s delay) once visible
import 'package:flutter/foundation.dart' show listEquals;
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// Builds [builder] with `visible = false` until the widget's top edge enters the viewport (−6% bottom margin, like
/// the prototype's reveal observer), then `true` forever.
class WhenVisible extends StatefulWidget {
  const WhenVisible({super.key, required this.builder});
  final Widget Function(BuildContext context, bool visible) builder;
  @override
  State<WhenVisible> createState() => _WhenVisibleState();
}

class _WhenVisibleState extends State<WhenVisible> {
  bool _visible = false;
  ScrollPosition? _pos;
  Timer? _poll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pos?.removeListener(_check);
    _pos = Scrollable.maybeOf(context)?.position;
    _pos?.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    // Layout/MediaQuery can still be settling on the first frames (route transition, web boot), so keep probing
    // briefly instead of relying on a single post-frame check.
    _poll ??= Timer.periodic(const Duration(milliseconds: 150), (t) {
      if (_visible || !mounted || t.tick > 40) {
        t.cancel();
        return;
      }
      _check();
    });
  }

  void _check() {
    if (_visible || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final h = MediaQuery.sizeOf(context).height;
    if (top < h * .94 && top + box.size.height > 0) {
      setState(() => _visible = true);
      _pos?.removeListener(_check);
    }
  }

  @override
  void dispose() {
    _pos?.removeListener(_check);
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _visible);
}

/// `.reveal` that waits for the element to scroll into view (fade + 14px rise, 600/700ms ease-out).
class RevealOnVisible extends StatelessWidget {
  const RevealOnVisible({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;
  @override
  Widget build(BuildContext context) => WhenVisible(
        builder: (_, v) => v
            ? child
                .animate(delay: delay)
                .fadeIn(duration: 600.ms, curve: AppMotion.easeOut)
                .moveY(begin: 14, end: 0, duration: 700.ms, curve: AppMotion.easeOut)
            : Opacity(opacity: 0, child: child),
      );
}

/// Count-up that starts when visible (data-count). [format] turns the animated value into text.
class CountWhenVisible extends StatelessWidget {
  const CountWhenVisible({super.key, required this.value, required this.style, this.format});
  final num value;
  final TextStyle style;
  final String Function(double v)? format;
  @override
  Widget build(BuildContext context) => WhenVisible(
        builder: (_, v) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v ? value.toDouble() : 0),
          duration: AppMotion.count,
          curve: Curves.easeOutQuart,
          builder: (_, x, _) => Text(format?.call(x) ?? fmtInt(x), style: style),
        ),
      );
}

/// Glass chip with a live countdown to [start] ("Còn 02:14:09" → "Đang diễn ra" → "Đã kết thúc").
/// Either a time of day today (prototype) or absolute [startAt]/[endAt] (API sessions, possibly days ahead).
class LiveCountdown extends StatefulWidget {
  const LiveCountdown({super.key, this.startHour = 0, this.startMinute = 0, this.endHour = 0, this.endMinute = 0, this.startAt, this.endAt});
  final int startHour, startMinute, endHour, endMinute;
  final DateTime? startAt, endAt;
  @override
  State<LiveCountdown> createState() => _LiveCountdownState();
}

class _LiveCountdownState extends State<LiveCountdown> {
  late final Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String get _label {
    final now = DateTime.now();
    final start = widget.startAt ?? DateTime(now.year, now.month, now.day, widget.startHour, widget.startMinute);
    final end = widget.endAt ?? DateTime(now.year, now.month, now.day, widget.endHour, widget.endMinute);
    if (now.isBefore(start)) {
      final s = start.difference(now).inSeconds;
      if (s >= 86400) return context.l10n.sessionCountdownDays(s ~/ 86400);
      String p(int n) => n.toString().padLeft(2, '0');
      return context.l10n.homeCountdown('${p(s ~/ 3600)}:${p(s % 3600 ~/ 60)}:${p(s % 60)}');
    }
    return now.isBefore(end) ? context.l10n.homeLive : context.l10n.homeEnded;
  }

  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Symbols.schedule_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(_label, style: AppText.num(11.5, color: Colors.white)),
          ],
        ),
      );
}

/// 30px empty slot: transparent, 1.5px dashed lime (70%) border, "+" icon, ink separator ring like the stack.
class DashedAddAvatar extends StatelessWidget {
  const DashedAddAvatar({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 30,
        height: 30,
        child: CustomPaint(
          painter: const _DashedRingPainter(),
          child: const Center(child: Icon(Symbols.add_rounded, size: 15, color: AppColors.lime400)),
        ),
      );
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - .75;
    final paint = Paint()
      ..color = AppColors.lime400.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    // CSS dashed border on a circle: dash ≈ 2×width, gap ≈ width.
    const dash = 4.5, gap = 3.0;
    final circ = 2 * math.pi * r;
    final n = (circ / (dash + gap)).floor();
    final step = 2 * math.pi / n;
    final sweep = step * dash / (dash + gap);
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2 + i * step, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Elo 30-day sparkline: gradient fill + court line drawn on first view + lime end dot with ink stroke.
class EloSparkline extends StatelessWidget {
  /// [series]: Elo after each change, oldest first (at least one value).
  const EloSparkline({super.key, required this.series});
  final List<int> series;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        width: double.infinity,
        child: WhenVisible(
          builder: (_, v) => TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v ? 1 : 0),
            duration: v ? 1800.ms : Duration.zero,
            curve: const Interval(.2 / 1.8, 1, curve: AppMotion.easeOut),
            builder: (_, t, _) => CustomPaint(painter: _SparklinePainter(t, series)),
          ),
        ),
      );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.t, List<int> series) : pts = _scale(series);
  final double t;

  /// y in the 300×64 viewBox: highest Elo at 12, lowest at 52 (a flat series sits in the middle).
  final List<double> pts;

  static List<double> _scale(List<int> series) {
    final v = series.length < 2 ? [series.firstOrNull ?? 0, series.firstOrNull ?? 0] : series;
    final lo = v.reduce((a, b) => a < b ? a : b), hi = v.reduce((a, b) => a > b ? a : b);
    return [for (final e in v) hi == lo ? 32.0 : 52 - (e - lo) * 40 / (hi - lo)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 300, sy = size.height / 64;
    final step = 300 / (pts.length - 1);
    Offset p(int i) => Offset(i * step * sx, pts[i] * sy);
    final line = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < pts.length; i++) {
      line.lineTo(p(i).dx, p(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.court600.withValues(alpha: .22), AppColors.court600.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    if (t > 0) {
      final metric = line.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * t),
        Paint()
          ..color = AppColors.court600
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    // SVG is preserveAspectRatio="none" → the r=4 dot is stretched horizontally by sx.
    final end = p(pts.length - 1);
    canvas.save();
    canvas.translate(end.dx, end.dy);
    canvas.scale(sx, sy);
    canvas.drawCircle(Offset.zero, 4, Paint()..color = AppColors.lime400);
    canvas.drawCircle(
      Offset.zero,
      4,
      Paint()
        ..color = AppColors.ink900
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => old.t != t || !listEquals(old.pts, pts);
}

/// `.live-dot` — 8px dot whose ping ring (scale 2.6, fade, 1.6s) does not take layout space
/// (core LiveDot reserves a 2.6× box, which pushes the chip label away).
class PingDot extends StatelessWidget {
  const PingDot({super.key, this.color = AppColors.ink900, this.size = 8});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) {
    final dot = Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        dot.animate(onPlay: (c) => c.repeat()).scaleXY(begin: 1, end: 2.6, duration: 1200.ms, curve: const Cubic(0, 0, .2, 1)).fadeOut(duration: 1200.ms).then().fadeOut(duration: 400.ms),
        dot,
      ]),
    );
  }
}

/// `.avatar-stack` inside `.card-dark`: 30px avatars every 22px (−8px overlap) with a 2.5px ink ring drawn
/// *outside* each avatar (box-shadow), so later avatars bite into earlier ones like the prototype.
class InkRingStack extends StatelessWidget {
  const InkRingStack({super.key, required this.children, this.size = 30, this.ring = 2.5, this.ringColor = AppColors.ink900});
  final List<Widget> children;
  final double size, ring;
  final Color ringColor;
  @override
  Widget build(BuildContext context) {
    final step = size - 8;
    return SizedBox(
      width: step * (children.length - 1) + size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        for (var i = 0; i < children.length; i++)
          Positioned(
            left: i * step - ring,
            top: -ring,
            child: Container(
              width: size + ring * 2,
              height: size + ring * 2,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ringColor, width: ring)),
              child: children[i],
            ),
          ),
      ]),
    );
  }
}

/// `.btn.btn-glass.w-12.!px-0` — 48×48 icon-only glass button with the .btn press spring (RallyButton has no
/// icon-only mode: an empty label still reserves the icon gap).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.size = 48});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: PressScale(
          scale: .965,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
            ),
            child: Icon(icon, size: 22, color: Colors.white),
          ),
        ),
      );
}
