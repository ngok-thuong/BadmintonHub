// Invite-code client (F10): public preview GET /invites/{code}, POST /invites/{code}/accept, scanner link parsing.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/auth_providers.dart' show dioProvider;
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider, sessionRepositoryProvider;
import '../../sessions/data/session_models.dart';
import '../../sessions/data/sessions_providers.dart' show noRetry, sessionActionsProvider;
import 'invite_mock.dart';

/// Host of public invite links (BR-10-19: the scanner accepts only this host).
const inviteHost = 'smashclub.app';

/// BR-10-19: drop spaces and "-", upper-case; null when not 6 chars of the 32-char alphabet.
String? normalizeInviteCode(String raw) {
  final c = raw.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  if (c.length != 6) return null;
  for (final ch in c.split('')) {
    if (!InviteMock.alphabet.contains(ch)) return null;
  }
  return c;
}

/// Parses a scanned QR payload. Only `https://smashclub.app/s/<code>` and `/c/<code>` are accepted (BR-10-19).
({InviteKind kind, String code})? parseInviteLink(String raw) {
  final u = Uri.tryParse(raw.trim());
  if (u == null || u.scheme != 'https' || u.host.toLowerCase() != inviteHost) return null;
  final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
  if (seg.length != 2 || (seg[0] != 's' && seg[0] != 'c')) return null;
  final code = normalizeInviteCode(seg[1]);
  if (code == null) return null;
  return (kind: seg[0] == 's' ? InviteKind.session : InviteKind.club, code: code);
}

DateTime? _dt(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
int? _int(Object? v) => v is num ? v.toInt() : null;

class SessionPreviewDto {
  const SessionPreviewDto({
    required this.id,
    required this.title,
    this.club,
    this.clubMonogram,
    required this.start,
    required this.end,
    this.occurrenceDate,
    this.venue,
    this.districtCode,
    this.audience = 'club_members',
    this.status = 'open',
    this.slotsLeft = 0,
    this.capacity = 0,
    this.waitlistAvailable = false,
    this.estFee,
    this.registrationClosesAt,
    this.cancelFreeUntil,
    this.eloMin,
    this.eloMax,
  });
  final String id, title;
  final String? club, clubMonogram, occurrenceDate, venue, districtCode;
  final DateTime start, end;
  final String audience, status;
  final int slotsLeft, capacity;
  final bool waitlistAvailable;
  final int? estFee;
  final DateTime? registrationClosesAt, cancelFreeUntil;
  final int? eloMin, eloMax;

  factory SessionPreviewDto.fromJson(Map<String, dynamic> j) {
    final elo = j['guest_elo'];
    return SessionPreviewDto(
      id: j['id'] as String,
      title: (j['title'] as String?) ?? '',
      club: j['club'] as String?,
      clubMonogram: j['club_monogram'] as String?,
      start: _dt(j['start_at'])!,
      end: _dt(j['end_at'])!,
      occurrenceDate: j['occurrence_date'] as String?,
      venue: j['venue'] as String?,
      districtCode: j['district_code'] as String?,
      audience: (j['audience'] as String?) ?? 'club_members',
      status: (j['status'] as String?) ?? 'open',
      slotsLeft: _int(j['slots_left']) ?? 0,
      capacity: _int(j['capacity']) ?? 0,
      waitlistAvailable: j['waitlist_available'] as bool? ?? false,
      estFee: _int(j['est_fee']),
      registrationClosesAt: _dt(j['registration_closes_at']),
      cancelFreeUntil: _dt(j['cancel_free_until']),
      eloMin: elo is List && elo.isNotEmpty ? _int(elo[0]) : null,
      eloMax: elo is List && elo.length > 1 ? _int(elo[1]) : null,
    );
  }

  int get filled => (capacity - slotsLeft).clamp(0, capacity);
  bool get guestsAllowed => audience != 'club_members';
}

class ClubPreviewDto {
  const ClubPreviewDto({
    required this.id,
    required this.name,
    required this.monogram,
    this.memberCount = 0,
    this.joinMode = 'approval',
    this.requiresApproval = true,
  });
  final String id, name, monogram, joinMode;
  final int memberCount;
  final bool requiresApproval;
  factory ClubPreviewDto.fromJson(Map<String, dynamic> j) => ClubPreviewDto(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    monogram: (j['monogram'] as String?) ?? '',
    memberCount: _int(j['member_count']) ?? 0,
    joinMode: (j['join_mode'] as String?) ?? 'approval',
    requiresApproval: j['requires_approval'] as bool? ?? true,
  );
}

class InviteMe {
  const InviteMe({required this.isMember, this.pendingRequest = false, this.rating, this.registration});
  final bool isMember, pendingRequest;
  final int? rating;
  final Registration? registration;
}

/// GET /invites/{code} (public; `me` only when signed in).
class InvitePreview {
  const InvitePreview({
    required this.code,
    required this.targetType,
    required this.status,
    this.inviterName,
    this.inviterRole,
    this.me,
    this.session,
    this.club,
  });
  final String code, targetType, status;
  final String? inviterName, inviterRole;
  final InviteMe? me;
  final SessionPreviewDto? session;
  final ClubPreviewDto? club;

  bool get isSession => targetType == 'session';

  factory InvitePreview.fromJson(Map<String, dynamic> j) {
    final inv = j['inviter'];
    final me = j['me'];
    final reg = me is Map ? me['registration'] : null;
    return InvitePreview(
      code: j['code'] as String,
      targetType: (j['target_type'] as String?) ?? 'session',
      status: (j['status'] as String?) ?? 'active',
      inviterName: inv is Map ? inv['name'] as String? : null,
      inviterRole: inv is Map ? inv['role'] as String? : null,
      me: me is Map
          ? InviteMe(
              isMember: me['is_member'] as bool? ?? false,
              pendingRequest: me['pending_request'] as bool? ?? false,
              rating: _int(me['rating']),
              registration: reg is Map ? Registration.fromJson(Map<String, dynamic>.from(reg)).copyWith(me: true) : null,
            )
          : null,
      session: j['session'] is Map ? SessionPreviewDto.fromJson(Map<String, dynamic>.from(j['session'] as Map)) : null,
      club: j['club'] is Map ? ClubPreviewDto.fromJson(Map<String, dynamic>.from(j['club'] as Map)) : null,
    );
  }
}

/// POST /invites/{code}/accept → registered | waitlisted | requested | joined | already_registered.
class InviteAcceptResult {
  const InviteAcceptResult({required this.result, required this.targetType, this.sessionId, this.clubId, this.registration});
  final String result, targetType;
  final String? sessionId, clubId;
  final Registration? registration;
  factory InviteAcceptResult.fromJson(Map<String, dynamic> j) => InviteAcceptResult(
    result: j['result'] as String,
    targetType: (j['target_type'] as String?) ?? 'session',
    sessionId: j['session_id'] as String?,
    clubId: j['club_id'] as String?,
    registration: j['registration'] is Map ? Registration.fromJson(Map<String, dynamic>.from(j['registration'] as Map)).copyWith(me: true) : null,
  );
}

class InviteRepository {
  InviteRepository(this._dio);
  final Dio _dio;

  Future<InvitePreview> preview(String code) => guardApi(() async {
    final r = await _dio.get<Object>('/invites/$code');
    return InvitePreview.fromJson(Map<String, dynamic>.from(r.data as Map));
  });

  /// One [idempotencyKey] per user intent (reuse it when retrying after a network failure).
  Future<InviteAcceptResult> accept(String code, {String? idempotencyKey, String? occurrenceDate, String? message}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/invites/$code/accept',
      data: {'occurrence_date': ?occurrenceDate, 'message': ?message},
      options: Options(headers: {'Idempotency-Key': idempotencyKey ?? const Uuid().v4()}),
    );
    return InviteAcceptResult.fromJson(Map<String, dynamic>.from(r.data as Map));
  });
}

