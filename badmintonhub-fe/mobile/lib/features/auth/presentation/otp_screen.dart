// OTP (J0 step 1/3) — mirrors prototype/pages/auth/otp.html.
// Custom numeric keypad (+ paste), OtpBoxes, ring countdown (resend_after_s), resend via SMS/Zalo.
// Real API: the challenge comes from /login (route extra). Verified → tokens saved → overlay →
// /onboarding/profile (new user) or /home. Errors (wrong/expired/locked/rate limit) shown in Vietnamese.
// Sign-ups (`?flow=register`, or a brand-new account from the email-code login) without a password go to
// /register/password first (LOGIN_METHODS has `password`; see AuthController.needsPasswordSetup).
// The demo chip only appears when the backend echoes `debug_code` (development).
// Email mode (UC-01-08 phase 4, challenge.channel == 'email'): masked email, 5:00 expiry from `expires_at`,
// resend after `resend_after_s`, "Đổi email", "Mở hộp thư", spam hint after 30 s, and GET /status every
// 3 s for up to 60 s → `delivery_failed` suggests Google / Facebook instead.
// A transparent TextField over the boxes carries AutofillHints.oneTimeCode (iOS suggests the code from Mail/SMS).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';
import '../data/auth_providers.dart';
import '../data/login_methods.dart';
import 'widgets/auth_errors.dart';
import 'widgets/mail_app_launcher.dart';
import 'widgets/otp_boxes.dart';
import 'widgets/social_buttons.dart';

class OtpScreen extends ConsumerStatefulWidget {
  /// [challenge] is injected by tests; at runtime it arrives as the route `extra` from the login screen.
  const OtpScreen({super.key, this.challenge, this.register});
  final OtpChallenge? challenge;

  /// Sign-up flow (`/login/otp?flow=register`); null = read the query parameter.
  final bool? register;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _countdown = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  OtpChallenge? _challenge;
  String? _errorText;
  bool _dead = false; // challenge can no longer be verified or resent -> must request a new one
  bool _resending = false;
  final _keyFocus = FocusNode();
  String _code = '';
  bool _error = false;
  bool _busy = false;
  bool _done = false;
  bool _ok = false;
  bool _focusOn = false;
  int _shake = 0;
  final _timers = <Timer>[];
  final _field = TextEditingController();

  // Email mode only.
  Timer? _clock;
  int _expiryLeft = 0;
  int _elapsed = 0;
  bool _polling = false;
  OtpDeliveryStatus _delivery = OtpDeliveryStatus.queued;

  bool get _isEmail => _challenge?.isEmail ?? false;
  bool _register = false;

