import 'dart:async';

import 'auth_models.dart';
import 'token_storage.dart';

/// Owns the current tokens and the (single-flight) refresh. Used by the Dio interceptor and the AuthController.
class SessionManager {
  SessionManager(this.storage);
  final TokenStorage storage;

  AuthTokens? _tokens;
  Future<AuthTokens?>? _refreshing;

  /// Set once by the provider graph (avoids a cycle between AuthApi's authed Dio and this class).
  late Future<AuthResult> Function(String refreshToken) refreshCall;

  /// Fired when refresh definitively fails (token expired/revoked/reused) -> UI must sign out.
  final _expired = StreamController<void>.broadcast();
  Stream<void> get onSessionExpired => _expired.stream;

  AuthTokens? get tokens => _tokens;
  String? get accessToken => _tokens?.accessToken;
  String? get refreshToken => _tokens?.refreshToken;

  Future<AuthTokens?> load() async => _tokens = await storage.readTokens();

  Future<void> set(AuthTokens tokens, AuthUser user) async {
    _tokens = tokens;
    await storage.save(tokens, user);
  }

  Future<void> clear() async {
    _tokens = null;
    await storage.clear();
  }

  /// Rotates the refresh token. Concurrent callers share one request (rotation makes a second call a "reuse").
  /// [staleAccess] = the access token that just got a 401; if someone already refreshed, reuse the new one.
  Future<AuthTokens?> refresh({String? staleAccess}) {
    final current = _tokens;
    if (current == null) return Future.value(null);
    if (staleAccess != null && current.accessToken != staleAccess) return Future.value(current);
    return _refreshing ??= _doRefresh(current).whenComplete(() => _refreshing = null);
  }

  Future<AuthTokens?> _doRefresh(AuthTokens current) async {
    try {
      final res = await refreshCall(current.refreshToken);
      _tokens = res.tokens;
      await storage.save(res.tokens, res.user);
      return res.tokens;
    } on ApiException catch (e) {
      // Network blips must not log the user out; only a definitive auth rejection does.
      if (e.status == 401 || e.status == 403) {
        await clear();
        _expired.add(null);
      }
      return null;
    }
  }
}
