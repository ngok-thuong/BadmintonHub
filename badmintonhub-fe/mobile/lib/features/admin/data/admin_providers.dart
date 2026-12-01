// Providers for member access and the audit log. Preview mode (signed out) keeps the prototype mock:
// the access provider yields null and the screen falls back to AdminMock, the log yields AdminMock.log.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../club/data/club_providers.dart' show clubLive, clubMembersProvider, noRetry, requireClubPermission;
import 'admin_api.dart';
import 'admin_mock.dart';
import 'admin_models.dart';

typedef MemberRef = (String clubId, String memberId);

/// GET …/members/{mid}/access (+ rating from the member directory when it is loaded). null = preview.
final memberAccessProvider = FutureProvider.family<AccessView?, MemberRef>((ref, key) async {
  if (!await clubLive(ref)) return null;
  final (clubId, memberId) = key;
  await requireClubPermission(ref, clubId, 'roles.assign');
  final j = await ref.watch(adminRepositoryProvider).access(clubId, memberId);
  final dir = ref.read(clubMembersProvider(clubId)).value?.items.where((m) => m.memberId == memberId).firstOrNull;
  return AccessView.fromJson(j, rating: dir?.player.elo, isMe: dir?.player.isMe ?? false);
}, retry: noRetry);

/// Audit timeline, newest first, cursor-paged.
class AuditLogNotifier extends AsyncNotifier<AuditLogState> {
  AuditLogNotifier(this.clubId);
  final String clubId;

  @override
  Future<AuditLogState> build() async {
    if (!await clubLive(ref)) return const AuditLogState(mockDays: AdminMock.log);
    await requireClubPermission(ref, clubId, 'audit.view');
    final (items, next) = await ref.watch(adminRepositoryProvider).auditLogs(clubId);
    return AuditLogState(entries: items, nextCursor: next);
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.hasMore || cur.loadingMore) return;
    state = AsyncData(AuditLogState(entries: cur.entries, nextCursor: cur.nextCursor, loadingMore: true));
    try {
      final (items, next) = await ref.read(adminRepositoryProvider).auditLogs(clubId, cursor: cur.nextCursor);
      state = AsyncData(AuditLogState(entries: [...cur.entries, ...items], nextCursor: next));
    } catch (e) {
      state = AsyncData(AuditLogState(entries: cur.entries, nextCursor: cur.nextCursor));
      rethrow;
    }
  }
}

final auditLogStateProvider = AsyncNotifierProvider.family<AuditLogNotifier, AuditLogState, String>(AuditLogNotifier.new, retry: noRetry);

/// GET …/audit-logs/{aid}. null = preview (the screen shows CANON #AUD-88219).
final auditDetailProvider = FutureProvider.family<AuditDetail?, (String clubId, String auditId)>((ref, key) async {
  if (!await clubLive(ref)) return null;
  await requireClubPermission(ref, key.$1, 'audit.view');
  return ref.watch(adminRepositoryProvider).auditDetail(key.$1, key.$2);
}, retry: noRetry);

/// Commands for the admin screens (API mode only).
class AdminActions {
  AdminActions(this._ref);
  final Ref _ref;

  AdminRepository get _repo => _ref.read(adminRepositoryProvider);

  Future<AccessView> saveAccess(String clubId, AccessView cur, Map<String, dynamic> body, {String? stepUpToken}) async {
    final j = await _repo.putAccess(clubId, cur.memberId, version: cur.version, body: body, stepUpToken: stepUpToken);
    _ref.invalidate(memberAccessProvider((clubId, cur.memberId)));
    _ref.invalidate(clubMembersProvider(clubId));
    _ref.invalidate(auditLogStateProvider(clubId));
    return AccessView.fromJson(j, rating: cur.member.elo, isMe: cur.member.me);
  }

  Future<AuditVerifyResult> verify(String clubId, {int? toSeq}) => _repo.verifyAudit(clubId, toSeq: toSeq);
}

final adminActionsProvider = Provider<AdminActions>(AdminActions.new);
