// View models for member access (F04 UC-04-01) and the audit log (UC-04-06/07), mapped from the API.
// Screens keep using the prototype shapes in admin_mock.dart (AccessMember, AuditDay, HashBlock).
import '../../../core/mock/canon.dart' show tierOf;
import '../../club/data/club_models.dart' show initialsOf, tintOf;
import 'admin_mock.dart';

/// `chairman | treasurer | pro_committee | member` ↔ [AccessRole].
AccessRole accessRoleOf(Object? api) => switch (api) {
  'chairman' => AccessRole.chairman,
  'treasurer' => AccessRole.treasurer,
  'pro_committee' => AccessRole.referee,
  _ => AccessRole.member,
};

String apiAccessRole(AccessRole r) => switch (r) {
  AccessRole.chairman => 'chairman',
  AccessRole.treasurer => 'treasurer',
  AccessRole.referee => 'pro_committee',
  AccessRole.member => 'member',
};

/// Bracket sizes behind the "quy mô giải" slider (AdminMock.scales order).
const bracketPairs = [8, 16, 32, 64];

/// GET /clubs/{id}/members/{mid}/access.
class AccessView {
  const AccessView({
    required this.member,
    required this.memberId,
    required this.version,
    required this.locks,
    this.permissions = const {},
    this.live = false,
    this.restricted = false,
  });
  final AccessMember member;
  final String memberId;

  /// `If-Match` for PUT …/access.
  final int version;

  /// Roles the server refuses (`selectable: false`) → its `lock_reason`.
  final Map<AccessRole, String> locks;
  final Set<String> permissions;
  final bool live;
  final bool restricted;

  /// [rating] comes from the member directory (AccessOut has no rating).
  factory AccessView.fromJson(Map<String, dynamic> j, {int? rating, bool isMe = false}) {
    final scope = j['scope'] is Map ? Map<String, dynamic>.from(j['scope'] as Map) : const <String, dynamic>{};
    final name = (j['display_name'] as String?)?.trim().isNotEmpty == true ? j['display_name'] as String : '—';
    final uid = j['user_id'] as String? ?? j['member_id'] as String;
    final pairs = (scope['max_bracket_pairs'] as num?)?.toInt();
    final locks = <AccessRole, String>{};
    for (final o in (j['roles'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(o as Map);
      if (m['selectable'] == false) locks[accessRoleOf(m['role'])] = (m['lock_reason'] as String?) ?? '';
    }
    final restricted = j['standing'] == 'restricted';
    return AccessView(
      memberId: j['member_id'] as String,
      version: (j['version'] as num?)?.toInt() ?? 0,
      locks: locks,
      permissions: {for (final p in (j['permissions'] as List? ?? const [])) '$p'},
      live: true,
      restricted: restricted,
      member: AccessMember(
        key: j['member_id'] as String,
        name: name,
        initials: initialsOf(name),
        tint: tintOf(uid),
        role: accessRoleOf(j['role']),
        tier: rating == null ? (j['role_label'] as String? ?? '') : tierOf(rating),
        elo: rating,
        me: isMe,
        limit: (scope['approval_limit'] as num?)?.toInt(),
        scale: pairs == null ? null : bracketPairs.indexOf(pairs).clamp(0, bracketPairs.length - 1),
        eloAdj: scope['can_adjust_elo'] == true,
      ),
    );
  }
}

/// Body of PUT …/access: role + the scope keys the server knows (BR-04-09…11).
Map<String, dynamic> accessPutBody({required AccessRole role, required int limit, required int scaleIndex, required bool eloAdj, String? reason}) => {
  'role': apiAccessRole(role),
  if (role == AccessRole.treasurer) 'scope': {'approval_limit': limit},
  if (role == AccessRole.referee) 'scope': {'max_bracket_pairs': bracketPairs[scaleIndex.clamp(0, bracketPairs.length - 1)], 'can_adjust_elo': eloAdj},
  'reason': ?reason,
};

/// One row of GET /clubs/{id}/audit-logs.
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.seq,
    required this.code,
    required this.action,
    required this.createdAt,
    this.category,
    this.actorName,
    this.targetType,
    this.before,
    this.after,
    this.authMethod,
    this.device,
    this.ipMasked,
    this.hashShort,
  });
  final String id, code, action;
  final int seq;
  final DateTime createdAt;
  final String? category, actorName, targetType, authMethod, device, ipMasked, hashShort;
  final Map<String, dynamic>? before, after;

  static Map<String, dynamic>? _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
    id: j['id'] as String,
    seq: (j['seq'] as num?)?.toInt() ?? 0,
    code: (j['code'] as String? ?? '').replaceFirst('#', ''),
    action: j['action'] as String? ?? '',
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
    category: j['category'] as String?,
    actorName: j['actor_name'] as String?,
    targetType: j['target_type'] as String?,
    before: _map(j['before']),
    after: _map(j['after']),
    authMethod: j['auth_method'] as String?,
    device: j['device'] as String?,
    ipMasked: j['ip_masked'] as String?,
    hashShort: j['hash_short'] as String?,
  );
}

/// GET /clubs/{id}/audit-logs/{aid}: the row plus its chain neighbours.
class AuditDetail {
  const AuditDetail({required this.entry, this.hash, this.prevHash, this.previous, this.next});
  final AuditEntry entry;
  final String? hash, prevHash;
  final HashBlock? previous, next;

  factory AuditDetail.fromJson(Map<String, dynamic> j) {
    HashBlock? link(Object? v, String label) {
      if (v is! Map) return null;
      return HashBlock('#${v['seq']}', (v['hash_short'] as String?) ?? '—', label);
    }

    return AuditDetail(
      entry: AuditEntry.fromJson(j),
      hash: j['hash'] as String?,
      prevHash: j['prev_hash'] as String?,
      previous: link(j['previous'], 'prev'),
      next: link(j['next'], 'next'),
    );
  }
}

/// POST /clubs/{id}/audit-logs/verify.
class AuditVerifyResult {
  const AuditVerifyResult({required this.valid, required this.checked, this.brokenAtSeq});
  final bool valid;
  final int checked;
  final int? brokenAtSeq;

  factory AuditVerifyResult.fromJson(Map<String, dynamic> j) =>
      AuditVerifyResult(valid: j['valid'] == true, checked: (j['checked'] as num?)?.toInt() ?? 0, brokenAtSeq: (j['broken_at_seq'] as num?)?.toInt());
}

/// Paged audit list; [mockDays] is set instead in preview mode.
class AuditLogState {
  const AuditLogState({this.entries = const [], this.nextCursor, this.loadingMore = false, this.mockDays});
  final List<AuditEntry> entries;
  final String? nextCursor;
  final bool loadingMore;
  final List<AuditDay>? mockDays;

  bool get live => mockDays == null;
  bool get hasMore => nextCursor != null;
}
