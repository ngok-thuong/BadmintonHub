// Small building blocks shared by the CLB and admin screens (prefixed `Club*` to avoid clashes).
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// Segmented control (`.seg`) with optional count badges and icons; compact 12.5px labels fit 4 segments.
class ClubSegmented<T> extends StatelessWidget {
  const ClubSegmented({super.key, required this.segments, required this.value, required this.onChanged, this.badges = const {}, this.icons = const {}, this.fontSize = 13});
  final Map<T, String> segments;
  final double fontSize;
  final T value;
  final ValueChanged<T> onChanged;
  final Map<T, int> badges;
  final Map<T, IconData> icons;

  @override
  Widget build(BuildContext context) {
    final keys = segments.keys.toList();
    final idx = keys.indexOf(value).clamp(0, keys.length - 1);
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 8) / keys.length;
      return Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(children: [
          AnimatedPositioned(
            duration: AppMotion.base,
            curve: AppMotion.spring,
            left: idx * w,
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
          Positioned.fill(
            child: Row(children: [
            for (final k in keys)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: k == value,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(k),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (icons[k] != null) ...[Icon(icons[k], size: 16, color: k == value ? AppColors.ink900 : AppColors.muted), const SizedBox(width: 4)],
                        Flexible(
                          child: AnimatedDefaultTextStyle(
                            duration: AppMotion.fast,
                            style: AppText.label.copyWith(fontSize: fontSize, letterSpacing: fontSize < 13 ? -.01 * fontSize : 0, color: k == value ? AppColors.ink900 : AppColors.muted),
                            child: Text(segments[k]!, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        if ((badges[k] ?? 0) > 0) ...[
                          const SizedBox(width: 5),
                          AnimatedContainer(
                            duration: AppMotion.fast,
                            constraints: const BoxConstraints(minWidth: 16),
                            height: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: k == value ? AppColors.court600 : const Color(0xFFD6DAE6), borderRadius: BorderRadius.circular(99)),
                            child: Text('${badges[k]}', style: AppText.num(10, color: k == value ? Colors.white : AppColors.ink900)),
                          ).animate(key: ValueKey('${badges[k]}')).scaleXY(begin: .6, end: 1, duration: 300.ms, curve: AppMotion.spring),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
          ),
        ]),
      );
    });
  }
}

/// Radio dot used in option cards / role tiles.
class ClubRadio extends StatelessWidget {
  const ClubRadio({super.key, required this.selected, this.color = AppColors.court600, this.ring = AppColors.ink300});
  final bool selected;
  final Color color;
  final Color ring;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.spring,
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? color : ring, width: selected ? 7 : 2)),
      );
}

/// `.opt` option card: white, line ring; selected = court ring + soft blue background.
class ClubOptionCard extends StatelessWidget {
  const ClubOptionCard({super.key, required this.selected, required this.onTap, required this.child, this.padding = const EdgeInsets.all(14)});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => _Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          padding: padding,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF7F9FF) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? AppColors.court600 : AppColors.line, width: selected ? 2 : 1.5),
            boxShadow: selected ? const [BoxShadow(color: Color(0x991E5BFF), blurRadius: 28, spreadRadius: -16, offset: Offset(0, 12))] : null,
          ),
          child: child,
        ),
      );
}

/// Scale-on-press wrapper (active:scale .97).
class _Pressable extends StatefulWidget {
  const _Pressable({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(scale: _down ? .985 : 1, duration: AppMotion.fast, curve: AppMotion.spring, child: widget.child),
      );
}

/// Public pressable for tiles (scale .94 like `.act:active`).
class ClubPressable extends StatefulWidget {
  const ClubPressable({super.key, required this.onTap, required this.child, this.scale = .95, this.onLongPress});
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final double scale;
  @override
  State<ClubPressable> createState() => _ClubPressableState();
}

class _ClubPressableState extends State<ClubPressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(scale: _down ? widget.scale : 1, duration: _down ? AppMotion.slow : AppMotion.fast, curve: AppMotion.easeOut, child: widget.child),
      );
}

/// `field-label` row: bold label + muted hint / counter on the right.
class ClubFieldLabel extends StatelessWidget {
  const ClubFieldLabel(this.label, {super.key, this.hint, this.trailing});
  final String label;
  final String? hint;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(label, style: AppText.label.copyWith(fontSize: 13.5))),
          if (hint != null) Flexible(flex: 0, child: Text(hint!, textAlign: TextAlign.right, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600))),
          ?trailing,
        ]),
      );
}

/// Meta line (`.meta`): icon + text pairs that wrap.
class ClubMeta extends StatelessWidget {
  const ClubMeta(this.items, {super.key});
  final List<(IconData, String)> items;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 12, runSpacing: 4, children: [
        for (final (ic, t) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 15, color: AppColors.muted),
            const SizedBox(width: 4),
            Flexible(child: Text(t, style: AppText.small.copyWith(fontWeight: FontWeight.w600))),
          ]),
      ]);
}

/// Week pills on dark hero (`.day-pill`). [days] maps T2…CN → time; [today] gets the lime pill.
class ClubDayPills extends StatelessWidget {
  const ClubDayPills({super.key, required this.days, this.today, this.limeOn = false});
  final Map<String, String> days;
  final String? today;
  final bool limeOn;
  static const week = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < week.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _pill(context, week[i])),
        ],
      ]);

  Widget _pill(BuildContext context, String d) {
    final isToday = d == today;
    final on = days.containsKey(d);
    final (bg, fg) = isToday
        ? (AppColors.lime400, AppColors.ink900)
        : on
            ? (limeOn ? AppColors.lime400.withValues(alpha: .16) : Colors.white.withValues(alpha: .14), Colors.white)
            : (Colors.white.withValues(alpha: .07), Colors.white.withValues(alpha: .48));
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
        border: on && limeOn && !isToday ? Border.all(color: AppColors.lime400.withValues(alpha: .35)) : null,
        boxShadow: isToday ? const [BoxShadow(color: Color(0xB3D4FF3A), blurRadius: 18, spreadRadius: -6, offset: Offset(0, 6))] : null,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(d, style: AppText.label.copyWith(fontWeight: FontWeight.w800, color: fg))),
        if (isToday || on) FittedBox(fit: BoxFit.scaleDown, child: Text(isToday ? context.l10n.commonToday : days[d]!, style: AppText.num(9.5, weight: FontWeight.w600, color: fg.withValues(alpha: .85)))),
      ]),
    );
  }
}

