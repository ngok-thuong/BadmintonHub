import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum AvatarSize { sm, md, lg, xl }

/// Initials avatar (`.avatar`). `tint` 0–5 = av-1…6; `me: true` = ink background + lime initials (current user).
/// [ring] draws a separator ring *outside* the circle like `box-shadow: 0 0 0 2.5px` (no layout space).
class RallyAvatar extends StatelessWidget {
  const RallyAvatar({super.key, required this.initials, this.tint = 0, this.size = AvatarSize.md, this.me = false, this.online = false, this.ring, this.ringWidth = 2.5});
  final String initials;
  final int tint;
  final AvatarSize size;
  final bool me;
  final bool online;
  final Color? ring;
  final double ringWidth;

  static double diameter(AvatarSize s) => switch (s) { AvatarSize.sm => 30, AvatarSize.md => 40, AvatarSize.lg => 56, AvatarSize.xl => 84 };
  static double _font(AvatarSize s) => switch (s) { AvatarSize.sm => 11, AvatarSize.md => 13, AvatarSize.lg => 18, AvatarSize.xl => 26 };

  @override
  Widget build(BuildContext context) {
    final d = diameter(size);
    final fs = _font(size);
    final (bg, fg) = me ? (AppColors.ink900, AppColors.lime400) : AppColors.avatarTints[tint % AppColors.avatarTints.length];
    return SizedBox(
      width: d,
      height: d,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: d,
          height: d,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            boxShadow: ring == null ? null : [BoxShadow(color: ring!, spreadRadius: ringWidth)],
          ),
          child: Text(initials, maxLines: 1, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: fs, height: 1, letterSpacing: -.02 * fs)),
        ),
        if (online)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 11,
              height: 11,
              decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.white, spreadRadius: 2.5)]),
            ),
          ),
      ]),
    );
  }
}

/// `.avatar-stack`: each avatar overlaps the previous by 8px and carries a 2.5px separator ring drawn outside it.
/// The layout width equals the visual width. `onDark` switches the ring to ink; [ring] overrides it.
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.avatars, this.onDark = false, this.trailing, this.ring, this.overlap = 8});
  final List<RallyAvatar> avatars;
  final bool onDark;
  final Widget? trailing;
  final Color? ring;
  final double overlap;
  @override
  Widget build(BuildContext context) {
    if (avatars.isEmpty) return trailing ?? const SizedBox.shrink();
    final d = RallyAvatar.diameter(avatars.first.size);
    final step = d - overlap;
    final ringColor = ring ?? (onDark ? AppColors.ink900 : Colors.white);
    final children = <Widget>[
      for (var i = 0; i < avatars.length; i++)
        Positioned(
          left: i * step,
          top: 0,
          child: RallyAvatar(initials: avatars[i].initials, tint: avatars[i].tint, size: avatars[i].size, me: avatars[i].me, ring: ringColor),
        ),
    ];
    final count = avatars.length + (trailing == null ? 0 : 1);
    if (trailing != null) {
      children.add(Positioned(
        left: avatars.length * step,
        top: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: ringColor, spreadRadius: 2.5)]),
          child: trailing,
        ),
      ));
    }
    return SizedBox(width: d + (count - 1) * step, height: d, child: Stack(clipBehavior: Clip.none, children: children));
  }
}
