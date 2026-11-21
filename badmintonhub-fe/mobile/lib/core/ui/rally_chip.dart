import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'typography.dart';

enum ChipTone { neutral, court, lime, limeSoft, coral, gold, ink, glass, outline, stripe }

/// `.chip` family (24px, 11.5px w700; `.chip-lg` 32px, 13px). `stripe` = rally stripe (LIVE / TỐI NAY only):
/// `repeating-linear-gradient(-45deg, lime 0 8px, #C2EE22 8px 16px)`.
/// [height] covers page-level overrides (e.g. `!h-5` = 20); [iconFill] = `ms-fill`; [num] = Space Grotesk label.
class RallyChip extends StatelessWidget {
  const RallyChip({super.key, required this.label, this.icon, this.tone = ChipTone.neutral, this.large = false, this.leading, this.height, this.iconFill = false, this.num = false, this.fontSize});
  final String label;
  final IconData? icon;
  final ChipTone tone;
  final bool large;
  final Widget? leading;
  final double? height;
  final bool iconFill;
  final bool num;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.neutral => (AppColors.ink100, AppColors.ink700),
      ChipTone.court => (AppColors.court100, AppColors.court700),
      ChipTone.lime => (AppColors.lime400, AppColors.ink900),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      ChipTone.coral => (AppColors.coral100, AppColors.coral600),
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      ChipTone.ink => (AppColors.ink900, Colors.white),
      ChipTone.glass => (Colors.white.withValues(alpha: .12), Colors.white),
      ChipTone.outline => (Colors.transparent, AppColors.ink700),
      ChipTone.stripe => (AppColors.lime400, AppColors.ink900),
    };
    final h = height ?? (large ? 32.0 : 24.0);
    final fs = fontSize ?? (large ? 13.0 : 11.5);
    final small = h <= 20;
    final body = Container(
      height: h,
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : (small ? 7 : 9)),
      decoration: BoxDecoration(
        color: tone == ChipTone.stripe ? null : bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: tone == ChipTone.outline ? Border.all(color: AppColors.line, width: 1.5) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (leading != null) ...[leading!, const SizedBox(width: 4)],
        if (icon != null) ...[Icon(icon, size: large ? 16 : (small ? 12 : 14), color: fg, fill: iconFill ? 1 : 0), const SizedBox(width: 4)],
        Text(label, style: num ? AppText.num(fs, color: fg) : AppText.smallStrong.copyWith(fontSize: fs, color: fg)),
      ]),
    );
    if (tone != ChipTone.stripe) return body;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: CustomPaint(painter: const RallyStripePainter(), child: body),
    );
  }
}

/// `repeating-linear-gradient(-45deg, #D4FF3A 0 8px, #C2EE22 8px 16px)` at true pixel size (independent of box size).
class RallyStripePainter extends CustomPainter {
  const RallyStripePainter({this.a = AppColors.lime400, this.b = const Color(0xFFC2EE22), this.band = 8});
  final Color a, b;
  final double band;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    // Bands are perpendicular to the -45° gradient axis, i.e. lines running "/" with an 8px perpendicular width.
    final p = Paint()..color = b;
    const r2 = 1.4142135623730951;
    final step = band * 2 * r2; // horizontal distance between band starts
    final w = band * r2;
    for (var x = -size.height + band * r2; x < size.width + size.height; x += step) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + w, size.height)
        ..lineTo(x + w + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(RallyStripePainter old) => old.a != a || old.b != b || old.band != band;
}

/// `.chip.chip-select`: #EEF0F6 fill (no border) → [activeColor] + white when selected, `.pop` (scale 1 → 1.18 → 1,
/// .45s spring) on every tap. [large] = `.chip-lg` (32px, 13px, default); [height] + [expand] cover the
/// `!h-10 justify-center` grid variants; [iconWhenActive] shows the icon only while selected (check marks);
/// [trailing] = small count text after the label.
class RallyChoiceChip extends StatefulWidget {
  const RallyChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.large = true,
    this.height,
    this.num = false,
    this.fontSize,
    this.maxLines = 1,
    this.activeColor = AppColors.ink900,
    this.iconWhenActive = false,
    this.leading,
    this.trailing,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool large;
  final double? height;
  final bool num;
  final double? fontSize;
  final int maxLines;
  final Color activeColor;
  final bool iconWhenActive;
  final Widget? leading;
  final String? trailing;
  @override
  State<RallyChoiceChip> createState() => _RallyChoiceChipState();
}

class _RallyChoiceChipState extends State<RallyChoiceChip> {
  int _pop = 0;
  @override
  Widget build(BuildContext context) {
    final fg = widget.selected ? Colors.white : AppColors.ink700;
    final fs = widget.fontSize ?? (widget.large ? 13.0 : 11.5);
    final grid = widget.height != null;
    final showIcon = widget.icon != null && (!widget.iconWhenActive || widget.selected);
    final text = Text(
      widget.label,
      maxLines: widget.maxLines,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: widget.num ? AppText.num(fs, color: fg) : AppText.smallStrong.copyWith(fontSize: fs, height: widget.maxLines > 1 ? 13 / fs : null, color: fg),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _pop++);
          widget.onTap();
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_pop),
          tween: Tween(begin: _pop == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 450),
          builder: (_, t, child) {
            // @keyframes pop: 1 → 1.18 (40%) → 1, eased with the spring curve.
            final double s = t < .4 ? 1 + .18 * AppMotion.spring.transform(t / .4) : 1 + .18 * (1 - AppMotion.spring.transform((t - .4) / .6));
            return Transform.scale(scale: s, child: child);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: widget.height ?? (widget.large ? 32 : 24),
            padding: EdgeInsets.symmetric(horizontal: grid ? 2 : (widget.large ? 12 : 9)),
            alignment: grid ? Alignment.center : null,
            decoration: BoxDecoration(color: widget.selected ? widget.activeColor : AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(mainAxisSize: grid ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 4)],
              if (showIcon) ...[Icon(widget.icon, size: widget.large ? 16 : 14, color: fg), const SizedBox(width: 4)],
              if (grid) Flexible(child: text) else text,
              if (widget.trailing != null) ...[
                const SizedBox(width: 4),
                Text(widget.trailing!, style: AppText.num(fs - 1, color: widget.selected ? Colors.white70 : AppColors.muted)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// `input.toggle` (iOS look on both platforms, as in the prototype): 46×28 track #D6DAE6 → court when on, 22px white
/// knob sliding 18px with the .35s spring; `onChanged == null` = disabled (dimmed). [small] = 40×24 inline variant.
class RallyToggle extends StatelessWidget {
  const RallyToggle({super.key, required this.value, required this.onChanged, this.small = false, this.activeColor = AppColors.court600});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool small;
  final Color activeColor;
  @override
  Widget build(BuildContext context) {
    final w = small ? 40.0 : 46.0, h = small ? 24.0 : 28.0, k = h - 6;
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: MouseRegion(
        cursor: onChanged == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: Opacity(
            opacity: onChanged == null ? .45 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: w,
              height: h,
              decoration: BoxDecoration(color: value ? activeColor : const Color(0xFFD6DAE6), borderRadius: BorderRadius.circular(99)),
              child: Stack(children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 350),
                  curve: AppMotion.spring,
                  left: value ? w - k - 3 : 3,
                  top: 3,
                  child: Container(
                    width: k,
                    height: k,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x400B1026), blurRadius: 6, offset: Offset(0, 2))]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
