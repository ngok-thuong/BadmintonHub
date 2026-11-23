/// Client mirror of the server password policy (422 `WEAK_PASSWORD`): length only. The server also
/// rejects common passwords and ones containing the email's local part (`details.reason`).
/// Length counts Unicode code points (`.runes`), like the server.
const passwordMinLength = 8;
const passwordMaxLength = 128;

int passwordLength(String p) => p.runes.length;

bool passwordLengthOk(String p) {
  final n = passwordLength(p);
  return n >= passwordMinLength && n <= passwordMaxLength;
}

enum PasswordStrength { weak, fair, strong }

/// Rough hint only (never blocks): length plus how many character classes are mixed in.
PasswordStrength passwordStrength(String p) {
  final n = passwordLength(p);
  if (n < passwordMinLength) return PasswordStrength.weak;
  var classes = 0;
  if (RegExp(r'[a-z]').hasMatch(p)) classes++;
  if (RegExp(r'[A-Z]').hasMatch(p)) classes++;
  if (RegExp(r'\d').hasMatch(p)) classes++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) classes++;
  if (n >= 12 && classes >= 3) return PasswordStrength.strong;
  if ((n >= 10 && classes >= 2) || classes >= 3) return PasswordStrength.fair;
  return PasswordStrength.weak;
}
