import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../format.dart';
import 'rally_button.dart';
import 'tokens.dart';
import 'typography.dart';

/// `.section-head`: icon (22px, wght 500) + 17px title on the left, optional `.link` (12.5px + chevron ms-sm) right.
/// [iconColor]/[filled] cover per-section icons (e.g. `ms-fill text-coral-500`); [titleSize] for 15px variants.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.linkLabel,
    this.onLink,
    this.trailing,
    this.iconColor = AppColors.court600,
    this.filled = false,
    this.titleSize,
    this.bottom = 10,
    this.linkChevron = true,
  });
  final String title;
  final IconData? icon;
  final String? linkLabel;
  final VoidCallback? onLink;
  final Widget? trailing;
  final Color iconColor;
  final bool filled;
  final double? titleSize;
  final double bottom;
  final bool linkChevron;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 22, fill: filled ? 1 : 0, weight: 500, color: iconColor), const SizedBox(width: 6)],
          Expanded(child: Text(title, style: titleSize == null ? AppText.section : AppText.section.copyWith(fontSize: titleSize, height: 20 / titleSize!))),
          ?trailing,
          if (linkLabel != null)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onLink,
                child: Row(children: [
                  Text(linkLabel!, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
                  if (linkChevron) ...[const SizedBox(width: 2), const Icon(Symbols.chevron_right_rounded, size: 18, weight: 500, color: AppColors.court600)],
                ]),
              ),
            ),
        ]),
      );
}

/// Rounded square icon tile (`row-icon`).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.bg = AppColors.ink100, this.fg = AppColors.ink900, this.size = 40, this.filled = false});
  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(icon, size: size * .55, color: fg, fill: filled ? 1 : 0),
      );
}

/// `list-row` with optional leading, subtitle, trailing and divider above.
class RallyListRow extends StatelessWidget {
  const RallyListRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.divider = true});
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle != null) Text(subtitle!, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      );
}

/// Soft stat tile: big number + label.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.color = AppColors.text, this.icon, this.dark = false});
  final String value;
  final String label;
  final Color color;
  final IconData? icon;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .08) : AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) Icon(icon, size: 20, color: AppColors.coral500, fill: 1),
            Text(value, style: AppText.num(24, color: dark ? Colors.white : color)),
          ]),
          const SizedBox(height: 2),
          Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: dark ? Colors.white60 : AppColors.muted), textAlign: TextAlign.center),
        ]),
      );
}

/// Animated progress bar (`.progress`), fills on first build.
class RallyProgressBar extends StatelessWidget {
  const RallyProgressBar({super.key, required this.value, this.color = AppColors.court600, this.track, this.height = 8});
  final double value;
  final Color color;
  final Color? track;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: double.infinity,
          height: height,
          color: track ?? const Color(0xFFE9ECF3),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 1100),
            curve: AppMotion.easeOut,
            builder: (_, v, _) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v, child: Container(color: color)),
          ),
        ),
      );
}

/// Count-up number (data-count). `money: true` → "3.450.000 ₫".
class CountUpText extends StatelessWidget {
  const CountUpText({super.key, required this.value, required this.style, this.money = false, this.suffix = ''});
  final num value;
  final TextStyle style;
  final bool money;
  final String suffix;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: AppMotion.count,
        curve: Curves.easeOutQuart,
        builder: (_, v, _) => Text('${money ? fmtMoney(v) : fmtInt(v)}$suffix', style: style),
      );
}

/// Pulsing live dot.
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, this.color = AppColors.lime400, this.size = 8});
  final Color color;
  final double size;
  @override
  // Layout size = the dot itself (`.live-dot` 8×8); the ping ring overflows like `::after` does.
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle))
              .animate(onPlay: (c) => c.repeat())
              .scaleXY(begin: 1, end: 2.6, duration: 1600.ms, curve: Curves.easeOut)
              .fadeOut(duration: 1600.ms),
          Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ]),
      );
}

/// Empty / error state (`system/states`): tinted circle + title + text + actions.
class RallyStateView extends StatelessWidget {
  const RallyStateView({super.key, required this.icon, required this.title, required this.message, this.tint = AppColors.court100, this.iconColor = AppColors.court600, this.primaryLabel, this.onPrimary, this.secondaryLabel, this.onSecondary});
  final IconData icon;
  final String title;
  final String message;
  final Color tint;
  final Color iconColor;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 96, height: 96, decoration: BoxDecoration(color: tint, shape: BoxShape.circle), child: Icon(icon, size: 44, color: iconColor)),
          const SizedBox(height: 16),
          Text(title, style: AppText.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: AppText.small.copyWith(fontSize: 13, height: 1.45), textAlign: TextAlign.center),
          if (primaryLabel != null) ...[const SizedBox(height: 16), RallyButton(label: primaryLabel!, onPressed: onPrimary, expand: true)],
          if (secondaryLabel != null) ...[const SizedBox(height: 8), RallyButton(label: secondaryLabel!, onPressed: onSecondary, variant: ButtonVariant.ghost, expand: true)],
        ]),
      );
}

/// Shimmer placeholder block.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 10});
  final double? width;
  final double height;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(radius)),
      ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1400.ms, color: Colors.white.withValues(alpha: .7));
}

/// Six-box code input display (OTP / invite code). Purely visual; pair with a hidden TextField.
class CodeBoxes extends StatelessWidget {
  const CodeBoxes({super.key, required this.value, this.length = 6, this.error = false, this.dark = false});
  final String value;
  final int length;
  final bool error;
  final bool dark;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: AppMotion.fast,
            width: 46,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? Colors.white.withValues(alpha: .08) : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                width: i == value.length ? 2 : 1.5,
                color: error ? AppColors.coral500 : (i == value.length ? AppColors.court600 : (dark ? Colors.white24 : AppColors.line)),
              ),
            ),
            child: Text(i < value.length ? value[i] : '', style: AppText.num(24, color: dark ? Colors.white : AppColors.text)),
          ),
      ]);
}

/// Thin sticky bottom CTA area for form / immersive screens (`.action-bar`).
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)], stops: const [0, .7, 1]),
        ),
        child: Row(children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 10), children[i]]]),
      );
}
