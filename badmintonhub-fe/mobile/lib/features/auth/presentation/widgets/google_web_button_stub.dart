import 'package:material_ui/material_ui.dart';

/// What the rendered button says (maps to Google's `text` option).
enum GoogleWebButtonText { continueWith, signUpWith, signInWith }

/// Native builds: never shown (callers check `kIsWeb`).
class GoogleWebButton extends StatelessWidget {
  const GoogleWebButton({super.key, required this.onIdToken, this.text = GoogleWebButtonText.continueWith, this.dark = false});
  final ValueChanged<String> onIdToken;
  final GoogleWebButtonText text;
  final bool dark;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
