// Small pieces shared by the J0 onboarding flow (OTP → profile → join club) and the Splash/Login screens.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// `.steps`: 3 progress pills. Pills before [step] are full; pill [step] fills in after a short delay.
class OnboardingSteps extends StatelessWidget {
  const OnboardingSteps({super.key, required this.step, this.total = 3});
  final int step; // 1-based
  final int total;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Bước $step trên $total',
        child: Row(children: [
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
        ]),
      );
}

/// White social sign-in button (Login sheet) or glass variant (Splash, on dark).
enum SocialProvider { google, apple }

class SocialLoginButton extends StatelessWidget {
  const SocialLoginButton({super.key, required this.provider, required this.onPressed, this.glass = false, this.label});
  final SocialProvider provider;
  final VoidCallback onPressed;
  final bool glass;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    final text = label ?? (provider == SocialProvider.google ? 'Tiếp tục với Google' : 'Tiếp tục với Apple');
    final fg = glass ? Colors.white : AppColors.ink900;
    final logo = provider == SocialProvider.google
        ? const SizedBox(width: 20, height: 20, child: CustomPaint(painter: GoogleLogoPainter()))
        : Icon(Icons.apple, size: 22, color: fg);
    final radius = BorderRadius.circular(glass ? AppRadius.button : AppRadius.buttonLg);
    return Semantics(
      button: true,
      label: text,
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
            splashFactory: ios ? NoSplash.splashFactory : InkSparkle.splashFactory,
            onTap: onPressed,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              logo,
              const SizedBox(width: 10),
              Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: AppText.button.copyWith(color: fg, fontSize: glass ? 14.5 : 15.5))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Four-colour Google "G".
class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final c = size.center(Offset.zero);
    final w = s * .2;
    final r = s / 2 - w / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    Paint p(Color col) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    const deg = math.pi / 180;
    canvas.drawArc(rect, 0, 45 * deg, false, p(const Color(0xFF1976D2))); // blue right
    canvas.drawArc(rect, 45 * deg, 90 * deg, false, p(const Color(0xFF4CAF50))); // green bottom
    canvas.drawArc(rect, 135 * deg, 90 * deg, false, p(const Color(0xFFFFC107))); // yellow left
    canvas.drawArc(rect, 225 * deg, 90 * deg, false, p(const Color(0xFFFF3D00))); // red top
    canvas.drawRect(Rect.fromLTWH(c.dx, c.dy - w / 2, r + w / 2, w), Paint()..color = const Color(0xFF1976D2));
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
