import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/l10n.dart';
import 'platform.dart';
import 'tokens.dart';
import 'typography.dart';

/// Adaptive header (DESIGN-SYSTEM §4.2 / §8 "App bar").
/// - Tab screens: brand mark + left-aligned kicker/title (both platforms).
/// - Detail screens (`showBack`): iOS = ‹ chevron + centred 17pt title; Android = ← arrow + left 20pt title.
class RallyAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RallyAppBar({super.key, required this.title, this.kicker, this.showBack = false, this.actions = const [], this.onBack, this.dark = false});
  final String title;
  final String? kicker;
  final bool showBack;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool dark;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    final fg = dark ? Colors.white : AppColors.text;
    final centred = ios && showBack;
    final titles = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centred ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (kicker != null)
          Text(kicker!.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppText.micro.copyWith(color: dark ? AppColors.lime400 : AppColors.court600, letterSpacing: .8)),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppText.headerTitle.copyWith(color: fg, fontSize: showBack ? (ios ? 17 : 20) : 18, fontWeight: showBack && !ios ? FontWeight.w700 : FontWeight.w800)),
      ],
    );
    final lead = showBack
        ? IconButton(
            tooltip: context.l10n.commonBack,
            onPressed: onBack ?? () => context.canPop() ? context.pop() : context.go('/home'),
            icon: Icon(ios ? Symbols.arrow_back_ios_new_rounded : Symbols.arrow_back_rounded, color: fg, size: 22),
          )
        : const Padding(padding: EdgeInsets.only(left: 4, right: 10), child: BrandMark());
    return Material(
      color: dark ? AppColors.ink900.withValues(alpha: .92) : AppColors.paper.withValues(alpha: .94),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: EdgeInsets.only(left: showBack ? 4 : 12, right: 8),
            child: centred
                ? Stack(alignment: Alignment.center, children: [
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 64), child: titles),
                    Row(children: [lead, const Spacer(), ...actions]),
                  ])
                : Row(children: [lead, Expanded(child: titles), ...actions]),
          ),
        ),
      ),
    );
  }
}

/// Ink rounded tile with the shuttlecock mark.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(size * .32)),
        child: CustomPaint(painter: _ShuttlePainter()),
      );
}

class _ShuttlePainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 24;
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * u
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(9.6 * u, 16.4 * u)
      ..lineTo(5 * u, 4.2 * u)
      ..lineTo(8.4 * u, 5.4 * u)
      ..lineTo(12 * u, 3 * u)
      ..lineTo(15.6 * u, 5.4 * u)
      ..lineTo(19 * u, 4.2 * u)
      ..lineTo(14.4 * u, 16.4 * u);
    c.drawPath(path, white);
    c.drawLine(Offset(6.6 * u, 8.6 * u), Offset(17.4 * u, 8.6 * u),
        Paint()
          ..color = AppColors.court600
          ..strokeWidth = 1.6 * u
          ..strokeCap = StrokeCap.round);
    c.drawCircle(Offset(12 * u, 18.6 * u), 2.7 * u, Paint()..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
