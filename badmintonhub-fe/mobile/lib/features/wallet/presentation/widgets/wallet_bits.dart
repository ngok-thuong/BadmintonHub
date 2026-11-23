// Small wallet-only building blocks that the shared core/ui kit does not cover yet:
//   WalletSeg   ← `.seg` with an icon / trailing badge per segment (core RallySegmented is text-only)
//   MiniChip    ← `.chip !h-5 !text-[10.5px]` (20px chip used in ledger / debt rows)
//   ShineSweep  ← `.shine` 5s diagonal light sweep over the balance hero
//   PopOnChange ← `.pop` keyframes (scale 1 → 1.18 → 1, spring) whenever [trigger] changes
//   ReceiptThumb← `.receipt-thumb` striped paper thumbnail
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

class WalletSegItem {
  const WalletSegItem(this.label, {this.icon, this.badge});
  final String label;
  final IconData? icon;
  final Widget? badge;
}

/// `.seg`: grey track, white thumb sliding with the spring curve (.45s), 36px buttons, 13px/700 labels.
class WalletSeg<T> extends StatelessWidget {
  const WalletSeg({super.key, required this.items, required this.value, required this.onChanged});
  final Map<T, WalletSegItem> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final keys = items.keys.toList();
    final idx = keys.indexOf(value).clamp(0, keys.length - 1);
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 8) / keys.length;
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
              Row(
                children: [
                  for (final k in keys)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: k == value,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(k),
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(end: k == value ? AppColors.ink900 : AppColors.muted),
                            duration: const Duration(milliseconds: 250),
                            builder: (_, color, _) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (items[k]!.icon != null) ...[Icon(items[k]!.icon, size: 16, color: color), const SizedBox(width: 5)],
                                Flexible(
                                  child: Text(
                                    items[k]!.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.label.copyWith(color: color),
                                  ),
                                ),
                                if (items[k]!.badge != null) ...[const SizedBox(width: 5), items[k]!.badge!],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 20px-high chip with 10.5px label.
class MiniChip extends StatelessWidget {
  const MiniChip({super.key, required this.label, this.icon, this.tone = ChipTone.neutral});
  final String label;
  final IconData? icon;
  final ChipTone tone;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.court => (AppColors.court100, AppColors.court700),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      ChipTone.coral => (AppColors.coral100, AppColors.coral600),
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      _ => (AppColors.ink100, AppColors.ink700),
    };
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 3)],
          Text(label, style: AppText.smallStrong.copyWith(fontSize: 10.5, height: 1, color: fg)),
        ],
      ),
    );
  }
}

/// `.shine`: transparent → white 8% → transparent band at 105°, idle 60% of a 5s loop, then sweeps left→right.
class ShineSweep extends StatefulWidget {
  const ShineSweep({super.key, this.borderRadius = AppRadius.hero});
  final double borderRadius;
  @override
  State<ShineSweep> createState() => _ShineSweepState();
}

class _ShineSweepState extends State<ShineSweep> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => setState(() => _t = (e.inMilliseconds % 5000) / 5000))..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: CustomPaint(painter: _ShinePainter(_t), size: Size.infinite),
      ),
    );
  }
}

class _ShinePainter extends CustomPainter {
  _ShinePainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t < .6) return;
    final k = Curves.easeInOut.transform((t - .6) / .4);
    // background-size 250%, position 120% → -120%  ⇒ band centre travels from -0.55W to 3.05W.
    final w = size.width;
    final cx = -.55 * w + 3.6 * w * k;
    const dir = Offset(.966, .259); // 105deg
    final half = .25 * w;
    final c = Offset(cx, size.height / 2);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromPoints(c - dir * half, c + dir * half)),
    );
  }

  @override
  bool shouldRepaint(_ShinePainter old) => old.t != t;
}

/// Plays `.pop` (scale 1 → 1.18 → 1 over 450ms, spring) whenever [trigger] changes (not on first build).
class PopOnChange extends StatefulWidget {
  const PopOnChange({super.key, required this.trigger, required this.child, this.peak = 1.18});
  final Object trigger;
  final Widget child;
  final double peak;
  @override
  State<PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<PopOnChange> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void didUpdateWidget(PopOnChange old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final v = _c.value;
      final s = v < .4
          ? 1 + (widget.peak - 1) * AppMotion.spring.transform(v / .4)
          : widget.peak - (widget.peak - 1) * AppMotion.spring.transform((v - .4) / .6);
      return Transform.scale(scale: _c.isAnimating ? s : 1, child: child);
    },
    child: widget.child,
  );
}

/// `.receipt-thumb`: white→ink100 paper with grey text lines (and an optional coral stamp ring).
class ReceiptThumb extends StatelessWidget {
  const ReceiptThumb({super.key, this.width = 52, this.height = 64, this.stamp = true});
  final double width, height;
  final bool stamp;
  @override
  Widget build(BuildContext context) {
    final small = width < 48;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(small ? 8 : 10),
        border: Border.all(color: AppColors.line),
        gradient: const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [Colors.white, AppColors.ink100]),
      ),
      child: Stack(
        children: [
          Positioned(
            left: small ? 7 : 8,
            right: small ? 7 : 8,
            top: small ? 8 : 10,
            height: small ? 24 : 34,
            child: CustomPaint(painter: _LinesPainter(gap: small ? 6 : 7)),
          ),
          if (stamp)
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.coral500.withValues(alpha: .7), width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  _LinesPainter({required this.gap});
  final double gap;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppColors.ink300;
    for (double y = 0; y < size.height; y += gap) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), p);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => old.gap != gap;
}

/// `.live-dot` (8px) whose ping ring overflows instead of taking layout space like core LiveDot does.
class TightLiveDot extends StatelessWidget {
  const TightLiveDot({super.key, this.color = AppColors.lime400, this.size = 8});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: OverflowBox(
      maxWidth: size * 2.6,
      maxHeight: size * 2.6,
      child: LiveDot(color: color, size: size),
    ),
  );
}

/// `.field-label`: 12.5px/700 label with a 12.5px/500 muted hint on the right (6px above the input).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.hint});
  final String label;
  final Widget? hint;
  static TextStyle get hintStyle => AppText.small.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(child: Text(label, style: AppText.label.copyWith(fontSize: 12.5))),
        if (hint != null) DefaultTextStyle.merge(style: hintStyle, child: hint!),
      ],
    ),
  );
}

/// `.input` text (14.5px) and `textarea.input` (min-height 96, padding 12/14, line-height 21).
abstract final class WalletInput {
  static TextStyle get text => AppText.body.copyWith(fontSize: 14.5, height: 21 / 14.5);
  static InputDecoration area({String? hint}) => InputDecoration(
    hintText: hint,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    constraints: const BoxConstraints(minHeight: 96),
  );
}

/// `.input:focus` → 4px court ring at 12% (the theme only recolours the border).
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child});
  final Widget child;
  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;
  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (f) => setState(() => _focused = f),
    child: AnimatedContainer(
      duration: AppMotion.fast,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.button),
        boxShadow: [BoxShadow(color: AppColors.court600.withValues(alpha: _focused ? .12 : 0), spreadRadius: 4)],
      ),
      child: widget.child,
    ),
  );
}
