// Real, scannable QR (qr_flutter) with the SmashClub mark in the centre, a running lime scan beam,
// and a "bloom" when the encoded link changes (new date / regenerated code).
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

class InviteQr extends StatefulWidget {
  const InviteQr({super.key, required this.data, this.size = 216, this.scan = true});
  final String data;
  final double size;
  final bool scan;

  @override
  State<InviteQr> createState() => _InviteQrState();
}

class _InviteQrState extends State<InviteQr> with SingleTickerProviderStateMixin {
  late final AnimationController _beam = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat(reverse: true);

  @override
  void dispose() {
    _beam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final s = widget.size;
    const pad = 14.0;
    return Semantics(
      label: context.l10n.sessionsWidgetsQrSemantics(widget.data),
      image: true,
      child: Container(
        width: s + pad * 2,
        height: s + pad * 2,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: Stack(alignment: Alignment.center, children: [
          AnimatedSwitcher(
            duration: reduce ? Duration.zero : 520.ms,
            transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: .82, end: 1.0).animate(CurvedAnimation(parent: a, curve: AppMotion.spring)), child: FadeTransition(opacity: a, child: c)),
            child: QrImageView(
              key: ValueKey(widget.data),
              data: widget.data,
              size: s,
              padding: EdgeInsets.zero,
              errorCorrectionLevel: QrErrorCorrectLevel.H,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.ink900),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.ink900),
            ),
          ),
          // Centre logo (22%) with a white keyline so the code still scans (EC level H).
          Container(
            width: s * .22,
            height: s * .22,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(s * .22 * .3),
            ),
            padding: const EdgeInsets.all(4),
            child: FittedBox(child: BrandMark(size: s * .22)),
          ),
          if (widget.scan && !reduce)
            AnimatedBuilder(
              animation: _beam,
              builder: (_, _) => Positioned(
                left: pad,
                right: pad,
                top: pad + (s - 3) * Cubic(.45, 0, .55, 1).transform(_beam.value),
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: const LinearGradient(colors: [Color(0x00D4FF3A), AppColors.lime400, Color(0x00D4FF3A)]),
                    boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .65), blurRadius: 14, spreadRadius: 3)],
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Six big code tiles (3 + gap + 3) that flip in when the code changes; copied state turns them lime-soft.
class CodeTiles extends StatelessWidget {
  const CodeTiles({super.key, required this.code, this.copied = false, this.dark = false});
  final String code;
  final bool copied, dark;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < code.length; i++) ...[
          if (i > 0) SizedBox(width: i == 3 ? 14 : 6),
          AnimatedContainer(
            duration: AppMotion.fast,
            width: 46,
            height: dark ? 56 : 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? Colors.white.withValues(alpha: .08) : (copied ? AppColors.lime100 : AppColors.ink100),
              borderRadius: BorderRadius.circular(14),
              border: dark ? Border.all(color: Colors.white.withValues(alpha: .14)) : null,
            ),
            // box-shadow: inset 0 -3px 0 rgba(11,16,38,.06)
            foregroundDecoration: dark
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.transparent, Color(0x0F0B1026), Color(0x0F0B1026)],
                      stops: [0, 55 / 58, 55 / 58, 1],
                    ),
                  ),
            child: Text(code[i], style: AppText.num(30, color: dark ? AppColors.lime400 : (copied ? AppColors.limeText : AppColors.ink900))),
          )
              .animate(key: ValueKey('$code$i'))
              .flipV(begin: -.25, end: 0, delay: (i * 50).ms, duration: 550.ms, curve: AppMotion.easeOut)
              .fadeIn(delay: (i * 50).ms, duration: 300.ms),
        ],
      ]),
      );
}
