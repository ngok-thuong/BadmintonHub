// Phương thức đăng nhập — F01 UC-01-07 (route /me/settings/sign-in-methods, from Settings → Tài khoản).
// GET /me/identities → list with link date; link Google / Facebook (provider SDK → POST /me/identities),
// email (OTP purpose `link_email` → POST /me/identities {provider:"email", challenge_id, code}) and phone
// (only when LOGIN_METHODS has `phone`); unlink → step-up `identity.unlink` → DELETE /me/identities/{id}.
// LAST_IDENTITY / IDENTITY_IN_USE show as an inline banner. Not in the prototype yet (F01 §11 Q5).
// "Mật khẩu" row (LOGIN_METHODS has `password`): "Đặt mật khẩu" when the account has none, else "Đổi mật
// khẩu" (current password required) → sheet → POST /me/password; STEP_UP_REQUIRED → step-up sheet → retry
// with `step_up_token`. Changing it signs out the other devices (server side).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/presentation/widgets/step_up_sheet.dart' show runWithStepUp;
import '../../onboarding/presentation/widgets/onboarding_widgets.dart' show FacebookLogoPainter, GoogleLogoPainter;
import '../data/auth_api.dart';
import '../data/auth_models.dart';
import '../data/auth_providers.dart';
import '../data/login_methods.dart';
import '../data/phone.dart';
import 'widgets/auth_error_banner.dart';
import 'widgets/auth_errors.dart';
import 'widgets/password_fields.dart';

String providerLabel(BuildContext context, String provider) => switch (provider) {
  'email' => context.l10n.signInMethodsProviderEmail,
  'phone' => context.l10n.signInMethodsProviderPhone,
  'google' => 'Google',
  'facebook' => 'Facebook',
  _ => provider,
};

class SignInMethodsScreen extends ConsumerStatefulWidget {
  const SignInMethodsScreen({super.key});

  @override
  ConsumerState<SignInMethodsScreen> createState() => _SignInMethodsScreenState();
}

class _SignInMethodsScreenState extends ConsumerState<SignInMethodsScreen> {
  List<AuthIdentity>? _items;
  bool _loading = false;
  bool _loadFailed = false;
  String? _error;
  String? _busy; // provider or identity id being changed

