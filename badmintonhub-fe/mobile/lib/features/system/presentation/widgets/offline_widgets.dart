// Shared bits for /offline and /states: shuttle glyph, haloed disc, white "card" button, copyable error code.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Shuttle line icon from the offline prototype (48×48 viewBox). [slash] adds the "no signal" stroke.
class ShuttleGlyphPainter extends CustomPainter {
  const ShuttleGlyphPainter({required this.color, required this.accent, this.slash = false});
  final Color color, accent;
  final bool slash;
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 48;
    canvas.save();
    canvas.scale(k);
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final main = stroke(color, 2.2);
    canvas.drawLine(const Offset(16, 11), const Offset(20, 28), main);
    canvas.drawLine(const Offset(24, 8), const Offset(24, 28), main);
    canvas.drawLine(const Offset(32, 11), const Offset(28, 28), main);
    final thin = stroke(accent, 1.6);
    canvas.drawPath(Path()
      ..moveTo(17, 17)
      ..quadraticBezierTo(24, 19.6, 31, 17), thin);
    canvas.drawPath(Path()
      ..moveTo(19, 23)
      ..quadraticBezierTo(24, 24.6, 29, 23), thin);
    final cork = Path()
      ..moveTo(19.5, 28.5)
      ..quadraticBezierTo(19.5, 26.5, 22, 26.5)
      ..lineTo(26, 26.5)
      ..quadraticBezierTo(28.5, 26.5, 28.5, 28.5)
      ..lineTo(28.5, 32)
      ..arcToPoint(const Offset(19.5, 32), radius: const Radius.circular(4.5))
      ..close();
    canvas.drawPath(cork, Paint()..color = Colors.white);
    canvas.drawPath(cork, stroke(color, 1.6));
    canvas.drawLine(const Offset(19.5, 30), const Offset(28.5, 30), stroke(color, 1.6));
    if (slash) canvas.drawLine(const Offset(8, 8), const Offset(40, 40), stroke(color, 2.6));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShuttleGlyphPainter old) => old.color != color || old.accent != accent || old.slash != slash;
}

/// 72px tinted disc with a pulsing halo ring (`.state .disc`).
class HaloDisc extends StatelessWidget {
  const HaloDisc({super.key, required this.bg, required this.fg, required this.child, this.size = 72});
  final Color bg, fg;
  final Widget child;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size + 12,
        height: size + 12,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: size + 12,
            height: size + 12,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: fg.withValues(alpha: .35), width: 2)),
          )
              .animate(onPlay: (c) => c.repeat())
              .scaleXY(begin: .85, end: 1.25, duration: 2600.ms, curve: AppMotion.easeOut)
              .fadeOut(duration: 2600.ms, curve: AppMotion.easeOut),
          Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: child),
        ]),
      );
}

/// White button with card shadow (`.btn.bg-white.shadow-card`).
class WhiteCardButton extends StatelessWidget {
  const WhiteCardButton({super.key, required this.label, required this.onPressed, this.icon, this.iconColor = AppColors.court600, this.trailing, this.small = false, this.expand = false});
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final Color iconColor;
  final Widget? trailing;
  final bool small;
  final bool expand;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(small ? AppRadius.buttonSm : AppRadius.buttonLg);
    return Container(
      height: small ? 36 : 56,
      width: expand ? double.infinity : null,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: radius, boxShadow: AppShadows.card),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          splashFactory: isIOS(context) ? NoSplash.splashFactory : InkSparkle.splashFactory,
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 12 : 20),
            child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: small ? 18 : 22, color: iconColor), SizedBox(width: small ? 6 : 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: AppText.button.copyWith(fontSize: small ? 13 : 15.5))),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Copy an error code to the clipboard with a toast + pop.
class CopyCodeButton extends StatefulWidget {
  const CopyCodeButton({super.key, required this.code, this.prefix});
  final String code;
  final String? prefix;
  @override
  State<CopyCodeButton> createState() => _CopyCodeButtonState();
}

class _CopyCodeButtonState extends State<CopyCodeButton> {
  int _pop = 0;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Sao chép mã lỗi ${widget.code}',
        child: GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: widget.code));
            showRallyToast(context, 'Đã sao chép mã lỗi ${widget.code}', icon: Symbols.content_copy_rounded);
            setState(() => _pop++);
          },
          child: Animate(
            key: ValueKey(_pop),
            autoPlay: _pop > 0,
            effects: [ScaleEffect(begin: const Offset(.9, .9), end: const Offset(1, 1), duration: 350.ms, curve: AppMotion.spring)],
            child: Container(
              height: widget.prefix == null ? 24 : 32,
              padding: EdgeInsets.symmetric(horizontal: widget.prefix == null ? 8 : 12),
              decoration: BoxDecoration(
                color: widget.prefix == null ? AppColors.surface : AppColors.paper,
                borderRadius: BorderRadius.circular(widget.prefix == null ? 6 : 10),
                boxShadow: widget.prefix == null ? AppShadows.card : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.prefix != null) ...[Text(widget.prefix!, style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted)), const SizedBox(width: 6)],
                Text(widget.code, style: AppText.num(12, color: widget.prefix == null ? AppColors.ink900 : AppColors.court600)),
                const SizedBox(width: 4),
                const Icon(Symbols.content_copy_rounded, size: 14, color: AppColors.muted),
              ]),
            ),
          ),
        ),
      );
}
