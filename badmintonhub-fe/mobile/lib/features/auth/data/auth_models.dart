/// Plain DTOs for the /auth API (hand-written: tiny surface, no codegen needed).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.emailVerified,
    required this.fullName,
    required this.avatarUrl,
    required this.providers,
  });

  final String id;
  final String? email;
  final bool emailVerified;
  final String? fullName;
  final String? avatarUrl;
  final List<String> providers;

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
        id: j['id'] as String,
        email: j['email'] as String?,
        emailVerified: j['email_verified'] as bool? ?? false,
        fullName: j['full_name'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        providers: [for (final p in (j['providers'] as List? ?? const [])) p as String],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'email_verified': emailVerified,
        'full_name': fullName,
        'avatar_url': avatarUrl,
        'providers': providers,
      };

  String get displayName => (fullName?.trim().isNotEmpty ?? false) ? fullName!.trim() : (email ?? 'Bạn');
}

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});
  final String accessToken;
  final String refreshToken;
}

/// Response of register / login / social / refresh.
class AuthResult {
  const AuthResult({required this.tokens, required this.user, required this.isNewUser});
  final AuthTokens tokens;
  final AuthUser user;
  final bool isNewUser;

  factory AuthResult.fromJson(Map<String, dynamic> j) => AuthResult(
        tokens: AuthTokens(accessToken: j['access_token'] as String, refreshToken: j['refresh_token'] as String),
        user: AuthUser.fromJson(j['user'] as Map<String, dynamic>),
        isNewUser: j['is_new_user'] as bool? ?? false,
      );
}

/// Error surfaced to the UI: `code` follows docs/backend/API-CONVENTIONS.md §2, `message` is user-facing Vietnamese.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status});
  final String code;
  final String message;
  final int? status;

  @override
  String toString() => 'ApiException($code): $message';
}
