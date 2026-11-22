// Small pieces shared by the J0 onboarding flow (OTP → profile → join club) and the Splash/Login screens.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// `.steps`: 3 progress pills. Pills before [step] are full; pill [step] fills in after a short delay.
class OnboardingSteps extends StatelessWidget {
  const OnboardingSteps({super.key, required this.step, this.total = 3});
  final int step; // 1-based
  final int total;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.onboardingStepOf(step, total),
    child: Row(
      children: [
        for (var i = 1; i <= total; i++) ...[
          if (i > 1) const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 5,
                color: AppColors.line,
                alignment: Alignment.centerLeft,
                child: i < step
                    ? Container(color: AppColors.court600)
                    : i == step
                    ? Container(color: AppColors.court600)
                          .animate(delay: 250.ms)
                          .scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 900.ms, curve: AppMotion.easeOut)
                    : null,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// White social sign-in button (Login sheet, `.btn.btn-lg.bg-white.shadow-card`) or glass variant (Splash, `.btn.btn-glass`).
enum SocialProvider { google, apple, facebook }

class SocialLoginButton extends StatelessWidget {
  const SocialLoginButton({super.key, required this.provider, required this.onPressed, this.glass = false, this.label});
  final SocialProvider provider;
  final VoidCallback onPressed;
  final bool glass;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    final text =
        label ??
        switch (provider) {
          SocialProvider.google => context.l10n.onboardingContinueWith('Google'),
          SocialProvider.apple => context.l10n.onboardingContinueWith('Apple'),
          SocialProvider.facebook => context.l10n.onboardingContinueWith('Facebook'),
        };
    final fg = glass ? Colors.white : AppColors.ink900;
    final logo = switch (provider) {
      SocialProvider.google => SizedBox.square(
        dimension: glass ? 18 : 20,
        child: const CustomPaint(painter: GoogleLogoPainter()),
      ),
      SocialProvider.apple => SizedBox(
        width: glass ? 16 : 17,
        height: glass ? 18 : 20,
        child: CustomPaint(painter: AppleLogoPainter(fg)),
      ),
      SocialProvider.facebook => SizedBox.square(
        dimension: glass ? 18 : 20,
        child: const CustomPaint(painter: FacebookLogoPainter()),
      ),
    };
    final radius = BorderRadius.circular(glass ? AppRadius.button : AppRadius.buttonLg);
    return Semantics(
      button: true,
      label: text,
      child: PressDim(
        child: Container(
          height: glass ? 48 : 56,
          decoration: BoxDecoration(
            color: glass ? Colors.white.withValues(alpha: .1) : AppColors.surface,
            borderRadius: radius,
            border: glass ? Border.all(color: Colors.white.withValues(alpha: .14)) : null,
            boxShadow: glass ? null : AppShadows.card,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              splashFactory: ios ? NoSplash.splashFactory : InkRipple.splashFactory,
              highlightColor: Colors.transparent,
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    logo,
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.button.copyWith(color: fg, fontSize: glass ? 14.5 : 15.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.btn:active` feel without stealing the tap: scale .97 + opacity .88 on iOS, scale .965 on Android (ripple from InkWell).
class PressDim extends StatefulWidget {
  const PressDim({super.key, required this.child});
  final Widget child;
  @override
  State<PressDim> createState() => _PressDimState();
}

class _PressDimState extends State<PressDim> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? (ios ? .97 : .965) : 1,
        duration: AppMotion.fast,
        curve: AppMotion.spring,
        child: AnimatedOpacity(opacity: _down && ios ? .88 : 1, duration: AppMotion.fast, child: widget.child),
      ),
    );
  }
}

/// Tiny SVG path-data parser (M L H V C S Q Z, absolute + relative) so logos match the prototype's inline SVGs exactly.
Path svgPath(String d) {
  final tokens = RegExp(r'[MmLlHhVvCcSsQqZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?').allMatches(d).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  var cmd = 'M';
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0, cx = 0.0, cy = 0.0;
  var lastCubic = false;
  double n() => double.parse(tokens[i++]);
  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  while (i < tokens.length) {
    if (isCmd(tokens[i])) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (cmd.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        path.moveTo(x, y);
        sx = x;
        sy = y;
        cmd = rel ? 'l' : 'L';
        lastCubic = false;
      case 'L':
        x = ox + n();
        y = oy + n();
        path.lineTo(x, y);
        lastCubic = false;
      case 'H':
        x = ox + n();
        path.lineTo(x, y);
        lastCubic = false;
      case 'V':
        y = oy + n();
        path.lineTo(x, y);
        lastCubic = false;
      case 'C':
        final x1 = ox + n(), y1 = oy + n(), x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cx = x2;
        cy = y2;
        lastCubic = true;
      case 'S':
        final x1 = lastCubic ? 2 * x - cx : x, y1 = lastCubic ? 2 * y - cy : y;
        final x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cx = x2;
        cy = y2;
        lastCubic = true;
      case 'Q':
        final x1 = ox + n(), y1 = oy + n();
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(x1, y1, x, y);
        lastCubic = false;
      case 'Z':
        path.close();
        x = sx;
        y = sy;
        lastCubic = false;
      default:
        i++;
    }
  }
  return path;
}

/// Four-colour Google "G" (exact paths from the prototype, viewBox 48×48).
class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();
  static final _parts = [
    (
      const Color(0xFFFFC107),
      svgPath(
        'M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.4-.4-3.5z',
      ),
    ),
    (const Color(0xFFFF3D00), svgPath('m6.3 14.7 6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z')),
    (const Color(0xFF4CAF50), svgPath('M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-8l-6.5 5C9.5 39.6 16.2 44 24 44z')),
    (const Color(0xFF1976D2), svgPath('M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.4-.4-3.5z')),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    for (final (c, p) in _parts) {
      canvas.drawPath(p, Paint()..color = c);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Apple logo (prototype path, viewBox 384×512).
class AppleLogoPainter extends CustomPainter {
  const AppleLogoPainter(this.color);
  final Color color;
  static final _path = svgPath(
    'M318.7 268.7c-.2-36.7 16.4-64.4 50-84.8-18.8-26.9-47.2-41.7-84.7-44.6-35.5-2.8-74.3 20.7-88.5 20.7-15 0-49.4-19.7-76.4-19.7C63.3 141.2 4 184.8 4 273.5q0 39.3 14.4 81.2c12.8 36.7 59 126.7 107.2 125.2 25.2-.6 43-17.9 75.8-17.9 31.8 0 48.3 17.9 76.4 17.9 48.6-.7 90.4-82.5 102.6-119.3-65.2-30.7-61.7-90-61.7-91.9zm-56.6-164.2c27.3-32.4 24.8-61.9 24-72.5-24.1 1.4-52 16.4-67.9 34.9-17.5 19.8-27.8 44.3-25.6 71.9 26.1 2 49.9-11.4 69.5-34.3z',
  );
  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / 384, size.height / 512);
    canvas.save();
    canvas.translate((size.width - 384 * k) / 2, (size.height - 512 * k) / 2);
    canvas.scale(k);
    canvas.drawPath(_path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppleLogoPainter old) => old.color != color;
}

/// Splash top-left mark: `.brand-mark !bg-white/10` (34px, radius 11) with the 22px shuttle glyph.
class GlassBrandMark extends StatelessWidget {
  const GlassBrandMark({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: Colors.white.withValues(alpha: .06)),
    ),
    child: const SizedBox.square(dimension: 22, child: CustomPaint(painter: _BrandGlyphPainter())),
  );
}

class _BrandGlyphPainter extends CustomPainter {
  const _BrandGlyphPainter();
  static final _cork = svgPath('M12 21.2c1.6 0 2.7-1.2 2.7-2.6S13.6 16 12 16s-2.7 1.2-2.7 2.6 1.1 2.6 2.7 2.6Z');
  static final _skirt = svgPath('M9.6 16.4 5 4.2l3.4 1.2L12 3l3.6 2.4L19 4.2l-4.6 12.2');
  static final _band = svgPath('M6.6 8.6c3.4 1 7.4 1 10.8 0');
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    canvas.drawPath(_cork, Paint()..color = AppColors.lime400);
    canvas.drawPath(
      _skirt,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      _band,
      Paint()
        ..color = AppColors.court600
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Confetti: use core showConfetti() (lib/core/ui/effects.dart).

class GlassPill extends StatelessWidget {
  const GlassPill({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8), this.radius = 16, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: .1)),
    ),
    child: child,
  );
}

/// Facebook "f" in a #1877F2 disc (viewBox 24×24).
class FacebookLogoPainter extends CustomPainter {
  const FacebookLogoPainter();
  static final _f = svgPath('M13.5 22v-8h2.7l.4-3.2h-3.1V8.8c0-.9.3-1.5 1.6-1.5h1.7V4.4c-.3 0-1.3-.1-2.4-.1-2.4 0-4.1 1.5-4.1 4.2v2.3H7.6V14h2.7v8z');

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width, size.height) / 24;
    canvas.save();
    canvas.scale(k);
    canvas.drawCircle(const Offset(12, 12), 12, Paint()..color = const Color(0xFF1877F2));
    canvas.drawPath(_f, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
