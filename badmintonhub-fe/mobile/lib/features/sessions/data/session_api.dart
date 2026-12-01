// Repository for F05 sessions + the session side of F10 invites (docs/spec/features/F05-sessions.md §7, F10 §7).
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/auth_providers.dart' show dioProvider, authControllerProvider, AuthStatus;
import 'api_error.dart';
import 'session_models.dart';

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class SessionRepository {
  SessionRepository(this._dio, {this.meId, String Function()? newKey}) : _newKey = newKey ?? (() => const Uuid().v4());
  final Dio _dio;

  /// Current user's id — marks "me" in rosters.
  final String? meId;
  final String Function() _newKey;

  Map<String, dynamic> _map(Object? data) => Map<String, dynamic>.from(data as Map);
  List<Map<String, dynamic>> _items(Object? data) => [for (final x in data as List) Map<String, dynamic>.from(x as Map)];

  // ── Calendar ──
  /// GET /me/sessions — my clubs' sessions + open games in my Elo range + sessions I'm on (BR-05-01). Max 93 days.
  Future<List<SessionDto>> mySessions({required DateTime from, required DateTime to, String filter = 'all', String? clubId}) => guardApi(() async {
    final r = await _dio.get<Object>('/me/sessions', queryParameters: {'from': _day(from), 'to': _day(to), 'filter': filter, 'club_id': ?clubId});
    return [for (final j in _items(r.data)) SessionDto.fromJson(j, meId: meId)];
  });

  Future<List<SessionDto>> clubSessions(String clubId, {DateTime? from, DateTime? to}) => guardApi(() async {
    final r = await _dio.get<Object>('/clubs/$clubId/sessions', queryParameters: {if (from != null) 'from': _day(from), if (to != null) 'to': _day(to)});
    return [for (final j in _items(r.data)) SessionDto.fromJson(j, meId: meId)];
  });

  Future<SessionDto> create(String clubId, SessionCreateInput input) => guardApi(() async {
    final r = await _dio.post<Object>('/clubs/$clubId/sessions', data: input.toJson());
    return SessionDto.fromJson(_map(r.data), meId: meId);
  });

  // ── Session ──
  Future<SessionDto> get(String id) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$id');
    return SessionDto.fromJson(_map(r.data), meId: meId);
  });

  /// PATCH with optimistic locking: `If-Match: "<version>"` (409 VERSION_CONFLICT when stale).
  Future<SessionDto> patch(String id, Map<String, dynamic> body, {int? version}) => guardApi(() async {
    final r = await _dio.patch<Object>(
      '/sessions/$id',
      data: body,
      options: Options(headers: {if (version != null) 'If-Match': '"$version"'}),
    );
    return SessionDto.fromJson(_map(r.data), meId: meId);
  });

  Future<SessionDto> cancel(String id, String reason) => guardApi(() async {
    final r = await _dio.post<Object>('/sessions/$id/cancel', data: {'reason': reason});
    return SessionDto.fromJson(_map(r.data), meId: meId);
  });

  // ── Registrations ──
  Future<List<Registration>> registrations(String id, {String? status}) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$id/registrations', queryParameters: {'status': ?status});
    return [for (final j in _items(r.data)) Registration.fromJson(j, meId: meId)];
  });

  /// Self-registration: a slot if free, else the waitlist (server decides, BR-05-13). One Idempotency-Key per tap.
  Future<Registration> register(String id, {String? idempotencyKey, String? guestName, String? userId, String? overrideReason}) => guardApi(() async {
    final body = {'guest_name': ?guestName, 'user_id': ?userId, 'override_reason': ?overrideReason};
    final r = await _dio.post<Object>(
      '/sessions/$id/registrations',
      data: body,
      options: Options(headers: {'Idempotency-Key': idempotencyKey ?? _newKey()}),
    );
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  Future<Registration> cancelMine(String id) => guardApi(() async {
    final r = await _dio.delete<Object>('/sessions/$id/registrations/me');
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  Future<Registration> approve(String id, String rid) => guardApi(() async {
    final r = await _dio.post<Object>('/sessions/$id/registrations/$rid/approve');
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  Future<Registration> reject(String id, String rid, {String? reason}) => guardApi(() async {
    final r = await _dio.post<Object>('/sessions/$id/registrations/$rid/reject', data: {'reason': ?reason});
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  Future<Registration> remove(String id, String rid, {String? reason}) => guardApi(() async {
    final r = await _dio.delete<Object>('/sessions/$id/registrations/$rid', data: {'reason': ?reason});
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  Future<Registration> patchRegistration(String id, String rid, {String? status, bool? cancelFeeWaived}) => guardApi(() async {
    final r = await _dio.patch<Object>('/sessions/$id/registrations/$rid', data: {'status': ?status, 'cancel_fee_waived': ?cancelFeeWaived});
    return Registration.fromJson(_map(r.data), meId: meId);
  });

  // ── Check-in ──
  Future<CheckInResult> checkIn(String id, {String method = 'manual', String? token, double? lat, double? lng, double? accuracyM}) => guardApi(() async {
    final r = await _dio.post<Object>('/sessions/$id/check-in', data: {'method': method, 'token': ?token, 'lat': ?lat, 'lng': ?lng, 'accuracy_m': ?accuracyM});
    return CheckInResult.fromJson(_map(r.data), meId: meId);
  });

  Future<CheckInQr> checkInQr(String id) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$id/check-in-qr');
    return CheckInQr.fromJson(_map(r.data));
  });

  // ── Cost ──
  Future<SettlementPreview> putExpenses(String id, List<ExpenseLine> items, {int fundSubsidy = 0, String? costSplit, int? fixedFee, int? version}) =>
      guardApi(() async {
        final r = await _dio.put<Object>(
          '/sessions/$id/expenses',
          data: {
            'items': [for (final e in items) e.toJson()],
            'fund_subsidy': fundSubsidy,
            'cost_split': ?costSplit,
            'fixed_fee': ?fixedFee,
            'version': ?version,
          },
        );
        return SettlementPreview.fromJson(_map(r.data));
      });

  Future<SettlementPreview> settlementPreview(String id) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$id/settlement/preview');
    return SettlementPreview.fromJson(_map(r.data));
  });

  // ── Session invite (F10) ──
  Future<InviteDto> sessionInvite(String id, {String? date}) => guardApi(() async {
    final r = await _dio.get<Object>('/sessions/$id/invite', queryParameters: {'date': ?date});
    return InviteDto.fromJson(_map(r.data));
  });

  /// Session-code settings write through to the session (BR-10-09): audience, elo_min/max, allow_waitlist,
  /// requires_approval, expires_at (= registration_closes_at).
  Future<InviteDto> patchInvite(String inviteId, Map<String, dynamic> body) => guardApi(() async {
    final r = await _dio.patch<Object>('/invites/$inviteId', data: body);
    return InviteDto.fromJson(_map(r.data));
  });

  Future<InviteDto> regenerateInvite(String inviteId) => guardApi(() async {
    final r = await _dio.post<Object>('/invites/$inviteId:regenerate');
    return InviteDto.fromJson(_map(r.data));
  });

  // ── Host picker (read-only call into the club area's endpoint) ──
  Future<List<ManagedClub>> managedClubs() => guardApi(() async {
    final r = await _dio.get<Object>('/me/clubs', queryParameters: {'group': 'managed'});
    final j = _map(r.data);
    // Treasurers are "managed" too but cannot create sessions (F04 §2.2): keep only clubs with `session.create`.
    return [
      for (final c in _items(j['items'] ?? const []))
        if (c['can_create_session'] != false) ManagedClub.fromJson(c),
    ];
  });
}

/// True once a real account is signed in; otherwise screens fall back to CANON mock data (prototype preview).
final signedInProvider = Provider<bool>((ref) => ref.watch(authControllerProvider.select((s) => s.status == AuthStatus.signedIn)));

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => SessionRepository(ref.watch(dioProvider), meId: ref.watch(authControllerProvider.select((s) => s.user?.id))),
);
