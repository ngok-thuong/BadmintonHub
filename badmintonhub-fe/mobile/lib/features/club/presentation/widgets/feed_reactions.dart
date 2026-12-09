// Reactions for Bảng tin: tap = 👍 toggle, long-press = ink picker 👍🔥🏸😂 (drag to pick), emojis fly up on choose.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';
import 'feed_parts.dart' show feedReactionLabel;

final _rand = math.Random();

/// Spawns [count] copies of [emoji] that float up from the widget owning [context].
void feedFlyEmoji(BuildContext context, String emoji, {int count = 4}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.attached) return;
  final origin = box.localToGlobal(Offset(box.size.width / 2, 0));
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Stack(
        children: [
          for (var k = 0; k < count; k++)
            _FlyingEmoji(emoji: emoji, origin: origin, dx: (_rand.nextDouble() - .5) * 80, index: k, onDone: k == count - 1 ? () => entry.remove() : null),
        ],
      ),
    ),
  );
  overlay.insert(entry);
}

class _FlyingEmoji extends StatefulWidget {
  const _FlyingEmoji({required this.emoji, required this.origin, required this.dx, required this.index, this.onDone});
  final String emoji;
  final Offset origin;
  final double dx;
  final int index;
  final VoidCallback? onDone;
  @override
  State<_FlyingEmoji> createState() => _FlyingEmojiState();
}

class _FlyingEmojiState extends State<_FlyingEmoji> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 900 + widget.index * 115),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.index * 65), () {
      if (mounted) _c.forward().whenComplete(() => widget.onDone?.call());
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) {
      final t = const Cubic(.2, .7, .3, 1).transform(_c.value);
      // keyframes: 0 → (.4dx, -40, ×1.4, α1) at 25% → (dx, -155, ×1, α0)
      final double x, y, s, o;
      if (t < .25) {
        final k = t / .25;
        x = widget.dx * .4 * k;
        y = -40 * k;
        s = .55 + .85 * k;
        o = k;
      } else {
        final k = (t - .25) / .75;
        x = widget.dx * (.4 + .6 * k);
        y = -40 - 115 * k;
        s = 1.4 - .4 * k;
        o = 1 - k;
      }
      return Positioned(
        left: widget.origin.dx - 16 + x,
        top: widget.origin.dy - 20 + y,
        child: Opacity(
          opacity: _c.isDismissed ? 0 : o.clamp(0, 1),
          child: Transform.scale(
            scale: s,
            child: Text(widget.emoji, style: const TextStyle(fontSize: 30, decoration: TextDecoration.none)),
          ),
        ),
      );
    },
  );
}

/// Footer reaction pill + its summary (stacked emojis + count) reported via [onChanged].
class FeedReactButton extends StatefulWidget {
  const FeedReactButton({super.key, required this.mine, required this.onChanged, this.enabled = true});
  final ReactionKind? mine;

  /// The next reaction (null = removed): tapping the current kind again removes it.
  final ValueChanged<ReactionKind?> onChanged;
  final bool enabled;
  @override
  State<FeedReactButton> createState() => _FeedReactButtonState();
}

class _FeedReactButtonState extends State<FeedReactButton> with SingleTickerProviderStateMixin {
  final _link = LayerLink();
  final _hot = ValueNotifier<int?>(null);
  OverlayEntry? _picker;
  late final AnimationController _bump = AnimationController(vsync: this, duration: 450.ms);
  bool _down = false, _hover = false;

  static const _pickerPad = 6.0, _cell = 44.0, _gap = 2.0;

  void _choose(ReactionKind e) {
    _closePicker();
    if (!widget.enabled) return;
    final next = widget.mine == e ? null : e;
    widget.onChanged(next);
    _bump.forward(from: 0);
    if (next != null) feedFlyEmoji(context, next.emoji);
  }

