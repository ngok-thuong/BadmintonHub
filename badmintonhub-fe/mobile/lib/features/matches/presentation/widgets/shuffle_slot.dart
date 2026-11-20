import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Wraps a lineup slot: flies around when [shuffleTick] changes (auto-pair / random draw)
/// and springs ("lands") when [landTick] changes.
class ShuffleSlot extends StatefulWidget {
  const ShuffleSlot({super.key, required this.child, required this.index, required this.shuffleTick, required this.landTick});
  final Widget child;
  final int index;
  final int shuffleTick;
  final int landTick;

  @override
  State<ShuffleSlot> createState() => _ShuffleSlotState();
}

class _ShuffleSlotState extends State<ShuffleSlot> with TickerProviderStateMixin {
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 500), value: 1);
  final _rnd = math.Random();
  double _sx = 0, _sy = 0, _sr = 0;

  @override
  void didUpdateWidget(ShuffleSlot old) {
    super.didUpdateWidget(old);
    if (old.shuffleTick != widget.shuffleTick) {
      final i = widget.index;
      _sx = (i.isOdd ? -1 : 1) * (30 + _rnd.nextDouble() * 30);
      _sy = (i < 2 ? 1 : -1) * (60 + _rnd.nextDouble() * 40);
      _sr = (_rnd.nextDouble() - .5) * 30 * math.pi / 180;
      _fly.forward(from: 0);
    }
    if (old.landTick != widget.landTick) {
      Future.delayed(Duration(milliseconds: widget.index * 70), () {
        if (mounted) _land.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _fly.dispose();
    _land.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_fly, _land]),
        builder: (context, child) {
          final t = AppMotion.easeOut.transform(_fly.value);
          double dx = 0, dy = 0, rot = 0, scale = 1, op = 1;
          if (_fly.isAnimating) {
            if (t < .3) {
              final k = t / .3;
              dx = _sx * k;
              dy = _sy * k;
              rot = _sr * k;
              scale = 1 - .18 * k;
              op = 1 - .25 * k;
            } else if (t < .6) {
              final k = (t - .3) / .3;
              dx = _sx + (_sx * -.6 - _sx) * k;
              dy = _sy + (_sy * -.4 - _sy) * k;
              rot = _sr + (-_sr - _sr) * k;
              scale = .82 + .08 * k;
              op = .75 + .25 * k;
            } else {
              final k = (t - .6) / .4;
              dx = _sx * -.6 * (1 - k);
              dy = _sy * -.4 * (1 - k);
              rot = -_sr * (1 - k);
              scale = .9 + .1 * k;
            }
          }
          final l = _land.value;
          final landScale = l >= 1 ? 1.0 : (l < .6 ? .8 + (.26 * l / .6) : 1.06 - .06 * ((l - .6) / .4));
          return Opacity(
            opacity: op.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.rotate(angle: rot, child: Transform.scale(scale: scale * landScale, child: child)),
            ),
          );
        },
        child: widget.child,
      );
}
