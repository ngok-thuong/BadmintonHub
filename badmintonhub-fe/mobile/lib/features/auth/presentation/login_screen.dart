// Login — mirrors prototype/pages/auth/login.html.
// Dark hero (top ~44%, allowed by DESIGN-SYSTEM §2.3) with the real 3D shuttle; light sheet slides up with the phone form.
// 9 digits after +84 → "Nhận mã OTP" → POST /auth/otp/request → smash → /login/otp (challenge passed as route extra);
// Google/Facebook → /auth/social (real); email → /login/email, /register.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../data/auth_api.dart';
import '../data/auth_providers.dart';
import '../data/phone.dart';
import 'widgets/auth_form.dart' show AuthErrorBanner;
import 'widgets/social_buttons.dart';
import '../../onboarding/presentation/widgets/splash_backdrop.dart' show EllipseGlowPainter;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _shuttle = Shuttle3DController();
  final _phone = TextEditingController();
  final _focus = FocusNode();
  int _okPulse = 0;
  bool _wasOk = false;
  bool _sending = false;
  String? _error;

  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '');
  bool get _ok => _digits.length == 9;
  String? get _e164 => normalizeVnPhone('+84$_digits');

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _shuttle.dispose();
    _phone.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String _) {
    final ok = _ok;
    setState(() {
      if (ok && !_wasOk) _okPulse++;
      _wasOk = ok;
    });
  }

  Future<void> _submit() async {
    if (!_ok || _sending) return;
    final e164 = _e164;
    if (e164 == null) {
      setState(() => _error = 'Số điện thoại không hợp lệ. Vui lòng nhập số di động Việt Nam.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final challenge = await ref.read(authControllerProvider.notifier).requestOtp(e164);
      if (!mounted) return;
      _shuttle.smash();
      final reduced = MediaQuery.disableAnimationsOf(context);
      await Future<void>.delayed(Duration(milliseconds: reduced ? 0 : 600));
      if (mounted) context.push('/login/otp', extra: challenge);
    } catch (e) {
      if (mounted) setState(() => _error = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screenH = mq.size.height;
    final heroH = (screenH * .44).clamp(330.0, 480.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: heroH,
                child: _Hero(shuttle: _shuttle),
              ),
              Padding(
                padding: EdgeInsets.only(top: heroH - 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: screenH - heroH + 28),
                  child: _sheet(context, mq.padding.bottom),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context, double safeBottom) {
    final focused = _focus.hasFocus;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, 26, 20, safeBottom + 24),
      decoration: const BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 50, spreadRadius: -20, offset: Offset(0, -24))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Chào mừng trở lại', style: AppText.h1.copyWith(fontSize: 23, height: 28 / 23)),
              const SizedBox(width: 8),
              // @keyframes wave (2.4s, delay 1.2s, ×2, origin 70% 80%): 0 → 14° → -8° → 14° → -8° → 0 over the first 60%.
              const Text('👋', style: TextStyle(fontSize: 22))
                  .animate(delay: 1200.ms, onPlay: (c) => c.repeat(count: 2))
                  .custom(
                    duration: 2400.ms,
                    builder: (_, v, child) => Transform.rotate(angle: _waveDeg(v) * math.pi / 180, alignment: const Alignment(.4, .6), child: child),
                  ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Đăng nhập để vào sân cùng CLB của bạn',
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          Text('SỐ ĐIỆN THOẠI DI ĐỘNG', style: AppText.micro.copyWith(letterSpacing: .84)),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: AppMotion.fast,
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: focused ? AppColors.court600 : AppColors.line, width: 1.5),
              boxShadow: focused ? [BoxShadow(color: AppColors.court600.withValues(alpha: .12), spreadRadius: 4)] : null,
            ),
            child: Row(
              children: [
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: const SizedBox(width: 20, height: 14, child: CustomPaint(painter: _VnFlagPainter())),
                      ),
                      const SizedBox(width: 6),
                      Text('+84', style: AppText.num(15)),
                    ],
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _phone,
                    focusNode: _focus,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumberNational],
                    textInputAction: TextInputAction.done,
                    onChanged: (v) {
                      if (_error != null) setState(() => _error = null);
                      _changed(v);
                    },
                    onSubmitted: (_) => _submit(),
                    inputFormatters: const [_PhoneFormatter()],
                    style: AppText.num(18, weight: FontWeight.w600).copyWith(letterSpacing: .36),
                    cursorColor: AppColors.court600,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                      hintText: '912 345 386',
                      hintStyle: AppText.num(18, weight: FontWeight.w600, color: AppColors.ink300),
                      semanticCounterText: 'Số điện thoại',
                    ),
                  ),
                ),
                AnimatedScale(
                  scale: _digits.isEmpty ? .6 : 1,
                  duration: AppMotion.base,
                  curve: AppMotion.spring,
                  child: AnimatedOpacity(
                    opacity: _digits.isEmpty ? 0 : 1,
                    duration: AppMotion.fast,
                    child: IgnorePointer(
                      ignoring: _digits.isEmpty,
                      child: IconButton(
                        tooltip: 'Xoá',
                        onPressed: () {
                          _phone.clear();
                          _changed('');
                          _focus.requestFocus();
                        },
                        icon: const Icon(Symbols.cancel_rounded, fill: 1, size: 20, color: AppColors.muted),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 10), AuthErrorBanner(_error!)],
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Symbols.info_rounded, size: 14, color: AppColors.muted),
              const SizedBox(width: 4),
              Expanded(child: Text('Nhập 9 số sau +84, bỏ số 0 ở đầu', style: AppText.small)),
            ],
          ),
          const SizedBox(height: 14),
          // `.pop` (1 → 1.18 → 1, 450ms spring) each time the number becomes complete; idle = no transform.
          Animate(
            key: ValueKey(_okPulse),
            autoPlay: _okPulse > 0,
            effects: [
              CustomEffect(
                duration: 450.ms,
                builder: (_, v, child) => Transform.scale(
                  scale: _okPulse == 0 ? 1 : 1 + .18 * (v < .4 ? AppMotion.spring.transform(v / .4) : 1 - AppMotion.spring.transform((v - .4) / .6)),
                  child: child,
                ),
              ),
            ],
            child: RallyButton(
              label: 'Nhận mã OTP',
              trailingIcon: Symbols.arrow_forward_rounded,
              size: ButtonSize.lg,
              expand: true,
              onPressed: _ok && !_sending ? _submit : null,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider(color: AppColors.line, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('hoặc', style: AppText.small),
              ),
              const Expanded(child: Divider(color: AppColors.line, height: 1)),
            ],
          ),
          const SizedBox(height: 20),
          const SocialAuthButtons(),
          const SizedBox(height: 14),
          RallyButton(
            label: 'Dùng email và mật khẩu',
            icon: Symbols.mail_rounded,
            variant: ButtonVariant.ghost,
            expand: true,
            onPressed: () => context.push('/login/email'),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              key: const Key('goto_register'),
              onPressed: () => context.push('/register'),
              child: Text(
                'Chưa có tài khoản? Đăng ký bằng email',
                style: AppText.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.court600),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text.rich(
              TextSpan(
                style: AppText.small.copyWith(fontSize: 11.5, height: 18 / 11.5),
                children: [
                  const TextSpan(text: 'Bằng việc tiếp tục, bạn đồng ý với '),
                  _link('Điều khoản sử dụng'),
                  const TextSpan(text: ' và '),
                  _link('Chính sách quyền riêng tư'),
                  const TextSpan(text: ' của SmashClub.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ).animate(delay: 250.ms).fadeIn(duration: 800.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 800.ms, curve: AppMotion.easeOut),
    );
  }

  WidgetSpan _link(String label) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: GestureDetector(
      onTap: () => showRallyToast(context, '$label sẽ có ở bản sau', icon: Symbols.info_rounded),
      child: Text(
        label,
        style: AppText.small.copyWith(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.court600,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.court600,
        ),
      ),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.shuttle});
  final Shuttle3DController shuttle;

  Widget _in(Widget child, int delayMs) => child
      .animate(delay: delayMs.ms)
      .fadeIn(duration: 900.ms, curve: AppMotion.easeOut)
      .slideY(begin: .05, end: 0, duration: 900.ms, curve: AppMotion.easeOut)
      .scaleXY(begin: .98, end: 1, duration: 900.ms, curve: AppMotion.easeOut);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(decoration: BoxDecoration(color: AppColors.ink950)),
          CustomPaint(
            painter: EllipseGlowPainter(center: const Offset(.2, 0), radii: const Size(360, 260), color: AppColors.court600.withValues(alpha: .55)),
          ),
          CustomPaint(
            painter: EllipseGlowPainter(center: const Offset(1, .45), radii: const Size(300, 220), color: AppColors.lime400.withValues(alpha: .16)),
          ),
          const Opacity(opacity: .16, child: CustomPaint(painter: _HeroCourtPainter())),
          Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, top + 16, 20, 0),
                child: _in(
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), shape: BoxShape.circle),
                        child: IconButton(
                          tooltip: 'Quay lại',
                          onPressed: () => context.canPop() ? context.pop() : context.go('/splash'),
                          icon: Icon(isIOS(context) ? Symbols.arrow_back_ios_new_rounded : Symbols.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const Spacer(),
                      RallyChip(label: 'RALLY', tone: ChipTone.glass, leading: const LiveDot(size: 6)),
                    ],
                  ),
                  50,
                ),
              ),
              Expanded(
                child: _in(
                  Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: -16,
                        bottom: 64,
                        child: Shuttle3D(variant: ShuttleVariant.hero, interactive: true, controller: shuttle),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 44,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(text: 'Smash'),
                                    TextSpan(
                                      text: 'Club',
                                      style: TextStyle(color: AppColors.lime400),
                                    ),
                                  ],
                                ),
                                style: AppText.display.copyWith(fontSize: 38, height: 40 / 38, letterSpacing: -.05 * 38, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Lên kèo, ghép cặp, ghi điểm, quản lý quỹ CLB',
                                style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .6)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  150,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Top-down court lines from the prototype SVG (viewBox 390×380).