  AuthController get _ctrl => ref.read(authControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authControllerProvider).status == AuthStatus.signedIn) _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final list = await _ctrl.identities();
      if (mounted) setState(() => _items = list);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String m, IconData i) => showRallyToast(context, m, icon: i);

  /// Runs a link/unlink call; null result = the user cancelled (provider dialog, sheet).
  Future<void> _change(String busyKey, Future<List<AuthIdentity>?> Function() call, String okToast, IconData icon) async {
    if (_busy != null) return;
    setState(() {
      _busy = busyKey;
      _error = null;
    });
    try {
      final list = await call();
      if (!mounted || list == null) return;
      setState(() => _items = list);
      HapticFeedback.lightImpact();
      _toast(okToast, icon);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, toApiException(e)));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _link(String provider) {
    final l = context.l10n;
    final label = providerLabel(context, provider);
    final ok = l.signInMethodsLinkedToast(label);
    switch (provider) {
      case 'google':
        _change(provider, _ctrl.linkGoogle, ok, Symbols.link_rounded);
      case 'facebook':
        _change(provider, _ctrl.linkFacebook, ok, Symbols.link_rounded);
      case 'email' || 'phone':
        _change(
          provider,
          () => showRallySheet<List<AuthIdentity>>(
            context,
            title: provider == 'email' ? l.linkEmailTitle : l.linkPhoneTitle,
            subtitle: provider == 'email' ? l.linkEmailSubtitle : l.linkPhoneSubtitle,
            child: LinkOtpPanel(phone: provider == 'phone'),
          ),
          ok,
          Symbols.link_rounded,
        );
    }
  }

  Future<void> _editPassword(bool hasPassword) async {
    if (_busy != null) return;
    final l = context.l10n;
    setState(() => _error = null);
    final ok = await showRallySheet<bool>(
      context,
      title: hasPassword ? l.signInMethodsChangePassword : l.signInMethodsSetPassword,
      subtitle: hasPassword ? l.changePasswordSubtitle : l.setPasswordSheetSubtitle,
      child: PasswordChangePanel(hasPassword: hasPassword),
    );
    if (ok != true || !mounted) return;
    HapticFeedback.lightImpact();
    _toast(hasPassword ? l.changePasswordDone : l.setPasswordSaved, Symbols.lock_rounded);
  }

  Future<void> _unlink(AuthIdentity id) async {
    final l = context.l10n;
    final label = providerLabel(context, id.provider);
    final sure = await showRallySheet<bool>(
      context,
      title: l.signInMethodsUnlinkTitle(label),
      subtitle: l.signInMethodsUnlinkBody(label),
      child: Builder(
        builder: (ctx) => Row(
          children: [
            Expanded(
              child: RallyButton(label: l.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx, false)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                key: const Key('unlink_confirm'),
                label: l.signInMethodsUnlinkConfirm,
                icon: Symbols.link_off_rounded,
                variant: ButtonVariant.danger,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ),
    );
    if (sure != true || !mounted) return;
    await _change(
      id.id,
      () => runWithStepUp<List<AuthIdentity>>(
        context,
        purpose: 'identity.unlink',
        subtitle: l.signInMethodsUnlinkStepUp,
        action: (token) => _ctrl.unlinkIdentity(id.id, stepUpToken: token),
      ),
      l.signInMethodsUnlinkedToast(label),
      Symbols.link_off_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final auth = ref.watch(authControllerProvider);
    // Session restore may finish after the first frame.
    ref.listen(authControllerProvider, (prev, next) {
      if (prev?.status != AuthStatus.signedIn && next.status == AuthStatus.signedIn && _items == null) _load();
    });
    final appBar = RallyAppBar(
      kicker: l.signInMethodsKicker,
      title: l.settingsSignInMethods,
      showBack: true,
      onBack: () => context.canPop() ? context.pop() : context.go('/me/settings'),
    );
    if (auth.status == AuthStatus.signedOut) {
      return RallyPage(
        appBar: appBar,
        children: [
          RallyStateView(
            icon: Symbols.passkey_rounded,
            title: l.signInMethodsSignedOutTitle,
            message: l.signInMethodsSignedOutBody,
            primaryLabel: l.signInMethodsGoLogin,
            onPrimary: () => context.go('/login'),
          ),
        ],
      );
    }
    final items = _items;
    final hasPassword = auth.user?.hasPassword ?? false;
    final sections = <Widget>[
      if (_error != null) AuthErrorBanner(_error!),
      if (items == null && (_loadFailed && !_loading))
        RallyStateView(
          icon: Symbols.cloud_off_rounded,
          tint: AppColors.coral100,
          iconColor: AppColors.coral600,
          title: l.signInMethodsLoadErrorTitle,
          message: l.signInMethodsLoadErrorBody,
          primaryLabel: l.commonRetry,
          onPrimary: _load,
        )
      else if (items == null)
        _group(l.signInMethodsInUse, [for (var i = 0; i < 2; i++) const _SkeletonRow()])
      else ...[
        _group(l.signInMethodsInUse, [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(l.signInMethodsEmpty, style: AppText.small),
            ),
          for (final id in items)
            _MethodRow(
              key: Key('identity_${id.provider}'),
              provider: id.provider,
              title: providerLabel(context, id.provider),
              subtitle: [?id.display, if (id.linkedAt != null) l.signInMethodsLinkedOn(fmtDateFull(id.linkedAt!.toLocal()))].join(' · '),
              trailing: RallyButton(
                key: Key('unlink_${id.provider}'),
                label: l.signInMethodsRemove,
                size: ButtonSize.sm,
                variant: ButtonVariant.ghost,
                loading: _busy == id.id,
                onPressed: _busy == null ? () => _unlink(id) : null,
              ),
            ),
        ]),
        if (_addable(items) case final add when add.isNotEmpty)
          _group(l.signInMethodsAddSection, [
            for (final p in add)
              _MethodRow(
                provider: p,
                title: providerLabel(context, p),
                trailing: RallyButton(
                  key: Key('link_$p'),
                  label: l.signInMethodsLink,
                  icon: Symbols.add_link_rounded,
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  loading: _busy == p,
                  onPressed: _busy == null ? () => _link(p) : null,
                ),
              ),
          ]),
      ],
      if (ref.watch(loginMethodsProvider).password)
        _group(l.signInMethodsPasswordSection, [
          _MethodRow(
            key: const Key('password_row'),
            provider: 'password',
            title: l.signInMethodsPasswordTitle,
            subtitle: hasPassword ? l.signInMethodsPasswordOn : l.signInMethodsPasswordOff,
            trailing: RallyButton(
              key: const Key('password_edit'),
              label: hasPassword ? l.signInMethodsChangePassword : l.signInMethodsSetPassword,
              size: ButtonSize.sm,
              variant: hasPassword ? ButtonVariant.ghost : ButtonVariant.outline,
              onPressed: _busy == null ? () => _editPassword(hasPassword) : null,
            ),
          ),
        ]),
      RallyCard(
        tone: CardTone.soft,
        color: AppColors.court50,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Symbols.verified_user_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36, filled: true),
            const SizedBox(width: 12),
            Expanded(child: Text(l.signInMethodsHint, style: AppText.small)),
          ],
        ),
      ),
    ];
    return RallyPage(
      appBar: appBar,
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i]
              .animate(delay: AppMotion.stagger * i)
              .fadeIn(duration: 400.ms, curve: AppMotion.easeOut)
              .slideY(begin: .06, end: 0, duration: 500.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  /// Providers this build offers that are not linked yet (one of each).
  List<String> _addable(List<AuthIdentity> items) {
    final m = ref.read(loginMethodsProvider);
    final have = {for (final i in items) i.provider};
    return [if (m.email) 'email', if (m.google) 'google', if (m.facebook) 'facebook', if (m.phone) 'phone'].where((p) => !have.contains(p)).toList();
  }

  Widget _group(String title, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(
          title.toUpperCase(),
          style: AppText.micro.copyWith(fontSize: 11, height: 14 / 11, fontWeight: FontWeight.w800, letterSpacing: .88),
        ),
      ),
      RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              Container(
                decoration: BoxDecoration(
                  border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100)),
                ),
                child: rows[i],
              ),
          ],
        ),
      ),
    ],
  );
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile(this.provider);
  final String provider;
  @override
  Widget build(BuildContext context) {
    final logo = switch (provider) {
      'google' => const CustomPaint(painter: GoogleLogoPainter()),
      'facebook' => const CustomPaint(painter: FacebookLogoPainter()),
      _ => null,
    };
    if (logo == null) {
      final icon = switch (provider) {
        'phone' => Symbols.smartphone_rounded,
        'password' => Symbols.password_rounded,
        _ => Symbols.mail_rounded,
      };
      return IconTile(icon: icon, bg: AppColors.court100, fg: AppColors.court600, size: 36);
    }
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.line),
      ),
      child: SizedBox.square(dimension: 18, child: logo),
    );
  }
}

