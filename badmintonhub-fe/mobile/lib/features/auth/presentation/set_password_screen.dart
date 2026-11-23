// Sign-up step "Mật khẩu" (/register/password): reached right after the email code verified a new
// account (OtpScreen, `AuthController.needsPasswordSetup`). Password + confirmation with the live
// checklist → POST /me/password (first set: no current password, session ≤ 15 min) → onboarding.
// Required for new sign-ups (product rule): no back / skip, and the router holds a fresh email account
// here until it has a password (AuthState.needsPassword). A late STEP_UP_REQUIRED goes through the
// step-up sheet and retries with the token.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/presentation/widgets/step_up_sheet.dart' show runWithStepUp;
import '../data/auth_api.dart';
import '../data/auth_providers.dart';
import 'login_screen.dart' show RegisterSteps;
import 'widgets/auth_error_banner.dart';
import 'widgets/auth_errors.dart';
import 'widgets/password_fields.dart';

class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(_changed);
    _confirm.addListener(_changed);
  }

  void _changed() => setState(() => _error = null);

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _ready => NewPasswordFields.valid(_password.text, _confirm.text) && !_busy;

  Future<void> _save() async {
    if (!_ready) return;
    final ctrl = ref.read(authControllerProvider.notifier);
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final done = await runWithStepUp<bool>(
        context,
        purpose: 'password.change',
        subtitle: l.passwordStepUp,
        action: (token) async {
          await ctrl.setPassword(_password.text, stepUpToken: token);
          return true;
        },
      );
      if (!mounted || done != true) return;
      TextInput.finishAutofillContext();
      HapticFeedback.lightImpact();
      showRallyToast(context, l.setPasswordSaved);
      context.go(ctrl.landing);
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
    final email = ref.watch(authControllerProvider).user?.email;
    final sections = <Widget>[
      const RegisterSteps(current: 1),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.setPasswordHeading, style: AppText.h1),
          const SizedBox(height: 6),
          Text(
            email == null ? l.setPasswordBodyNoEmail : l.setPasswordBody(email),
            key: const Key('set_password_body'),
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
        ],
      ),
      RallyCard(
        child: AutofillGroup(
          child: NewPasswordFields(password: _password, confirm: _confirm, enabled: !_busy, label: l.loginPasswordLabel, onSubmitted: _save),
        ),
      ),
      if (_error != null) AuthErrorBanner(_error!),
      RallyButton(
        key: const Key('set_password_submit'),
        label: l.setPasswordSubmit,
        icon: Symbols.lock_rounded,
        size: ButtonSize.lg,
        expand: true,
        loading: _busy,
        onPressed: _ready ? _save : null,
      ),
      RallyCard(
        tone: CardTone.soft,
        color: AppColors.court50,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Symbols.verified_user_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36, filled: true),
            const SizedBox(width: 12),
            Expanded(child: Text(l.setPasswordNote, style: AppText.small)),
          ],
        ),
      ),
    ];
    return PopScope(
      canPop: false, // the password is required for a new sign-up
      child: RallyPage(
        appBar: RallyAppBar(kicker: l.otpRegisterKicker, title: l.setPasswordTitle),
        gap: 16,
        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 20),
        children: [
          for (var i = 0; i < sections.length; i++)
            sections[i]
                .animate(delay: AppMotion.stagger * i)
                .fadeIn(duration: 400.ms, curve: AppMotion.easeOut)
                .slideY(begin: .06, end: 0, duration: 500.ms, curve: AppMotion.easeOut),
        ],
      ),
    );
  }
}
