import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum AvatarSize { sm, md, lg, xl }

/// Initials avatar. `tint` 0–5 = av-1…6; `me: true` = ink background + lime initials (current user).
class RallyAvatar extends StatelessWidget {
  const RallyAvatar({super.key, required this.initials, this.tint = 0, this.size = AvatarSize.md, this.me = false, this.online = false, this.ring});
  final String initials;
  final int tint;
  final AvatarSize size;
  final bool me;
  final bool online;
  final Color? ring;

  double get _d => switch (size) { AvatarSize.sm => 30, AvatarSize.md => 40, AvatarSize.lg => 56, AvatarSize.xl => 84 };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = me ? (AppColors.ink900, AppColors.lime400) : AppColors.avatarTints[tint % AppColors.avatarTints.length];
    return SizedBox(
      width: _d,
      height: _d,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: _d,
          height: _d,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: ring == null ? null : Border.all(color: ring!, width: 2.5)),
          child: Text(initials, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: _d * .33, letterSpacing: -.3)),
        ),
        if (online)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: _d * .26,
              height: _d * .26,
              decoration: BoxDecoration(color: const Color(0xFF22C55E), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)),
            ),
          ),
      ]),
    );
  }
}

/// Overlapping avatars (-8px). `onDark` switches the separator ring to ink.
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.avatars, this.onDark = false, this.trailing});
  final List<RallyAvatar> avatars;
  final bool onDark;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < avatars.length; i++) {
      final a = avatars[i];
      children.add(Transform.translate(
        offset: Offset(-8.0 * i, 0),
        child: RallyAvatar(initials: a.initials, tint: a.tint, size: a.size, me: a.me, ring: onDark ? AppColors.ink900 : Colors.white),
      ));
    }
    if (trailing != null) children.add(Transform.translate(offset: Offset(-8.0 * avatars.length, 0), child: trailing));
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}
