import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'notifications_data.dart';
import 'package:badminton_hub/l10n/l10n.dart';

/// `.nf` card: icon tile with unread dot, kicker + time, title/body, optional extra + footer actions.
/// Unread cards get a 3px left accent (court · lime when urgent · coral when warn).
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.item,
    required this.unread,
    this.kicker,
    this.extra,
    this.footer,
    this.trailing,
    this.background = AppColors.surface,
    this.onTap,
    this.showTitle = true,
    this.showBody = true,
    this.flash = 0,
  });
  final NotifItem item;
  final bool unread;
  final Widget? kicker;
  final Widget? extra;
  final Widget? footer;

  /// Vertically centred on the right (`.icon-btn self-center`).
  final Widget? trailing;
  final Color background;
  final VoidCallback? onTap;
  final bool showTitle;
  final bool showBody;

  /// Bump to play `.flash-ok` (lime ring pulse, .8s).
  final int flash;

  Color get _accent => switch (item.accent) {
        NotifAccent.urgent => AppColors.lime500,
        NotifAccent.warn => AppColors.coral500,
        NotifAccent.normal => AppColors.court600,
      };

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    final titleStyle = AppText.body.copyWith(fontSize: 14, height: 20 / 14, fontWeight: item.titleWeight);
    final money = AppText.num(12, color: AppColors.ink900).copyWith(letterSpacing: -.03 * 12);
    final defaultKicker = Text(
      item.kicker,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppText.small.copyWith(fontWeight: item.kickerStrong ? FontWeight.w700 : FontWeight.w600, color: item.kickerStrong ? AppColors.court600 : AppColors.muted),
    );
    final content = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 44,
        height: 44,
        child: Stack(clipBehavior: Clip.none, children: [
          IconTile(icon: item.icon, bg: item.iconBg, fg: item.iconFg, size: 44, filled: item.iconFilled),
          Positioned(
            top: -3,
            right: -3,
            child: AnimatedScale(
              scale: unread ? 1 : .2,
              duration: AppMotion.slow,
              curve: AppMotion.easeOut,
              child: AnimatedOpacity(
                opacity: unread ? 1 : 0,
                duration: AppMotion.slow,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: item.accent == NotifAccent.urgent ? AppColors.lime500 : AppColors.court600,
                    shape: BoxShape.circle,
                    boxShadow: const [BoxShadow(color: Colors.white, spreadRadius: 2.5)],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: kicker ?? defaultKicker)),
            const SizedBox(width: 8),
            Text(item.time, style: item.time.contains(':') || item.time.contains('/') ? AppText.num(11, weight: FontWeight.w500, color: AppColors.muted) : AppText.small.copyWith(fontSize: 11)),
          ]),
          SizedBox(height: item.chipKicker ? 6 : 4),
          if (showTitle) Text.rich(TextSpan(children: richSpans(item.title, item.titleMoneyCoral ? AppText.num(14, color: AppColors.coral600).copyWith(letterSpacing: -.03 * 14) : titleStyle.copyWith(fontWeight: FontWeight.w800), link: AppText.num(14, weight: FontWeight.w800, color: AppColors.court600).copyWith(decoration: TextDecoration.underline, decorationColor: AppColors.court200, decorationThickness: 1.5))), style: titleStyle),
          if (showBody && item.body != null) ...[
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: richSpans(item.body!, money)), style: AppText.small),
          ],
          if (extra != null) ...[SizedBox(height: item.id == 'mention' ? 8 : 6), extra!],
        ]),
      ),
      if (trailing != null) ...[const SizedBox(width: 8), Align(alignment: Alignment.center, child: trailing)],
    ]);
    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(color: background, borderRadius: radius, boxShadow: AppShadows.card),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Stack(children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: AnimatedOpacity(opacity: unread ? 1 : 0, duration: AppMotion.slow, child: Container(width: 3, color: _accent)),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (trailing != null) IntrinsicHeight(child: content) else content,
                  if (footer != null)
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.only(top: 12),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                      child: AnimatedSwitcher(
                        duration: AppMotion.base,
                        switchInCurve: AppMotion.easeOut,
                        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: AppMotion.spring)), alignment: Alignment.centerLeft, child: c)),
                        child: footer!,
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    if (flash > 0) {
      card = Stack(clipBehavior: Clip.none, children: [
        card,
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(flash),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOut,
              builder: (_, t, _) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [BoxShadow(color: AppColors.lime500.withValues(alpha: .7 * (1 - t)), spreadRadius: 14 * t)],
                ),
              ),
            ),
          ),
        ),
      ]);
    }
    return card;
  }
}

