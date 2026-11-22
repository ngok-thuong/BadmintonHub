// Step-up re-auth sheet (F04 UC-04-05): FaceID giả lập → OTP 6 số → ghi nhật ký. Pops `true` when done.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'admin_diff_line.dart';
import '../../../../l10n/l10n.dart';

Future<bool> showStepUpSheet(BuildContext context, {required String name, required List<(String, String, String)> diffs}) async {
  final ok = await showRallySheet<bool>(
    context,
    title: context.l10n.stepUpTitle,
    subtitle: context.l10n.stepUpSubtitle(name),
    child: _StepUp(diffs: diffs),
  );
  return ok ?? false;
}

class _StepUp extends StatefulWidget {
  const _StepUp({required this.diffs});
  final List<(String, String, String)> diffs;
  @override
  State<_StepUp> createState() => _StepUpState();
}

class _StepUpState extends State<_StepUp> {
  int _stage = 1; // 1 FaceID · 2 OTP · 3 ghi nhật ký · 4 xong
  bool _faceOk = false;
  bool _otpOk = false;
  int _left = 299;
  final _otp = TextEditingController();
  final _focus = FocusNode();
  final _timers = <Timer>[];
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _after(1700, () {
      HapticFeedback.lightImpact();
      setState(() => _faceOk = true);
      _after(450, () {
        setState(() => _stage = 2);
        _focus.requestFocus();
        _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
          if (_left <= 0) return t.cancel();
          setState(() => _left--);
        });
      });
    });
    _focus.addListener(() => setState(() {}));
  }

  void _after(int ms, VoidCallback f) => _timers.add(
    Timer(Duration(milliseconds: ms), () {
      if (mounted) f();
    }),
  );

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _countdown?.cancel();
    _otp.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onOtp(String v) {
    setState(() {});
    if (v.length < 6 || _otpOk) return;
    _focus.unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _otpOk = true;
      _stage = 3;
    });
    _countdown?.cancel();
    _after(900, () {
      setState(() => _stage = 4);
      _after(350, () => Navigator.of(context).pop(true));
    });
  }

  void _demo() {
    if (_stage != 2 || _otpOk) return;
    const code = '482913';
    for (var j = 0; j < code.length; j++) {
      _after(120 * (j + 1), () {
        _otp.text = code.substring(0, j + 1);
        _onOtp(_otp.text);
      });
    }
  }

  String get _timer => '0${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(children: [_dot(1, 'FaceID'), _bar(), _dot(2, context.l10n.stepUpStepOtp), _bar(), _dot(3, context.l10n.stepUpStepLog)]),
      const SizedBox(height: 20),
      _face(),
      const SizedBox(height: 20),
      AnimatedOpacity(
        duration: 350.ms,
        opacity: _stage >= 2 ? 1 : .35,
        child: AnimatedSlide(
          duration: 450.ms,
          curve: AppMotion.easeOut,
          offset: _stage >= 2 ? Offset.zero : const Offset(0, .05),
          child: IgnorePointer(ignoring: _stage < 2, child: _otpBlock()),
        ),
      ),
      const SizedBox(height: 16),
      RallyCard(
        tone: CardTone.soft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.stepUpWillLog, style: AppText.micro),
            const SizedBox(height: 6),
            for (final d in widget.diffs)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: AdminDiffLine(field: d.$1, before: d.$2, after: d.$3),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      RallyButton(label: context.l10n.stepUpLater, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(context).pop(false)),
    ],
  );

  Widget _bar() => Expanded(
    child: Container(
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(2)),
    ),
  );

  Widget _dot(int k, String label) {
    final done = _stage > k;
    final on = _stage == k;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: AppMotion.fast,
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: done ? AppColors.lime400 : (on ? AppColors.ink900 : AppColors.ink100)),
          child: done
              ? const Icon(Symbols.check_rounded, size: 14, color: AppColors.ink900).animate().scaleXY(begin: .3, end: 1, curve: AppMotion.spring)
              : Text('$k', style: AppText.num(11, color: on ? AppColors.lime400 : AppColors.muted)),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppText.smallStrong),
      ],
    );
  }

  Widget _face() => Column(
    children: [
      AnimatedScale(
        scale: _faceOk ? 1.04 : 1,
        duration: 500.ms,
        curve: AppMotion.spring,
        child: AnimatedContainer(
          duration: 400.ms,
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            color: _faceOk ? AppColors.lime400 : AppColors.ink900,
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [BoxShadow(color: Color(0xCC0B1026), blurRadius: 40, spreadRadius: -18, offset: Offset(0, 18))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedOpacity(
                  duration: 200.ms,
                  opacity: _faceOk ? 0 : 1,
                  child: const SizedBox(width: 76, height: 76, child: CustomPaint(painter: _FacePainter())),
                ),
                if (!_faceOk)
                  Positioned(
                    left: 14,
                    right: 14,
                    top: 0,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        gradient: const LinearGradient(colors: [Color(0x00D4FF3A), AppColors.lime400, Color(0x00D4FF3A)]),
                        boxShadow: const [BoxShadow(color: Color(0x8CD4FF3A), blurRadius: 16, spreadRadius: 3)],
                      ),
                    ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 22, end: 96, duration: 1100.ms, curve: Curves.easeInOut),
                  ),
                if (_faceOk)
                  const Icon(Symbols.check_circle_rounded, fill: 1, size: 56, color: AppColors.ink900).animate().scaleXY(begin: .4, end: 1, duration: 450.ms, curve: AppMotion.spring).fadeIn(),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(_faceOk ? context.l10n.stepUpFaceOk : context.l10n.stepUpFaceScanning, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
      Text(context.l10n.stepUpTrustedDevice('iPhone 15'), style: AppText.small),
    ],
  );

  Widget _otpBlock() {
    final v = _otp.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(context.l10n.stepUpEnterOtp, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: _demo,
              child: Text(context.l10n.stepUpFillDemo, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < 6; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: _box(i, v))],
              ],
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: _otp,
                  focusNode: _focus,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  showCursor: false,
                  enabled: !_otpOk,
                  decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                  onChanged: _onOtp,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Symbols.timer_rounded, size: 14, color: AppColors.muted),
            const SizedBox(width: 4),
            Text(context.l10n.stepUpExpiresIn, style: AppText.small),
            Text(_timer, style: AppText.num(12)),
            Text(' · ', style: AppText.small),
            GestureDetector(
              onTap: () => showRallyToast(context, context.l10n.stepUpResent, icon: Symbols.sms_rounded),
              child: Text(context.l10n.stepUpResend, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _box(int i, String v) {
    final filled = i < v.length;
    final cur = _focus.hasFocus && i == v.length;
    final (bg, border, fg) = _otpOk
        ? (AppColors.lime100, AppColors.lime500, AppColors.limeText)
        : filled
        ? (AppColors.ink50, AppColors.ink900, AppColors.text)
        : (Colors.white, cur ? AppColors.court600 : AppColors.line, AppColors.text);
    return AnimatedContainer(
      duration: Duration(milliseconds: 200 + (_otpOk ? i * 70 : 0)),
      curve: AppMotion.spring,
      height: 56,
      alignment: Alignment.center,
      transform: Matrix4.translationValues(0, filled && !_otpOk ? -2 : 0, 0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.5),
        boxShadow: cur ? [BoxShadow(color: AppColors.court600.withValues(alpha: .12), spreadRadius: 4)] : null,
      ),
      child: Text(filled ? v[i] : '', style: AppText.num(24, color: fg)),
    );
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 76;
    final lime = Paint()
      ..color = AppColors.lime400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final corners = Path()
      ..moveTo(4 * u, 20 * u)
      ..lineTo(4 * u, 12 * u)
      ..quadraticBezierTo(4 * u, 4 * u, 12 * u, 4 * u)
      ..lineTo(20 * u, 4 * u)
      ..moveTo(56 * u, 4 * u)
      ..lineTo(64 * u, 4 * u)
      ..quadraticBezierTo(72 * u, 4 * u, 72 * u, 12 * u)
      ..lineTo(72 * u, 20 * u)
      ..moveTo(72 * u, 56 * u)
      ..lineTo(72 * u, 64 * u)
      ..quadraticBezierTo(72 * u, 72 * u, 64 * u, 72 * u)
      ..lineTo(56 * u, 72 * u)
      ..moveTo(20 * u, 72 * u)
      ..lineTo(12 * u, 72 * u)
      ..quadraticBezierTo(4 * u, 72 * u, 4 * u, 64 * u)
      ..lineTo(4 * u, 56 * u);
    canvas.drawPath(corners, lime);
    final face = Path()
      ..moveTo(26 * u, 28 * u)
      ..lineTo(26 * u, 33 * u)
      ..moveTo(50 * u, 28 * u)
      ..lineTo(50 * u, 33 * u)
      ..moveTo(38 * u, 30 * u)
      ..lineTo(38 * u, 42 * u)
      ..lineTo(35 * u, 44 * u)
      ..moveTo(29 * u, 52 * u)
      ..quadraticBezierTo(38 * u, 58 * u, 47 * u, 52 * u);
    canvas.drawPath(face, lime..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
