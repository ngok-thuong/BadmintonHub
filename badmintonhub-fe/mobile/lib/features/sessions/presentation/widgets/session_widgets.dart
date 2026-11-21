// Shared building blocks for the sessions screens: dark slot grid tiles, mini map, date options,
// toggle row, dashed borders.
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Rounded dashed border.
class DashedRRectPainter extends CustomPainter {
  const DashedRRectPainter({required this.color, this.radius = 18, this.strokeWidth = 1.5, this.dash = 5, this.gap = 4});
  final Color color;
  final double radius, strokeWidth, dash, gap;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius((Offset.zero & size).deflate(strokeWidth / 2), Radius.circular(radius));
    final path = Path()..addRRect(rr);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(DashedRRectPainter old) => old.color != color;
}

/// Occupied slot on a dark card (`.slot`).
class SlotTile extends StatelessWidget {
  const SlotTile({super.key, required this.no, required this.initials, required this.name, required this.elo, this.tint = 0, this.me = false, this.checkedIn = false, this.star = false, this.onTap, this.highlight = false, this.inkAvatar = false});
  final int no;
  final String initials, name;
  final int elo;
  final int tint;
  final bool me, checkedIn, star, highlight;

  /// `av-ink` avatar without the is-me slot highlight.
  final bool inkAvatar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hl = me || highlight;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.base,
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
        decoration: BoxDecoration(
          color: hl ? AppColors.lime400.withValues(alpha: .1) : Colors.white.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hl ? AppColors.lime400.withValues(alpha: .4) : Colors.white.withValues(alpha: .08)),
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          SizedBox(
            width: double.infinity,
            child: Column(children: [
              RallyAvatar(initials: initials, tint: tint, me: me || inkAvatar),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 11.5, height: 14 / 11.5))),
                if (star) const Icon(Symbols.star_rounded, size: 12, color: AppColors.gold400, fill: 1),
              ]),
              const SizedBox(height: 6),
              Text(fmtElo(elo), style: AppText.num(10.5, weight: FontWeight.w500, color: Colors.white54, height: 12 / 10.5)),
            ]),
          ),
          Positioned(top: -6, left: 4, child: Text('$no', style: AppText.num(9.5, color: hl ? AppColors.lime400 : Colors.white38))),
          Positioned(
            top: -6,
            right: 2,
            child: AnimatedScale(
              scale: checkedIn ? 1 : 0,
              duration: const Duration(milliseconds: 450),
              curve: AppMotion.spring,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                child: const Icon(Symbols.check_rounded, size: 12, color: AppColors.ink900, weight: 800),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Free slot: dashed lime border that blinks (`.slot-empty`).
class EmptySlotTile extends StatelessWidget {
  const EmptySlotTile({super.key, required this.no, required this.label, this.onTap, this.blink = true, this.dim = false});
  final int no;
  final String label;
  final VoidCallback? onTap;
  final bool blink, dim;

  @override
  Widget build(BuildContext context) {
    Widget tile(double t) => CustomPaint(
          painter: DashedRRectPainter(color: AppColors.lime400.withValues(alpha: .85 - .6 * t)),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .45 * t), blurRadius: 18, spreadRadius: -2)],
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              SizedBox(
                width: double.infinity,
                child: Column(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: AppColors.lime400.withValues(alpha: .12), shape: BoxShape.circle),
                    child: const Icon(Symbols.add_rounded, color: AppColors.lime400),
                  ),
                  const SizedBox(height: 6),
                  // white-space: nowrap — the label may spill past the tile like the prototype.
                  Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: AppText.smallStrong.copyWith(color: AppColors.lime400, fontSize: 11.5, height: 14 / 11.5)),
                  const SizedBox(height: 6),
                  Text('còn trống', style: AppText.num(10.5, weight: FontWeight.w500, color: AppColors.lime400.withValues(alpha: .7), height: 12 / 10.5)),
                ]),
              ),
              Positioned(top: -6, left: 4, child: Text('$no', style: AppText.num(9.5, color: AppColors.lime400.withValues(alpha: .6)))),
            ]),
          ),
        );
    final body = blink ? _Blink(builder: tile) : tile(0);
    return GestureDetector(onTap: onTap, child: Opacity(opacity: dim ? .55 : 1, child: body));
  }
}