class _MethodRow extends StatelessWidget {
  const _MethodRow({super.key, required this.provider, required this.title, this.subtitle, required this.trailing});
  final String provider;
  final String title;
  final String? subtitle;
  final Widget trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        _ProviderTile(provider),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
              if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: AppText.small, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 8),
        trailing,
      ],
    ),
  );
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        Skeleton(width: 36, height: 36, radius: 11),
        SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 120), SizedBox(height: 6), Skeleton(width: 180, height: 10)]),
        ),
      ],
    ),
  );
}

/// Sheet body: enter email (or phone) → "Gửi mã" → 6-digit code → POST /me/identities. Pops the new
/// identity list.
class LinkOtpPanel extends ConsumerStatefulWidget {
  const LinkOtpPanel({super.key, this.phone = false});
  final bool phone;
  @override
  ConsumerState<LinkOtpPanel> createState() => _LinkOtpPanelState();
}

class _LinkOtpPanelState extends ConsumerState<LinkOtpPanel> {
  final _input = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  OtpChallenge? _ch;
  bool _busy = false;
  String? _error;
  int _left = 0;
  Timer? _timer;

  AuthController get _ctrl => ref.read(authControllerProvider.notifier);

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  String? get _target => widget.phone ? normalizeVnPhone(_input.text) : (isPlausibleEmail(normalizeEmail(_input.text)) ? normalizeEmail(_input.text) : null);

