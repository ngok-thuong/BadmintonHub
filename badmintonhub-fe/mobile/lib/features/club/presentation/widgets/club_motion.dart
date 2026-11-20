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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  // app.css `@keyframes shake` stops: 0 → −1 → 2 → −4 → 4 → −4 → 4 → −4 → 2 → −1 → 0 (every 10%).
  static const _stops = [0.0, -1.0, 2.0, -4.0, 4.0, -4.0, 4.0, -4.0, 2.0, -1.0, 0.0];
  static double _dx(double t) {
    final x = t.clamp(0.0, 1.0) * 10;
    final i = x.floor().clamp(0, 9);
    return _stops[i] + (_stops[i + 1] - _stops[i]) * (x - i);
  }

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
          return Transform.translate(offset: Offset(_dx(_c.value), 0), child: child);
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

/// `.club-card` / `.res` entrance: rise + 3D tip-back (rotateX) + slight scale, staggered by [index].
/// Mirrors `@keyframes cc-in { from { opacity:0; transform: translateY(22px) rotateX(10deg) scale(.97) } }`.
class ClubCardIn extends StatelessWidget {
  const ClubCardIn({super.key, required this.index, required this.child, this.stagger = 80, this.duration = 650, this.rise = 22, this.tipDeg = 10, this.scale = .97});
  final int index;
  final Widget child;
  final int stagger;
  final int duration;
  final double rise;
  final double tipDeg;
  final double scale;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return child
        .animate(delay: Duration(milliseconds: stagger * index))
        .custom(
          duration: Duration(milliseconds: duration),
          curve: AppMotion.easeOut,
          builder: (_, v, c) {
            final k = 1 - v;
            final s = 1 - (1 - scale) * k;
            return Opacity(
              opacity: v.clamp(0, 1),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 1000)
                  ..translateByDouble(0, rise * k, 0, 1)
                  ..rotateX(tipDeg * math.pi / 180 * k)
                  ..scaleByDouble(s, s, 1, 1),
                child: c,
              ),
            );
          },
        );
  }
}

/// Confetti burst over the whole app (prototype `SC.confetti`): delegates to the shared core [showConfetti]
/// (pieces fall from the top centre, 4 brand colours + white). Respects reduced motion.
void showClubConfetti(BuildContext context, {int count = 90}) => showConfetti(context, count: count);
