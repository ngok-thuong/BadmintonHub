// "Quên mật khẩu?" (/forgot-password, public; email prefilled from the login screen via route `extra`).
// Step 1: email → "Gửi mã" → POST /auth/otp/request {email, purpose:"reset_password"} (always succeeds:
// the copy never says whether the account exists). Step 2 on the same screen (the challenge stays here,
// the code is never sent to /auth/otp/verify): 6-digit code (OtpBoxes + hidden autofill field) + new
// password + confirmation → POST /auth/password/reset {challenge_id, code, password} → every other session
// is revoked, this device is signed in → toast "Đã đặt lại mật khẩu" → landing. Resend via /auth/otp/resend
// after `resend_after_s`. OTP_INVALID shows attempts left; exhausted / unknown challenges ask for a new code.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';
import '../data/auth_providers.dart';
import '../data/login_methods.dart';
import 'widgets/auth_error_banner.dart';
import 'widgets/auth_errors.dart';
import 'widgets/otp_boxes.dart';
import 'widgets/password_fields.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _emailFocus = FocusNode();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  OtpChallenge? _ch;
  bool _busy = false;
  bool _resending = false;

  /// The challenge can no longer be used (too many attempts, unknown, locked): ask for a new code.
  bool _dead = false;
  bool _codeError = false;
  String? _error;
  int _left = 0;
  int _shake = 0;
  Timer? _timer;

  AuthController get _ctrl => ref.read(authControllerProvider.notifier);

  static const _terminal = {'OTP_TOO_MANY_ATTEMPTS', 'OTP_CHALLENGE_NOT_FOUND', 'EMAIL_LOCKED'};

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() => setState(() {}));
    _codeFocus.addListener(() => setState(() {}));
    for (final c in [_password, _confirm]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _emailFocus.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String get _normEmail => normalizeEmail(_email.text);
  bool get _emailOk => isPlausibleEmail(_normEmail);
  bool get _ready => _code.text.length == 6 && NewPasswordFields.valid(_password.text, _confirm.text) && !_busy && !_dead;

  void _startResendCountdown(int seconds) {
    _timer?.cancel();
    _left = seconds.clamp(0, 600);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _left <= 0) return t.cancel();
      setState(() => _left--);
    });
  }

  Future<void> _send() async {
    if (!_emailOk || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final ch = await _ctrl.requestPasswordReset(_normEmail);
      if (!mounted) return;
      setState(() {
        _ch = ch;
        _dead = false;
        _codeError = false;
        _code.clear();
      });
      _startResendCountdown(ch.resendAfterS);
      _codeFocus.requestFocus();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, toApiException(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final ch = _ch;
    if (ch == null || _resending || _left > 0) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final next = await _ctrl.resendOtp(ch);
      if (!mounted) return;
      setState(() {
        _ch = next;
        _code.clear();
        _codeError = false;
      });
      _startResendCountdown(next.resendAfterS);
      showRallyToast(context, context.l10n.otpResentEmail, icon: Symbols.mail_rounded);
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      setState(() {
        _error = authErrorText(context, err);
        _dead = _terminal.contains(err.code);
      });
      final wait = err.retryAfterS;
      if (wait != null && wait > 0) _startResendCountdown(wait);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  /// Back to the email step (also after a dead challenge).
  void _changeEmail() {
    _timer?.cancel();
    setState(() {
      _ch = null;
      _dead = false;
      _codeError = false;
      _error = null;
      _left = 0;
      _code.clear();
    });
    _emailFocus.requestFocus();
  }

  Future<void> _reset() async {
    final ch = _ch;
    if (!_ready || ch == null) return;
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
      _codeError = false;
    });
    FocusScope.of(context).unfocus();
    try {
      final res = await _ctrl.resetPassword(ch, _code.text, _password.text);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      HapticFeedback.lightImpact();
      showRallyToast(context, l.forgotDone);
      context.go(AuthController.landingFor(res));
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      final err = toApiException(e);
      final left = err.details['attempts_left'];
      final codeProblem = err.code.startsWith('OTP_') || _terminal.contains(err.code);
      setState(() {
        _error = err.code == 'OTP_INVALID' && left is num ? l.otpAttemptsLeft(err.message, left.toInt()) : authErrorText(context, err);
        _dead = _terminal.contains(err.code);
        if (codeProblem) {
          _codeError = true;
          _shake++;
          _code.clear();
        }
      });
      if (codeProblem && !_dead) _codeFocus.requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ch = _ch;
    final sections = <Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ch == null ? l.forgotHeading : l.forgotTitle, style: AppText.h1),
          const SizedBox(height: 6),
          Text(
            ch == null ? l.forgotBody : l.forgotCodeSentTo(ch.masked.isEmpty ? _normEmail : ch.masked),
            key: const Key('forgot_body'),
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
          if (ch != null)
            TextButton(
              key: const Key('forgot_change_email'),
              onPressed: _busy ? null : _changeEmail,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
              child: Text(l.otpChangeEmail, style: AppText.label.copyWith(color: AppColors.court600)),
            ),
        ],
      ),
      if (ch == null) ..._emailStep(context) else ..._resetStep(context, ch),
    ];
    return RallyPage(
      appBar: RallyAppBar(kicker: l.forgotKicker, title: l.forgotTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/login')),
      gap: 16,
      padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 20),
      children: [
        for (var i = 0; i < sections.length; i++)
          KeyedSubtree(
            key: ValueKey('${ch == null}-$i'),
            child: sections[i]
                .animate(delay: AppMotion.stagger * i)
                .fadeIn(duration: 400.ms, curve: AppMotion.easeOut)
                .slideY(begin: .06, end: 0, duration: 500.ms, curve: AppMotion.easeOut),
          ),
      ],
    );
  }

  List<Widget> _emailStep(BuildContext context) {
    final l = context.l10n;
    final focused = _emailFocus.hasFocus;
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthFieldLabel(l.loginEmailLabel),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: AppMotion.fast,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: authFieldDecoration(focused),
            child: Row(
              children: [
                Icon(Symbols.mail_rounded, size: 20, color: focused ? AppColors.court600 : AppColors.muted),
                Expanded(
                  child: TextField(
                    key: const Key('forgot_email'),
                    controller: _email,
                    focusNode: _emailFocus,
                    autofocus: widget.initialEmail == null,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.send,
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => _send(),
                    inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s')), LengthLimitingTextInputFormatter(254)],
                    style: AppText.bodyStrong.copyWith(fontSize: 16.5),
                    cursorColor: AppColors.court600,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 17),
                      hintText: l.loginEmailHint,
                      hintStyle: AppText.bodyStrong.copyWith(fontSize: 16.5, color: AppColors.ink300),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      if (_error != null) AuthErrorBanner(_error!),
      RallyButton(
        key: const Key('forgot_send'),
        label: l.forgotSendCode,
        icon: Symbols.send_rounded,
        size: ButtonSize.lg,
        expand: true,
        loading: _busy,
        onPressed: _emailOk && !_busy ? _send : null,
      ),
    ];
  }

  List<Widget> _resetStep(BuildContext context, OtpChallenge ch) {
    final l = context.l10n;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthFieldLabel(l.forgotCodeLabel),
          const SizedBox(height: 6),
          Animate(
            key: ValueKey(_shake),
            autoPlay: _shake > 0 && !reduced,
            effects: [ShakeEffect(hz: 10, offset: const Offset(4, 0), rotation: 0, duration: 500.ms)],
            child: Semantics(
              label: l.otpBoxesSemantics(_code.text.length),
              child: Stack(
                children: [
                  OtpBoxes(value: _code.text, error: _codeError, focused: _codeFocus.hasFocus && !_busy ? math.min(_code.text.length, 5) : null),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        key: const Key('forgot_code'),
                        controller: _code,
                        focusNode: _codeFocus,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                        showCursor: false,
                        enableInteractiveSelection: false,
                        enabled: !_busy && !_dead,
                        decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                        onChanged: (_) => setState(() {
                          _codeError = false;
                          _error = null;
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              if (_dead)
                TextButton(
                  key: const Key('forgot_new_code'),
                  onPressed: _changeEmail,
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: Text(l.otpRequestNewCode, style: AppText.label.copyWith(color: AppColors.court600)),
                )
              else if (_left > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l.stepUpResendIn(_left), key: const Key('forgot_resend_in'), style: AppText.small),
                )
              else
                TextButton.icon(
                  key: const Key('forgot_resend'),
                  onPressed: _resending ? null : _resend,
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  icon: const Icon(Symbols.refresh_rounded, size: 18, color: AppColors.court600),
                  label: Text(l.otpResend, style: AppText.label.copyWith(color: AppColors.court600)),
                ),
              if (ch.debugCode != null && !_dead)
                GestureDetector(
                  key: const Key('forgot_demo_code'),
                  onTap: () => setState(() {
                    _code.text = ch.debugCode!;
                    _codeError = false;
                  }),
                  child: RallyChip(label: l.stepUpDemoCode(ch.debugCode!), tone: ChipTone.limeSoft, icon: Symbols.bolt_rounded),
                ),
            ],
          ),
        ],
      ),
      RallyCard(
        child: AutofillGroup(
          child: NewPasswordFields(password: _password, confirm: _confirm, enabled: !_busy, onSubmitted: _reset),
        ),
      ),
      if (_error != null) AuthErrorBanner(_error!),
      RallyButton(
        key: const Key('forgot_submit'),
        label: l.forgotSubmit,
        icon: Symbols.lock_reset_rounded,
        size: ButtonSize.lg,
        expand: true,
        loading: _busy,
        onPressed: _ready ? _reset : null,
      ),
      RallyCard(
        tone: CardTone.soft,
        color: AppColors.court50,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Symbols.devices_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36, filled: true),
            const SizedBox(width: 12),
            Expanded(child: Text(l.forgotSessionsNote, style: AppText.small)),
          ],
        ),
      ),
    ];
  }
}