/// Animated match ring (`.mring`).
class ClubMatchRing extends StatelessWidget {
  const ClubMatchRing({super.key, required this.percent, this.size = 52});
  final int percent;
  final double size;
  Color get color => percent >= 85 ? AppColors.lime600 : percent >= 75 ? AppColors.court600 : AppColors.gold600;
  @override
  Widget build(BuildContext context) => Semantics(
        label: context.l10n.clubWidgetsMatchPercent(percent),
        child: SizedBox(
          width: size,
          height: size + 12,
          child: Column(children: [
            SizedBox(
              width: size,
              height: size,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: percent / 100),
                duration: const Duration(milliseconds: 1200),
                curve: AppMotion.easeOut,
                builder: (_, v, _) => CustomPaint(
                  painter: _RingPainter(v, color),
                  child: Center(child: Text('$percent%', style: AppText.num(13, color: color))),
                ),
              ),
            ),
            Text(context.l10n.clubWidgetsMatch, style: AppText.small.copyWith(fontSize: 9.5, fontWeight: FontWeight.w700, height: 1.2)),
          ]),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color);
  final double v;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 4;
    final c = size.center(Offset.zero);
    final base = Paint()
      ..color = AppColors.ink100
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawCircle(c, r, base);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi * 2 * v, false,
        base
          ..color = color
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color;
}

/// Toggle row used in settings cards (`.toggle-row`).
class ClubToggleRow extends StatelessWidget {
  const ClubToggleRow({super.key, required this.icon, required this.title, required this.subtitle, required this.value, this.onChanged, this.iconColor = AppColors.muted, this.divider = true, this.subtitleColor, this.dimTitle = false});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color iconColor;
  final bool divider;
  final Color? subtitleColor;
  final bool dimTitle;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
        child: Row(children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.bodyStrong.copyWith(fontSize: 13.5, color: dimTitle ? AppColors.muted : null)),
              Text(subtitle, style: AppText.small.copyWith(color: subtitleColor, fontWeight: subtitleColor != null ? FontWeight.w600 : null)),
            ]),
          ),
          Opacity(opacity: onChanged == null ? .45 : 1, child: Switch.adaptive(value: value, onChanged: onChanged)),
        ]),
      );
}

/// `card-soft` note with a court icon (rules, privacy, etc.).
class ClubNote extends StatelessWidget {
  const ClubNote({super.key, required this.icon, required this.child});
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppColors.court600, size: 22),
          const SizedBox(width: 12),
          Expanded(child: DefaultTextStyle.merge(style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700), child: child)),
        ]),
      );
}

/// Pill counter used inside hero glass tiles.
class ClubGlassStat extends StatelessWidget {
  const ClubGlassStat({super.key, required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final Widget value;
  @override
  Widget build(BuildContext context) => GlassPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 15, color: Colors.white60),
            const SizedBox(width: 4),
            Flexible(child: Text(label, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600, color: Colors.white60), overflow: TextOverflow.ellipsis)),
          ]),
          SizedBox(height: 28, width: double.infinity, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: value)),
        ]),
      );
}

/// `.list-row` (12px vertical padding, hairline divider, 14px bold title, one-line truncated subtitle) with hover tint.
class ClubListRow extends StatefulWidget {
  const ClubListRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.divider = true, this.kicker});
  final String title;
  final String? subtitle;
  final String? kicker;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  @override
  State<ClubListRow> createState() => _ClubListRowState();
}

class _ClubListRowState extends State<ClubListRow> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: widget.divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
      child: Row(children: [
        if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.kicker != null) Text(widget.kicker!, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
            Text(widget.title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (widget.subtitle != null) Text(widget.subtitle!, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        if (widget.trailing != null) ...[const SizedBox(width: 12), widget.trailing!],
      ]),
    );
    if (widget.onTap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          decoration: BoxDecoration(color: _hover ? AppColors.ink900.withValues(alpha: .03) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          child: row,
        ),
      ),
    );
  }
}

/// Full-bleed wrapper (`margin: 0 -16px`): lets a child of the 16px-padded page list span the screen edge to edge.
/// Used for the club sub-tabs, which scroll with the content in the prototype (`data-club-tabs` inside `.app-main`).
class ClubBleed extends StatelessWidget {
  const ClubBleed({super.key, required this.child, this.inset = 16});
  final Widget child;
  final double inset;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => OverflowBox(
          fit: OverflowBoxFit.deferToChild,
          minWidth: c.maxWidth + inset * 2,
          maxWidth: c.maxWidth + inset * 2,
          child: child,
        ),
      );
}

/// [RallyChip] that scales down (never clips) when its slot is narrower than the chip.
class ClubChip extends StatelessWidget {
  const ClubChip({super.key, required this.label, this.icon, this.tone = ChipTone.neutral, this.large = false, this.leading});
  final String label;
  final IconData? icon;
  final ChipTone tone;
  final bool large;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: RallyChip(label: label, icon: icon, tone: tone, large: large, leading: leading),
      );
}
