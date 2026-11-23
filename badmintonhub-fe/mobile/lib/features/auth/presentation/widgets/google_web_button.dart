// Google sign-in button for the WEB build. On web, google_sign_in only offers Google's own rendered
// button (no programmatic dialog), so this replaces our SocialLoginButton there. Native builds never
// import the web implementation (conditional export), they keep the SDK dialog.
export 'google_web_button_stub.dart' if (dart.library.js_interop) 'google_web_button_web.dart';
