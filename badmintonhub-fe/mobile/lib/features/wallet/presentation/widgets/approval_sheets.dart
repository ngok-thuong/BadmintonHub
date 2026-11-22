import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'fund_common.dart';
import 'wallet_bits.dart';
import '../../../../l10n/l10n.dart';

/// Simulated Face ID step-up: progress ring fills (1.9s) → tick → pops `true` at 2.8s.
class FaceIdSheet extends StatefulWidget {
  const FaceIdSheet({super.key, required this.deviceOwner});
  final String deviceOwner;
  @override
  State<FaceIdSheet> createState() => _FaceIdSheetState();
}

class _FaceIdSheetState extends State<FaceIdSheet> with TickerProviderStateMixin {
  // `.prog`: stroke-dashoffset 100 → 0 over 1.8s cubic-bezier(.45,0,.2,1)
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
  // `.scanl`: translateY ±26 · 1.1s ease-in-out alternate
  late final AnimationController _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  // `.is-ok`: glyph opacity .3s / scale .7 (.4s spring), tick draws .5s after .1s, ring turns lime
  late final AnimationController _okC = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  bool _ok = false;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    _timers
      ..add(
        Timer(const Duration(milliseconds: 1900), () {
          if (!mounted) return;
          HapticFeedback.mediumImpact();
          setState(() => _ok = true);
          _okC.forward();
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 2800), () {
          if (mounted) Navigator.pop(context, true);
        }),
      );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _c.dispose();
    _scan.dispose();
    _okC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 12),
      SizedBox(
        width: 148,
        height: 148,
        child: AnimatedBuilder(
          animation: Listenable.merge([_c, _scan, _okC]),
          builder: (_, _) {
            final ms = _okC.value * 600;
            return CustomPaint(
              painter: _FaceIdPainter(
                progress: const Cubic(.45, 0, .2, 1).transform(_c.value),
                scan: Curves.easeInOut.transform(_scan.value) * 2 - 1,
                glyphOpacity: 1 - (ms / 300).clamp(0.0, 1.0),
                glyphScale: 1 - .3 * AppMotion.spring.transform((ms / 400).clamp(0.0, 1.0)),
                tick: AppMotion.easeOut.transform(((ms - 100) / 500).clamp(0.0, 1.0)),
                ok: _ok,
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      AnimatedSwitcher(
        duration: AppMotion.fast,
        child: Text(
          _ok ? context.l10n.approvalsVerified : context.l10n.approvalsScanningFace,
          key: ValueKey(_ok),
          style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      Text(context.l10n.approvalsFaceIdDevice(widget.deviceOwner), style: AppText.small),
      const SizedBox(height: 16),
      RallyButton(
        label: context.l10n.approvalsUsePin,
        variant: ButtonVariant.ghost,
        expand: true,
        onPressed: () => showRallyToast(context, context.l10n.approvalsPinToast, icon: Symbols.pin_rounded),
      ),
    ],
  );
}

class _FaceIdPainter extends CustomPainter {
  _FaceIdPainter({required this.progress, required this.scan, required this.glyphOpacity, required this.glyphScale, required this.tick, required this.ok});
  final double progress, scan, glyphOpacity, glyphScale, tick;
  final bool ok;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 148;
    final c = Offset(74 * u, 74 * u);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, 66 * u, ring..color = AppColors.ink100);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 66 * u),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        ring..color = ok ? AppColors.lime500 : AppColors.court600,
      );
    }

    if (glyphOpacity > 0) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(glyphScale);
      canvas.translate(-c.dx, -c.dy);
      final g = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.ink900.withValues(alpha: glyphOpacity);
      final corners = Path()
        ..moveTo(46 * u, 58 * u)
        ..lineTo(46 * u, 52 * u)
        ..arcToPoint(Offset(54 * u, 44 * u), radius: Radius.circular(8 * u))
        ..lineTo(60 * u, 44 * u)
        ..moveTo(88 * u, 44 * u)
        ..lineTo(94 * u, 44 * u)
        ..arcToPoint(Offset(102 * u, 52 * u), radius: Radius.circular(8 * u))
        ..lineTo(102 * u, 58 * u)
        ..moveTo(102 * u, 90 * u)
        ..lineTo(102 * u, 96 * u)
        ..arcToPoint(Offset(94 * u, 104 * u), radius: Radius.circular(8 * u))
        ..lineTo(88 * u, 104 * u)
        ..moveTo(60 * u, 104 * u)
        ..lineTo(54 * u, 104 * u)
        ..arcToPoint(Offset(46 * u, 96 * u), radius: Radius.circular(8 * u))
        ..lineTo(46 * u, 90 * u);
      final face = Path()
        ..moveTo(62 * u, 64 * u)
        ..lineTo(62 * u, 69 * u)
        ..moveTo(86 * u, 64 * u)
        ..lineTo(86 * u, 69 * u)
        ..moveTo(74 * u, 64 * u)
        ..lineTo(74 * u, 78 * u)
        ..lineTo(70 * u, 78 * u)
        ..moveTo(64 * u, 88 * u)
        ..cubicTo(70 * u, 93 * u, 78 * u, 93 * u, 84 * u, 88 * u);
      canvas.drawPath(corners, g);
      canvas.drawPath(face, g);
      final y = (74 + 26 * scan) * u;
      canvas.drawLine(
        Offset(48 * u, y),
        Offset(100 * u, y),
        Paint()
          ..strokeWidth = 2.5 * u
          ..strokeCap = StrokeCap.round
          ..color = AppColors.court600.withValues(alpha: .8 * glyphOpacity),
      );
      canvas.restore();
    }
    if (tick > 0) {
      final path = Path()
        ..moveTo(56 * u, 75 * u)
        ..lineTo(68 * u, 87 * u)
        ..lineTo(93 * u, 61 * u);
      final m = path.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * tick),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * u
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = AppColors.ink900,
      );
    }
  }

  @override
  bool shouldRepaint(_FaceIdPainter old) =>
      old.progress != progress || old.scan != scan || old.glyphOpacity != glyphOpacity || old.glyphScale != glyphScale || old.tick != tick || old.ok != ok;
}

/// Reject sheet body: reason chips + note. Pops `(reason_code, note)` on confirm (codes: [rejectReasonCodes]).
class RejectSheet extends StatefulWidget {
  const RejectSheet({super.key});
  @override
  State<RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<RejectSheet> {
  int _reason = 0;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.l10n.approvalsReason, style: AppText.label.copyWith(fontSize: 12.5)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, code) in rejectReasonCodes.indexed)
            RallyChoiceChip(label: fundRejectReasonLabel(context.l10n, code), selected: _reason == i, onTap: () => setState(() => _reason = i)),
        ],
      ),
      const SizedBox(height: 16),
      FieldLabel(context.l10n.approvalsNoteForCreator),
      FocusRing(
        child: TextField(
          key: const ValueKey('reject-note'),
          controller: _note,
          minLines: 3,
          maxLines: 5,
          style: WalletInput.text,
          decoration: WalletInput.area(hint: context.l10n.approvalsNoteHint),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: context.l10n.approvalsConfirmReject,
              icon: Symbols.block_rounded,
              variant: ButtonVariant.danger,
              onPressed: () => Navigator.pop<(String, String?)>(context, (rejectReasonCodes[_reason], _note.text.trim().isEmpty ? null : _note.text.trim())),
            ),
          ),
        ],
      ),
    ],
  );
}
