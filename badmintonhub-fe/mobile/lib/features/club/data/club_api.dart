// Repository over the authed Dio for clubs, membership, club invites and step-up (F03, F10, F04 UC-04-05).
// Contract: badmintonhub-be/openapi.json. Every call throws [ApiException] (code + Vietnamese message).
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_models.dart' show StepUpChallenge;
import '../../auth/data/auth_providers.dart' show dioProvider;
import 'club_models.dart';

String newIdempotencyKey() => const Uuid().v4();

Options _headers(Map<String, Object?> h) => Options(
  headers: {
    for (final e in h.entries)
      if (e.value != null) e.key: e.value,
  },
);

class ClubRepository {
  ClubRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() send, T Function(dynamic data) parse) async {
    try {
      final r = await send();
      return parse(r.data);
    } catch (e) {
      throw toApiException(e);
    }
  }

  static Map<String, dynamic> _map(dynamic d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  static List<Map<String, dynamic>> _items(dynamic d) => [for (final e in (d is Map ? d['items'] : d) as List? ?? const []) _map(e)];

  // ─────────────────────────────────────────────────────────── me
  Future<List<MyClub>> myClubs() => _call(() => _dio.get<dynamic>('/me/clubs'), (d) => [for (final j in _items(d)) MyClub.fromJson(j)]);

  /// (pending join requests, invitations addressed to me).
  Future<(List<Map<String, dynamic>>, List<Map<String, dynamic>>)> myClubRequests() => _call(
    () => _dio.get<dynamic>('/me/club-requests'),
    (d) =>
        ([for (final e in (_map(d)['join_requests'] as List? ?? const [])) _map(e)], [for (final e in (_map(d)['invitations'] as List? ?? const [])) _map(e)]),
  );

  // ─────────────────────────────────────────────────────────── discovery (UC-03-03, UC-01-05)
  /// GET /clubs/search: listed, non invite-only clubs ranked by match score (BR-03-06) → (page, next cursor).
  Future<(List<DiscoverResult>, String?)> searchClubs(ClubSearchQuery f, {String? cursor, int limit = 20}) => _call(
    () => _dio.get<dynamic>(
      '/clubs/search',
      queryParameters: {
        if (f.q.trim().isNotEmpty) 'q': f.q.trim(),
        'elo': ?f.elo,
        'slot': ?f.slot,
        if (f.openOnly) 'mode': 'open',
        'cursor': ?cursor,
        'limit': limit,
      },
    ),
    (d) => ([for (final j in _items(d)) DiscoverResult.fromJson(j)], _map(d)['next_cursor'] as String?),
  );

  /// GET /clubs/suggestions?context=onboarding: up to 5 clubs I am not in (empty → the block is hidden).
  Future<List<DiscoverResult>> clubSuggestions({String context = 'onboarding'}) =>
      _call(() => _dio.get<dynamic>('/clubs/suggestions', queryParameters: {'context': context}), (d) => [for (final j in _items(d)) DiscoverResult.fromJson(j)]);

  Future<void> setPrimaryClub(String clubId) => _call(() => _dio.put<dynamic>('/me/primary-club', data: {'club_id': clubId}), (_) {});

  Future<void> withdrawJoinRequest(String requestId) => _call(() => _dio.post<dynamic>('/join-requests/$requestId:withdraw'), (_) {});

  /// Returns the new member id.
  Future<String?> acceptInvitation(String invitationId) =>
      _call(() => _dio.post<dynamic>('/club-invitations/$invitationId:accept'), (d) => _map(d)['member_id'] as String?);

  Future<void> declineInvitation(String invitationId) => _call(() => _dio.post<dynamic>('/club-invitations/$invitationId:decline'), (_) {});

  // ─────────────────────────────────────────────────────────── clubs
  Future<ClubDetail> club(String id) => _call(() => _dio.get<dynamic>('/clubs/$id'), (d) => ClubDetail.fromJson(_map(d)));

  /// Public card (chairman, venue, schedules, dues, join questions) — also fine for non-members.
  Future<Map<String, dynamic>> clubPublic(String id) => _call(() => _dio.get<dynamic>('/clubs/$id/public'), _map);

  /// POST /clubs with an Idempotency-Key (a retried tap never creates two clubs).
  Future<ClubCreated> createClub(ClubDraft draft, {String? idempotencyKey}) =>
      _call(() => _dio.post<dynamic>('/clubs', data: draft.toJson(), options: _headers({'Idempotency-Key': idempotencyKey ?? newIdempotencyKey()})), (d) {
        final j = _map(d);
        return ClubCreated(club: ClubDetail.fromJson(j), inviteCode: _map(j['invite'])['code'] as String?);
      });

  /// PATCH /clubs/{id} — `If-Match: <version>` is mandatory (428 without, 412 VERSION_CONFLICT if stale).
  Future<ClubDetail> patchClub(String id, {required int version, required Map<String, dynamic> body}) =>
      _call(() => _dio.patch<dynamic>('/clubs/$id', data: body, options: _headers({'If-Match': '$version'})), (d) => ClubDetail.fromJson(_map(d)));

  // ─────────────────────────────────────────────────────────── members
  Future<(List<ClubMember>, String?)> members(String clubId, {String? cursor, int limit = 50, String filter = 'all'}) => _call(
    () => _dio.get<dynamic>('/clubs/$clubId/members', queryParameters: {'filter': filter, 'limit': limit, 'cursor': ?cursor}),
    (d) => ([for (final j in _items(d)) ClubMember.fromJson(j)], _map(d)['next_cursor'] as String?),
  );

  Future<MemberStats> memberStats(String clubId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/members/stats'), (d) => MemberStats.fromJson(_map(d)));

  Future<List<Map<String, dynamic>>> joinRequests(String clubId) =>
      _call(() => _dio.get<dynamic>('/clubs/$clubId/join-requests', queryParameters: {'status': 'pending'}), _items);

  Future<void> approveJoinRequest(String clubId, String requestId) =>
      _call(() => _dio.post<dynamic>('/clubs/$clubId/join-requests/$requestId:approve'), (_) {});

  Future<void> rejectJoinRequest(String clubId, String requestId, {String? reason}) =>
      _call(() => _dio.post<dynamic>('/clubs/$clubId/join-requests/$requestId:reject', data: {'reason': ?reason, 'share_reason': false}), (_) {});

  /// POST /clubs/{id}/join-requests: `joined` (open club) or `requested`.
  Future<JoinOutcome> requestJoin(String clubId, {String? message, List<String> answers = const []}) => _call(
    () => _dio.post<dynamic>('/clubs/$clubId/join-requests', data: {'message': ?message, 'answers': answers}),
    (d) => _map(d)['result'] == 'joined' ? JoinOutcome.joined : JoinOutcome.requested,
  );

  /// DELETE /clubs/{id}/members/me (CHAIRMAN_MUST_TRANSFER for the chairman).
  Future<void> leaveClub(String clubId) => _call(() => _dio.delete<dynamic>('/clubs/$clubId/members/me'), (_) {});

  /// Needs a step-up token for `members.remove` (403 STEP_UP_REQUIRED without one).
  Future<void> removeMember(String clubId, String memberId, {required String reason, bool ban = false, String? stepUpToken}) => _call(
    () => _dio.post<dynamic>(
      '/clubs/$clubId/members/$memberId:remove',
      data: {'reason': reason, 'ban': ban},
      options: _headers({'X-Step-Up-Token': stepUpToken}),
    ),
    (_) {},
  );

  // ─────────────────────────────────────────────────────────── invites (F10)
  Future<Map<String, dynamic>> clubInvite(String clubId) => _call(() => _dio.get<dynamic>('/clubs/$clubId/invite'), _map);

  Future<Map<String, dynamic>> regenerateInvite(String inviteId) => _call(() => _dio.post<dynamic>('/invites/$inviteId:regenerate'), _map);

  /// [body]: `expires_in` (24h|7d|30d|never) and/or `max_uses` (null = unlimited).
  Future<Map<String, dynamic>> patchInvite(String inviteId, Map<String, dynamic> body) =>
      _call(() => _dio.patch<dynamic>('/invites/$inviteId', data: body), _map);

  Future<Map<String, dynamic>> invitePreview(String code) => _call(() => _dio.get<dynamic>('/invites/${Uri.encodeComponent(code)}'), _map);

  /// POST /invites/{code}/accept with an Idempotency-Key → (joined|requested, club id, join request id).
  Future<(JoinOutcome, String?, String?)> acceptInvite(String code, {String? message, List<String> answers = const [], String? idempotencyKey}) => _call(
    () => _dio.post<dynamic>(
      '/invites/${Uri.encodeComponent(code)}/accept',
      data: {'message': ?message, if (answers.isNotEmpty) 'answers': answers},
      options: _headers({'Idempotency-Key': idempotencyKey ?? newIdempotencyKey()}),
    ),
    (d) {
      final j = _map(d);
      return (j['result'] == 'joined' ? JoinOutcome.joined : JoinOutcome.requested, j['club_id'] as String?, j['join_request_id'] as String?);
    },
  );

  // ─────────────────────────────────────────────────────────── step-up (F04 UC-04-05)
  Future<StepUpChallenge> startStepUp(String purpose, {String? clubId}) =>
      _call(() => _dio.post<dynamic>('/me/step-up', data: {'purpose': purpose, 'club_id': ?clubId}), (d) => StepUpChallenge.fromJson(_map(d)));

  /// Single-use token for `X-Step-Up-Token`.
  Future<String> completeStepUp(String challengeId, String otp) =>
      _call(() => _dio.post<dynamic>('/me/step-up/$challengeId:complete', data: {'otp': otp}), (d) => _map(d)['step_up_token'] as String);
}

final clubRepositoryProvider = Provider<ClubRepository>((ref) => ClubRepository(ref.watch(dioProvider)));
