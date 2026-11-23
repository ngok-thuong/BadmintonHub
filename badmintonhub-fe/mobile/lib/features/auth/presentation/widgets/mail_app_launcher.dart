import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Mở hộp thư" on the email OTP screen. Best effort: any failure is swallowed (the user can always
/// switch to their mail app by hand).
abstract class MailAppLauncher {
  /// True when an app was opened.
  Future<bool> open();
}

class UrlMailAppLauncher implements MailAppLauncher {
  const UrlMailAppLauncher();

  @override
  Future<bool> open() async {
    if (kIsWeb) return false;
    try {
      return switch (defaultTargetPlatform) {
        // Apple Mail's inbox.
        TargetPlatform.iOS => await launchUrl(Uri.parse('message://')),
        // Gmail handles its web URL as an app link; non-browser mode fails instead of opening a browser.
        TargetPlatform.android => await launchUrl(Uri.parse('https://mail.google.com/mail/'), mode: LaunchMode.externalNonBrowserApplication),
        _ => false,
      };
    } catch (_) {
      return false;
    }
  }
}

final mailAppLauncherProvider = Provider<MailAppLauncher>((ref) => const UrlMailAppLauncher());
