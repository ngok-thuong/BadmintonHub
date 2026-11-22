// Email + password login. Route: /login/email
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_api.dart';
import '../data/auth_providers.dart';
import 'widgets/auth_form.dart';
import 'widgets/social_buttons.dart';

class EmailLoginScreen extends ConsumerStatefulWidget {
  const EmailLoginScreen({super.key});
  @override
  ConsumerState<EmailLoginScreen> createState() => _EmailLoginScreenState();
}

class _EmailLoginScreenState extends ConsumerState<EmailLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailErr, _passErr, _serverErr;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _emailErr = validateEmail(context.l10n, _email.text);
      _passErr = _password.text.isEmpty ? context.l10n.authPasswordRequired : null;
      _serverErr = null;
    });
    if (_emailErr != null || _passErr != null) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(authControllerProvider.notifier).login(_email.text.trim(), _password.text);
      if (mounted) context.go(AuthController.landingFor(res));
    } catch (e) {
      if (mounted) setState(() => _serverErr = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: context.l10n.emailLoginTitle,
      subtitle: context.l10n.emailLoginSubtitle,
      children: [
        if (_serverErr != null) ...[AuthErrorBanner(_serverErr!), const SizedBox(height: 14)],
        AuthField(
          fieldKey: const Key('login_email'),
          label: 'Email',
          controller: _email,
          hint: 'ban@example.com',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          errorText: _emailErr,
        ),
        const SizedBox(height: 14),
        AuthField(
          fieldKey: const Key('login_password'),
          label: context.l10n.authPasswordLabel,
          controller: _password,
          obscure: true,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onSubmitted: _submit,
          errorText: _passErr,
        ),
        const SizedBox(height: 20),
        RallyButton(label: context.l10n.loginSubmit, size: ButtonSize.lg, expand: true, loading: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => context.pushReplacement('/register'),
            child: Text(
              context.l10n.emailLoginGotoRegister,
              style: AppText.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.court600),
            ),
          ),
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 16),
        SocialAuthButtons(onError: (m) => setState(() => _serverErr = m)),
      ],
    );
  }
}
