import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// One `.seg` button: optional leading icon (ms-sm 18), label and trailing widget (e.g. "Sắp có" chip).
class SegItem<T> {
  const SegItem(this.value, this.label, {this.icon, this.trailing, this.disabled = false});
  final T value;
  final String label;
  final IconData? icon;
  final Widget? trailing;
  final bool disabled;
}

/// `.seg` with icons / trailing chips / disabled buttons (core RallySegmented is text-only).
/// Thumb slides with transform .45s spring; labels 13px w700, muted → ink (.25s); disabled = opacity .55.
class RichSegmented<T> extends StatelessWidget {
  const RichSegmented({super.key, required this.items, required this.value, required this.onChanged, this.onDisabledTap});
  final List<SegItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final ValueChanged<T>? onDisabledTap;

  @override
  Widget build(BuildContext context) {
    // No match (e.g. gender not set yet) → no thumb.
    final found = items.indexWhere((i) => i.value == value);
    final idx = found.clamp(0, items.length - 1);
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 8) / items.length;
      return Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(children: [
          if (found >= 0) AnimatedPositioned(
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
          Row(children: [
            for (final it in items)
              Expanded(
                child: MouseRegion(
                  cursor: it.disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => it.disabled ? onDisabledTap?.call(it.value) : onChanged(it.value),
                    child: Opacity(
                      opacity: it.disabled ? .55 : 1,
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: it.value == value ? AppColors.ink900 : AppColors.muted),
                        duration: const Duration(milliseconds: 250),
                        builder: (_, col, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          if (it.icon != null) ...[Icon(it.icon, size: 18, color: col), const SizedBox(width: 5)],
                          Flexible(child: Text(it.label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(fontSize: 13, height: 1.1, fontWeight: FontWeight.w700, color: col))),
                          if (it.trailing != null) ...[const SizedBox(width: 5), it.trailing!],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      );
    });
  }
}

/// `.chip.chip-select.chip-lg`: 32px pill, #EEF0F6 → [activeColor] + white, check/icon shown only when active,
/// `.pop` (scale 1 → 1.18 → 1, .45s spring) on every tap. Core RallyChoiceChip is the outlined variant.
class SelectChip extends StatefulWidget {
  const SelectChip({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.activeColor = AppColors.court600});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color activeColor;
  @override
  State<SelectChip> createState() => _SelectChipState();
}

class _SelectChipState extends State<SelectChip> with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  double _scale(double t) => t < .4 ? 1 + .18 * AppMotion.spring.transform(t / .4) : 1.18 - .18 * AppMotion.spring.transform((t - .4) / .6);

  @override
  Widget build(BuildContext context) {
    final on = widget.selected;
    final fg = on ? Colors.white : AppColors.ink700;
    return Semantics(
      button: true,
      selected: on,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () {
            _pop.forward(from: 0);
            widget.onTap();
          },
          child: AnimatedBuilder(
            animation: _pop,
            builder: (_, child) => Transform.scale(scale: _pop.isAnimating ? _scale(_pop.value) : 1, child: child),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: on ? widget.activeColor : AppColors.ink100, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (on && widget.icon != null) ...[Icon(widget.icon, size: 14, color: fg), const SizedBox(width: 4)],
                Text(widget.label, style: AppText.smallStrong.copyWith(fontSize: 13, color: fg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
