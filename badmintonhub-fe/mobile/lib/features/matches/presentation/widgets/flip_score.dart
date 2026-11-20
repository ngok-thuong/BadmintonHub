import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Big scoreboard digits that flip (rotateX) when the value changes.
class FlipScore extends StatelessWidget {
  const FlipScore({super.key, required this.value, required this.style});
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 620),
      reverseDuration: reduce ? Duration.zero : const Duration(milliseconds: 320),
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.center, children: [...previous, ?current]),
      transitionBuilder: (child, anim) {
        final incoming = child.key == ValueKey(value);
        return AnimatedBuilder(
          animation: anim,
          child: child,
          builder: (_, c) {
            final t = anim.value;
            final angle = incoming ? (1 - const Cubic(.34, 1.56, .64, 1).transform(t)) * -math.pi / 2 : (1 - t) * math.pi / 2;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform(
                alignment: const Alignment(0, .1),
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0019)
                  ..rotateX(angle),
                child: c,
              ),
            );
          },
        );
      },
      child: Text('$value', key: ValueKey(value), style: style),
    );
  }
}
