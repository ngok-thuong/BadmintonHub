import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_models.dart';

/// Persists the session between app launches.
abstract class TokenStorage {
  Future<AuthTokens?> readTokens();
  Future<AuthUser?> readUser();
  Future<void> save(AuthTokens tokens, AuthUser user);
  Future<void> saveTokens(AuthTokens tokens);
  Future<void> clear();
}

/// Keychain / Keystore (and WebCrypto-backed localStorage on web) via flutter_secure_storage.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  static const _kAccess = 'auth.access';
  static const _kRefresh = 'auth.refresh';
  static const _kUser = 'auth.user';

  @override
  Future<AuthTokens?> readTokens() async {
    final a = await _s.read(key: _kAccess);
    final r = await _s.read(key: _kRefresh);
    return (a == null || r == null) ? null : AuthTokens(accessToken: a, refreshToken: r);
  }

  @override
  Future<AuthUser?> readUser() async {
    final raw = await _s.read(key: _kUser);
    if (raw == null) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(AuthTokens tokens, AuthUser user) async {
    await saveTokens(tokens);
    await _s.write(key: _kUser, value: jsonEncode(user.toJson()));
  }

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    await _s.write(key: _kAccess, value: tokens.accessToken);
    await _s.write(key: _kRefresh, value: tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    await _s.delete(key: _kAccess);
    await _s.delete(key: _kRefresh);
    await _s.delete(key: _kUser);
  }
}

class MemoryTokenStorage implements TokenStorage {
  AuthTokens? _t;
  AuthUser? _u;
  @override
  Future<AuthTokens?> readTokens() async => _t;
  @override
  Future<AuthUser?> readUser() async => _u;
  @override
  Future<void> save(AuthTokens tokens, AuthUser user) async {
    _t = tokens;
    _u = user;
  }

  @override
  Future<void> saveTokens(AuthTokens tokens) async => _t = tokens;
  @override
  Future<void> clear() async {
    _t = null;
    _u = null;
  }
}
