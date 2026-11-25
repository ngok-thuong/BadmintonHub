// REST calls of F11 §7 (notification centre, in-notification actions) + F02 notification settings.
// Every call throws [ApiException] (code + server message).
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart' show dioProvider;
import 'notification_models.dart';

class NotificationRepository {
  NotificationRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() send, T Function(dynamic data) parse) async {
    try {
      return parse((await send()).data);
    } catch (e) {
      throw toApiException(e);
    }
  }

  static Map<String, dynamic> _map(dynamic d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

  Future<NotifPage> list({NotifFilter filter = NotifFilter.all, String? clubId, String? cursor, int limit = 20}) => _call(
    () => _dio.get<dynamic>('/me/notifications', queryParameters: {'filter': filter.wire, 'club_id': ?clubId, 'cursor': ?cursor, 'limit': limit}),
    (d) => NotifPage.fromJson(_map(d)),
  );

  Future<UnreadCounts> unreadCount() => _call(() => _dio.get<dynamic>('/me/notifications/unread-count'), (d) => UnreadCounts.fromJson(_map(d)));

  Future<void> markRead(String id) => _call(() => _dio.post<dynamic>('/me/notifications/$id:read'), (_) {});

  /// Marks the tab's notifications created up to [before] (BR-11-20: never the ones that arrived meanwhile).
  Future<void> readAll({NotifFilter filter = NotifFilter.all, DateTime? before}) => _call(
    () => _dio.post<dynamic>('/me/notifications:read-all', data: {'filter': filter.wire, 'before': (before ?? DateTime.now()).toUtc().toIso8601String()}),
    (_) {},
  );

  Future<void> delete(String id) => _call(() => _dio.delete<dynamic>('/me/notifications/$id'), (_) {});

  /// Runs `data.actions[].id` on the server (permission and entity state are re-checked there, BR-11-22).
  /// Answer: `{notification, action_state, result}`; the updated notification is returned (a flat notification
  /// body is accepted too), null when the server sends none.
  Future<AppNotification?> runAction(String id, String action) => _call(
    () => _dio.post<dynamic>('/me/notifications/$id/actions/$action'),
    (d) {
      final m = _map(d);
      final n = m['notification'];
      if (n is Map) return AppNotification.fromJson(Map<String, dynamic>.from(n));
      return m['id'] != null ? AppNotification.fromJson(m) : null;
    },
  );

  // ─────────────────────────────────────────────────── quiet hours (BR-11-06)
  Future<QuietHours> quietHours() => _call(() => _dio.get<dynamic>('/me/notifications/quiet-hours'), (d) => QuietHours.fromJson(_map(d)));

  Future<QuietHours> setQuietHours(QuietHours q) =>
      _call(() => _dio.put<dynamic>('/me/notifications/quiet-hours', data: q.toJson()), (d) => QuietHours.fromJson(_map(d)));
}

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) => NotificationRepository(ref.watch(dioProvider)));
