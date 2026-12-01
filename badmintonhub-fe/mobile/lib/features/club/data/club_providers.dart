// Riverpod providers for the club area. Signed in → the API (club_api.dart); otherwise the prototype mock mapped to
// the same view models, so every screen still renders by URL without an account (preview mode).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../auth/data/auth_providers.dart' show AuthStatus, authControllerProvider;
import '../../sessions/data/session_api.dart' show sessionRepositoryProvider;
import '../../sessions/data/session_models.dart' show SessionDto;
import 'club_api.dart';
import 'club_mock.dart';
import 'club_models.dart';

/// true = API, false = preview mock, null = session restore still running.
final clubLiveModeProvider = Provider<bool?>((ref) {
  return switch (ref.watch(authControllerProvider.select((s) => s.status))) {
    AuthStatus.signedIn => true,
    AuthStatus.signedOut || AuthStatus.locked => false,
    AuthStatus.unknown => null,
  };
});

/// Resolves once the auth state is known (a never-completing future keeps the provider loading until then;
/// it rebuilds when the status changes because it is watched).
Future<bool> clubLive(Ref ref) {
  final v = ref.watch(clubLiveModeProvider);
  return v == null ? Completer<bool>().future : Future.value(v);
}

/// Errors are shown with a retry button; no automatic retry loop.
Duration? noRetry(int _, Object _) => null;

/// Throws [ClubNoPermission] unless the user holds [permission] in club [id] (`GET /clubs/{id}` → `me.permissions`).
/// API mode only: call it after the `clubLive` check.
Future<void> requireClubPermission(Ref ref, String id, String permission) async {
  final club = await ref.watch(clubDetailProvider(id).future);
  if (!club.can(permission)) throw ClubNoPermission(permission);
}

/// UI gate for tabs / buttons: does the user hold `key.$2` in club `key.$1`? Preview mode (signed out) → true, so
/// the prototype stays complete; while the club is loading → false (the entry appears once it is known).
final clubCanProvider = Provider.family<bool, (String clubId, String permission)>((ref, key) {
  if (ref.watch(clubLiveModeProvider) == false) return true;
  return ref.watch(clubDetailProvider(key.$1)).value?.can(key.$2) ?? false;
});

// ───────────────────────────────────────────────────────────── preview data

abstract final class ClubPreview {
  static const _smashersDays = {'T3': '19:30', 'T5': '19:30', 'T7': '19:30', 'CN': '08:00'};
  static const _pmhDays = {'T2': '06:00', 'T4': '06:00', 'T6': '06:00'};
  static const _itDays = {'T7': '08:00'};

  static MyClub _club(ClubSummary c, Map<String, String> days, {int pending = 0, int expenses = 0, String? founded, String? next}) => MyClub(
    id: c.id,
    name: c.name,
    monogram: clubMonos[c.id]?.$1 ?? c.monogram,
    palette: clubMonos[c.id]?.$2 ?? MonoPalettes.lime,
    role: c.myRole,
    roleLabel: c.myRole.label,
    memberCount: c.members,
    venue: c.venue,
    days: days,
    isPrimary: c.primary,
    joinMode: JoinMode.approve,
    pendingJoinRequests: pending,
    canInvite: c.myRole != ClubRole.member,
    fund: c.fund,
    chairman: c.chairman,
    foundedLabel: founded,
    pendingExpenses: expenses,
    nextSessionLabel: next,
  );

  static MyClubsData get myClubs => MyClubsData(
    clubs: [
      _club(Canon.smashers, _smashersDays, pending: 1, expenses: Canon.expenses.length),
      _club(Canon.phuMyHung, _pmhDays, pending: 3, founded: 'Lập 10/2026'),
      _club(Canon.itSaigon, _itDays, next: 'Buổi tới: Thứ 7 22/11'),
    ],
    pending: ClubMock.pending,
    invitations: ClubMock.invitations,
  );

