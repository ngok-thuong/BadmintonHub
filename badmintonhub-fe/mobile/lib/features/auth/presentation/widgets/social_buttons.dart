import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../data/auth_api.dart';
import '../../data/auth_providers.dart';
import '../../../../l10n/l10n.dart';

/// Google + Facebook buttons wired to the API (provider SDK -> /auth/social). Shared by Login and Register.
class SocialAuthButtons extends ConsumerStatefulWidget {
  const SocialAuthButtons({super.key, this.onError});
  final ValueChanged<String>? onError;

  @override
  ConsumerState<SocialAuthButtons> createState() => _SocialAuthButtonsState();
}

class _SocialAuthButtonsState extends ConsumerState<SocialAuthButtons> {
  bool _busy = false;

  Future<void> _run(Future<dynamic> Function(AuthController c) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await action(ref.read(authControllerProvider.notifier));
      if (!mounted || res == null) return; // null = user cancelled the dialog
      showRallyToast(context, context.l10n.authLoginSuccess);
      context.go('/home');
    } catch (e) {
      final msg = toApiException(e).message;
      if (!mounted) return;
      widget.onError != null ? widget.onError!(msg) : showRallyToast(context, msg, icon: Symbols.error_rounded);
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
        child: Column(children: [
          SocialLoginButton(provider: SocialProvider.google, onPressed: () => _run((c) => c.signInWithGoogle())),
          const SizedBox(height: 10),
          SocialLoginButton(provider: SocialProvider.facebook, onPressed: () => _run((c) => c.signInWithFacebook())),
        ]),
      ),
    );
  }
}