class _Blink extends StatefulWidget {
  const _Blink({required this.builder});
  final Widget Function(double t) builder;
  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, _) => widget.builder(Curves.easeInOut.transform(_c.value)));
}

/// 4-column grid of slot tiles with staggered pop-in.
class SlotGrid extends StatelessWidget {
  const SlotGrid({super.key, required this.children, this.footer});
  final List<Widget> children;
  final Widget? footer;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var r = 0; r < children.length; r += 4) {
      rows.add(Padding(
        padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var c = r; c < r + 4; c++) ...[
            if (c > r) const SizedBox(width: 10),
            Expanded(
              child: c < children.length
                  ? children[c].animate(delay: (c * 60).ms).scaleXY(begin: .6, end: 1, duration: 500.ms, curve: AppMotion.spring).fadeIn(duration: 300.ms).moveY(begin: 10, end: 0, duration: 500.ms)
                  : const SizedBox(),
            ),
          ],
        ]),
      ));
    }
    if (footer != null) rows.add(Padding(padding: const EdgeInsets.only(top: 10), child: footer));
    return Column(children: rows);
  }
}

/// Stylised map preview with a lime pin dropping in and a pulse ring (`.map`).
class MiniMap extends StatefulWidget {
  const MiniMap({super.key, this.height = 128, this.action});
  final double height;
  final Widget? action;
  @override
  State<MiniMap> createState() => _MiniMapState();
}

class _MiniMapState extends State<MiniMap> with TickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  late final AnimationController _pin = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    Future.delayed(400.ms, () {
      if (mounted) _pin.forward();
    });
  }

  @override
  void dispose() {
    _ring.dispose();
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: widget.height,
          child: Stack(children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: Listenable.merge([_ring, _pin]),
                builder: (_, _) => CustomPaint(painter: _MapPainter(ring: _ring.value, pin: _pin.value)),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), boxShadow: AppShadows.card),
                child: Row(children: [
                  const Icon(Symbols.two_wheeler_rounded, size: 14, color: AppColors.court600),
                  const SizedBox(width: 4),
                  Text('Khoảng 4 phút', style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.ink700)),
                ]),
              ),
            ),
            if (widget.action != null) Positioned(right: 12, bottom: 12, child: widget.action!),
          ]),
        ),
      );
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.ring, required this.pin});
  final double ring, pin;
  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 360 × 128, "slice" → scale to cover.
    final s = math.max(size.width / 360, size.height / 128);
    canvas.translate((size.width - 360 * s) / 2, (size.height - 128 * s) / 2);
    canvas.scale(s);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 360, 128), Paint()..color = const Color(0xFFE8EEF9));
    // Exact port of the inline SVG in session-detail.html / session-join.html.
    final road = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(-10, 92)
        ..cubicTo(80, 80, 140, 110, 220, 86)
        ..cubicTo(300, 62, 330, 60, 380, 70),
      road..strokeWidth = 14,
    );
    canvas.drawLine(const Offset(120, -10), const Offset(150, 140), road..strokeWidth = 10);
    canvas.drawLine(const Offset(250, -10), const Offset(230, 140), road..strokeWidth = 8);
    final block = Paint()..color = const Color(0xFFDCE6F7);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(20, 14, 80, 44), const Radius.circular(8)), block);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(170, 10, 50, 50), const Radius.circular(8)), Paint()..color = const Color(0xFFD6F0DD));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(270, 96, 70, 30), const Radius.circular(8)), block);
    // Route (me → venue): stroke-dasharray="2 7", round caps.
    final route = Path()
      ..moveTo(60, 110)
      ..cubicTo(110, 100, 150, 70, 196, 58);
    final dash = Paint()
      ..color = AppColors.court600
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final m in route.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 2, m.length)), dash);
      }
    }
    canvas.drawCircle(const Offset(60, 110), 6, Paint()..color = AppColors.court600);
    canvas.drawCircle(
      const Offset(60, 110),
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // .pulse-ring: scale .4 → 2.2, opacity .8 → 0 (ease-out, 2s), on an element at opacity .6.
    final rk = Curves.easeOut.transform(ring);
    canvas.drawCircle(const Offset(196, 56), 10 * (.4 + 1.8 * rk), Paint()..color = AppColors.lime400.withValues(alpha: (.6 * .8 * (1 - rk)).clamp(0, 1)));
    // .pin: drop from -40px at scale .6, transform-origin bottom centre (196, 58).
    final pk = AppMotion.spring.transform(pin);
    canvas.save();
    canvas.translate(196, 58 - 40 * (1 - pk));
    canvas.scale(.6 + .4 * pk);
    canvas.translate(-196, -58);
    final a = pin.clamp(0.0, 1.0);
    final pinPath = Path()
      ..moveTo(196, 58)
      ..cubicTo(186, 46, 182, 40, 182, 34)
      ..arcToPoint(const Offset(210, 34), radius: const Radius.circular(14), largeArc: true)
      ..cubicTo(210, 40, 206, 46, 196, 58)
      ..close();
    canvas.drawPath(pinPath, Paint()..color = AppColors.ink900.withValues(alpha: a));
    canvas.drawCircle(const Offset(196, 34), 5.5, Paint()..color = AppColors.lime400.withValues(alpha: a));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.ring != ring || old.pin != pin;
}