  static ClubDetail detail(String id) {
    final c = [Canon.smashers, Canon.phuMyHung, Canon.itSaigon].firstWhere((c) => c.id == id, orElse: () => Canon.smashers);
    final smashers = c.id == Canon.smashers.id;
    return ClubDetail(
      id: c.id,
      name: c.name,
      monogram: clubMonos[c.id]?.$1 ?? c.monogram,
      palette: clubMonos[c.id]?.$2 ?? MonoPalettes.lime,
      memberCount: c.members,
      days: switch (c.id) {
        'pmh' => _pmhDays,
        'it-sg' => _itDays,
        _ => _smashersDays,
      },
      joinMode: JoinMode.approve,
      listed: true,
      version: 1,
      avgElo: smashers ? 1398 : 1360,
      sessionsPerWeek: smashers ? 4 : 3,
      venueName: smashers ? 'Sân Tân Phong' : c.venue,
      venueAddress: smashers ? '12 Nguyễn Thị Thập, Q7' : null,
      myRole: c.myRole,
      myRoleLabel: c.myRole.label,
      isPrimary: c.primary,
      permissions: const {'members.approve', 'members.invite', 'roles.assign', 'audit.view', 'members.remove'},
      pendingJoinRequests: smashers ? 1 : 0,
      memberLimit: 20,
      createdAt: DateTime(2024, 3),
      monthlyDues: Canon.monthlyDues,
      fund: c.fund,
    );
  }

  static List<ClubMember> get members => [for (final p in Canon.members) ClubMember(player: p, userId: p.id, restricted: p.debt > 0)];

  static MemberStats stats(String clubId) {
    int n(ClubRole r) => Canon.members.where((p) => p.role == r).length;
    return MemberStats(
      total: detail(clubId).memberCount,
      byRole: {
        for (final r in [ClubRole.chairman, ClubRole.treasurer, ClubRole.proCommittee]) r: n(r),
      },
      pendingJoinRequests: 1,
      memberLimit: 20,
    );
  }

  static List<JoinRequestView> get joinRequests => [
    JoinRequestView(
      id: ClubMock.joinRequest.player.id,
      player: ClubMock.joinRequest.player,
      message: ClubMock.joinRequest.message,
      mockSentLine: ClubMock.joinRequest.sentLine,
      phoneVerified: true,
    ),
  ];

  static ClubInviteData invite(String clubId) {
    final info = clubId == 'pmh' ? ClubMock.invitePmh : ClubMock.inviteSmashers;
    return ClubInviteData(info: info, inviteId: null, link: 'https://smashclub.app/c/${info.code}', expiresAt: Canon.today.add(const Duration(days: 7)));
  }
}

// ───────────────────────────────────────────────────────────── queries

/// "CLB của tôi": GET /me/clubs + GET /me/club-requests.
final myClubListProvider = FutureProvider<MyClubsData>((ref) async {
  if (!await clubLive(ref)) return ClubPreview.myClubs;
  final repo = ref.watch(clubRepositoryProvider);
  final clubs = await repo.myClubs();
  final (reqs, invs) = await repo.myClubRequests();
  return MyClubsData(clubs: clubs, pending: [for (final r in reqs) pendingRequestFromJson(r)], invitations: [for (final i in invs) invitationFromJson(i)]);
}, retry: noRetry);

/// GET /clubs/{id}.
final clubDetailProvider = FutureProvider.family<ClubDetail, String>((ref, id) async {
  if (!await clubLive(ref)) return ClubPreview.detail(id);
  return ref.watch(clubRepositoryProvider).club(id);
}, retry: noRetry);

/// GET /clubs/{id}/members/stats.
final clubMemberStatsProvider = FutureProvider.family<MemberStats, String>((ref, id) async {
  if (!await clubLive(ref)) return ClubPreview.stats(id);
  return ref.watch(clubRepositoryProvider).memberStats(id);
}, retry: noRetry);

/// GET /clubs/{id}/join-requests?status=pending — empty for members without `members.approve`.
final clubJoinRequestsProvider = FutureProvider.family<List<JoinRequestView>, String>((ref, id) async {
  if (!await clubLive(ref)) return ClubPreview.joinRequests;
  final club = await ref.watch(clubDetailProvider(id).future);
  if (!club.can('members.approve')) return const [];
  try {
    return [for (final j in await ref.watch(clubRepositoryProvider).joinRequests(id)) JoinRequestView.fromJson(j)];
  } on ApiException catch (e) {
    if (e.status == 403) return const [];
    rethrow;
  }
}, retry: noRetry);

/// Member directory with cursor paging ("Xem thêm").
class ClubMembersNotifier extends AsyncNotifier<MembersPage> {
  ClubMembersNotifier(this.clubId);
  final String clubId;

  @override
  Future<MembersPage> build() async {
    if (!await clubLive(ref)) return MembersPage(items: ClubPreview.members);
    final (items, next) = await ref.watch(clubRepositoryProvider).members(clubId);
    return MembersPage(items: items, nextCursor: next);
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.hasMore || cur.loadingMore) return;
    state = AsyncData(MembersPage(items: cur.items, nextCursor: cur.nextCursor, loadingMore: true));
    try {
      final (items, next) = await ref.read(clubRepositoryProvider).members(clubId, cursor: cur.nextCursor);
      state = AsyncData(MembersPage(items: [...cur.items, ...items], nextCursor: next));
    } catch (e) {
      state = AsyncData(MembersPage(items: cur.items, nextCursor: cur.nextCursor));
      rethrow;
    }
  }
}

