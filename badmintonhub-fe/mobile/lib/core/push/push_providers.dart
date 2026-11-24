import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_providers.dart';
import '../../features/notifications/data/notification_api.dart';
import '../../features/notifications/domain/notification_routes.dart';
import '../router/app_router.dart';
import 'push_service.dart';

/// Overridden in tests with a fake. Default: FCM only when built with `--dart-define=FCM_ENABLED=true`.
final pushServiceProvider = Provider<PushService>((ref) => buildPushService());

/// Registers this device's push token with the API once signed in (`PUT /me/devices/{installation_id}`),
/// keeps it fresh on rotation, and opens `data.route` when a push is tapped (BR-11-26 / 11-27).
class PushController {
  PushController(this._ref) {
    final push = _ref.read(pushServiceProvider);
    _ref.listen<AuthStatus>(authControllerProvider.select((s) => s.status), (_, s) => _onAuth(s), fireImmediately: true);
    _subs
      ..add(push.onTokenRefresh.listen((_) => unawaited(_register())))
      ..add(push.onOpened.listen(_opened));
    unawaited(push.init().then((_) async {
      if (_disposed) return;
      await _register();
      final first = await push.initialMessage();
      if (first != null) _opened(first); // no-op once disposed
    }));
    _ref.onDispose(() {
      _disposed = true;
      for (final s in _subs) {
        unawaited(s.cancel());
      }
    });
  }

  final Ref _ref;
  final _subs = <StreamSubscription<Object?>>[];
  bool _disposed = false;
  String? _registered;
  PushMessage? _pending;

  bool get _signedIn => _ref.read(authControllerProvider).status == AuthStatus.signedIn;

  void _onAuth(AuthStatus s) {
    if (s == AuthStatus.signedIn) {
      unawaited(_register());
      final p = _pending;
      if (p != null) {
        _pending = null;
        _opened(p);
      }
    } else {
      _registered = null;
    }
  }

  Future<void> _chain = Future.value();

  /// Sends the token when there is one and the user is signed in. Never throws. Calls are serialised so the
  /// sign-in listener and the SDK init cannot both register the same token.
  Future<void> _register({bool force = false}) => _chain = _chain.then((_) => _registerNow(force: force));

  Future<void> _registerNow({required bool force}) async {
    final push = _ref.read(pushServiceProvider);
    if (_disposed || !push.available || !_signedIn) return;
    try {
      final token = await push.token();
      if (_disposed || token == null || (!force && token == _registered)) return;
      final id = await _ref.read(deviceIdentityProvider.future);
      if (_disposed) return;
      id.pushToken = token;
      await _ref.read(authApiProvider).putDevice(id);
      _registered = token;
    } catch (_) {
      // Offline or refused: retried on the next sign-in or token refresh.
    }
  }

  /// UC-11-01 A4: call from a user-facing moment after onboarding (never at launch).
  Future<bool> enable() async {
    final granted = await _ref.read(pushServiceProvider).requestPermission();
    if (granted && !_disposed) await _register(force: true);
    return granted;
  }

  void _opened(PushMessage m) {
    if (_disposed) return;
    if (!_signedIn) {
      _pending = m; // BR-11-27: go after the session is restored / the user signs in
      return;
    }
    final id = m.notificationId;
    if (id != null) unawaited(_ref.read(notificationRepositoryProvider).markRead(id).then<void>((_) {}, onError: (Object _) {}));
    final router = _ref.read(appRouterProvider);
    router.go('/home'); // back button of the target returns to the root tab
    router.push(safeNotificationRoute(m.route));
  }
}

final pushControllerProvider = Provider<PushController>((ref) => PushController(ref));
