// Shared building blocks for the sessions screens: dark slot grid tiles, mini map, date options,
// toggle row, dashed borders.
import 'dart:math' as math;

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
  const SlotTile({super.key, required this.no, required this.initials, required this.name, required this.elo, this.tint = 0, this.me = false, this.checkedIn = false, this.star = false, this.onTap, this.highlight = false});
  final int no;
  final String initials, name;
  final int elo;
  final int tint;
  final bool me, checkedIn, star, highlight;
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
              RallyAvatar(initials: initials, tint: tint, me: me),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 11.5))),
                if (star) const Icon(Symbols.star_rounded, size: 12, color: AppColors.gold400, fill: 1),
              ]),
              Text(fmtElo(elo), style: AppText.num(10.5, weight: FontWeight.w500, color: Colors.white54)),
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
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.smallStrong.copyWith(color: AppColors.lime400, fontSize: 11.5)),
                  Text('còn trống', style: AppText.num(10.5, weight: FontWeight.w500, color: AppColors.lime400.withValues(alpha: .7))),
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
                builder: (_, _) => CustomPaint(painter: _MapPainter(ring: _ring.value, pin: AppMotion.spring.transform(_pin.value))),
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
    final block = Paint()..color = const Color(0xFFDCE6F7);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(20, 14, 80, 44), const Radius.circular(8)), block);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(170, 10, 50, 50), const Radius.circular(8)), Paint()..color = const Color(0xFFD6F0DD));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(270, 96, 70, 30), const Radius.circular(8)), block);
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke;
    canvas.drawPath(Path()..moveTo(0, 80)..quadraticBezierTo(140, 66, 196, 74)..quadraticBezierTo(270, 82, 360, 70), road);
    canvas.drawLine(const Offset(130, 0), const Offset(150, 128), road);
    // Route (me → venue).
    canvas.drawPath(
      Path()..moveTo(60, 110)..quadraticBezierTo(120, 70, 196, 56),
      Paint()
        ..color = AppColors.court600.withValues(alpha: .6)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(60, 110), 6, Paint()..color = AppColors.court600);
    canvas.drawCircle(const Offset(60, 110), 6, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    final rs = .4 + 1.8 * ring;
    canvas.drawCircle(const Offset(196, 56), 10 * rs, Paint()..color = AppColors.lime400.withValues(alpha: (.8 * (1 - ring)).clamp(0, 1)));
    // Pin
    final dy = -40 * (1 - pin);
    canvas.save();
    canvas.translate(196, 56 + dy);
    canvas.scale(.6 + .4 * pin);
    final pinPath = Path()
      ..moveTo(0, 0)
      ..cubicTo(-4, -8, -13, -14, -13, -23)
      ..arcToPoint(const Offset(13, -23), radius: const Radius.circular(13))
      ..cubicTo(13, -14, 4, -8, 0, 0)
      ..close();
    canvas.drawPath(pinPath, Paint()..color = AppColors.ink900);
    canvas.drawCircle(const Offset(0, -23), 5.5, Paint()..color = AppColors.lime400);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.ring != ring || old.pin != pin;
}

/// Ink-when-active date option (`.date-opt`), used on invite + join.
class DateOption extends StatelessWidget {
  const DateOption({super.key, required this.kicker, required this.title, required this.sub, required this.active, required this.onTap, this.tick = false});
  final String kicker, title, sub;
  final bool active, tick;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.easeOut,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: active ? AppColors.ink900 : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: active ? AppColors.ink900 : AppColors.line, width: 1.5),
            boxShadow: active ? const [BoxShadow(color: Color(0xB30B1026), blurRadius: 26, spreadRadius: -14, offset: Offset(0, 12))] : null,
          ),
          child: Stack(children: [
            SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kicker.toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .8, color: active ? AppColors.lime400 : AppColors.muted)),
                Text(title, style: AppText.h3.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.text)),
                Text(sub, style: AppText.num(12, weight: FontWeight.w500, color: active ? Colors.white.withValues(alpha: .65) : AppColors.muted)),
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
                Text(title, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
                if (subtitleWidget != null) subtitleWidget! else if (subtitle != null) Text(subtitle!, style: AppText.small.copyWith(fontSize: 11.5)),
              ]),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: AppColors.court600),
          ]),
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
          Expanded(child: DefaultTextStyle.merge(style: AppText.body.copyWith(fontSize: 12.5, color: AppColors.ink700), child: child)),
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
            Text(label, style: AppText.small.copyWith(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600)),
            Text(value, style: AppText.bodyStrong.copyWith(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w700)),
            if (sub != null)
              Text(sub!, style: subLime ? AppText.num(14, color: AppColors.lime400) : (subNum ? AppText.num(12, weight: FontWeight.w500, color: Colors.white70) : AppText.small.copyWith(fontSize: 12, color: Colors.white70))),
          ]),
        ),
      );
}
