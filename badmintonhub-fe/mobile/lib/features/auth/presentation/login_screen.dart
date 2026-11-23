// Login — mirrors prototype/pages/auth/login.html.
// Dark hero (top ~44%, allowed by DESIGN-SYSTEM §2.3) with the real 3D shuttle; light sheet slides up with the form.
// Methods come from --dart-define=LOGIN_METHODS (default `email,password,google,facebook`, F01 UC-01-08):
// - password (login only) → email + password → "Đăng nhập" → POST /auth/password/login (no OTP);
//   "Quên mật khẩu?" → /forgot-password; PASSWORD_LOCKED / RATE_LIMITED count down on the button;
//   "Đăng nhập bằng mã email" swaps in the email-code form (and back). Without `password`: code form only;
// - email → "Nhận mã qua email" → POST /auth/otp/request {email, purpose:"login"} → smash → /login/otp;
//   a @gmail.com address also suggests "Tiếp tục với Google" (no code to wait for);
// - phone (only when listed) → 9 digits after +84 → "Nhận mã OTP" → same OTP screen;
// - Google / Facebook → /auth/social.
// `/register` reuses this screen with [LoginScreen.register]: email OTP first (the server creates the
// account on first verify), then /register/password; plus the Email · Mật khẩu · Hồ sơ indicator,
// explicit consent (BR-01-30) and "Đăng ký với …" labels. Both screens link to each other; Splash opens either.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';
import '../data/auth_providers.dart';
import '../data/client_attestation.dart';
import '../data/login_methods.dart';
import '../data/phone.dart';
import 'widgets/auth_error_banner.dart';
import 'widgets/auth_errors.dart';
import 'widgets/password_fields.dart';
import 'widgets/social_buttons.dart';
import '../../onboarding/presentation/widgets/onboarding_widgets.dart' show GoogleLogoPainter;
import '../../onboarding/presentation/widgets/splash_backdrop.dart' show EllipseGlowPainter;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.register = false});

  /// Sign-up variant (`/register`).
  final bool register;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

