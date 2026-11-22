// Repository for member access (roles / scope) and the audit log (F04 §7). Throws [ApiException].
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart' show dioProvider;
import 'admin_models.dart';

class AdminRepository {
  AdminRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() send, T Function(Map<String, dynamic> data) parse) async {
    try {
      final r = await send();
      return parse(r.data is Map ? Map<String, dynamic>.from(r.data as Map) : <String, dynamic>{});
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<Map<String, dynamic>> access(String clubId, String memberId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/members/$memberId/access'), (d) => d);

  /// PUT …/access with `If-Match: <version>`; a real change needs `X-Step-Up-Token` (403 STEP_UP_REQUIRED,
  /// `details.purpose` = `roles.assign` when the role changes, `roles.scope.update` for scope only).
  Future<Map<String, dynamic>> putAccess(String clubId, String memberId, {required int version, required Map<String, dynamic> body, String? stepUpToken}) =>
      _call(
        () => _dio.put<dynamic>(
          '/clubs/$clubId/members/$memberId/access',
          data: body,
          options: Options(headers: {'If-Match': '$version', 'X-Step-Up-Token': ?stepUpToken}),
        ),
        (d) => d,
      );

  /// Newest first, cursor on `seq`.
  Future<(List<AuditEntry>, String?)> auditLogs(String clubId, {String? cursor, String? category, int limit = 30}) => _call(
    () => _dio.get<dynamic>('/clubs/$clubId/audit-logs', queryParameters: {'limit': limit, 'cursor': ?cursor, 'category': ?category}),
    (d) => ([for (final e in (d['items'] as List? ?? const [])) AuditEntry.fromJson(Map<String, dynamic>.from(e as Map))], d['next_cursor'] as String?),
  );

  Future<AuditDetail> auditDetail(String clubId, String auditId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/audit-logs/$auditId'), AuditDetail.fromJson);

  Future<AuditVerifyResult> verifyAudit(String clubId, {int? toSeq}) =>
      _call(() => _dio.post<dynamic>('/clubs/$clubId/audit-logs/verify', data: {'to_seq': ?toSeq}), AuditVerifyResult.fromJson);
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(dioProvider)));
