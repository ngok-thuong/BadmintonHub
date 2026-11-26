// My settings (GET / PATCH /me/settings, F02 UC-02-05 / UC-02-06). Signed out → the prototype defaults, kept in
// memory only, so the settings screen can be previewed without an account.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../club/data/club_providers.dart' show clubLive, noRetry;
import 'player_api.dart';
import 'settings_models.dart';

class MySettingsNotifier extends AsyncNotifier<UserSettings> {
  bool _live = false;
  int _seq = 0;

  @override
  Future<UserSettings> build() async {
    _live = await clubLive(ref);
    if (!_live) return const UserSettings();
    return ref.watch(playerRepositoryProvider).settings();
  }

  /// Optimistic PATCH: shows [patch] at once, then the server's answer; on error puts back what was shown before
  /// and rethrows the [ApiException] for the caller's toast.
  Future<void> patch(Map<String, dynamic> patch) async {
    final before = state.value;
    if (before == null) return;
    final seq = ++_seq;
    state = AsyncData(before.applyPatch(patch));
    if (!_live) return;
    try {
      final saved = await ref.read(playerRepositoryProvider).patchSettings(patch);
      // A newer change is already on screen: its own answer will land next.
      if (seq == _seq) state = AsyncData(saved);
    } catch (_) {
      if (seq == _seq) state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> setNotify(Map<String, dynamic> notify) => patch({'notify': notify});

  /// The Cá nhân tab's single switch (UC-02-05 A1): all three groups on or off together.
  Future<void> setAllPush(bool on) => setNotify({'session': on, 'match': on, 'fund': on, 'social': on});
}

final mySettingsProvider = AsyncNotifierProvider<MySettingsNotifier, UserSettings>(MySettingsNotifier.new, retry: noRetry);
