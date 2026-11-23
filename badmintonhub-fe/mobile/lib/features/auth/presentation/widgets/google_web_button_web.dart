import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as gweb;
import 'package:material_ui/material_ui.dart';

import '../../data/social_sign_in.dart';

/// What the rendered button says (maps to Google's `text` option).
enum GoogleWebButtonText { continueWith, signUpWith, signInWith }

/// Google Identity Services button. A successful sign-in arrives on
/// `GoogleSignIn.instance.authenticationEvents`; several screens can hold a button at once (Splash
/// under Login in the stack), so only the button on the current route handles the event.
class GoogleWebButton extends StatefulWidget {
  const GoogleWebButton({super.key, required this.onIdToken, this.text = GoogleWebButtonText.continueWith, this.dark = false});
  final ValueChanged<String> onIdToken;
  final GoogleWebButtonText text;

  /// Dark stage (Splash): filled black theme instead of outline.
  final bool dark;

  @override
  State<GoogleWebButton> createState() => _GoogleWebButtonState();
}

class _GoogleWebButtonState extends State<GoogleWebButton> {
  late final Future<void> _ready = initGoogleSignIn();
  StreamSubscription<GoogleSignInAuthenticationEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _ready.then((_) {
      if (!mounted) return;
      _sub = GoogleSignIn.instance.authenticationEvents.listen((e) {
        if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
        if (e is GoogleSignInAuthenticationEventSignIn) {
          final token = e.user.authentication.idToken;
          if (token != null) widget.onIdToken(token);
        }
      }, onError: (_) {}); // cancelled / popup closed: nothing to do
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  gweb.GSIButtonText get _text => switch (widget.text) {
    GoogleWebButtonText.continueWith => gweb.GSIButtonText.continueWith,
    GoogleWebButtonText.signUpWith => gweb.GSIButtonText.signupWith,
    GoogleWebButtonText.signInWith => gweb.GSIButtonText.signinWith,
  };

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 44);
      return LayoutBuilder(
        builder: (context, c) => SizedBox(
          height: 44,
          child: Center(
            child: gweb.renderButton(
              configuration: gweb.GSIButtonConfiguration(
                type: gweb.GSIButtonType.standard,
                theme: widget.dark ? gweb.GSIButtonTheme.filledBlack : gweb.GSIButtonTheme.outline,
                size: gweb.GSIButtonSize.large,
                text: _text,
                shape: gweb.GSIButtonShape.pill,
                logoAlignment: gweb.GSIButtonLogoAlignment.center,
                // GIS caps the width at 400 px.
                minimumWidth: c.maxWidth.isFinite ? c.maxWidth.clamp(200, 400).toDouble() : 320,
                locale: 'vi',
              ),
            ),
          ),
        ),
      );
    },
  );
}
