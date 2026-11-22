// Shared bits for /offline and /states: shuttle glyph, haloed disc, white "card" button, copyable error code.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'package:badminton_hub/l10n/l10n.dart';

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
  // Halo is `inset: -6px` around the disc: painted outside, takes no layout space.
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Positioned(
            left: -6,
            top: -6,
            right: -6,
            bottom: -6,
            child: Container(
            width: size + 12,
            height: size + 12,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: fg.withValues(alpha: .35), width: 2)),
          )
              .animate(onPlay: (c) => c.repeat())
              .scaleXY(begin: .85, end: 1.25, duration: 2600.ms, curve: AppMotion.easeOut)
              .fadeOut(duration: 2600.ms, curve: AppMotion.easeOut),
          ),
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
        label: context.l10n.offlineCopyErrorCode(widget.code),
        child: GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: widget.code));
            showRallyToast(context, context.l10n.offlineErrorCodeCopied(widget.code), icon: Symbols.content_copy_rounded);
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

enum StateGlyph { offline, notFound, server, empty }

/// Line illustrations from prototype/pages/system/states.html (`.state .disc svg`, 48×48 viewBox, stroke = currentColor).
class StateGlyphPainter extends CustomPainter {
  const StateGlyphPainter(this.glyph, {required this.color});
  final StateGlyph glyph;
  final Color color;

  Paint _stroke(double w, [double opacity = 1, Color? c]) => Paint()
    ..color = (c ?? color).withValues(alpha: opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill(double opacity, [Color? c]) => Paint()..color = (c ?? color).withValues(alpha: opacity);

  /// SVG stroke-dasharray on an arbitrary path.
  static Path _dashed(Path src, double on, double off) {
    final out = Path();
    for (final m in src.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        out.addPath(m.extractPath(d, (d + on).clamp(0, m.length)), Offset.zero);
        d += on + off;
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48);
    switch (glyph) {
      case StateGlyph.offline:
        final s = _stroke(2);
        canvas.drawLine(const Offset(15, 14), const Offset(20, 34), s);
        canvas.drawLine(const Offset(24, 12), const Offset(24, 34), s);
        canvas.drawLine(const Offset(33, 14), const Offset(28, 34), s);
        canvas.drawPath(Path()
          ..moveTo(12, 16)
          ..cubicTo(16, 13, 32, 13, 36, 16), s);
        canvas.drawPath(Path()
          ..moveTo(15, 22)
          ..cubicTo(18, 20, 30, 20, 33, 22), s);
        final cork = Path()
          ..moveTo(20, 34)
          ..lineTo(28, 34)
          ..lineTo(28, 38)
          ..arcToPoint(const Offset(20, 38), radius: const Radius.circular(4))
          ..close();
        canvas.drawPath(cork, _fill(.15));
        canvas.drawPath(cork, s);
        canvas.drawLine(const Offset(8, 8), const Offset(40, 40), _stroke(2.6));
      case StateGlyph.notFound:
        canvas.drawPath(_dashed(Path()..addRRect(RRect.fromLTRBR(8, 26, 40, 42, const Radius.circular(2))), 3, 2), _stroke(2, .5));
        canvas.drawPath(_dashed(Path()
          ..moveTo(24, 26)
          ..lineTo(24, 42), 2, 2), _stroke(2, .4));
        final s = _stroke(2);
        canvas.drawLine(const Offset(30, 6), const Offset(36, 14), s);
        canvas.drawLine(const Offset(39, 10), const Offset(32, 17), s);
        final cork = Path()
          ..moveTo(36, 13)
          ..cubicTo(37, 15, 36, 17, 34, 18)
          ..cubicTo(32, 19, 30, 18, 29, 16)
          ..close();
        canvas.drawPath(cork, _fill(.2));
        canvas.drawPath(cork, s);
        canvas.drawPath(_dashed(Path()
          ..moveTo(26, 20)
          ..lineTo(18, 26), 2, 2), _stroke(2, 1, AppColors.coral600));
      case StateGlyph.server:
        canvas.drawOval(Rect.fromCenter(center: const Offset(24, 19), width: 26, height: 24), _stroke(2));
        canvas.drawPath(Path()
          ..moveTo(16, 15)
          ..lineTo(22, 20)
          ..lineTo(20, 25)
          ..lineTo(28, 21)
          ..lineTo(32, 24), _stroke(2.3));
        canvas.drawLine(const Offset(24, 31), const Offset(24, 42), _stroke(2.6));
      case StateGlyph.empty:
        canvas.drawPath(_dashed(Path()..addRRect(RRect.fromLTRBR(8, 10, 40, 38, const Radius.circular(3))), 2, 2), _stroke(2, .6));
        canvas.drawLine(const Offset(8, 18), const Offset(40, 18), _stroke(2, .5));
        final s = _stroke(2);
        canvas.drawLine(const Offset(19, 22), const Offset(22, 30), s);
        canvas.drawLine(const Offset(24, 21), const Offset(24, 30), s);
        canvas.drawLine(const Offset(29, 22), const Offset(26, 30), s);
        final cork = Path()
          ..moveTo(21, 30)
          ..lineTo(27, 30)
          ..lineTo(27, 33)
          ..arcToPoint(const Offset(21, 33), radius: const Radius.circular(3))
          ..close();
        canvas.drawPath(cork, _fill(.2));
        canvas.drawPath(cork, s);
        canvas.drawCircle(const Offset(37, 11), 5, _fill(1, AppColors.court600));
        canvas.drawCircle(const Offset(37, 11), 5, _stroke(2, 1, AppColors.court600));
        final plus = _stroke(1.6, 1, Colors.white);
        canvas.drawLine(const Offset(37, 9), const Offset(37, 13), plus);
        canvas.drawLine(const Offset(35, 11), const Offset(39, 11), plus);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StateGlyphPainter old) => old.glyph != glyph || old.color != color;
}
