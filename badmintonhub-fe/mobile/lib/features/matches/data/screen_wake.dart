// "Giữ màn hình sáng" on the live scoring screen (UC-06-02): a thin seam over wakelock_plus so widget tests can
// override [screenWakeProvider] instead of reaching the platform channel.
import 'package:flutter/services.dart' show MissingPluginException, PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

abstract class ScreenWake {
  /// Keeps the screen on ([on]) or lets it sleep again.
  Future<void> set(bool on);
}

class PlatformScreenWake implements ScreenWake {
  const PlatformScreenWake();

  @override
  Future<void> set(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } on MissingPluginException {
      // platform without the plugin (tests, unsupported desktop): the toggle stays a preference only
    } on PlatformException {
      // the OS refused: nothing else to do
    }
  }
}

final screenWakeProvider = Provider<ScreenWake>((_) => const PlatformScreenWake());