final inviteRepositoryProvider = Provider<InviteRepository>((ref) => InviteRepository(ref.watch(dioProvider)));

/// CANON demo codes keep the prototype's scripted join page when nobody is signed in.
bool isDemoCode(String code) => InviteMock.targets.containsKey(code);

/// Live preview for /s/:code. Null → render the CANON mock (signed out + demo code).
final invitePreviewProvider = FutureProvider.family<InvitePreview?, String>((ref, raw) async {
  final code = normalizeInviteCode(raw) ?? raw.toUpperCase();
  if (!ref.watch(signedInProvider) && isDemoCode(code)) return null;
  return ref.watch(inviteRepositoryProvider).preview(code);
}, retry: noRetry);

/// Scanner / manual code lookup → where to go. Null when the code doesn't exist.
final inviteResolverProvider = Provider<Future<InviteTarget?> Function(String code, {InviteKind? kind})>((ref) {
  final signedIn = ref.watch(signedInProvider);
  final repo = ref.watch(inviteRepositoryProvider);
  return (raw, {kind}) async {
    final code = normalizeInviteCode(raw);
    if (code == null) return null;
    final mock = InviteMock.targets[code];
    if (!signedIn && mock != null) return mock;
    try {
      final p = await repo.preview(code);
      final k = p.isSession ? InviteKind.session : InviteKind.club;
      final s = p.session, c = p.club;
      return InviteTarget(
        code: code,
        kind: k,
        name: s?.title ?? c?.name ?? code,
        sub: s != null ? [s.club, s.venue].whereType<String>().join(' · ') : (c != null ? c.name : ''),
      );
    } on ApiError catch (e) {
      if (e.code == 'INVITE_NOT_FOUND') return null;
      if (e.code == 'INVITE_EXPIRED') return InviteTarget(code: code, kind: kind ?? InviteKind.session, name: code, sub: e.message);
      if (mock != null) return mock; // server unreachable → CANON demo
      // Unknown failure: still let the join page explain (it re-fetches and shows retry).
      if (kind != null) return InviteTarget(code: code, kind: kind, name: code, sub: e.message);
      rethrow;
    }
  };
});

/// Accepts a code (registers / waitlists / requests to join) and refreshes session views.
final inviteAcceptProvider = Provider<Future<InviteAcceptResult> Function(String code, {String? idempotencyKey, String? occurrenceDate, String? message})>((
  ref,
) {
  return (code, {idempotencyKey, occurrenceDate, message}) async {
    final r = await ref.read(inviteRepositoryProvider).accept(code, idempotencyKey: idempotencyKey, occurrenceDate: occurrenceDate, message: message);
    ref.read(sessionActionsProvider).invalidate(r.sessionId);
    ref.invalidate(invitePreviewProvider(code));
    return r;
  };
});

/// Roster for the join page when the viewer may see it (club members); null otherwise (BR-10-14: the public
/// preview carries no roster).
final joinRosterProvider = FutureProvider.family<List<Registration>?, String>((ref, sessionId) async {
  if (!ref.watch(signedInProvider)) return null;
  try {
    return await ref.watch(sessionRepositoryProvider).registrations(sessionId);
  } on ApiError {
    return null;
  }
}, retry: noRetry);