/// Ink-when-active date option (`.date-opt`), used on invite + join.
class DateOption extends StatelessWidget {
  const DateOption({super.key, required this.kicker, required this.title, required this.sub, required this.active, required this.onTap, this.tick = false, this.compact = false});
  final String kicker, title, sub;
  final bool active, tick;

  /// join page variant: padding 10/12, radius 16, 14px title.
  final bool compact;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.easeOut,
          padding: compact ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10) : const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: active ? AppColors.ink900 : Colors.white,
            borderRadius: BorderRadius.circular(compact ? 16 : 18),
            border: Border.all(color: active ? AppColors.ink900 : AppColors.line, width: 1.5),
            boxShadow: active ? const [BoxShadow(color: Color(0xB30B1026), blurRadius: 26, spreadRadius: -14, offset: Offset(0, 12))] : null,
          ),
          child: Stack(children: [
            SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kicker.toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .84, height: 1.5, color: active ? AppColors.lime400 : AppColors.muted)),
                Text(title, style: AppText.h3.copyWith(fontSize: compact ? 14 : 15, fontWeight: FontWeight.w800, height: 1.5, letterSpacing: compact ? 0 : -.3, color: active ? Colors.white : AppColors.text)),
                Text(sub, style: AppText.num(12, weight: FontWeight.w500, height: 1.5, color: active ? Colors.white.withValues(alpha: .65) : AppColors.muted)),
              ]),
            ),
            if (tick)
              Positioned(
                top: 0,
                right: 0,
                child: AnimatedScale(
                  scale: active ? 1 : 0,
                  duration: AppMotion.base,
                  curve: AppMotion.spring,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                    child: const Icon(Symbols.check_rounded, size: 14, color: AppColors.ink900),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Row with icon tile, title/subtitle and adaptive switch.
class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.title, this.subtitle, this.icon, this.iconBg = AppColors.ink100, this.iconFg = AppColors.ink900, required this.value, required this.onChanged, this.subtitleWidget});
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final IconData? icon;
  final Color iconBg, iconFg;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            if (icon != null) ...[IconTile(icon: icon!, bg: iconBg, fg: iconFg), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
                DefaultTextStyle.merge(
                  style: const TextStyle(height: 1.5),
                  child: subtitleWidget ?? (subtitle != null ? Text(subtitle!, style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)) : const SizedBox.shrink()),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            RallyToggle(value: value, onChanged: onChanged),
          ]),
        ),
      );
}

/// `.toggle` — 46×28 pill, court when on, white 22px knob sliding 18px with the spring curve.
class RallyToggle extends StatelessWidget {
  const RallyToggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        child: GestureDetector(
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 46,
            height: 28,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: value ? AppColors.court600 : const Color(0xFFD6DAE6), borderRadius: BorderRadius.circular(99)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 350),
              curve: AppMotion.spring,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x400B1026), blurRadius: 6, offset: Offset(0, 2))],
                ),
              ),
            ),
          ),
        ),
      );
}

