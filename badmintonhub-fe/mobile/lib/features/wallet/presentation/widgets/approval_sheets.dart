import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/approvals_mock.dart';

/// Simulated Face ID step-up: progress ring fills (1.9s) → tick → pops `true` at 2.8s.
class FaceIdSheet extends StatefulWidget {
  const FaceIdSheet({super.key, required this.deviceOwner});
  final String deviceOwner;
  @override
  State<FaceIdSheet> createState() => _FaceIdSheetState();
}

class _FaceIdSheetState extends State<FaceIdSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..forward();
  bool _ok = false;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    _timers
      ..add(Timer(const Duration(milliseconds: 1900), () {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() => _ok = true);
      }))
      ..add(Timer(const Duration(milliseconds: 2800), () {
        if (mounted) Navigator.pop(context, true);
      }));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        const SizedBox(height: 12),
        SizedBox(
          width: 148,
          height: 148,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _ok ? 1 : 0),
              duration: const Duration(milliseconds: 500),
              curve: AppMotion.easeOut,
              builder: (_, okT, _) => CustomPaint(painter: _FaceIdPainter(progress: AppMotion.easeOut.transform(_c.value), scan: _c.value, ok: okT)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: AppMotion.fast,
          child: Text(_ok ? 'Đã xác thực' : 'Đang quét khuôn mặt…', key: ValueKey(_ok), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
        ),
        Text('Face ID · iPhone 15 của ${widget.deviceOwner}', style: AppText.small),
        const SizedBox(height: 16),
        RallyButton(label: 'Dùng mã PIN', variant: ButtonVariant.ghost, expand: true, onPressed: () => showRallyToast(context, 'Nhập mã PIN 6 số (giả lập)', icon: Symbols.pin_rounded)),
      ]);
}

class _FaceIdPainter extends CustomPainter {
  _FaceIdPainter({required this.progress, required this.scan, required this.ok});
  final double progress, scan, ok;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 148;
    final c = Offset(74 * u, 74 * u);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, 66 * u, ring..color = AppColors.ink100);
    canvas.drawArc(Rect.fromCircle(center: c, radius: 66 * u), -math.pi / 2, math.pi * 2 * progress, false, ring..color = ok > 0 ? Color.lerp(AppColors.court600, AppColors.lime500, ok)! : AppColors.court600);

    // Face glyph fades/shrinks out as the tick draws in.
    final glyphA = 1 - ok;
    if (glyphA > 0) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1 - .2 * ok);
      canvas.translate(-c.dx, -c.dy);
      final g = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.ink900.withValues(alpha: glyphA);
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
        ..quadraticBezierTo(74 * u, 96 * u, 84 * u, 88 * u);
      canvas.drawPath(corners, g);
      canvas.drawPath(face, g);
      final y = (50 + 48 * (.5 - .5 * math.cos(scan * math.pi * 4))) * u;
      canvas.drawLine(Offset(48 * u, y), Offset(100 * u, y), Paint()
        ..strokeWidth = 2.5 * u
        ..color = AppColors.court600.withValues(alpha: .8 * glyphA));
      canvas.restore();
    }
    if (ok > 0) {
      final tick = Path()
        ..moveTo(56 * u, 75 * u)
        ..lineTo(68 * u, 87 * u)
        ..lineTo(93 * u, 61 * u);
      final m = tick.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * ok),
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
  bool shouldRepaint(_FaceIdPainter old) => old.progress != progress || old.ok != ok || old.scan != scan;
}

/// Reject sheet body: reason chips + note, pops `true` on confirm.
class RejectSheet extends StatefulWidget {
  const RejectSheet({super.key});
  @override
  State<RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<RejectSheet> {
  int _reason = 0;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Lý do', style: AppText.label),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, r) in ApprovalsMock.rejectReasons.indexed) RallyChoiceChip(label: r, selected: _reason == i, onTap: () => setState(() => _reason = i)),
        ]),
        const SizedBox(height: 16),
        Text('Ghi chú cho người tạo', style: AppText.label),
        const SizedBox(height: 6),
        const TextField(minLines: 2, maxLines: 4, decoration: InputDecoration(hintText: 'Ví dụ: bổ sung ảnh hoá đơn rồi gửi lại')),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: RallyButton(label: 'Huỷ', variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context, false))),
          const SizedBox(width: 8),
          Expanded(child: RallyButton(label: 'Xác nhận từ chối', icon: Symbols.block_rounded, variant: ButtonVariant.danger, onPressed: () => Navigator.pop(context, true))),
        ]),
      ]);
}
