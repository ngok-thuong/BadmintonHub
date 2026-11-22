// Six OTP boxes exactly like prototype/pages/auth/otp.html `.otp input`:
// 60px tall, radius 16, card shadow; focused box = court border + 4px glow + lifts 2px (spring);
// filled = court-50 bg + "bump" (scale .82 → 1.1 → 1, 320ms spring); error = coral; ok = green.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

class OtpBoxes extends StatelessWidget {
  const OtpBoxes({super.key, required this.value, this.focused, this.error = false, this.ok = false, this.onTapBox});
  final String value;

  /// Index of the box showing focus (null = none).
  final int? focused;
  final bool error;
  final bool ok;
  final ValueChanged<int>? onTapBox;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < 6; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: onTapBox == null ? null : () => onTapBox!(i),
            child: _OtpBox(char: i < value.length ? value[i] : '', focused: focused == i, error: error, ok: ok),
          ),
        ),
      ],
    ],
  );
}

class _OtpBox extends StatefulWidget {
  const _OtpBox({required this.char, required this.focused, required this.error, required this.ok});
  final String char;
  final bool focused, error, ok;
  @override
  State<_OtpBox> createState() => _OtpBoxState();
}

class _OtpBoxState extends State<_OtpBox> with SingleTickerProviderStateMixin {
  late final AnimationController _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  static const _green = Color(0xFF22C55E), _greenBg = Color(0xFFE9FBEF), _greenText = Color(0xFF15803D);

  static final _bumpTween = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: .82, end: 1.1), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.1, end: 1), weight: 40),
  ]);

  @override
  void didUpdateWidget(_OtpBox old) {
    super.didUpdateWidget(old);
    if (widget.char.isNotEmpty && widget.char != old.char && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _bump.forward(from: 0);
  }

  @override
  void dispose() {
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.char.isNotEmpty;
    final (bg, border, fg) = widget.error
        ? (AppColors.coral100, AppColors.coral500, AppColors.coral600)
        : widget.ok
        ? (_greenBg, _green, _greenText)
        : (filled ? AppColors.court50 : AppColors.surface, widget.focused ? AppColors.court600 : Colors.transparent, AppColors.text);
    final shadow = widget.focused && !widget.error && !widget.ok
        ? [BoxShadow(color: AppColors.court600.withValues(alpha: .14), spreadRadius: 4)]
        : const [
            BoxShadow(color: Color(0x0A0B1026), blurRadius: 2, offset: Offset(0, 1)),
            BoxShadow(color: Color(0x2E0B1026), blurRadius: 20, spreadRadius: -12, offset: Offset(0, 8)),
          ];
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.focused ? -2 : 0),
      duration: const Duration(milliseconds: 250),
      curve: AppMotion.spring,
      builder: (context, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
      child: AnimatedBuilder(
        animation: _bump,
        builder: (context, child) =>
            Transform.scale(scale: _bump.isAnimating ? _bumpTween.transform(AppMotion.spring.transform(_bump.value).clamp(0, 1)) : 1, child: child),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.5),
            boxShadow: shadow,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (filled) Text(widget.char, style: AppText.num(26, color: fg, height: 1)),
              if (widget.focused && !filled) const _Caret(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Caret extends StatelessWidget {
  const _Caret();
  @override
  Widget build(BuildContext context) => Container(width: 2, height: 28, color: AppColors.court600)
      .animate(onPlay: (c) => c.repeat())
      .custom(
        duration: 1000.ms,
        builder: (context, v, child) => Opacity(opacity: v < .5 ? 1 : 0, child: child),
      );
}