/// `input[type=range].range` — 6px track (court fill up to the value, #E4E7F0 after), 24px white thumb with a 3px court ring.
class RallyRange extends StatelessWidget {
  const RallyRange({super.key, required this.value, required this.min, required this.max, this.step = 1, required this.onChanged, this.onChangeEnd});
  final double value, min, max, step;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  double _snap(double v) => ((v - min) / step).round() * step + min;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final t = ((value - min) / (max - min)).clamp(0.0, 1.0);
          // Native range: thumb centre travels from 12 to w-12.
          double toValue(double dx) => _snap(min + ((dx - 12) / (w - 24)).clamp(0.0, 1.0) * (max - min)).clamp(min, max);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onChanged(toValue(d.localPosition.dx)),
            onTapUp: (_) => onChangeEnd?.call(value),
            onHorizontalDragUpdate: (d) => onChanged(toValue(d.localPosition.dx)),
            onHorizontalDragEnd: (_) => onChangeEnd?.call(value),
            child: SizedBox(
              height: 24,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      gradient: LinearGradient(colors: const [AppColors.court600, AppColors.court600, AppColors.line, AppColors.line], stops: [0, t, t, 1]),
                    ),
                  ),
                  Positioned(
                    left: 12 + t * (w - 24) - 12,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.court600, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x801E5BFF), blurRadius: 10, spreadRadius: -2, offset: Offset(0, 4))],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

/// `.chip.chip-lg.chip-select` — grey pill, ink when active, `pop` (scale 1→1.18→1) when picked.
class SelectChip extends StatefulWidget {
  const SelectChip({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.leading, this.count});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;
  final String? count;
  @override
  State<SelectChip> createState() => _SelectChipState();
}

class _SelectChipState extends State<SelectChip> {
  int _pop = 0;
  @override
  Widget build(BuildContext context) {
    final fg = widget.selected ? Colors.white : AppColors.ink700;
    final chip = AnimatedContainer(
      duration: AppMotion.fast,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: widget.selected ? AppColors.ink900 : AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 4)],
          if (widget.icon != null) ...[Icon(widget.icon, size: 14, color: fg), const SizedBox(width: 4)],
          Text(widget.label, style: AppText.smallStrong.copyWith(fontSize: 13, color: fg)),
          if (widget.count != null) ...[const SizedBox(width: 4), Text(widget.count!, style: AppText.num(13, color: fg.withValues(alpha: .7)))],
        ],
      ),
    );
    return GestureDetector(
      onTap: () {
        setState(() => _pop++);
        widget.onTap();
      },
      child: _pop == 0
          ? chip
          : chip
              .animate(key: ValueKey(_pop))
              .scaleXY(begin: 1, end: 1.18, duration: 180.ms, curve: Curves.easeOut)
              .then()
              .scaleXY(begin: 1, end: 1 / 1.18, duration: 270.ms, curve: AppMotion.spring),
    );
  }
}

/// Generic `.chip` (24px) with optional Space Grotesk label (`.num`), filled icon and outline variant.
class FlatChip extends StatelessWidget {
  const FlatChip({
    super.key,
    required this.label,
    this.icon,
    this.bg = AppColors.ink100,
    this.fg = AppColors.ink700,
    this.num = false,
    this.filledIcon = false,
    this.outline = false,
    this.iconColor,
  });
  final String label;
  final IconData? icon;
  final Color bg, fg;
  final Color? iconColor;
  final bool num, filledIcon, outline;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: outline ? Colors.transparent : bg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: outline ? Border.all(color: AppColors.line, width: 1.5) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: iconColor ?? fg, fill: filledIcon ? 1 : 0), const SizedBox(width: 4)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: num ? AppText.num(11.5, color: fg) : AppText.smallStrong.copyWith(fontSize: 11.5, color: fg),
              ),
            ),
          ],
        ),
      );
}

/// Square icon-only button with the `.btn` press spring: `.icon-btn !w-8 !h-8` (32, transparent) or
/// `.btn-glass w-12 !px-0` (48, glass). RallyButton has no icon-only mode (an empty label keeps the gap).
class SquareIconBtn extends StatelessWidget {
  const SquareIconBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 48,
    this.bg,
    this.fg = Colors.white,
    this.glass = true,
    this.iconSize,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final Color? bg;
  final Color fg;
  final bool glass;
  final double? iconSize;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: PressScale(
          scale: .965,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bg ?? (glass ? Colors.white.withValues(alpha: .1) : Colors.transparent),
              borderRadius: BorderRadius.circular(size >= 44 ? AppRadius.button : 99),
              border: glass && bg == null ? Border.all(color: Colors.white.withValues(alpha: .14)) : null,
            ),
            child: Icon(icon, size: iconSize ?? (size >= 44 ? 22 : 18), color: fg),
          ),
        ),
      );
}

