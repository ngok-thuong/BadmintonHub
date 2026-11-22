// Email registration. Route: /register
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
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
      _nameErr = (name.length < 2 || name.length > 50) ? 'Họ tên từ 2 đến 50 ký tự' : null;
      _emailErr = validateEmail(_email.text);
      _passErr = validatePassword(_password.text);
      _serverErr = null;
    });
    if (_nameErr != null || _emailErr != null || _passErr != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).register(_email.text.trim(), _password.text, name);
      if (mounted) {
        showRallyToast(context, 'Tạo tài khoản thành công');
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
      title: 'Tạo tài khoản',
      subtitle: 'Đăng ký bằng email để vào sân cùng CLB của bạn.',
      children: [
        if (_serverErr != null) ...[AuthErrorBanner(_serverErr!), const SizedBox(height: 14)],
        AuthField(
          fieldKey: const Key('register_name'),
          label: 'Họ và tên',
          controller: _name,
          hint: 'Nguyễn Văn A',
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
          label: 'Mật khẩu',
          controller: _password,
          hint: 'Tối thiểu 8 ký tự',
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: _submit,
          errorText: _passErr,
        ),
        const SizedBox(height: 20),
        RallyButton(label: 'Đăng ký', size: ButtonSize.lg, expand: true, loading: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => context.pushReplacement('/login/email'),
            child: Text(
              'Đã có tài khoản? Đăng nhập',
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
              child: Text('hoặc', style: AppText.small),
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