final clubMembersProvider = AsyncNotifierProvider.family<ClubMembersNotifier, MembersPage, String>(ClubMembersNotifier.new, retry: noRetry);

/// /c/:code landing: GET /invites/{code} then GET /clubs/{id}/public (schedules, venue, chairman, dues).
final invitePreviewProvider = FutureProvider.family<InvitePreviewResult, String>((ref, code) async {
  final c = code.toUpperCase();
  if (!await clubLive(ref)) return InvitePreviewResult(info: ClubMock.join[c]);
  final repo = ref.watch(clubRepositoryProvider);
  try {
    final preview = await repo.invitePreview(c);
    if (preview['target_type'] != 'club') return const InvitePreviewResult();
    final clubId = (preview['club'] as Map?)?['id'] as String?;
    var pub = const <String, dynamic>{};
    if (clubId != null) {
      try {
        pub = await repo.clubPublic(clubId);
      } on ApiException {
        // Public card is a nice-to-have: the preview alone is enough to join.
      }
    }
    return InvitePreviewResult(info: joinInfoFromJson(preview, pub));
  } on ApiException catch (e) {
    if (e.code == 'INVITE_EXPIRED' || e.status == 410) return const InvitePreviewResult(expired: true);
    if (e.code == 'INVITE_NOT_FOUND' || e.status == 404) return const InvitePreviewResult();
    rethrow;
  }
}, retry: noRetry);

/// "Tìm CLB" (UC-03-03, API mode): first 50 results of GET /clubs/search, best match first. Preview → empty (the
/// screen shows the CANON prototype instead).
final clubSearchProvider = FutureProvider.autoDispose.family<List<DiscoverResult>, ClubSearchQuery>((ref, f) async {
  if (!await clubLive(ref)) return const [];
  final (items, _) = await ref.watch(clubRepositoryProvider).searchClubs(f, limit: 50);
  return items;
}, retry: noRetry);

/// Onboarding step 3 / UC-01-05: GET /clubs/suggestions (≤ 5 clubs I am not in). Preview → empty.
final clubSuggestionsProvider = FutureProvider<List<DiscoverResult>>((ref) async {
  if (!await clubLive(ref)) return const [];
  return ref.watch(clubRepositoryProvider).clubSuggestions();
}, retry: noRetry);

/// Join page reached from search / suggestions (no invite code): GET /clubs/{id}/public. A club that went
/// invite-only or unlisted answers 403 / 404 → "not available" state.
final clubJoinByIdProvider = FutureProvider.family<InvitePreviewResult, String>((ref, clubId) async {
  if (!await clubLive(ref)) return const InvitePreviewResult();
  try {
    final pub = await ref.watch(clubRepositoryProvider).clubPublic(clubId);
    return InvitePreviewResult(info: joinInfoFromJson(const {}, pub));
  } on ApiException catch (e) {
    if (e.status == 404 || e.code == 'CLUB_INVITE_ONLY') return const InvitePreviewResult();
    rethrow;
  }
}, retry: noRetry);

/// Club overview "Buổi sắp tới" (API mode only): GET /clubs/{id}/sessions for the next 14 days → the first one that
/// has not ended and is not cancelled; null when there is none.
final clubNextSessionProvider = FutureProvider.family<SessionDto?, String>((ref, clubId) async {
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final list = await ref.watch(sessionRepositoryProvider).clubSessions(clubId, from: from, to: from.add(const Duration(days: 14)));
  final upcoming = list.where((s) => s.end.isAfter(now) && !s.isCancelled).toList()..sort((a, b) => a.start.compareTo(b.start));
  return upcoming.firstOrNull;
}, retry: noRetry);

/// "Mời vào CLB": GET /clubs/{id} + GET /clubs/{id}/invite.
final clubInviteProvider = FutureProvider.family<ClubInviteData, String>((ref, id) async {
  if (!await clubLive(ref)) return ClubPreview.invite(id);
  final repo = ref.watch(clubRepositoryProvider);
  final club = await ref.watch(clubDetailProvider(id).future);
  if (!club.can('members.invite')) throw const ClubNoPermission('members.invite');
  return clubInviteFromJson(await repo.clubInvite(id), club, pendingWho: '');
}, retry: noRetry);

// ───────────────────────────────────────────────────────────── commands

