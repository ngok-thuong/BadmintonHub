import 'package:dio/dio.dart';

import 'auth_models.dart';

/// Converts any Dio failure into an [ApiException] carrying the backend's `code` + Vietnamese `message`.
ApiException toApiException(Object e) {
  if (e is ApiException) return e;
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['code'] is String) {
      return ApiException(data['code'] as String, (data['message'] as String?) ?? 'Đã có lỗi xảy ra.', status: e.response?.statusCode);
    }
    final status = e.response?.statusCode;
    if (status != null) return ApiException('HTTP_$status', 'Máy chủ lỗi ($status). Thử lại sau.', status: status);
    return const ApiException('NETWORK', 'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.');
  }
  return ApiException('UNKNOWN', e.toString());
}

/// Raw /auth endpoints. Uses a bare [Dio] (no auth interceptor) except for [me]/[logout], which get the
/// authed client, so refresh itself can never recurse through the interceptor.
class AuthApi {
  AuthApi({required this.bare, required this.authed});
  final Dio bare;
  final Dio authed;

  Future<AuthResult> _post(String path, Map<String, dynamic> body) async {
    try {
      final r = await bare.post<Map<String, dynamic>>(path, data: body);
      return AuthResult.fromJson(r.data!);
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<AuthResult> register({required String email, required String password, required String fullName}) =>
      _post('/auth/register', {'email': email, 'password': password, 'full_name': fullName});

  Future<AuthResult> login({required String email, required String password}) => _post('/auth/login', {'email': email, 'password': password});

  /// [provider] = `google` (token = id_token) | `facebook` (token = access token).
  Future<AuthResult> social({required String provider, required String token, String? nonce}) =>
      _post('/auth/social', {'provider': provider, 'token': token, 'nonce': ?nonce});

  Future<AuthResult> refresh(String refreshToken) => _post('/auth/refresh', {'refresh_token': refreshToken});

  Future<AuthUser> me() async {
    try {
      final r = await authed.get<Map<String, dynamic>>('/auth/me');
      return AuthUser.fromJson(r.data!);
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> logout() async {
    try {
      await authed.post<void>('/auth/logout');
    } catch (e) {
      throw toApiException(e);
    }
  }
}
