import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../data/auth_api.dart';
import '../../data/auth_models.dart';
import '../../data/auth_providers.dart';
import '../../data/social_sign_in.dart' show appleServiceId;

/// BR-01-12: iOS always offers Apple next to Google. Android/web only when the web flow is configured
/// (BR-01-13, open question F01 §11.6).
bool get showAppleSignIn => (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) || appleServiceId.isNotEmpty;

/// Runs a provider sign-in and routes the result. Shared by Login, Register and Splash.
/// - cancelled → nothing; success → onboarding or home;
/// - `ACCOUNT_LINK_REQUIRED` → OTP to that account's phone, then `/auth/link/confirm` on the OTP screen.
Future<void> runSocialSignIn(
  BuildContext context,
  WidgetRef ref,
  Future<AuthResult?> Function(AuthController c) action, {
  ValueChanged<String>? onError,
}) async {
  final ctrl = ref.read(authControllerProvider.notifier);
  void fail(String msg) => onError != null ? onError(msg) : showRallyToast(context, msg, icon: Symbols.error_rounded);
  try {
    final res = await action(ctrl);
    if (!context.mounted || res == null) return; // null = user cancelled the dialog
    showRallyToast(context, context.l10n.authLoginSuccess);
    context.go(AuthController.landingFor(res));
  } on AccountLinkRequired catch (link) {
    try {
      final ch = await ctrl.requestLinkOtp(link.linkToken);
      if (!context.mounted) return;
      showRallyToast(context, context.l10n.authLinkVerifyToast(link.maskedPhone), icon: Symbols.link_rounded);
      context.push('/login/otp', extra: ch);
    } catch (e) {
      if (context.mounted) fail(toApiException(e).message);
    }
  } catch (e) {
    if (context.mounted) fail(toApiException(e).message);
  }
}

/// Google + Apple (+ Facebook) buttons wired to the API (provider SDK -> /auth/social).
class SocialAuthButtons extends ConsumerStatefulWidget {
  const SocialAuthButtons({super.key, this.onError});
  final ValueChanged<String>? onError;

  @override
  ConsumerState<SocialAuthButtons> createState() => _SocialAuthButtonsState();
}

class _SocialAuthButtonsState extends ConsumerState<SocialAuthButtons> {
  bool _busy = false;

  Future<void> _run(Future<AuthResult?> Function(AuthController c) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await runSocialSignIn(context, ref, action, onError: widget.onError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _busy,
      child: Opacity(
        opacity: _busy ? .6 : 1,
        child: Column(
          children: [
            SocialLoginButton(provider: SocialProvider.google, onPressed: () => _run((c) => c.signInWithGoogle())),
            if (showAppleSignIn) ...[
              const SizedBox(height: 10),
              SocialLoginButton(provider: SocialProvider.apple, onPressed: () => _run((c) => c.signInWithApple())),
            ],
            const SizedBox(height: 10),
            SocialLoginButton(provider: SocialProvider.facebook, onPressed: () => _run((c) => c.signInWithFacebook())),
          ],
        ),
      ),
    );
  }
}
