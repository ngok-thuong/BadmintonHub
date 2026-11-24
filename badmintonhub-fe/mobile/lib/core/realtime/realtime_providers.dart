import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_providers.dart';
import '../network/dio_client.dart';
import 'realtime_client.dart';

/// Overridden in tests with a fake socket.
final realtimeConnectorProvider = Provider<WsConnector>((ref) => connectWebSocket);

/// Overridden in tests for fast reconnects.
final realtimeBackoffProvider = Provider<Duration Function(int attempt)>((ref) => defaultBackoff);

/// One socket per signed-in session: opens when the user is signed in, closes on sign-out / lock.
/// Nothing connects until something reads this provider (the bell, a live screen).
final realtimeClientProvider = Provider<RealtimeClient>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final client = RealtimeClient(
    uri: realtimeUri(apiBaseUrl),
    token: () => session.accessToken,
    refreshToken: () => session.refresh(),
    connector: ref.watch(realtimeConnectorProvider),
    backoff: ref.watch(realtimeBackoffProvider),
  );
  ref.listen<AuthStatus>(authControllerProvider.select((s) => s.status), (_, s) {
    if (s == AuthStatus.signedIn) {
      client.connect();
    } else {
      client.disconnect();
    }
  }, fireImmediately: true);
  ref.onDispose(client.dispose);
  return client;
});
