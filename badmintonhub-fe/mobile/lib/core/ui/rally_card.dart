import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum CardTone { white, flat, soft }

/// `.card` / `.card-flat` / `.card-soft`
class RallyCard extends StatelessWidget {
  const RallyCard({super.key, required this.child, this.tone = CardTone.white, this.padding, this.onTap, this.color});
  final Widget child;
  final CardTone tone;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(tone == CardTone.soft ? AppRadius.soft : AppRadius.card);
    final deco = BoxDecoration(
      color: color ?? (tone == CardTone.soft ? AppColors.surfaceSoft : AppColors.surface),
      borderRadius: radius,
      border: tone == CardTone.flat ? Border.all(color: AppColors.line) : null,
      boxShadow: tone == CardTone.white ? AppShadows.card : null,
    );
    final content = Padding(padding: padding ?? EdgeInsets.all(tone == CardTone.soft ? 12 : 16), child: child);
    return Container(
      decoration: deco,
      child: onTap == null
          ? content
          : Material(type: MaterialType.transparency, child: InkWell(borderRadius: radius, onTap: onTap, child: content)),
    );
  }
}

/// `.card-dark` — ink hero card with faint badminton court lines and court/lime glows.
/// Max ONE per screen (DESIGN-SYSTEM §0.2).
class RallyHeroCard extends StatelessWidget {
  const RallyHeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.hero);
    return Container(
      decoration: BoxDecoration(color: AppColors.ink900, borderRadius: radius, boxShadow: AppShadows.hero),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(children: [
          const Positioned.fill(child: _HeroBackdrop()),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: Padding(padding: padding, child: child)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HeroBackdrop extends StatelessWidget {
  const _HeroBackdrop();
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(1.1, -1.2), radius: 1.2, colors: [AppColors.court600.withValues(alpha: .55), Colors.transparent]),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(-1.1, 1.2), radius: 1.0, colors: [AppColors.lime400.withValues(alpha: .16), Colors.transparent]),
          ),
        ),
        const CustomPaint(painter: CourtLinesPainter()),
      ]);
}

/// Faint top-down badminton court (doubles/singles sidelines, service lines, net, centre line).
class CourtLinesPainter extends CustomPainter {
  const CourtLinesPainter({this.color = const Color(0x17FFFFFF), this.strokeWidth = 1.5});
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final w = size.width, h = size.height;
    final r = Rect.fromLTWH(w * .035, h * .06, w * .93, h * .88);
    canvas.drawRect(r, p);
    double x(double f) => r.left + r.width * f;
    double y(double f) => r.top + r.height * f;
    canvas.drawLine(Offset(x(.5), r.top), Offset(x(.5), r.bottom), p); // net
    canvas.drawLine(Offset(r.left, y(.094)), Offset(r.right, y(.094)), p); // singles sidelines
    canvas.drawLine(Offset(r.left, y(.906)), Offset(r.right, y(.906)), p);
    canvas.drawLine(Offset(x(.33), r.top), Offset(x(.33), r.bottom), p); // short service lines
    canvas.drawLine(Offset(x(.67), r.top), Offset(x(.67), r.bottom), p);
    canvas.drawLine(Offset(x(.054), r.top), Offset(x(.054), r.bottom), p); // long service (doubles)
    canvas.drawLine(Offset(x(.946), r.top), Offset(x(.946), r.bottom), p);
    canvas.drawLine(Offset(r.left, y(.5)), Offset(x(.33), y(.5)), p); // centre lines
    canvas.drawLine(Offset(x(.67), y(.5)), Offset(r.right, y(.5)), p);
  }

  @override
  bool shouldRepaint(CourtLinesPainter old) => old.color != color;
}

/// `.glass` sub-panel inside a hero card.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: .1)),
        ),
        child: child,
      );
}
