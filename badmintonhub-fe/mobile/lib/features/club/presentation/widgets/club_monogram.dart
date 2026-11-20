import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/club_mock.dart';

/// `.mono` club monogram tile: rounded square, bottom stripe, inner shadow.
class ClubMonogram extends StatelessWidget {
  const ClubMonogram({super.key, required this.text, required this.palette, this.size = 52, this.onDark = false});
  final String text;
  final MonoPalette palette;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(size * .32);
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.bg2 == null ? palette.bg : null,
        gradient: palette.bg2 == null ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [palette.bg, palette.bg2!]),
        borderRadius: r,
        boxShadow: [BoxShadow(color: (onDark ? Colors.black : AppColors.ink900).withValues(alpha: onDark ? .6 : .4), blurRadius: 18, spreadRadius: -8, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(children: [
        // `inset 0 -3px 0 rgba(11,16,38,.14)` — clipped so it follows the rounded corners.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 3,
          child: ColoredBox(color: AppColors.ink900.withValues(alpha: .14)),
        ),
        Center(
          child: Padding(
            padding: EdgeInsets.only(bottom: size * .04),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.spring), child: c),
              child: Text(text, key: ValueKey(text), style: AppText.num(size * .29, color: palette.fg)),
            ),
          ),
        ),
        Positioned(
          left: size * .16,
          right: size * .16,
          bottom: size * .17,
          height: 2,
          child: DecoratedBox(decoration: BoxDecoration(color: palette.fg.withValues(alpha: .35), borderRadius: BorderRadius.circular(2))),
        ),
      ]),
      ),
    );
  }
}