  Future<void> _send() async {
    final target = _target;
    if (target == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ch = widget.phone ? await _ctrl.requestLinkPhoneOtp(target) : await _ctrl.requestLinkEmailOtp(target);
      if (!mounted) return;
      setState(() {
        _ch = ch;
        _left = ch.resendAfterS;
        _code.clear();
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _left <= 0) return t.cancel();
        setState(() => _left--);
      });
      _codeFocus.requestFocus();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, toApiException(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify(String v) async {
    setState(() => _error = null);
    final ch = _ch;
    if (v.length < 6 || ch == null || _busy) return;
    setState(() => _busy = true);
    try {
      final list = await _ctrl.linkWithOtp(ch, v);
      if (mounted) Navigator.of(context).pop(list);
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      final err = toApiException(e);
      final left = err.details['attempts_left'];
      setState(() {
        _error = err.code == 'OTP_INVALID' && left is num ? context.l10n.otpAttemptsLeft(err.message, left.toInt()) : authErrorText(context, err);
        _code.clear();
        _busy = false;
      });
      _codeFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ch = _ch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.phone ? l.loginPhoneLabel : l.loginEmailLabel, style: AppText.micro.copyWith(letterSpacing: .84)),
        const SizedBox(height: 6),
        TextField(
          key: const Key('link_input'),
          controller: _input,
          enabled: ch == null && !_busy,
          keyboardType: widget.phone ? TextInputType.phone : TextInputType.emailAddress,
          autofillHints: [widget.phone ? AutofillHints.telephoneNumber : AutofillHints.email],
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.send,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: widget.phone ? '0912 345 386' : l.loginEmailHint,
            prefixIcon: Icon(widget.phone ? Symbols.smartphone_rounded : Symbols.mail_rounded, size: 20),
          ),
        ),
        if (ch != null) ...[
          const SizedBox(height: 16),
          Text(l.linkCodeSentTo(ch.masked), key: const Key('link_sent_to'), style: AppText.label),
          const SizedBox(height: 8),
          Stack(
            children: [
              CodeBoxes(value: _code.text, error: _error != null),
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    key: const Key('link_code'),
                    controller: _code,
                    focusNode: _codeFocus,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    showCursor: false,
                    enabled: !_busy,
                    decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                    onChanged: (v) {
                      setState(() {});
                      _verify(v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ch.isEmail ? Symbols.mail_rounded : Symbols.sms_rounded, size: 14, color: AppColors.muted),
              const SizedBox(width: 4),
              _left > 0
                  ? Text(l.stepUpResendIn(_left), style: AppText.small)
                  : GestureDetector(
                      onTap: () {
                        setState(() => _ch = null);
                        _send();
                      },
                      child: Text(l.stepUpResend, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                    ),
            ],
          ),
          if (ch.debugCode != null) ...[
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                key: const Key('link_demo_code'),
                onTap: () {
                  _code.text = ch.debugCode!;
                  setState(() {});
                  _verify(ch.debugCode!);
                },
                child: RallyChip(label: l.stepUpDemoCode(ch.debugCode!), tone: ChipTone.limeSoft, icon: Symbols.bolt_rounded),
              ),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            key: const Key('link_error'),
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 16),
        if (ch == null)
          RallyButton(
            key: const Key('link_send'),
            label: l.linkSendCode,
            icon: Symbols.send_rounded,
            expand: true,
            loading: _busy,
            onPressed: _target != null && !_busy ? _send : null,
          )
        else if (_busy)
          Center(child: Text(l.stepUpVerifying, style: AppText.small)),
        const SizedBox(height: 8),
        RallyButton(label: l.commonCancel, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Sheet body: (current password when the account has one) + new + confirm → POST /me/password.
/// STEP_UP_REQUIRED opens the step-up sheet and retries once with the token. Pops `true` when saved.
class PasswordChangePanel extends ConsumerStatefulWidget {
  const PasswordChangePanel({super.key, required this.hasPassword});
  final bool hasPassword;
  @override
  ConsumerState<PasswordChangePanel> createState() => _PasswordChangePanelState();
}

class _PasswordChangePanelState extends ConsumerState<PasswordChangePanel> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_current, _password, _confirm]) {
      c.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() => _error = null);
  }

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _ready => (!widget.hasPassword || _current.text.isNotEmpty) && NewPasswordFields.valid(_password.text, _confirm.text) && !_busy;

  Future<void> _save() async {
    if (!_ready) return;
    final ctrl = ref.read(authControllerProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await runWithStepUp<bool>(
        context,
        purpose: 'password.change',
        subtitle: context.l10n.passwordStepUp,
        action: (token) async {
          await ctrl.setPassword(_password.text, currentPassword: widget.hasPassword ? _current.text : null, stepUpToken: token);
          return true;
        },
      );
      if (!mounted || done != true) return;
      TextInput.finishAutofillContext();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _error = authErrorText(context, toApiException(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.hasPassword) ...[
            PasswordField(
              fieldKey: const Key('password_current'),
              controller: _current,
              label: l.passwordCurrentLabel,
              hint: l.passwordCurrentHint,
              enabled: !_busy,
              error: _error != null && _error == l.authErrInvalidPassword,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
          ],
          NewPasswordFields(password: _password, confirm: _confirm, enabled: !_busy, keyPrefix: 'password_new', onSubmitted: _save),
          if (_error != null) ...[const SizedBox(height: 12), AuthErrorBanner(_error!)],
          const SizedBox(height: 16),
          RallyButton(
            key: const Key('password_save'),
            label: widget.hasPassword ? l.signInMethodsChangePassword : l.setPasswordSubmit,
            icon: Symbols.lock_rounded,
            expand: true,
            loading: _busy,
            onPressed: _ready ? _save : null,
          ),
          const SizedBox(height: 8),
          RallyButton(label: l.commonCancel, variant: ButtonVariant.ghost, expand: true, onPressed: _busy ? null : () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
