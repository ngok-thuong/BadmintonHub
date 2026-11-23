import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../data/auth_api.dart';
import '../../data/auth_models.dart';
import '../../data/auth_providers.dart';
import '../../data/login_methods.dart';
import '../../data/social_sign_in.dart' show googleConfigured;
import 'google_web_button.dart';

/// Runs a provider sign-in and routes the result. Shared by Login and Splash.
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

/// Google + Facebook buttons wired to the API (provider SDK -> /auth/social); each only when listed in
/// LOGIN_METHODS (see [loginMethodsProvider]).
class SocialAuthButtons extends ConsumerStatefulWidget {
  const SocialAuthButtons({super.key, this.onError, this.guard, this.label, this.locked = false});
  final ValueChanged<String>? onError;

  /// Runs before the provider dialog; false = stop (e.g. sign-up consent not ticked yet).
  final bool Function()? guard;

  /// Button text from the provider name ("Đăng ký với Google"); default "Tiếp tục với …".
  /// Also switches the web Google button to "Đăng ký bằng Google".
  final String Function(String provider)? label;

  /// True while [guard] would refuse (sign-up consent not ticked). Google's web button is an iframe we
  /// cannot intercept, so a transparent layer catches the tap and runs [guard] to explain why.
  final bool locked;

  @override
  ConsumerState<SocialAuthButtons> createState() => _SocialAuthButtonsState();
}

class _SocialAuthButtonsState extends ConsumerState<SocialAuthButtons> {
  bool _busy = false;

  Widget _lockable(Widget child) => !widget.locked
      ? child
      : Stack(
          children: [
            child,
            Positioned.fill(
              child: GestureDetector(key: const Key('google_web_locked'), behavior: HitTestBehavior.opaque, onTap: () => widget.guard?.call()),
            ),
          ],
        );

  Future<void> _run(Future<AuthResult?> Function(AuthController c) action) async {
    if (_busy) return;
    if (widget.guard?.call() == false) return;
    setState(() => _busy = true);
    try {
      await runSocialSignIn(context, ref, action, onError: widget.onError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(loginMethodsProvider);
    return IgnorePointer(
      ignoring: _busy,
      child: Opacity(
        opacity: _busy ? .6 : 1,
        child: Column(
          children: [
            if (m.google && kIsWeb && googleConfigured)
              _lockable(
                GoogleWebButton(
                  text: widget.label != null ? GoogleWebButtonText.signUpWith : GoogleWebButtonText.continueWith,
                  onIdToken: (t) => _run((c) => c.signInWithGoogleIdToken(t)),
                ),
              )
            else if (m.google)
              SocialLoginButton(provider: SocialProvider.google, label: widget.label?.call('Google'), onPressed: () => _run((c) => c.signInWithGoogle())),
            if (m.google && m.facebook) const SizedBox(height: 10),
            if (m.facebook)
              SocialLoginButton(provider: SocialProvider.facebook, label: widget.label?.call('Facebook'), onPressed: () => _run((c) => c.signInWithFacebook())),
          ],
        ),
      ),
    );
  }
}