  @override
  void initState() {
    super.initState();
    _countdown.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() {});
    });
    _later(400, () => setState(() => _focusOn = true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_challenge != null) return;
    _register = widget.register ?? (widget.challenge == null && GoRouterState.of(context).uri.queryParameters['flow'] == 'register');
    final extra = widget.challenge ?? GoRouterState.of(context).extra;
    if (extra is OtpChallenge) {
      _challenge = extra;
      _startCountdown(extra.resendAfterS);
      if (extra.isEmail) _startEmailClock(extra);
    } else {
      // Opened without a challenge (deep link / web reload): go back to enter the number.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(_register ? '/register' : '/login');
      });
    }
  }

  void _startCountdown(int seconds) {
    _countdown.duration = Duration(seconds: seconds < 1 ? 1 : seconds);
    _countdown.forward(from: 0);
  }

  int get _waitS => _countdown.duration?.inSeconds ?? 60;

  /// 5:00 from `expires_at` (fallback when missing or the device clock is far off), spam hint and
  /// delivery-status polling all run off one 1 s tick (fake-clock friendly in tests).
  void _startEmailClock(OtpChallenge ch) {
    var left = ch.expiresAt?.difference(DateTime.now()).inSeconds ?? 300;
    if (left <= 0 || left > 900) left = 300;
    _expiryLeft = left;
    _elapsed = 0;
    _delivery = OtpDeliveryStatus.queued;
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_expiryLeft > 0) _expiryLeft--;
        _elapsed++;
      });
      if (_elapsed % 3 == 0 && _elapsed <= 60) _poll();
    });
  }

  Future<void> _poll() async {
    final ch = _challenge;
    if (ch == null || _polling || _delivery == OtpDeliveryStatus.sent || _delivery == OtpDeliveryStatus.deliveryFailed) return;
    _polling = true;
    try {
      final st = await ref.read(authControllerProvider.notifier).otpStatus(ch);
      if (mounted && ch.challengeId == _challenge?.challengeId && st != OtpDeliveryStatus.unknown) setState(() => _delivery = st);
    } catch (_) {
      // status is advisory: keep the code entry usable
    } finally {
      _polling = false;
    }
  }

  Future<void> _openMail() async {
    await ref.read(mailAppLauncherProvider).open(); // falls back silently
  }

  /// Keeps the hidden autofill field in step with the keypad.
  void _setCode(String c) {
    _code = c;
    if (_field.text == c) return;
    _field.value = TextEditingValue(
      text: c,
      selection: TextSelection.collapsed(offset: c.length),
    );
  }

  /// Typing / autofill through the system keyboard.
  void _onField(String v) {
    final d = v.replaceAll(RegExp(r'\D'), '');
    final next = d.substring(0, math.min(6, d.length));
    if (_busy || next == _code) return;
    if (next.length - _code.length > 1) {
      _fill(next); // pasted or suggested code: animate like the demo chip
      return;
    }
    setState(() {
      _setCode(next);
      _changed();
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _clock?.cancel();
    _countdown.dispose();
    _keyFocus.dispose();
    _field.dispose();
    super.dispose();
  }

  void _later(int ms, VoidCallback fn) => _timers.add(
    Timer(Duration(milliseconds: ms), () {
      if (mounted) fn();
    }),
  );

  String _maskedPhone() => _challenge?.masked ?? '';

  void _changed() {
    _error = false;
    _errorText = null;
    if (_code.length == 6) _later(220, _verify);
  }

  void _type(String d) {
    if (_busy || _code.length >= 6) return;
    setState(() {
      _setCode(_code + d);
      _changed();
    });
  }

  void _backspace() {
    if (_busy || _code.isEmpty) return;
    setState(() {
      _setCode(_code.substring(0, _code.length - 1));
      _changed();
    });
  }

  bool _fill(String? str) {
    final d = (str ?? '').replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty || _busy) return false;
    final digits = d.substring(0, math.min(6, d.length));
    setState(() {
      _setCode('');
      _error = false;
    });
    for (var i = 0; i < digits.length; i++) {
      _later(
        i * 70,
        () => setState(() {
          _setCode(digits.substring(0, i + 1));
          if (i == digits.length - 1) _changed();
        }),
      );
    }
    return true;
  }

  static const _terminal = {'OTP_TOO_MANY_ATTEMPTS', 'OTP_CHALLENGE_NOT_FOUND', 'PHONE_LOCKED', 'EMAIL_LOCKED'};

  Future<void> _verify() async {
    final ch = _challenge;
    if (_busy || _code.length != 6 || ch == null) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(authControllerProvider.notifier).verifyOtp(ch, _code);
      if (!mounted) return;
      setState(() => _ok = true);
      HapticFeedback.lightImpact();
      _later(250, () => setState(() => _done = true));
      // Passwordless: one endpoint signs in or creates the account. Tell the user when that differs
      // from the button they pressed (sign-up on a known email, sign-in on a new one).
      final note = _register && !res.isNewUser
          ? context.l10n.authExistingAccountSignedIn
          : (!_register && res.isNewUser && _isEmail ? context.l10n.authNewAccountCreated : null);
      final setPassword = AuthController.needsPasswordSetup(
        res,
        register: _register,
        passwordEnabled: ref.read(loginMethodsProvider).password,
        emailCode: _isEmail && !ch.isLink,
      );
      _later(1500, () {
        if (note != null) showRallyToast(context, note, icon: Symbols.info_rounded);
        context.go(setPassword ? '/register/password' : AuthController.landingFor(res));
      });
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      HapticFeedback.heavyImpact();
      final left = err.details['attempts_left'];
      setState(() {
        _error = true;
        _shake++;
        _errorText = err.code == 'OTP_INVALID' && left is num ? context.l10n.otpAttemptsLeft(err.message, left.toInt()) : authErrorText(context, err);
        // Exhausted / unknown / locked challenges can't be resent: the user has to start over.
        _dead = _terminal.contains(err.code);
      });
      _later(
        900,
        () => setState(() {
          _setCode('');
          _busy = false;
        }),
      );
    }
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      if (!_fill(data?.text)) showRallyToast(context, context.l10n.otpClipboardNoCode, icon: Symbols.content_paste_off_rounded);
    } catch (_) {
      if (mounted) showRallyToast(context, context.l10n.otpClipboardError, icon: Symbols.content_paste_off_rounded);
    }
  }

  Future<void> _resend(String channel) async {
    final ch = _challenge;
    if (ch == null || _resending) return;
    setState(() {
      _resending = true;
      _errorText = null;
    });
    try {
      final next = await ref.read(authControllerProvider.notifier).resendOtp(ch, channel: channel);
      if (!mounted) return;
      setState(() {
        _challenge = next;
        _setCode('');
        _error = false;
      });
      _startCountdown(next.resendAfterS);
      if (next.isEmail) _startEmailClock(next);
      showRallyToast(
        context,
        next.isEmail ? context.l10n.otpResentEmail : (channel == 'zalo' ? context.l10n.otpSentZalo : context.l10n.otpResentSms),
        icon: next.isEmail ? Symbols.mail_rounded : (channel == 'zalo' ? Symbols.chat_rounded : Symbols.sms_rounded),
      );
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      final wait = err.retryAfterS;
      setState(() {
        _errorText = authErrorText(context, err);
        _error = false;
        _dead = _terminal.contains(err.code);
      });
      if (wait != null && wait > 0) _startCountdown(wait > 600 ? 600 : wait);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final ch = e.character;
    if (ch != null && RegExp(r'^\d$').hasMatch(ch)) {
      _type(ch);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Expiry line, delivery state, spam hint and the `delivery_failed` fallback (email mode).
  List<Widget> _emailStatus(BuildContext context) {
    final l = context.l10n;
    final failed = _delivery == OtpDeliveryStatus.deliveryFailed;
    return [
      const SizedBox(height: 10),
      Row(
        key: const Key('otp_expiry'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Symbols.timer_rounded, size: 14, color: _expiryLeft == 0 ? AppColors.coral600 : AppColors.muted),
          const SizedBox(width: 4),
          if (_expiryLeft > 0) ...[
            Text(l.otpExpiresIn, style: AppText.small),
            Text(fmtCountdown(_expiryLeft), style: AppText.num(12)),
          ] else
            Flexible(
              child: Text(l.otpExpired, style: AppText.smallStrong.copyWith(color: AppColors.coral600)),
            ),
        ],
      ),
      if (!failed) ...[
        const SizedBox(height: 6),
        Text(
          _delivery == OtpDeliveryStatus.sent ? l.otpEmailSent : l.otpEmailQueued,
          key: const Key('otp_delivery'),
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(fontSize: 11.5),
        ),
      ],
      if (_elapsed >= 30 && !failed) ...[
        const SizedBox(height: 10),
        Container(
          key: const Key('otp_spam_hint'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              const Icon(Symbols.report_rounded, size: 18, color: AppColors.goldText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(l.otpSpamHint, style: AppText.smallStrong.copyWith(color: AppColors.goldText)),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 300.ms),
      ],
      if (failed) ...[
        const SizedBox(height: 12),
        RallyCard(
          key: const Key('otp_delivery_failed'),
          tone: CardTone.soft,
          color: AppColors.coral100,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Symbols.unsubscribe_rounded, size: 20, color: AppColors.coral600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(l.otpDeliveryFailedTitle, style: AppText.label.copyWith(color: AppColors.coral600)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(l.otpDeliveryFailedBody(_maskedPhone()), style: AppText.small.copyWith(color: AppColors.ink700)),
              const SizedBox(height: 12),
              const SocialAuthButtons(),
            ],
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _countdown.isCompleted && !_resending && !_dead;
    final email = _isEmail;
    final sections = <Widget>[
      const OnboardingSteps(step: 1),
      // Heading
      Column(
        children: [
          const SizedBox(height: 4),
          RallyChip(
            label: email ? context.l10n.otpEmailChip : context.l10n.otpCodeChip,
            leading: Icon(email ? Symbols.mail_rounded : Symbols.sms_rounded, size: 16, fill: 1, color: AppColors.court700),
            tone: ChipTone.court,
            large: true,
          ),
          const SizedBox(height: 12),
          Text(context.l10n.otpHeading, style: AppText.h1, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.l10n.otpSentTo,
                style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
              ),
              Text(_maskedPhone(), key: const Key('otp_masked'), style: email ? AppText.label.copyWith(fontSize: 13.5) : AppText.num(13.5)),
              if (!(_challenge?.isLink ?? false)) ...[
                Text(
                  ' · ',
                  style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
                ),
                GestureDetector(
                  onTap: () => context.canPop() ? context.pop() : context.go(_register ? '/register' : '/login'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        email ? context.l10n.otpChangeEmail : context.l10n.otpChangeNumber,
                        style: AppText.label.copyWith(color: AppColors.court600, fontSize: 13.5),
                      ),
                      const Icon(Symbols.chevron_right_rounded, size: 16, color: AppColors.court600),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (_challenge?.isLink ?? false) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.otpLinkHint,
              key: const Key('otp_link_hint'),
              textAlign: TextAlign.center,
              style: AppText.small.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
      // Code boxes
      Column(
        children: [
          Animate(
            key: ValueKey(_shake),
            autoPlay: _shake > 0,
            effects: [ShakeEffect(hz: 10, offset: const Offset(4, 0), rotation: 0, duration: 500.ms)],
            child: Semantics(
              label: context.l10n.otpBoxesSemantics(_code.length),
              child: Stack(
                children: [
                  OtpBoxes(value: _code, error: _error, ok: _ok, focused: _focusOn && !_busy ? math.min(_code.length, 5) : null),
                  // Tapping the boxes opens the system keyboard; iOS offers the code from Mail / Messages.
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        key: const Key('otp_autofill'),
                        controller: _field,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                        showCursor: false,
                        enableInteractiveSelection: false,
                        enabled: !_busy && !_dead,
                        decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                        onChanged: _onField,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 16),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _errorText != null
                  ? Text(
                      _errorText!,
                      key: const Key('otp_error'),
                      textAlign: TextAlign.center,
                      style: AppText.smallStrong.copyWith(color: AppColors.coral600),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
      // Countdown + resend
      Column(
        children: [
          RallyCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: AnimatedBuilder(
              animation: _countdown,
              builder: (_, _) {
                final left = (_waitS * (1 - _countdown.value)).ceil();
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 22, height: 22, child: CustomPaint(painter: _RingPainter(1 - _countdown.value))),
                    const SizedBox(width: 8),
                    if (canResend)
                      Text.rich(
                        TextSpan(
                          style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted),
                          children: [
                            TextSpan(text: context.l10n.otpCanResendPrefix),
                            TextSpan(text: context.l10n.otpCanResendLink, style: AppText.label),
                            TextSpan(text: context.l10n.otpCanResendSuffix),
                          ],
                        ),
                      )
                    else
                      Text.rich(
                        TextSpan(
                          style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted),
                          children: [
                            TextSpan(text: context.l10n.otpResendIn),
                            TextSpan(text: '${(left ~/ 60).toString().padLeft(2, '0')}:${(left % 60).toString().padLeft(2, '0')}', style: AppText.num(13)),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              RallyButton(
                key: const Key('otp_resend'),
                label: context.l10n.otpResend,
                icon: Symbols.refresh_rounded,
                size: ButtonSize.sm,
                variant: ButtonVariant.ghost,
                onPressed: canResend ? () => _resend(email ? 'email' : 'sms') : null,
              ),
              if (email)
                RallyButton(
                  key: const Key('otp_open_mail'),
                  label: context.l10n.otpOpenMail,
                  icon: Symbols.mail_rounded,
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  onPressed: _openMail,
                )
              else
                _ZaloButton(onPressed: canResend ? () => _resend('zalo') : null),
            ],
          ),
          if (email) ..._emailStatus(context),
          const SizedBox(height: 10),
          if (_dead) ...[
            RallyButton(
              label: context.l10n.otpRequestNewCode,
              icon: Symbols.refresh_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => context.canPop() ? context.pop() : context.go(_register ? '/register' : '/login'),
            ),
            const SizedBox(height: 10),
          ],
          if (_challenge?.debugCode != null)
            GestureDetector(
              key: const Key('otp_demo_chip'),
              onTap: () => _fill(_challenge!.debugCode),
              child: Tooltip(
                message: context.l10n.otpDemoTooltip,
                child: Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.lightbulb_rounded, size: 14, color: AppColors.goldText),
                      const SizedBox(width: 4),
                      Text(context.l10n.otpDemoPrefix, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.goldText)),
                      Text(_challenge!.debugCode!, style: AppText.num(11.5, color: AppColors.goldText)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      // Security note
      RallyCard(
        tone: CardTone.soft,
        color: AppColors.court50,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Symbols.verified_user_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.otpSecurityTitle, style: AppText.label),
                  const SizedBox(height: 2),
                  Text(email ? context.l10n.otpEmailSecurityBody : context.l10n.otpSecurityBody, style: AppText.small),
                ],
              ),
            ),
          ],
        ),
      ),
      RallyButton(
        label: context.l10n.commonConfirm,
        trailingIcon: Symbols.arrow_forward_rounded,
        size: ButtonSize.lg,
        expand: true,
        onPressed: _code.length == 6 && !_busy && !_dead ? _verify : null,
      ),
      _Keypad(onDigit: _type, onDelete: _backspace, onPaste: _paste),
    ];

    return Focus(
      focusNode: _keyFocus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Stack(
        children: [
          RallyPage(
            appBar: RallyAppBar(
              kicker: _register ? context.l10n.otpRegisterKicker : context.l10n.otpKicker,
              title: _register ? context.l10n.otpRegisterTitle : context.l10n.otpTitle,
              showBack: true,
              onBack: () => context.canPop() ? context.pop() : context.go(_register ? '/register' : '/login'),
            ),
            gap: 16,
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 20),
            children: [
              for (var i = 0; i < sections.length; i++)
                sections[i]
                    .animate(delay: AppMotion.stagger * i)
                    .fadeIn(duration: 500.ms, curve: AppMotion.easeOut)
                    .slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
            ],
          ),
          if (_done) const Positioned.fill(child: _DoneOverlay()),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.left);
  final double left; // 1 → 0
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1.5;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(c, r, p..color = AppColors.line);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * left,
      false,
      p
        ..color = AppColors.court600
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.left != left;
}

class _ZaloButton extends StatelessWidget {
  const _ZaloButton({required this.onPressed});
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: AppMotion.fast,
    opacity: onPressed == null ? .45 : 1,
    child: Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.buttonSm),
        side: const BorderSide(color: AppColors.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(6)),
                  child: const Text(
                    'Z',
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 6),
                Text(context.l10n.otpResendZalo, style: AppText.button.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onDelete, required this.onPaste});
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final VoidCallback onPaste;

  static const _keys = [
    ('1', ''), ('2', 'ABC'), ('3', 'DEF'), //
    ('4', 'GHI'), ('5', 'JKL'), ('6', 'MNO'),
    ('7', 'PQRS'), ('8', 'TUV'), ('9', 'WXYZ'),
    ('paste', ''), ('0', '+'), ('del', ''),
  ];

  @override
  Widget build(BuildContext context) => RallyCard(
    padding: const EdgeInsets.all(10),
    child: LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 16) / 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in _keys)
              SizedBox(
                width: w,
                child: _Key(
                  plain: k.$1 == 'paste' || k.$1 == 'del',
                  label: k.$1 == 'paste' ? context.l10n.otpPasteCode : (k.$1 == 'del' ? context.l10n.commonDelete : k.$1),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    switch (k.$1) {
                      case 'del':
                        onDelete();
                      case 'paste':
                        onPaste();
                      default:
                        onDigit(k.$1);
                    }
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (k.$1 == 'paste')
                        const Icon(Symbols.content_paste_rounded, size: 22, color: AppColors.muted)
                      else if (k.$1 == 'del')
                        const Icon(Symbols.backspace_rounded, size: 22, color: AppColors.muted)
                      else
                        Text(k.$1, style: AppText.num(21, height: 22 / 21)),
                      SizedBox(
                        height: 10,
                        child: Text(
                          k.$1 == 'paste' ? context.l10n.otpPasteKeyHint : k.$2,
                          style: AppText.micro.copyWith(fontSize: 8.5, height: 10 / 8.5, letterSpacing: 1.2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Key extends StatefulWidget {
  const _Key({required this.child, required this.onTap, required this.label, this.plain = false});
  final Widget child;
  final VoidCallback onTap;
  final String label;
  final bool plain;
  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? .92 : 1,
        duration: const Duration(milliseconds: 150),
        curve: AppMotion.spring,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 52,
          decoration: BoxDecoration(
            color: widget.plain ? (_down ? AppColors.ink100 : Colors.transparent) : (_down ? AppColors.ink100 : AppColors.surface),
            borderRadius: BorderRadius.circular(14),
            boxShadow: widget.plain ? null : const [BoxShadow(color: Color(0x0F0B1026), blurRadius: 2, offset: Offset(0, 1))],
          ),
          child: widget.child,
        ),
      ),
    ),
  );
}

class _DoneOverlay extends StatelessWidget {
  const _DoneOverlay();
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.paper.withValues(alpha: .86),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: AppColors.court600,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: AppColors.court600.withValues(alpha: .7), blurRadius: 50, spreadRadius: -14, offset: const Offset(0, 20))],
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: 550.ms,
              curve: const Interval(.35, 1, curve: AppMotion.easeOut),
              builder: (_, v, _) => CustomPaint(painter: _CheckPainter(v)),
            ),
          ).animate().scaleXY(begin: .4, end: 1, duration: 500.ms, curve: AppMotion.spring),
          const SizedBox(height: 20),
          Text(context.l10n.otpVerified, style: AppText.h2),
          const SizedBox(height: 4),
          Text(context.l10n.otpVerifiedNext, style: AppText.small),
        ],
      ),
    ),
  ).animate().fadeIn(duration: 300.ms);
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24 * .52;
    final o = Offset(size.width / 2 - 12 * s, size.height / 2 - 12 * s);
    final path = Path()
      ..moveTo(o.dx + 5 * s, o.dy + 12.5 * s)
      ..lineTo(o.dx + 9.2 * s, o.dy + 16.7 * s)
      ..lineTo(o.dx + 19 * s, o.dy + 7 * s);
    final m = path.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..color = AppColors.lime400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}