/// Mutations used by the screens; each one refreshes the queries it affects. API mode only.
class ClubActions {
  ClubActions(this._ref);
  final Ref _ref;

  ClubRepository get _repo => _ref.read(clubRepositoryProvider);

  /// Re-reads detail, members, stats and requests (e.g. after an approve animation finished).
  void refreshClub(String clubId) => _refreshClub(clubId);

  void _refreshClub(String clubId) {
    _ref.invalidate(clubDetailProvider(clubId));
    _ref.invalidate(clubMembersProvider(clubId));
    _ref.invalidate(clubMemberStatsProvider(clubId));
    _ref.invalidate(clubJoinRequestsProvider(clubId));
  }

  Future<void> setPrimary(String clubId) async {
    await _repo.setPrimaryClub(clubId);
    _ref.invalidate(myClubListProvider);
    _ref.invalidate(clubDetailProvider(clubId));
  }

  Future<void> withdrawRequest(String requestId) async {
    await _repo.withdrawJoinRequest(requestId);
  }

  /// Withdraws my pending request to [clubId] (the invite landing page only knows the club).
  Future<void> withdrawForClub(String clubId, {String? requestId}) async {
    var id = requestId;
    if (id == null) {
      final (reqs, _) = await _repo.myClubRequests();
      id = reqs.map(pendingRequestFromJson).where((r) => r.clubId == clubId).firstOrNull?.id;
    }
    if (id != null) await _repo.withdrawJoinRequest(id);
    _ref.invalidate(myClubListProvider);
  }

  Future<void> acceptInvitation(String invitationId) => _repo.acceptInvitation(invitationId);

  Future<void> declineInvitation(String invitationId) => _repo.declineInvitation(invitationId);

  /// Call when the local list was edited optimistically and the server copy should be re-read.
  void refreshMyClubs() => _ref.invalidate(myClubListProvider);

  Future<ClubCreated> createClub(ClubDraft draft, {required String idempotencyKey}) async {
    final r = await _repo.createClub(draft, idempotencyKey: idempotencyKey);
    _ref.invalidate(myClubListProvider);
    return r;
  }

  /// [refresh] false lets the screen finish its animation first, then call [refreshClub].
  Future<void> approve(String clubId, String requestId, {bool refresh = true}) async {
    await _repo.approveJoinRequest(clubId, requestId);
    if (refresh) _refreshClub(clubId);
  }

  Future<void> reject(String clubId, String requestId, {bool refresh = true}) async {
    await _repo.rejectJoinRequest(clubId, requestId);
    if (refresh) _refreshClub(clubId);
  }

  Future<JoinOutcome> requestJoin(String clubId, {String? message, List<String> answers = const []}) async {
    final r = await _repo.requestJoin(clubId, message: message, answers: answers);
    _ref.invalidate(myClubListProvider);
    return r;
  }

  Future<(JoinOutcome, String?, String?)> acceptInvite(String code, {String? message, List<String> answers = const [], required String idempotencyKey}) async {
    final r = await _repo.acceptInvite(code, message: message, answers: answers, idempotencyKey: idempotencyKey);
    _ref.invalidate(myClubListProvider);
    return r;
  }

  Future<void> leave(String clubId) async {
    await _repo.leaveClub(clubId);
    _ref.invalidate(myClubListProvider);
    _ref.invalidate(clubDetailProvider(clubId));
  }

  Future<void> removeMember(String clubId, String memberId, {required String reason, bool ban = false, String? stepUpToken}) async {
    await _repo.removeMember(clubId, memberId, reason: reason, ban: ban, stepUpToken: stepUpToken);
    _refreshClub(clubId);
  }

  Future<ClubInviteData> regenerateInvite(ClubInviteData cur) async {
    final j = await _repo.regenerateInvite(cur.inviteId!);
    return clubInviteFromJson(j, cur.club!, pendingWho: '');
  }

  Future<ClubInviteData> patchInvite(ClubInviteData cur, Map<String, dynamic> body) async {
    final j = await _repo.patchInvite(cur.inviteId!, body);
    return clubInviteFromJson(j, cur.club!, pendingWho: '');
  }

  /// PATCH /clubs/{id} with the version we last read (If-Match).
  Future<ClubDetail> patchClub(ClubDetail club, Map<String, dynamic> body) async {
    final next = await _repo.patchClub(club.id, version: club.version, body: body);
    _ref.invalidate(myClubListProvider);
    _ref.invalidate(clubDetailProvider(club.id));
    return next;
  }
}

final clubActionsProvider = Provider<ClubActions>(ClubActions.new);
