// Motion helpers shared by the CLB / admin screens: shake, slide-out removal, confetti burst.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Horizontal shake (`.shake`) replayed every time [trigger] changes.
class ClubShake extends StatefulWidget {
  const ClubShake({super.key, required this.trigger, required this.child});
  final int trigger;
  final Widget child;
  @override
  State<ClubShake> createState() => _ClubShakeState();
}

class _ClubShakeState extends State<ClubShake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(ClubShake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = _c.value;
          final dx = t == 0 || t == 1 ? 0.0 : math.sin(t * math.pi * 6) * 8 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );
}

/// Slide-out + collapse removal (prototype `slideOut`). Flip [removing] to true to play, then [onRemoved] fires.
class ClubRemovable extends StatefulWidget {
  const ClubRemovable({super.key, required this.removing, required this.child, this.direction = 1, this.onRemoved});
  final bool removing;
  final double direction;
  final VoidCallback? onRemoved;
  final Widget child;
  @override
  State<ClubRemovable> createState() => _ClubRemovableState();
}

class _ClubRemovableState extends State<ClubRemovable> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 720));
  static const _out = Interval(0, .58, curve: Cubic(.5, 0, .75, 0));
  static const _collapse = Interval(.58, 1, curve: AppMotion.easeOut);

  @override
  void initState() {
    super.initState();
    if (widget.removing) _play();
  }

  @override
  void didUpdateWidget(ClubRemovable old) {
    super.didUpdateWidget(old);
    if (widget.removing && !old.removing) _play();
  }

  Future<void> _play() async {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      widget.onRemoved?.call();
      return;
    }
    await _c.forward(from: 0);
    if (mounted) widget.onRemoved?.call();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final s = _out.transform(_c.value);
          final h = 1 - _collapse.transform(_c.value);
          return IgnorePointer(
            ignoring: _c.value > 0,
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: h,
                child: FractionalTranslation(
                  translation: Offset(widget.direction * 1.12 * s, 0),
                  child: Transform.rotate(angle: widget.direction * .105 * s, child: Opacity(opacity: (1 - s).clamp(0, 1), child: child)),
                ),
              ),
            ),
          );
        },
      );
}

/// Confetti burst over the whole app (prototype `SC.confetti`). Respects reduced motion.
void showClubConfetti(BuildContext context, {int count = 90}) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => IgnorePointer(child: _Confetti(count: count, onDone: () => entry.remove())));
  overlay.insert(entry);
}

class _Particle {
  _Particle(math.Random r)
      : angle = -math.pi / 2 + (r.nextDouble() - .5) * math.pi * .95,
        speed = 0.55 + r.nextDouble() * .75,
        spin = (r.nextDouble() - .5) * 14,
        size = 6 + r.nextDouble() * 6,
        color = _colors[r.nextInt(_colors.length)],
        wobble = r.nextDouble() * math.pi * 2;
  static const _colors = [AppColors.lime400, AppColors.court600, AppColors.coral500, AppColors.gold400, AppColors.ink900, AppColors.court400];
  final double angle, speed, spin, size, wobble;
  final Color color;
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.count, required this.onDone});
  final int count;
  final VoidCallback onDone;
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final List<_Particle> _ps;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _ps = List.generate(widget.count, (_) => _Particle(r));
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(size: MediaQuery.sizeOf(context), painter: _ConfettiPainter(_ps, _c.value)),
      );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.ps, this.t);
  final List<_Particle> ps;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * .38);
    final reach = size.height * .55;
    for (final p in ps) {
      final v = p.speed * reach;
      final x = origin.dx + math.cos(p.angle) * v * t + math.sin(t * 8 + p.wobble) * 10;
      final y = origin.dy + math.sin(p.angle) * v * t + 0.5 * reach * 1.6 * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: (1 - Curves.easeIn.transform(t)).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * .55), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
