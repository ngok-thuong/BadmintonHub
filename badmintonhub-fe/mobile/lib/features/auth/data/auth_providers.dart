import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import 'auth_api.dart';
import 'auth_models.dart';
import 'session_manager.dart';
import 'social_sign_in.dart';
import 'token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());

final sessionManagerProvider = Provider<SessionManager>((ref) {
  return SessionManager(ref.watch(tokenStorageProvider));
});

final socialSignInProvider = Provider<SocialSignIn>((ref) => SdkSocialSignIn());

/// Authed client: Bearer header + single 401 → refresh → retry.
final dioProvider = Provider<Dio>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final dio = buildBaseDio();
  dio.interceptors.add(AuthInterceptor(dio: dio, session: session));
  return dio;
});

final authApiProvider = Provider<AuthApi>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final api = AuthApi(bare: buildBaseDio(), authed: ref.watch(dioProvider));
  session.refreshCall = api.refresh;
  return api;
});

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState(this.status, [this.user]);
  final AuthStatus status;
  final AuthUser? user;
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _sub;

  @override
  AuthState build() {
    final session = ref.read(sessionManagerProvider);
    ref.read(authApiProvider); // wires session.refreshCall
    _sub = session.onSessionExpired.listen((_) => state = const AuthState(AuthStatus.signedOut));
    ref.onDispose(() => _sub?.cancel());
    unawaited(_restore());
    return const AuthState(AuthStatus.unknown);
  }

  SessionManager get _session => ref.read(sessionManagerProvider);
  AuthApi get _api => ref.read(authApiProvider);

  Future<void> _restore() async {
    AuthTokens? tokens;
    try {
      tokens = await _session.load();
    } catch (_) {
      tokens = null; // secure storage unavailable (e.g. blocked in a private tab) -> behave as signed out
    }
    if (tokens == null) {
      state = const AuthState(AuthStatus.signedOut);
      return;
    }
    final cached = await _session.storage.readUser().catchError((_) => null);
    if (cached != null) state = AuthState(AuthStatus.signedIn, cached);
    try {
      final user = await _api.me(); // interceptor refreshes the access token if needed
      await _session.storage.save(_session.tokens!, user);
      state = AuthState(AuthStatus.signedIn, user);
    } on ApiException catch (e) {
      // Offline at launch keeps the cached session; a real rejection signs out.
      if (e.status == 401 || e.status == 403) {
        await _session.clear();
        state = const AuthState(AuthStatus.signedOut);
      } else if (cached == null) {
        state = const AuthState(AuthStatus.signedOut);
      }
    }
  }

  Future<AuthResult> _finish(AuthResult r) async {
    await _session.set(r.tokens, r.user);
    state = AuthState(AuthStatus.signedIn, r.user);
    return r;
  }

  Future<AuthResult> login(String email, String password) async => _finish(await _api.login(email: email, password: password));

  Future<AuthResult> register(String email, String password, String fullName) async =>
      _finish(await _api.register(email: email, password: password, fullName: fullName));

  /// Returns null when the user cancelled the provider dialog.
  Future<AuthResult?> signInWithGoogle() async {
    final token = await ref.read(socialSignInProvider).googleIdToken();
    if (token == null) return null;
    return _finish(await _api.social(provider: 'google', token: token));
  }

  Future<AuthResult?> signInWithFacebook() async {
    final token = await ref.read(socialSignInProvider).facebookAccessToken();
    if (token == null) return null;
    return _finish(await _api.social(provider: 'facebook', token: token));
  }

  Future<void> signOut() async {
    try {
      await _api.logout(); // best effort: revoke server-side
    } on ApiException {
      // already invalid / offline -> still drop local session
    }
    await _session.clear();
    state = const AuthState(AuthStatus.signedOut);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