  void _openPicker() {
    if (!widget.enabled) return;
    if (!isIOS(context)) HapticFeedback.selectionClick();
    HapticFeedback.lightImpact();
    _hot.value = null;
    _picker = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closePicker),
          ),
          CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.topLeft,
            followerAnchor: Alignment.bottomLeft,
            offset: const Offset(-4, -8),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: _Picker(hot: _hot, onPick: _choose),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_picker!);
  }

  void _closePicker() {
    _picker?.remove();
    _picker = null;
  }

  /// While the finger is still down after the long-press, highlight the emoji under it.
  void _track(Offset local) {
    final x = local.dx + 4 - _pickerPad;
    final y = local.dy;
    if (y > -8 || y < -8 - (_cell + _pickerPad * 2) - 30) {
      _hot.value = null;
      return;
    }
    final i = (x / (_cell + _gap)).floor();
    _hot.value = i >= 0 && i < ReactionKind.values.length ? i : null;
  }

  @override
  void dispose() {
    _closePicker();
    _hot.dispose();
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.mine ?? ReactionKind.like;
    final on = widget.mine != null;
    return CompositedTransformTarget(
      link: _link,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: () => _choose(widget.mine ?? ReactionKind.like),
          onLongPressStart: (_) {
            setState(() => _down = false);
            _openPicker();
          },
          onLongPressMoveUpdate: (d) => _track(d.localPosition),
          onLongPressEnd: (_) {
            final h = _hot.value;
            if (h != null) _choose(ReactionKind.values[h]);
          },
          child: AnimatedScale(
            scale: _down ? .94 : 1,
            duration: AppMotion.fast,
            curve: AppMotion.spring,
            child: AnimatedContainer(
              duration: AppMotion.fast,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: on ? AppColors.court100 : (_hover ? AppColors.ink100 : Colors.transparent),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _bump,
                    builder: (_, child) {
                      final t = _bump.value;
                      final k = t < .5 ? t * 2 : (1 - t) * 2;
                      return Transform.rotate(
                        angle: -.21 * k,
                        child: Transform.scale(scale: 1 + .6 * Curves.easeOut.transform(k), child: child),
                      );
                    },
                    child: Text(cur.emoji, style: const TextStyle(fontSize: 17, height: 1)),
                  ),
                  const SizedBox(width: 6),
                  Text(feedReactionLabel(context, cur), style: AppText.label.copyWith(color: on ? AppColors.court700 : AppColors.ink700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.hot, required this.onPick});
  final ValueNotifier<int?> hot;
  final ValueChanged<ReactionKind> onPick;
  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.ink900,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: const [BoxShadow(color: Color(0xB30B1026), blurRadius: 34, spreadRadius: -12, offset: Offset(0, 16))],
      ),
      child: ValueListenableBuilder<int?>(
        valueListenable: hot,
        builder: (_, h, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ReactionKind.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              GestureDetector(
                onTap: () => onPick(ReactionKind.values[i]),
                child:
                    AnimatedContainer(
                          duration: 250.ms,
                          curve: AppMotion.spring,
                          width: 44,
                          height: 44,
                          transform: Matrix4.translationValues(0, h == i ? -6 : 0, 0)..scaleByDouble(h == i ? 1.25 : 1, h == i ? 1.25 : 1, 1, 1),
                          transformAlignment: Alignment.center,
                          decoration: BoxDecoration(color: h == i ? Colors.white.withValues(alpha: .08) : Colors.transparent, shape: BoxShape.circle),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Text(ReactionKind.values[i].emoji, style: const TextStyle(fontSize: 26)),
                              if (h == i)
                                Positioned(
                                  top: -22,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .9), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      feedReactionLabel(context, ReactionKind.values[i]),
                                      style: AppText.micro.copyWith(color: Colors.white, letterSpacing: 0),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )
                        .animate(delay: (40 * i).ms)
                        .fadeIn(duration: 200.ms)
                        .slideY(begin: .35, end: 0, duration: 400.ms, curve: AppMotion.spring)
                        .scaleXY(begin: .3, end: 1, duration: 400.ms, curve: AppMotion.spring),
              ),
            ],
          ],
        ),
      ),
    ),
  ).animate().fadeIn(duration: 200.ms).scaleXY(begin: .4, end: 1, alignment: const Alignment(-.75, 1), duration: 350.ms, curve: AppMotion.spring);
}

/// Stacked emoji bubbles + total (`.react-sum`).
class FeedReactSummary extends StatelessWidget {
  const FeedReactSummary({super.key, required this.snap});
  final ReactionSnap snap;
  @override
  Widget build(BuildContext context) {
    final mix = snap.mix;
    final set = (snap.mine != null && !mix.contains(snap.mine) ? [snap.mine!, ...mix] : mix).take(3).toList();
    return Semantics(
      label: context.l10n.feedReactionsA11y(snap.count),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < set.length; i++)
            Transform.translate(
              offset: Offset(-5.0 * i, 0),
              child: Container(
                key: ValueKey(set[i]),
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(set[i].emoji, style: const TextStyle(fontSize: 12, height: 1)),
              ),
            ),
          Transform.translate(
            offset: Offset(set.isEmpty ? 0 : -5.0 * (set.length - 1) + 4, 0),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text(
                fmtInt(snap.count),
                key: ValueKey(snap.count),
                style: AppText.smallStrong.copyWith(color: AppColors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
