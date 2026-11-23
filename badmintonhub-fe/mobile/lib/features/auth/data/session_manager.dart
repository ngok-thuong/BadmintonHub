import 'dart:async';

import 'auth_models.dart';
import 'token_storage.dart';

/// Stored instead of the refresh token when the biometric vault holds it (F01 UC-01-09).
const vaultedRefreshMarker = '@biometric-vault';

/// Owns the current tokens and the (single-flight) refresh. Used by the Dio interceptor and the AuthController.
class SessionManager {
  SessionManager(this.storage);
  final TokenStorage storage;

  AuthTokens? _tokens;
  Future<AuthTokens?>? _refreshing;

  /// Set once by the provider graph (avoids a cycle between AuthApi's authed Dio and this class).
  late Future<AuthResult> Function(String refreshToken) refreshCall;

  /// Called on EVERY save (sign-in and each refresh rotation) so the biometric vault always has the newest
  /// refresh token. Returns true when it took custody: plain storage then keeps only the access token.
  Future<bool> Function(AuthTokens tokens, AuthUser user)? onTokens;

  /// Fired when refresh definitively fails (token expired/revoked/reused) -> UI must sign out.
  final _expired = StreamController<void>.broadcast();
  Stream<void> get onSessionExpired => _expired.stream;

  AuthTokens? get tokens => _tokens;
  String? get accessToken => _tokens?.accessToken;
  String? get refreshToken => _tokens?.refreshToken;

  Future<AuthTokens?> load() async => _tokens = await storage.readTokens();

  Future<void> set(AuthTokens tokens, AuthUser user) async {
    _tokens = tokens;
    await persist(tokens, user);
  }

  /// Writes [tokens] + [user] through the [onTokens] hook (see there).
  Future<void> persist(AuthTokens tokens, AuthUser user) async {
    var vaulted = false;
    try {
      vaulted = await onTokens?.call(tokens, user) ?? false;
    } catch (_) {
      vaulted = false;
    }
    await storage.save(vaulted ? AuthTokens(accessToken: tokens.accessToken, refreshToken: vaultedRefreshMarker) : tokens, user);
  }

  /// Drops the in-memory tokens without touching storage (app locked behind biometrics: nothing may use them).
  void forget() => _tokens = null;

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
      await persist(res.tokens, res.user);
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
