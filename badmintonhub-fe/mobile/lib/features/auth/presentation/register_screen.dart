// Email registration. Route: /register
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_api.dart';
import '../data/auth_providers.dart';
import 'widgets/auth_form.dart';
import 'widgets/social_buttons.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _nameErr, _emailErr, _passErr, _serverErr;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    setState(() {
      _nameErr = (name.length < 2 || name.length > 50) ? context.l10n.registerNameLength : null;
      _emailErr = validateEmail(context.l10n, _email.text);
      _passErr = validatePassword(context.l10n, _password.text);
      _serverErr = null;
    });
    if (_nameErr != null || _emailErr != null || _passErr != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).register(_email.text.trim(), _password.text, name);
      if (mounted) {
        showRallyToast(context, context.l10n.registerSuccess);
        context.go('/onboarding/profile');
      }
    } catch (e) {
      if (mounted) setState(() => _serverErr = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: context.l10n.registerTitle,
      subtitle: context.l10n.registerSubtitle,
      children: [
        if (_serverErr != null) ...[AuthErrorBanner(_serverErr!), const SizedBox(height: 14)],
        AuthField(
          fieldKey: const Key('register_name'),
          label: context.l10n.registerNameLabel,
          controller: _name,
          hint: context.l10n.registerNameHint,
          autofillHints: const [AutofillHints.name],
          errorText: _nameErr,
        ),
        const SizedBox(height: 14),
        AuthField(
          fieldKey: const Key('register_email'),
          label: 'Email',
          controller: _email,
          hint: 'ban@example.com',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          errorText: _emailErr,
        ),
        const SizedBox(height: 14),
        AuthField(
          fieldKey: const Key('register_password'),
          label: context.l10n.authPasswordLabel,
          controller: _password,
          hint: context.l10n.registerPasswordHint,
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: _submit,
          errorText: _passErr,
        ),
        const SizedBox(height: 20),
        RallyButton(label: context.l10n.registerSubmit, size: ButtonSize.lg, expand: true, loading: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => context.pushReplacement('/login/email'),
            child: Text(
              context.l10n.registerGotoLogin,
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
