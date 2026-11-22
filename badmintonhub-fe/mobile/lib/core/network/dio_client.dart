import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../features/auth/data/session_manager.dart';

/// Base URL of the BadmintonHub API.
///
/// Default `10.0.2.2` is the Android emulator alias for the host machine's
/// localhost (browser builds use localhost). Override at build time:
/// `--dart-define=API_BASE_URL=...`.
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

String get apiBaseUrl => _apiBaseUrl.isNotEmpty ? _apiBaseUrl : (kIsWeb ? 'http://localhost:8011/api/v1' : 'http://10.0.2.2:8011/api/v1');

/// Plain client, no auth handling. Providers (`dioProvider` in auth_providers.dart) add [AuthInterceptor].
Dio buildBaseDio() => Dio(
      BaseOptions(
        baseUrl: apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

const _retriedKey = 'auth_retried';

/// Adds `Authorization: Bearer`, and on a 401 refreshes the token pair once (single-flight) and replays the request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.dio, required this.session});
  final Dio dio;
  final SessionManager session;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final t = session.accessToken;
    if (t != null) options.headers['Authorization'] = 'Bearer $t';
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final req = err.requestOptions;
    final isAuthCall = req.path.startsWith('/auth/') && !req.path.endsWith('/me') && !req.path.endsWith('/logout');
    if (err.response?.statusCode != 401 || req.extra[_retriedKey] == true || isAuthCall) return handler.next(err);

    final sent = (req.headers['Authorization'] as String?)?.replaceFirst('Bearer ', '');
    final fresh = await session.refresh(staleAccess: sent);
    if (fresh == null) return handler.next(err);
    req.extra[_retriedKey] = true;
    req.headers['Authorization'] = 'Bearer ${fresh.accessToken}';
    try {
      handler.resolve(await dio.fetch<dynamic>(req));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