/// Small solid pill (`.chip !h-[22px] !text-[10.5px]` and friends).
class NfPill extends StatelessWidget {
  const NfPill({super.key, required this.label, required this.bg, required this.fg, this.leading, this.icon, this.height = 22, this.fontSize = 10.5, this.numeric = false});
  final String label;
  final Color bg, fg;
  final Widget? leading;
  final IconData? icon;
  final double height, fontSize;
  final bool numeric;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: height > 28 ? 12 : 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          if (icon != null) ...[Icon(icon, size: height > 28 ? 18 : 14, fill: 1, color: fg), const SizedBox(width: 4)],
          Text(label, style: numeric ? AppText.num(fontSize, color: fg, height: 1) : AppText.smallStrong.copyWith(fontSize: fontSize, height: 1, color: fg)),
        ]),
      );
}

enum NfBtnTone { ghost, primary, ink, danger }

/// `.btn.btn-sm` (36px, radius 11, 13px bold) with spring press and `:hover` tint.
class NfButton extends StatefulWidget {
  const NfButton({super.key, required this.label, required this.onTap, this.tone = NfBtnTone.ghost, this.icon, this.trailingIcon, this.iconColor, this.expand = false});
  final String label;
  final VoidCallback onTap;
  final NfBtnTone tone;
  final IconData? icon, trailingIcon;
  final Color? iconColor;
  final bool expand;

  @override
  State<NfButton> createState() => _NfButtonState();
}

class _NfButtonState extends State<NfButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final (bg, hover, fg, shadow) = switch (w.tone) {
      NfBtnTone.ghost => (AppColors.ink100, AppColors.ink200, AppColors.ink900, null),
      NfBtnTone.primary => (AppColors.court600, AppColors.court700, Colors.white, AppShadows.court),
      NfBtnTone.ink => (AppColors.ink900, AppColors.ink800, Colors.white, null),
      NfBtnTone.danger => (AppColors.coral500, AppColors.coral600, Colors.white, null),
    };
    final label = w.label, icon = w.icon, trailingIcon = w.trailingIcon, iconColor = w.iconColor, expand = w.expand;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: PressScale(
      onTap: w.onTap,
      scale: .97,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: _hover ? hover : bg, borderRadius: BorderRadius.circular(11), boxShadow: shadow),
        child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: iconColor ?? fg), const SizedBox(width: 6)],
          Text(label, style: AppText.button.copyWith(fontSize: 13, color: fg)),
          if (trailingIcon != null) ...[const SizedBox(width: 6), Icon(trailingIcon, size: 18, color: iconColor ?? fg)],
        ]),
      ),
      ),
    );
  }
}

/// `.avatar-stack`: 30px avatars overlapping by 8px (layout width shrinks too, unlike a translate).
class NfAvatarStack extends StatelessWidget {
  const NfAvatarStack({super.key, required this.avatars});
  final List<RallyAvatar> avatars;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 30.0 + 22 * (avatars.length - 1),
        height: 30,
        child: Stack(children: [
          for (var i = 0; i < avatars.length; i++)
            Positioned(
              left: 22.0 * i,
              child: RallyAvatar(initials: avatars[i].initials, tint: avatars[i].tint, size: AvatarSize.sm, me: avatars[i].me, ring: Colors.white),
            ),
        ]),
      );
}

/// Filter segment with unread count bubbles (`.seg` + `.cnt`). Equal columns like the CSS grid
/// (so "Buổi & trận" wraps onto two lines, as in the prototype).
class NotificationsSegment extends StatelessWidget {
  const NotificationsSegment({super.key, required this.value, required this.counts, required this.onChanged});
  final NotifCat value;
  final Map<NotifCat, int> counts;
  final ValueChanged<NotifCat> onChanged;

  @override
  Widget build(BuildContext context) {
    const keys = NotifCat.values;
    final idx = keys.indexOf(value);
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 8) / keys.length;
      return Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(clipBehavior: Clip.none, children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 450),
            curve: AppMotion.spring,
            left: w * idx,
            top: 0,
            bottom: 0,
            width: w,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
              ),
            ),
          ),
          Row(children: [
            for (var i = 0; i < keys.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(keys[i]),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: AppText.label.copyWith(height: 20 / 13, color: keys[i] == value ? AppColors.ink900 : AppColors.muted),
                        child: Text(keys[i].label(context.l10n), maxLines: 2, overflow: TextOverflow.visible, textAlign: TextAlign.center),
                      ),
                    ),
                    AnimatedScale(
                      scale: (counts[keys[i]] ?? 0) > 0 ? 1 : .4,
                      duration: const Duration(milliseconds: 300),
                      child: AnimatedOpacity(
                        opacity: (counts[keys[i]] ?? 0) > 0 ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: Container(
                          margin: const EdgeInsets.only(left: 5),
                          constraints: const BoxConstraints(minWidth: 18),
                          height: 18,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(99)),
                          child: Text('${counts[keys[i]] ?? 0}', style: AppText.num(10.5, color: Colors.white, height: 1)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ]),
      );
    });
  }
}
