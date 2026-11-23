import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which sign-in methods this build offers (F01 UC-01-08: phone OTP stays in the code, off by default).
/// `password` = email + password sign-in (sign-up still proves the email by OTP, then sets a password);
/// without it the login screen falls back to the email-code form.
/// Build with `--dart-define=LOGIN_METHODS=email,password,google,facebook,phone` to turn phone back on.
const loginMethodsDefine = String.fromEnvironment('LOGIN_METHODS', defaultValue: 'email,password,google,facebook');

class LoginMethods {
  const LoginMethods(this.methods);

  /// Lower-case method names: `email` | `password` | `phone` | `google` | `facebook` (unknown names are ignored).
  final Set<String> methods;

  factory LoginMethods.parse(String raw) {
    final set = {for (final m in raw.split(',')) m.trim().toLowerCase()}..remove('');
    return LoginMethods(set.isEmpty ? const {'email', 'password', 'google', 'facebook'} : set);
  }

  bool get email => methods.contains('email');

  /// Email + password sign-in on /login (plus "Quên mật khẩu?" and the password row in settings).
  bool get password => methods.contains('password');
  bool get phone => methods.contains('phone');
  bool get google => methods.contains('google');
  bool get facebook => methods.contains('facebook');
  bool get anySocial => google || facebook;
}

/// Overridden in tests to render the login screen for a given LOGIN_METHODS value.
final loginMethodsProvider = Provider<LoginMethods>((ref) => LoginMethods.parse(loginMethodsDefine));

final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// BR-01-31 client side: drop whitespace + lower-case; the server does the full check (MX, disposable list).
/// Gmail dots and `+tag` are NOT folded: every string is its own account.
String normalizeEmail(String raw) => raw.replaceAll(RegExp(r'\s'), '').toLowerCase();

bool isPlausibleEmail(String normalized) => normalized.length <= 254 && _emailRe.hasMatch(normalized);

bool isGmail(String normalized) => normalized.endsWith('@gmail.com') || normalized.endsWith('@googlemail.com');