/// `.seg` with rich segments (icon + label + optional trailing chip). Thumb slides with .45s spring.
class RichSegmented<T> extends StatelessWidget {
  const RichSegmented({super.key, required this.segments, required this.value, required this.onChanged});
  final List<(T, IconData?, String, Widget?)> segments;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final idx = segments.indexWhere((s) => s.$1 == value).clamp(0, segments.length - 1);
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 8) / segments.length;
        return Container(
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 450),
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
                child: Row(
                  children: [
                    for (final (k, icon, label, trailing) in segments)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(k),
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(end: k == value ? AppColors.ink900 : AppColors.muted),
                            duration: const Duration(milliseconds: 250),
                            builder: (_, col, _) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icon != null) ...[Icon(icon, size: 18, color: col), const SizedBox(width: 5)],
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.label.copyWith(color: col),
                                  ),
                                ),
                                if (trailing != null) ...[const SizedBox(width: 5), trailing],
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Forwards vertical drags on an overlay (sticky dock) to [controller], so it behaves like content inside the scroll.
class DragToScroll extends StatefulWidget {
  const DragToScroll({super.key, required this.controller, required this.child});
  final ScrollController controller;
  final Widget child;
  @override
  State<DragToScroll> createState() => _DragToScrollState();
}

class _DragToScrollState extends State<DragToScroll> {
  Drag? _drag;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onVerticalDragStart: (d) => _drag = widget.controller.hasClients ? widget.controller.position.drag(d, () => _drag = null) : null,
        onVerticalDragUpdate: (d) => _drag?.update(d),
        onVerticalDragEnd: (d) => _drag?.end(d),
        onVerticalDragCancel: () => _drag?.cancel(),
        child: widget.child,
      );
}

/// 0→1 after [delay] ms over [ms] ms with ease-out (CSS width transition with a setTimeout delay).
class DelayedFill extends StatelessWidget {
  const DelayedFill({super.key, required this.delay, required this.ms, required this.builder});
  final int delay, ms;
  final Widget Function(double t) builder;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: delay + ms),
        curve: Interval(delay / (delay + ms), 1, curve: AppMotion.easeOut),
        builder: (_, t, _) => builder(t),
      );
}

/// Full-width `.progress` (RallyProgressBar shrinks to its fill inside a centred Column).
class FullProgress extends StatelessWidget {
  const FullProgress({super.key, required this.value, this.color = AppColors.court600, this.track, this.height = 8});
  final double value;
  final Color color;
  final Color? track;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: RallyProgressBar(value: value, color: color, track: track, height: height),
      );
}

/// `.chip.chip-glass.num` — glass chip whose label uses Space Grotesk tabular figures (RallyChip is text-font only).
class GlassNumChip extends StatelessWidget {
  const GlassNumChip({super.key, required this.label, this.icon});
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: Colors.white), const SizedBox(width: 4)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.num(11.5, color: Colors.white),
              ),
            ),
          ],
        ),
      );
}

/// Small "kicker" text in court blue.
class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.color = AppColors.court600});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: AppText.micro.copyWith(color: color, letterSpacing: .8));
}

/// Bulleted rule line with a court-blue icon.
class InfoLine extends StatelessWidget {
  const InfoLine({super.key, required this.icon, required this.child});
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppColors.court600),
          const SizedBox(width: 8),
          Expanded(child: DefaultTextStyle.merge(style: AppText.body.copyWith(fontSize: 12.5, color: AppColors.ink700, height: 1.5), child: child)),
        ]),
      );
}

/// Glass info box inside a hero card.
class GlassInfo extends StatelessWidget {
  const GlassInfo({super.key, required this.label, required this.value, this.sub, this.subLime = false, this.subNum = false});
  final String label, value;
  final String? sub;
  final bool subLime, subNum;
  @override
  Widget build(BuildContext context) => GlassPanel(
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppText.small.copyWith(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600, height: 1.5)),
            Text(value, style: AppText.bodyStrong.copyWith(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w700, height: 1.5)),
            if (sub != null)
              Text(sub!, style: subLime ? AppText.num(14, color: AppColors.lime400, height: 1.5) : (subNum ? AppText.num(12, weight: FontWeight.w500, color: Colors.white70, height: 1.5) : AppText.small.copyWith(fontSize: 12, color: Colors.white70, height: 1.5))),
          ]),
        ),
      );
}
