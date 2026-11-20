// Platform adaptation helpers (DESIGN-SYSTEM §4.2).
// iOS (incl. iPhone Safari on Flutter web) → iOS chrome; everything else → Android/Material 3 chrome.
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool isIOS(BuildContext context) {
  final p = Theme.of(context).platform;
  return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
}

/// `?platform=ios|android` on Flutter web lets a desktop browser preview either style.
TargetPlatform? platformOverrideFromUrl() {
  if (!kIsWeb) return null;
  final q = Uri.base.queryParameters['platform'];
  return switch (q) { 'ios' => TargetPlatform.iOS, 'android' => TargetPlatform.android, _ => null };
}
