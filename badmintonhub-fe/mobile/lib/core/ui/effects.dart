// Shared motion/interaction effects ported from prototype/assets/js/app.js + app.css (DESIGN-SYSTEM §10).
//   RallyTilt      ← [data-tilt]      3D tilt toward pointer/finger with glare (max 7° by default)
//   showConfetti   ← SC.confetti()    90 pieces, 4 brand colours + white, ~1.6–2.8 s
//   PressScale     ← .btn:active      spring scale on press (for any tappable non-button)
//   Reveal         ← .reveal          fade + 14px rise, 60ms stagger by index
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class RallyTilt extends StatefulWidget {
  const RallyTilt({super.key, required this.child, this.maxDeg = 7, this.borderRadius = AppRadius.hero, this.glare = true});
  final Widget child;
  final double maxDeg;
  final double borderRadius;
  final bool glare;
  @override
  State<RallyTilt> createState() => _RallyTiltState();
}

class _RallyTiltState extends State<RallyTilt> {
  Offset? _p; // 0..1 within the box
  bool get _active => _p != null;

  void _update(Offset local, Size size) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    setState(() => _p = Offset((local.dx / size.width).clamp(0, 1), (local.dy / size.height).clamp(0, 1)));
  }

  void _reset() => setState(() => _p = null);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth.isFinite ? c.maxWidth : 300, c.maxHeight.isFinite ? c.maxHeight : 200);
        final p = _p ?? const Offset(.5, .5);
        final rad = widget.maxDeg * math.pi / 180;
        final m = Matrix4.identity()
          ..setEntry(3, 2, 1 / 900) // perspective 900px
          ..rotateY((p.dx - .5) * 2 * rad)
          ..rotateX((.5 - p.dy) * 2 * rad);
        return MouseRegion(
          onHover: (e) => _update(e.localPosition, context.size ?? size),
          onExit: (_) => _reset(),
          child: Listener(
            onPointerDown: (e) => _update(e.localPosition, context.size ?? size),
            onPointerMove: (e) => _update(e.localPosition, context.size ?? size),
            onPointerUp: (_) => _reset(),
            onPointerCancel: (_) => _reset(),
            child: TweenAnimationBuilder<Matrix4>(
              tween: Matrix4Tween(end: m),
              duration: _active ? const Duration(milliseconds: 80) : const Duration(milliseconds: 500),
              curve: _active ? Curves.linear : AppMotion.easeOut,
              builder: (context, mat, child) => Transform(transform: mat, alignment: Alignment.center, child: child),
              child: Stack(children: [
                widget.child,
                if (widget.glare)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _active ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(widget.borderRadius),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(p.dx * 2 - 1, p.dy * 2 - 1),
                                radius: .9,
                                colors: [Colors.white.withValues(alpha: .22), Colors.transparent],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        );
      });
}

/// Spring scale-down while pressed (iOS .97 / Android .965 feel). Wrap any tappable.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap, this.scale = .96});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(scale: _down ? widget.scale : 1, duration: AppMotion.fast, curve: AppMotion.spring, child: widget.child),
      );
}

/// Entrance like `.reveal`: fade + 14px rise, delay = index × 60ms (capped at 480ms).
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final delay = Duration(milliseconds: math.min(index * 60, 480));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700) + delay,
      curve: Interval(delay.inMilliseconds / (700 + delay.inMilliseconds), 1, curve: AppMotion.easeOut),
      builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child)),
      child: child,
    );
  }
}

/// Fire confetti over the whole app (90 pieces; lime, court, gold, coral, white).
void showConfetti(BuildContext context, {int count = 90}) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => IgnorePointer(child: _Confetti(count: count, onDone: () => entry.remove())));
  overlay.insert(entry);
}

class _Piece {
  _Piece(math.Random r, double w)
      : x0 = w / 2 + (r.nextDouble() - .5) * math.min(w, 430),
        dx = (r.nextDouble() - .5) * 260,
        rot = r.nextDouble() * 900 - 450,
        dur = 1.6 + r.nextDouble() * 1.2,
        delay = r.nextDouble() * .2,
        fall = .7 + r.nextDouble() * .5;
  final double x0, dx, rot, dur, delay, fall;
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.count, required this.onDone});
  final int count;
  final VoidCallback onDone;
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _t = 0;
  List<_Piece>? _pieces;
  static const _colors = [AppColors.lime400, AppColors.court600, AppColors.gold400, AppColors.coral500, Colors.white];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      setState(() => _t = e.inMicroseconds / 1e6);
      if (_t > 3.1) {
        _ticker.stop();
        widget.onDone();
      }
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _pieces ??= List.generate(widget.count, (i) => _Piece(math.Random(i * 31 + 7), size.width));
    return CustomPaint(size: size, painter: _ConfettiPainter(_pieces!, _t, size, _colors));
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t, this.size, this.colors);
  final List<_Piece> pieces;
  final double t;
  final Size size;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < pieces.length; i++) {
      final p = pieces[i];
      final k = ((t - p.delay) / p.dur).clamp(0.0, 1.0);
      if (k <= 0) continue;
      final e = Curves.easeOutCubic.transform(k);
      final opacity = k < .85 ? 1.0 : (1 - (k - .85) / .15);
      final pos = Offset(p.x0 + p.dx * e, -20 + size.height * p.fall * e);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.rot * math.pi / 180 * e);
      final paint = Paint()..color = colors[i % colors.length].withValues(alpha: opacity.clamp(0, 1));
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 4.5, paint);
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -7, 9, 14), const Radius.circular(2)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