class _HeroCourtPainter extends CustomPainter {
  const _HeroCourtPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 390, sy = size.height / 380;
    Offset p(double x, double y) => Offset(x * sx, y * sy);
    final w = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRect(Rect.fromPoints(p(28, 24), p(362, 364)), w);
    // dashed inner (singles) sidelines
    for (final x in [48.0, 342.0]) {
      for (var y = 24.0; y < 364; y += 7) {
        canvas.drawLine(p(x, y), p(x, (y + 4).clamp(0, 364)), w);
      }
    }
    for (var x = 48.0; x < 342; x += 7) {
      canvas.drawLine(p(x, 24), p((x + 4).clamp(0, 342), 24), w);
      canvas.drawLine(p(x, 364), p((x + 4).clamp(0, 342), 364), w);
    }
    canvas.drawLine(p(28, 130), p(362, 130), w);
    canvas.drawLine(p(28, 250), p(362, 250), w);
    canvas.drawLine(p(195, 24), p(195, 130), w);
    canvas.drawLine(p(195, 250), p(195, 364), w);
    canvas.drawLine(
      p(24, 190),
      p(366, 190),
      Paint()
        ..color = AppColors.lime400
        ..strokeWidth = 2.4,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VnFlagPainter extends CustomPainter {
  const _VnFlagPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFDA251D));
    final sx = size.width / 30, sy = size.height / 20;
    const pts = [(15.0, 4.0), (16.5, 8.8), (21.5, 8.8), (17.5, 11.8), (19.0, 16.5), (15.0, 13.5), (11.0, 16.5), (12.5, 11.8), (8.5, 8.8), (13.5, 8.8)];
    final path = Path()..moveTo(pts[0].$1 * sx, pts[0].$2 * sy);
    for (final pt in pts.skip(1)) {
      path.lineTo(pt.$1 * sx, pt.$2 * sy);
    }
    canvas.drawPath(path..close(), Paint()..color = const Color(0xFFFFFF00));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Keeps 9 national digits ("912 345 386"): strips a leading 0 or 84 when pasted.
class _PhoneFormatter extends TextInputFormatter {
  const _PhoneFormatter();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('0')) d = d.substring(1); // national numbers never start with 0: "0901…" == "901…"
    if (d.startsWith('84') && d.length > 9) d = d.substring(2);
    if (d.length > 9) d = d.substring(0, 9);
    final parts = <String>[for (var i = 0; i < d.length; i += 3) d.substring(i, (i + 3).clamp(0, d.length))];
    final text = parts.join(' ');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Piecewise-linear `@keyframes wave` (ease-in-out per segment): 0%,60%,100% → 0; 10%,30% → 14°; 20%,40% → -8°.
double _waveDeg(double v) {
  const stops = [0.0, .1, .2, .3, .4, .6, 1.0];
  const vals = [0.0, 14.0, -8.0, 14.0, -8.0, 0.0, 0.0];
  for (var i = 0; i < stops.length - 1; i++) {
    if (v <= stops[i + 1]) {
      final t = Curves.easeInOut.transform((v - stops[i]) / (stops[i + 1] - stops[i]));
      return vals[i] + (vals[i + 1] - vals[i]) * t;
    }
  }
  return 0;
}