enum _Mode { password, email, phone }

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _shuttle = Shuttle3DController();
  final _phone = TextEditingController();
  final _focus = FocusNode();
  final _email = TextEditingController();
  final _emailFocus = FocusNode();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  int _okPulse = 0;
  bool _wasOk = false;
  bool _sending = false;
  String? _error;

  /// Last server rejection (kept so the rate-limit text can count down live).
  ApiException? _apiError;
  int _retryLeft = 0;
  Timer? _retryTimer;
  _Mode? _picked;

  /// Register only: Terms + Privacy ticked (BR-01-30). Login keeps the passive "by continuing" line.
  bool _agreed = false;

  /// Wrong password: shake the form (500 ms, §10.2 "Lỗi").
  int _shake = 0;

  bool get _reg => widget.register;

  /// Register needs the consent box first; shows why otherwise.
  bool _consentOk() {
    if (!_reg || _agreed) return true;
    setState(() => _error = context.l10n.registerAgreeRequired);
    return false;
  }

  /// Login defaults to email + password when offered; sign-up always starts with the email code.
  _Mode? _modeFor(LoginMethods m) {
    if (_picked == _Mode.phone && m.phone) return _Mode.phone;
    if (_picked == _Mode.email && m.email) return _Mode.email;
    if (!_reg && m.password) return _Mode.password;
    if (m.email) return _Mode.email;
    return m.phone ? _Mode.phone : null;
  }

  /// A lock on one method must not block the other (PASSWORD_LOCKED says "hoặc đăng nhập bằng mã email").
  void _switchTo(_Mode? picked) => setState(() {
    _picked = picked;
    _retryTimer?.cancel();
    _retryLeft = 0;
    _clearError();
  });

  /// Email (code or password) ⇄ phone.
  void _toggleMode() => _switchTo(_modeFor(ref.read(loginMethodsProvider)) == _Mode.phone ? null : _Mode.phone);

  /// "Đăng nhập bằng mã email" ⇄ "Đăng nhập bằng mật khẩu".
  void _toggleCode() => _switchTo(_modeFor(ref.read(loginMethodsProvider)) == _Mode.password ? _Mode.email : null);

  void _clearError() {
    _error = null;
    _apiError = null;
  }

  String? _errorText(BuildContext context) => _apiError != null ? authErrorText(context, _apiError!, retryLeftS: _retryLeft) : _error;

  String get _normEmail => normalizeEmail(_email.text);
  bool get _emailOk => isPlausibleEmail(_normEmail);

  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '');
  bool get _ok => _digits.length == 9;
  String? get _e164 => normalizeVnPhone('+84$_digits');

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _emailFocus.addListener(() => setState(() {}));
  }

  bool get _passwordReady => _emailOk && _password.text.isNotEmpty && !_sending && _retryLeft == 0;

  /// POST /auth/password/login → landing. 401 INVALID_CREDENTIALS inline; 429 PASSWORD_LOCKED /
  /// RATE_LIMITED keep the button disabled with the `retry_after_s` countdown.
  Future<void> _submitPassword() async {
    if (_sending || _retryLeft > 0 || _password.text.isEmpty) return;
    if (!_emailOk) {
      setState(() => _error = context.l10n.loginEmailInvalid);
      return;
    }
    setState(() {
      _sending = true;
      _clearError();
    });
    FocusScope.of(context).unfocus();
    try {
      final res = await ref.read(authControllerProvider.notifier).signInWithPassword(_normEmail, _password.text);
      if (!mounted) return;
      TextInput.finishAutofillContext(); // offer to save the credentials
      HapticFeedback.lightImpact();
      showRallyToast(context, context.l10n.authLoginSuccess);
      context.go(AuthController.landingFor(res));
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      HapticFeedback.heavyImpact();
      final wait = err.retryAfterS;
      if ((err.code == 'PASSWORD_LOCKED' || err.code == 'RATE_LIMITED') && wait != null && wait > 0) _startRetryCountdown(wait);
      setState(() {
        _apiError = err;
        _shake++;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _forgot() {
    final email = _emailOk ? _normEmail : null;
    context.push('/forgot-password', extra: email);
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _shuttle.dispose();
    _phone.dispose();
    _focus.dispose();
    _email.dispose();
    _emailFocus.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// OTP_RATE_LIMITED: keep the button disabled and count `retry_after_s` down (capped at 1 h on screen).
  void _startRetryCountdown(int seconds) {
    _retryTimer?.cancel();
    _retryLeft = seconds.clamp(0, 3600);
    _retryTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _retryLeft--;
        if (_retryLeft <= 0) {
          t.cancel();
          _retryLeft = 0;
          _clearError();
        }
      });
    });
  }

  Future<void> _goOtp(OtpChallenge challenge) async {
    _shuttle.smash();
    final reduced = MediaQuery.disableAnimationsOf(context);
    await Future<void>.delayed(Duration(milliseconds: reduced ? 0 : 600));
    if (mounted) context.push(_reg ? '/login/otp?flow=register' : '/login/otp', extra: challenge);
  }

  Future<void> _submitEmail({String? captchaToken}) async {
    if (_sending || _retryLeft > 0) return;
    if (!_consentOk()) return;
    if (!_emailOk) {
      setState(() => _error = context.l10n.loginEmailInvalid);
      return;
    }
    setState(() {
      _sending = true;
      _clearError();
    });
    FocusScope.of(context).unfocus();
    try {
      final challenge = await ref.read(authControllerProvider.notifier).requestEmailOtp(_normEmail, captchaToken: captchaToken);
      if (mounted) await _goOtp(challenge);
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      final captcha = ref.read(captchaProvider);
      if (err.code == 'CAPTCHA_REQUIRED' && captchaToken == null && captcha.available) {
        setState(() => _sending = false);
        final token = await captcha.solve();
        if (token != null && mounted) return _submitEmail(captchaToken: token);
      }
      if (!mounted) return;
      final wait = err.retryAfterS;
      if (err.code == 'OTP_RATE_LIMITED' && wait != null && wait > 0) _startRetryCountdown(wait);
      setState(() => _apiError = err);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _google() {
    if (!_consentOk()) return;
    runSocialSignIn(context, ref, (c) => c.signInWithGoogle(), onError: (m) => setState(() => _error = m));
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
    if (!_consentOk()) return;
    final e164 = _e164;
    if (e164 == null) {
      setState(() => _error = context.l10n.loginPhoneInvalid);
      return;
    }
    setState(() {
      _sending = true;
      _clearError();
    });
    FocusScope.of(context).unfocus();
    try {
      final challenge = await ref.read(authControllerProvider.notifier).requestOtp(e164);
      if (mounted) await _goOtp(challenge);
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      final wait = err.retryAfterS;
      if (err.code == 'OTP_RATE_LIMITED' && wait != null && wait > 0) _startRetryCountdown(wait);
      setState(() => _apiError = err);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screenH = mq.size.height;
    // Same hero on both: the 3D shuttle sizes from the width and clips in a shorter stage.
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
                child: _Hero(shuttle: _shuttle, register: _reg),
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
    final methods = ref.watch(loginMethodsProvider);
    final mode = _modeFor(methods);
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
              Text(_reg ? context.l10n.registerTitle : context.l10n.loginWelcomeBack, style: AppText.h1.copyWith(fontSize: 23, height: 28 / 23)),
              const SizedBox(width: 8),
              // @keyframes wave (2.4s, delay 1.2s, ×2, origin 70% 80%): 0 → 14° → -8° → 14° → -8° → 0 over the first 60%.
              Text(_reg ? '🏸' : '👋', style: const TextStyle(fontSize: 22))
                  .animate(delay: 1200.ms, onPlay: (c) => c.repeat(count: 2))
                  .custom(
                    duration: 2400.ms,
                    builder: (_, v, child) => Transform.rotate(angle: _waveDeg(v) * math.pi / 180, alignment: const Alignment(.4, .6), child: child),
                  ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _reg ? context.l10n.registerSubtitle : context.l10n.loginSubtitle,
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
          if (_reg) ...[const SizedBox(height: 16), const RegisterSteps()],
          const SizedBox(height: 20),
          if (mode == _Mode.password) ..._passwordForm(context),
          if (mode == _Mode.email) ..._emailForm(context),
          if (mode == _Mode.phone) ..._phoneForm(context),
          if (!_reg && methods.password && methods.email && mode != _Mode.phone) ...[
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                key: const Key('login_toggle_code'),
                onPressed: _toggleCode,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                icon: Icon(mode == _Mode.password ? Symbols.pin_rounded : Symbols.password_rounded, size: 18, color: AppColors.court600),
                label: Text(
                  mode == _Mode.password ? context.l10n.loginUseEmailCode : context.l10n.loginUsePassword,
                  style: AppText.label.copyWith(color: AppColors.court600),
                ),
              ),
            ),
          ],
          if (methods.email && methods.phone) ...[
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                key: const Key('login_toggle_mode'),
                onPressed: _toggleMode,
                icon: Icon(mode == _Mode.email ? Symbols.smartphone_rounded : Symbols.mail_rounded, size: 18, color: AppColors.court600),
                label: Text(
                  mode == _Mode.email ? context.l10n.loginUsePhone : context.l10n.loginUseEmail,
                  style: AppText.label.copyWith(color: AppColors.court600),
                ),
              ),
            ),
          ],
          if (mode != null && methods.anySocial) ...[
            SizedBox(height: (methods.email && methods.phone) || (!_reg && methods.password && methods.email) ? 8 : 20),
            Row(
              children: [
                const Expanded(child: Divider(color: AppColors.line, height: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(context.l10n.authOr, style: AppText.small),
                ),
                const Expanded(child: Divider(color: AppColors.line, height: 1)),
              ],
            ),
            const SizedBox(height: 20),
          ],
          if (methods.anySocial)
            SocialAuthButtons(
              onError: mode == null ? null : (m) => setState(() => _error = m),
              guard: _reg ? _consentOk : null,
              locked: _reg && !_agreed,
              label: _reg ? (p) => context.l10n.registerWith(p) : null,
            ),
          const SizedBox(height: 20),
          _switchLink(context),
          const SizedBox(height: 12),
          if (!_reg)
            Center(
              child: Text.rich(
                TextSpan(
                  style: AppText.small.copyWith(fontSize: 11.5, height: 18 / 11.5),
                  children: [
                    TextSpan(text: context.l10n.loginTermsPrefix),
                    _link(context.l10n.loginTerms),
                    TextSpan(text: context.l10n.loginTermsAnd),
                    _link(context.l10n.loginPrivacy),
                    TextSpan(text: context.l10n.loginTermsSuffix),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ).animate(delay: 250.ms).fadeIn(duration: 800.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 800.ms, curve: AppMotion.easeOut),
    );
  }

  BoxDecoration _fieldDecoration(bool focused) => BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: focused ? AppColors.court600 : AppColors.line, width: 1.5),
    boxShadow: focused ? [BoxShadow(color: AppColors.court600.withValues(alpha: .12), spreadRadius: 4)] : null,
  );

  Widget _clearButton({required bool visible, required VoidCallback onPressed}) => AnimatedScale(
    scale: visible ? 1 : .6,
    duration: AppMotion.base,
    curve: AppMotion.spring,
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: AppMotion.fast,
      child: IgnorePointer(
        ignoring: !visible,
        child: IconButton(
          tooltip: context.l10n.commonDelete,
          onPressed: onPressed,
          icon: const Icon(Symbols.cancel_rounded, fill: 1, size: 20, color: AppColors.muted),
        ),
      ),
    ),
  );

  /// Email box shared by the code and password forms. [password]: "next" moves to the password field.
  Widget _emailBox(BuildContext context, {required bool password}) {
    final l = context.l10n;
    final focused = _emailFocus.hasFocus;
    return AnimatedContainer(
      duration: AppMotion.fast,
      height: 56,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: _fieldDecoration(focused),
      child: Row(
        children: [
          Icon(Symbols.mail_rounded, size: 20, color: focused ? AppColors.court600 : AppColors.muted),
          Expanded(
            child: TextField(
              key: const Key('login_email'),
              controller: _email,
              focusNode: _emailFocus,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              textInputAction: password ? TextInputAction.next : TextInputAction.go,
              onChanged: (v) {
                final ok = _emailOk;
                setState(() {
                  if (_retryLeft == 0) _clearError();
                  if (ok && !_wasOk && !password) _okPulse++;
                  _wasOk = ok;
                });
              },
              onSubmitted: (_) => password ? _passwordFocus.requestFocus() : _submitEmail(),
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
                semanticCounterText: l.loginEmailSemantics,
              ),
            ),
          ),
          _clearButton(
            visible: _email.text.isNotEmpty,
            onPressed: () {
              _email.clear();
              setState(() {
                _wasOk = false;
                if (_retryLeft == 0) _clearError();
              });
              _emailFocus.requestFocus();
            },
          ),
        ],
      ),
    );
  }

  /// "Dùng Gmail? …" + "Tiếp tục với Google" once the address is a valid Gmail.
  List<Widget> _gmailHint(BuildContext context) {
    final l = context.l10n;
    final gmail = isGmail(_normEmail) && _emailOk && ref.watch(loginMethodsProvider).google && !kIsWeb; // web: Google only via its rendered button below
    if (!gmail) return const [];
    return [
      const SizedBox(height: 10),
      Container(
        key: const Key('login_gmail_hint'),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(color: AppColors.court50, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            const SizedBox.square(dimension: 18, child: CustomPaint(painter: GoogleLogoPainter())),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l.loginGmailHint, style: AppText.small.copyWith(color: AppColors.ink700)),
            ),
            TextButton(
              key: const Key('login_gmail_google'),
              onPressed: _sending ? null : _google,
              child: Text(l.onboardingContinueWith('Google'), style: AppText.label.copyWith(color: AppColors.court600)),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 250.ms).slideY(begin: -.1, end: 0, duration: 300.ms, curve: AppMotion.easeOut),
    ];
  }

  /// `.pop` (1 → 1.18 → 1, 450ms spring) each time the input becomes complete; idle = no transform.
  Widget _pulse(Widget child) => Animate(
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
    child: child,
  );

  /// Email + password in one AutofillGroup (password managers fill both), "Quên mật khẩu?" under the
  /// password, one primary "Đăng nhập".
  List<Widget> _passwordForm(BuildContext context) {
    final l = context.l10n;
    final err = _errorText(context);
    return [
      Animate(
        key: ValueKey('shake$_shake'),
        autoPlay: _shake > 0 && !MediaQuery.disableAnimationsOf(context),
        effects: [ShakeEffect(hz: 10, offset: const Offset(4, 0), rotation: 0, duration: 500.ms)],
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthFieldLabel(l.loginEmailLabel),
              const SizedBox(height: 6),
              _emailBox(context, password: true),
              const SizedBox(height: 14),
              PasswordField(
                fieldKey: const Key('login_password'),
                controller: _password,
                focusNode: _passwordFocus,
                label: l.loginPasswordLabel,
                hint: l.loginPasswordHint,
                error: _apiError?.code == 'INVALID_CREDENTIALS',
                onChanged: (_) => setState(() {
                  if (_retryLeft == 0) _clearError();
                }),
                onSubmitted: (_) => _submitPassword(),
              ),
            ],
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          key: const Key('login_forgot'),
          onPressed: _sending ? null : _forgot,
          style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 6)),
          child: Text(l.loginForgotPassword, style: AppText.label.copyWith(color: AppColors.court600)),
        ),
      ),
      if (err != null) ...[AuthErrorBanner(err), const SizedBox(height: 10)],
      ..._gmailHint(context),
      const SizedBox(height: 10),
      RallyButton(
        key: const Key('login_password_submit'),
        label: _retryLeft > 0 ? l.loginRetryIn(fmtCountdown(_retryLeft)) : l.loginSubmit,
        trailingIcon: _retryLeft > 0 ? null : Symbols.arrow_forward_rounded,
        size: ButtonSize.lg,
        expand: true,
        loading: _sending,
        onPressed: _passwordReady ? _submitPassword : null,
      ),
    ];
  }

  List<Widget> _emailForm(BuildContext context) {
    final l = context.l10n;
    final err = _errorText(context);
    return [
      AuthFieldLabel(l.loginEmailLabel),
      const SizedBox(height: 6),
      AutofillGroup(child: _emailBox(context, password: false)),
      if (err != null) ...[const SizedBox(height: 10), AuthErrorBanner(err)],
      const SizedBox(height: 8),
      Row(
        children: [
          const Icon(Symbols.info_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 4),
          Expanded(child: Text(l.loginEmailHelper, style: AppText.small)),
        ],
      ),
      ..._gmailHint(context),
      if (_reg) ...[const SizedBox(height: 12), _consentBox(context)],
      const SizedBox(height: 14),
      _pulse(
        RallyButton(
          key: const Key('login_email_submit'),
          label: _retryLeft > 0 ? l.loginRetryIn(fmtCountdown(_retryLeft)) : (_reg ? l.registerSubmit : l.loginGetEmailCode),
          trailingIcon: _retryLeft > 0 ? null : Symbols.arrow_forward_rounded,
          size: ButtonSize.lg,
          expand: true,
          loading: _sending,
          onPressed: _emailOk && !_sending && _retryLeft == 0 && (!_reg || _agreed) ? () => _submitEmail() : null,
        ),
      ),
    ];
  }

  List<Widget> _phoneForm(BuildContext context) {
    final focused = _focus.hasFocus;
    return [
      Text(context.l10n.loginPhoneLabel, style: AppText.micro.copyWith(letterSpacing: .84)),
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
                  if (_error != null || _apiError != null) setState(_clearError);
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
                  semanticCounterText: context.l10n.loginPhoneSemantics,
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
                    tooltip: context.l10n.commonDelete,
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
      if (_errorText(context) case final err?) ...[const SizedBox(height: 10), AuthErrorBanner(err)],
      const SizedBox(height: 8),
      Row(
        children: [
          const Icon(Symbols.info_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 4),
          Expanded(child: Text(context.l10n.loginPhoneHelper, style: AppText.small)),
        ],
      ),
      if (_reg) ...[const SizedBox(height: 12), _consentBox(context)],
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
          label: context.l10n.loginGetOtp,
          trailingIcon: Symbols.arrow_forward_rounded,
          size: ButtonSize.lg,
          expand: true,
          onPressed: _ok && !_sending && (!_reg || _agreed) ? _submit : null,
        ),
      ),
    ];
  }

  /// "Tôi đồng ý với Điều khoản sử dụng và Chính sách quyền riêng tư của SmashClub." (register only).
  Widget _consentBox(BuildContext context) {
    final l = context.l10n;
    void toggle() => setState(() {
      _agreed = !_agreed;
      if (_agreed && _error == l.registerAgreeRequired) _error = null;
    });
    return Semantics(
      checked: _agreed,
      button: true,
      child: InkWell(
        key: const Key('register_consent'),
        borderRadius: BorderRadius.circular(12),
        onTap: toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: _agreed,
                  onChanged: (_) => toggle(),
                  activeColor: AppColors.court600,
                  side: const BorderSide(color: AppColors.ink300, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text.rich(
                    TextSpan(
                      style: AppText.small.copyWith(fontSize: 12.5, height: 19 / 12.5, color: AppColors.ink700),
                      children: [
                        TextSpan(text: l.registerAgreePrefix),
                        _link(l.loginTerms, size: 12.5),
                        TextSpan(text: l.loginTermsAnd),
                        _link(l.loginPrivacy, size: 12.5),
                        TextSpan(text: l.loginTermsSuffix),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Chưa có tài khoản? Tạo tài khoản" ⇄ "Đã có tài khoản? Đăng nhập" (replaces this screen).
  Widget _switchLink(BuildContext context) {
    final l = context.l10n;
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_reg ? l.registerHaveAccount : l.loginNoAccount, style: AppText.small.copyWith(fontSize: 13.5, color: AppColors.muted)),
          TextButton(
            key: Key(_reg ? 'auth_go_login' : 'auth_go_register'),
            onPressed: () => context.pushReplacement(_reg ? '/login' : '/register'),
            style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 6)),
            child: Text(_reg ? l.registerGoLogin : l.loginGoRegister, style: AppText.label.copyWith(color: AppColors.court600)),
          ),
        ],
      ),
    );
  }

  WidgetSpan _link(String label, {double size = 11.5}) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: GestureDetector(
      onTap: () => showRallyToast(context, context.l10n.commonComingSoon(label), icon: Symbols.info_rounded),
      child: Text(
        label,
        style: AppText.small.copyWith(
          fontSize: size,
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
  const _Hero({required this.shuttle, this.register = false});
  final Shuttle3DController shuttle;
  final bool register;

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
                          tooltip: context.l10n.commonBack,
                          onPressed: () => context.canPop() ? context.pop() : context.go('/splash'),
                          icon: Icon(isIOS(context) ? Symbols.arrow_back_ios_new_rounded : Symbols.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const Spacer(),
                      RallyChip(label: register ? context.l10n.registerChip : 'RALLY', tone: ChipTone.glass, leading: const LiveDot(size: 6)),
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
                                register ? context.l10n.registerHeroTagline : context.l10n.loginHeroTagline,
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

/// Sign-up progress: 1 Email (OTP on /register → /login/otp) · 2 Mật khẩu (/register/password) · 3 Hồ sơ
/// (onboarding; joining a club stays an optional onboarding step after it). Done steps show a tick.
class RegisterSteps extends StatelessWidget {
  const RegisterSteps({super.key, this.current = 0});
  final int current;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = [l.registerStepVerify, l.registerStepPassword, l.registerStepProfile];
    Widget dot(int i) {
      final on = i <= current;
      return AnimatedContainer(
        duration: AppMotion.base,
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? AppColors.court600 : AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: on ? AppColors.court600 : AppColors.line, width: 1.5),
        ),
        child: i < current
            ? const Icon(Symbols.check_rounded, size: 14, weight: 700, color: Colors.white)
            : Text(
                '${i + 1}',
                style: AppText.num(12, weight: FontWeight.w700, color: on ? Colors.white : AppColors.muted),
              ),
      );
    }

    return Semantics(
      label: l.registerStepsSemantics(current + 1, labels.length, labels[current]),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              dot(i),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  labels[i],
                  overflow: TextOverflow.ellipsis,
                  style: AppText.small.copyWith(
                    fontSize: 12,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                    color: i == current ? AppColors.ink900 : AppColors.muted,
                  ),
                ),
              ),
              if (i < labels.length - 1)
                Expanded(
                  child: Container(height: 1.5, margin: const EdgeInsets.symmetric(horizontal: 8), color: i < current ? AppColors.court600 : AppColors.line),
                ),
            ],
          ],
        ),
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
