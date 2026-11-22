/// Vietnamese mobile numbers → E.164 (mirrors the backend's `normalize_vn_phone`).
/// `0901234567`, `901 234 567`, `84901234567`, `+84 901-234-567` → `+84901234567`; invalid → null.
String? normalizeVnPhone(String raw) {
  var s = raw.replaceAll(RegExp(r'[\s\-.()]'), '');
  if (s.startsWith('+')) {
    if (!s.startsWith('+84')) return null;
    s = s.substring(3);
  } else if (s.startsWith('84') && s.length == 11) {
    s = s.substring(2);
  }
  if (s.startsWith('0') && s.length == 10) s = s.substring(1);
  return RegExp(r'^[35789]\d{8}$').hasMatch(s) ? '+84$s' : null;
}
