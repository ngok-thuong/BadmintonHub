// View models + hand-written JSON mapping for the club area (F03 clubs & membership, F04 roles & audit, F10 club invites).
// Screens only see these types; `club_providers.dart` fills them from the API (signed in) or from the mock (preview).
import 'package:material_ui/material_ui.dart';

import '../../../core/areas.dart';
import '../../../core/format.dart';
import '../../../core/mock/canon.dart';
import '../../../core/ui/tokens.dart';
import 'club_mock.dart';

// ───────────────────────────────────────────────────────────── shared helpers

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int? _i(Object? v) => v is num ? v.toInt() : null;
bool _b(Object? v, [bool or = false]) => v is bool ? v : or;
DateTime? _dt(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(Object? v) => [for (final e in (v is List ? v : const [])) _m(e)];

/// `chairman | treasurer | pro_committee | member` → the canon enum (unknown → member).
ClubRole clubRoleOf(Object? api) => switch (api) {
  'chairman' => ClubRole.chairman,
  'treasurer' => ClubRole.treasurer,
  'pro_committee' => ClubRole.proCommittee,
  _ => ClubRole.member,
};

String apiRoleOf(ClubRole r) => switch (r) {
  ClubRole.chairman => 'chairman',
  ClubRole.treasurer => 'treasurer',
  ClubRole.proCommittee => 'pro_committee',
  _ => 'member',
};

/// `open | approval | invite_only` ↔ [JoinMode].
JoinMode joinModeOf(Object? api) => switch (api) {
  'open' => JoinMode.open,
  'invite_only' => JoinMode.invite,
  _ => JoinMode.approve,
};

String apiJoinModeOf(JoinMode m) => switch (m) {
  JoinMode.open => 'open',
  JoinMode.approve => 'approval',
  JoinMode.invite => 'invite_only',
};

const _weekShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

/// `[{weekday: 1..7, start_time: "19:30:00"}]` → `{T2: 19:30, …}` in week order.
Map<String, String> daysOfSchedules(Object? schedules) {
  final out = <int, String>{};
  for (final s in _list(schedules)) {
    final wd = _i(s['weekday']);
    final t = _s(s['start_time']);
    if (wd == null || wd < 1 || wd > 7 || t == null) continue;
    out.putIfAbsent(wd, () => t.length >= 5 ? t.substring(0, 5) : t);
  }
  final keys = out.keys.toList()..sort();
  return {for (final k in keys) _weekShort[k - 1]: out[k]!};
}

/// "T3 · T5 · T7 · CN" and the shared start time when every day starts at the same hour.
(String, String?) scheduleText(Map<String, String> days) {
  if (days.isEmpty) return ('—', null);
  final times = days.values.toSet();
  return (days.keys.join(' · '), times.length == 1 ? times.first : null);
}

/// Vietnamese initials: first letters of the last two words ("Lê Quốc Anh" → QA).
String initialsOf(String? name) {
  final w = (name ?? '').trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (w.isEmpty) return '?';
  if (w.length == 1) return w.first.substring(0, w.first.length.clamp(1, 2)).toUpperCase();
  return (w[w.length - 2][0] + w.last[0]).toUpperCase();
}

/// Stable avatar tint (0–5) for a user id.
int tintOf(String id) => id.codeUnits.fold<int>(0, (a, b) => (a + b) % 6);

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Hex sent on create for a swatch (`MonoPalettes.swatches`).
String hexOfPalette(MonoPalette p) => _hex(p.bg);

/// Club `color` → monogram palette (known swatch, else a readable fg on the stored colour).
MonoPalette paletteOf(String? hex) {
  if (hex == null) return MonoPalettes.lime;
  final h = hex.toUpperCase();
  for (final p in [...MonoPalettes.swatches, MonoPalettes.ink, MonoPalettes.night]) {
    if (_hex(p.bg) == h.substring(0, h.length.clamp(0, 7))) return p;
  }
  final v = int.tryParse(h.replaceFirst('#', '').padRight(6, '0').substring(0, 6), radix: 16);
  if (v == null) return MonoPalettes.lime;
  final bg = Color(0xFF000000 | v);
  return MonoPalette(bg, bg.computeLuminance() > .45 ? AppColors.ink900 : const Color(0xFFFFFFFF));
}

// ──────────────────────────────────────────────────────────────── my clubs

class MyClub {
  const MyClub({
    required this.id,
    required this.name,
    required this.monogram,
    required this.palette,
    required this.role,
    required this.roleLabel,
    required this.memberCount,
    required this.venue,
    required this.days,
    required this.isPrimary,
    required this.joinMode,
    this.pendingJoinRequests = 0,
    this.canInvite = false,
    this.restricted = false,
    this.fund,
    this.chairman,
    this.foundedLabel,
    this.pendingExpenses = 0,
    this.nextSessionLabel,
  });
  final String id, name, monogram, roleLabel, venue;
  final MonoPalette palette;
  final ClubRole role;
  final int memberCount, pendingJoinRequests;
  final Map<String, String> days;
  final bool isPrimary, canInvite, restricted;
  final JoinMode joinMode;

  // Not served by the API yet (fund = F08 Sprint 4, sessions = other feature); mock only.
  final int? fund;
  final String? chairman, foundedLabel, nextSessionLabel;
  final int pendingExpenses;

  bool get manages => role != ClubRole.member;

  factory MyClub.fromJson(Map<String, dynamic> j) => MyClub(
    id: j['club_id'] as String,
    name: j['name'] as String? ?? '',
    monogram: j['monogram'] as String? ?? 'CLB',
    palette: paletteOf(_s(j['color'])),
    role: clubRoleOf(j['role']),
    roleLabel: j['role_label'] as String? ?? '',
    memberCount: _i(j['member_count']) ?? 0,
    venue: _s(_m(j['home_venue'])['name']) ?? '',
    days: daysOfSchedules(j['schedules']),
    isPrimary: _b(j['is_primary']),
    joinMode: joinModeOf(j['join_mode']),
    pendingJoinRequests: _i(j['pending_join_requests']) ?? 0,
    canInvite: _b(j['can_invite']),
    restricted: j['standing'] == 'restricted',
  );
}

class MyClubsData {
  const MyClubsData({required this.clubs, required this.pending, required this.invitations});
  final List<MyClub> clubs;
  final List<MyPendingRequest> pending;
  final List<MyInvitation> invitations;

  String? get primaryId => clubs.where((c) => c.isPrimary).firstOrNull?.id;
  bool get isEmpty => clubs.isEmpty && pending.isEmpty && invitations.isEmpty;
}

/// GET /me/club-requests → my pending join requests (UC-03-05) …
MyPendingRequest pendingRequestFromJson(Map<String, dynamic> j) {
  final r = _m(j['request']);
  final c = _m(j['club']);
  final created = _dt(r['created_at']);
  final exp = _dt(r['expires_at']);
  return MyPendingRequest(
    id: r['id'] as String,
    name: c['name'] as String? ?? '',
    mono: c['monogram'] as String? ?? 'CLB',
    palette: paletteOf(_s(c['color'])),
    members: _i(c['member_count']) ?? 0,
    place: '',
    sentAt: created == null ? '' : fmtDateFull(created),
    expiresAt: exp == null ? '' : fmtDateFull(exp),
    clubId: _s(c['id']),
  );
}

/// … and the invitations addressed to me (UC-03-06).
MyInvitation invitationFromJson(Map<String, dynamic> j) {
  final inv = _m(j['invitation']);
  final c = _m(j['club']);
  final p = _m(j['inviter']);
  final from = _s(p['display_name']) ?? _s(p['full_name']) ?? '';
  final created = _dt(inv['created_at']);
  final msg = _s(inv['message']);
  return MyInvitation(
    id: inv['id'] as String,
    fromName: from,
    fromInitials: initialsOf(from),
    fromTint: tintOf(_s(p['user_id']) ?? from),
    date: created == null ? '' : fmtDate(created),
    name: c['name'] as String? ?? '',
    mono: c['monogram'] as String? ?? 'CLB',
    palette: paletteOf(_s(c['color'])),
    members: _i(c['member_count']) ?? 0,
    area: '',
    quote: msg == null ? '' : '“$msg”',
  );
}

// ──────────────────────────────────────────────────────────────── club detail

class ClubDetail {
  const ClubDetail({
    required this.id,
    required this.name,
    required this.monogram,
    required this.palette,
    required this.memberCount,
    required this.days,
    required this.joinMode,
    required this.listed,
    required this.version,
    this.avgElo,
    this.sessionsPerWeek = 0,
    this.venueName,
    this.venueAddress,
    this.myRole,
    this.myRoleLabel,
    this.isPrimary = false,
    this.permissions = const {},
    this.pendingJoinRequests = 0,
    this.memberLimit,
    this.plan = 'free',
    this.createdAt,
    this.monthlyDues = 0,
    this.joinQuestions = const [],
    this.fund,
    this.areaCode,
  });
  final String id, name, monogram, plan;

  /// `area_code` (show with `areaName` from core/areas.dart).
  final String? areaCode;
  final MonoPalette palette;
  final int memberCount, sessionsPerWeek, pendingJoinRequests, version, monthlyDues;
  final int? avgElo, memberLimit;
  final Map<String, String> days;
  final JoinMode joinMode;
  final bool listed, isPrimary;
  final String? venueName, venueAddress, myRoleLabel;
  final ClubRole? myRole;
  final Set<String> permissions;
  final DateTime? createdAt;
  final List<String> joinQuestions;

  /// Preview (CANON) value only; signed in, screens read GET /clubs/{id}/fund (`fundOverviewProvider`).
  final int? fund;

  bool can(String permission) => permissions.contains(permission);
  bool get isMember => myRole != null;
  bool get isAdmin => myRole != null && myRole != ClubRole.member;

  ClubDetail copyWith({JoinMode? joinMode, bool? listed, int? version, bool? isPrimary}) => ClubDetail(
    id: id,
    name: name,
    monogram: monogram,
    palette: palette,
    memberCount: memberCount,
    days: days,
    joinMode: joinMode ?? this.joinMode,
    listed: listed ?? this.listed,
    version: version ?? this.version,
    avgElo: avgElo,
    sessionsPerWeek: sessionsPerWeek,
    venueName: venueName,
    venueAddress: venueAddress,
    myRole: myRole,
    myRoleLabel: myRoleLabel,
    isPrimary: isPrimary ?? this.isPrimary,
    permissions: permissions,
    pendingJoinRequests: pendingJoinRequests,
    memberLimit: memberLimit,
    plan: plan,
    createdAt: createdAt,
    monthlyDues: monthlyDues,
    joinQuestions: joinQuestions,
    fund: fund,
    areaCode: areaCode,
  );

  factory ClubDetail.fromJson(Map<String, dynamic> j) {
    final me = j['me'] is Map ? _m(j['me']) : null;
    final venue = _m(j['home_venue']);
    return ClubDetail(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      monogram: j['monogram'] as String? ?? 'CLB',
      palette: paletteOf(_s(j['color'])),
      memberCount: _i(j['member_count']) ?? 0,
      days: daysOfSchedules(j['schedules']),
      joinMode: joinModeOf(j['join_mode']),
      listed: _b(j['listed'], true),
      version: _i(j['version']) ?? 1,
      avgElo: _i(j['avg_elo']),
      sessionsPerWeek: _i(j['sessions_per_week']) ?? 0,
      venueName: _s(venue['name']),
      venueAddress: _s(venue['address']),
      myRole: me == null ? null : clubRoleOf(me['role']),
      myRoleLabel: me == null ? null : _s(me['role_label']),
      isPrimary: me != null && _b(me['is_primary']),
      permissions: {for (final p in (me?['permissions'] as List? ?? const [])) '$p'},
      pendingJoinRequests: _i(j['pending_join_requests']) ?? 0,
      memberLimit: _i(_m(j['member_limit'])['limit']),
      plan: j['plan'] as String? ?? 'free',
      createdAt: _dt(j['created_at']),
      monthlyDues: _i(j['monthly_dues']) ?? 0,
      joinQuestions: [for (final q in (j['join_questions'] as List? ?? const [])) '$q'],
      areaCode: _s(j['area_code']),
    );
  }
}

/// Body of POST /clubs (F03 UC-03-01).
class ClubDraft {
  const ClubDraft({
    required this.name,
    required this.monogram,
    required this.color,
    this.description,
    this.areaCode,
    this.homeVenueId,
    required this.joinMode,
    required this.listed,
    required this.monthlyDues,
    this.eloMin,
    this.eloMax,
    this.joinQuestions = const [],
    this.schedules = const [],
  });
  final String name, monogram, color;
  final String? description, areaCode, homeVenueId;
  final JoinMode joinMode;
  final bool listed;
  final int monthlyDues;
  final int? eloMin, eloMax;
  final List<String> joinQuestions;

  /// (weekday 1 = Thứ 2 … 7 = CN, "HH:mm").
  final List<(int, String)> schedules;

  Map<String, dynamic> toJson() => {
    'name': name,
    'monogram': monogram,
    'color': color,
    'description': ?description,
    'area_code': ?areaCode,
    'home_venue_id': ?homeVenueId,
    'join_mode': apiJoinModeOf(joinMode),
    'listed': listed,
    'monthly_dues': monthlyDues,
    'elo_min': ?eloMin,
    'elo_max': ?eloMax,
    'join_questions': joinQuestions,
    'schedules': [
      for (final (wd, t) in schedules) {'weekday': wd, 'start_time': t, 'venue_id': ?homeVenueId},
    ],
  };
}

class ClubCreated {
  const ClubCreated({required this.club, required this.inviteCode});
  final ClubDetail club;
  final String? inviteCode;
}

// ──────────────────────────────────────────────────────────────── members

class ClubMember {
  const ClubMember({required this.player, required this.userId, this.restricted = false, this.roleLabel});
  final Player player;
  final String userId;
  final bool restricted;
  final String? roleLabel;

  String get memberId => player.id;

  factory ClubMember.fromJson(Map<String, dynamic> j) {
    final uid = j['user_id'] as String;
    final name = _s(j['display_name']) ?? _s(j['full_name']) ?? '';
    return ClubMember(
      player: Player(
        id: _s(j['member_id']) ?? uid,
        name: name,
        initials: initialsOf(name),
        elo: _i(j['rating']),
        role: clubRoleOf(j['role']),
        tint: tintOf(uid),
        isMe: _b(j['is_me']),
      ),
      userId: uid,
      restricted: _b(j['restricted']),
      roleLabel: _s(j['role_label']),
    );
  }
}

class MemberStats {
  const MemberStats({required this.total, required this.byRole, this.pendingJoinRequests, this.memberLimit});
  final int total;
  final Map<ClubRole, int> byRole;
  final int? pendingJoinRequests, memberLimit;

  factory MemberStats.fromJson(Map<String, dynamic> j) {
    final by = _m(j['by_role']);
    return MemberStats(
      total: _i(j['total']) ?? 0,
      byRole: {for (final e in by.entries) clubRoleOf(e.key): _i(e.value) ?? 0},
      pendingJoinRequests: _i(j['pending_join_requests']),
      memberLimit: _i(_m(j['member_limit'])['limit']),
    );
  }
}

class MembersPage {
  const MembersPage({required this.items, this.nextCursor, this.loadingMore = false});
  final List<ClubMember> items;
  final String? nextCursor;
  final bool loadingMore;

  bool get hasMore => nextCursor != null;
}

/// One pending request in "Yêu cầu tham gia" (UC-03-07).
class JoinRequestView {
  const JoinRequestView({
    required this.id,
    required this.player,
    required this.message,
    this.sentAt,
    this.viaInvite = false,
    this.mockSentLine,
    this.phoneVerified = false,
  });
  final String id;
  final Player player;
  final String message;
  final DateTime? sentAt;
  final bool viaInvite;

  /// Preview copy ("Gửi hôm nay 08:40 · qua link mời của Bích Phương"); API rows are formatted by the screen.
  final String? mockSentLine;
  final bool phoneVerified;

  factory JoinRequestView.fromJson(Map<String, dynamic> j) {
    final a = _m(j['applicant']);
    final name = _s(a['display_name']) ?? _s(a['full_name']) ?? '';
    final uid = _s(a['user_id']) ?? j['id'] as String;
    final msg = _s(j['message']);
    return JoinRequestView(
      id: j['id'] as String,
      player: Player(id: uid, name: name, initials: initialsOf(name), elo: _i(a['rating']), role: ClubRole.pending, tint: tintOf(uid)),
      sentAt: _dt(j['created_at']),
      viaInvite: j['invite_id'] != null,
      message: msg == null ? '' : '“$msg”',
      phoneVerified: _b(j['phone_verified']),
    );
  }
}

/// GET /invites/{code} (+ /clubs/{id}/public): [info] null = unknown code; [expired] = 410 INVITE_EXPIRED.
class InvitePreviewResult {
  const InvitePreviewResult({this.info, this.expired = false});
  final JoinClubInfo? info;
  final bool expired;
}

/// Builds the landing-page model from the invite preview and the club's public card.
JoinClubInfo joinInfoFromJson(Map<String, dynamic> preview, Map<String, dynamic> pub) {
  final c = _m(preview['club']);
  final me = _m(preview['me']);
  final days = daysOfSchedules(pub['schedules']);
  final venue = _m(pub['home_venue']);
  final avg = _i(c['elo_avg']) ?? _i(pub['avg_elo']);
  final owner = _s(pub['chairman_name']) ?? _s(_m(preview['inviter'])['name']) ?? '';
  // Without an invite (search → /discover/clubs/:id) the mode comes from the public card.
  final open = (c['join_mode'] ?? pub['join_mode']) == 'open' || c['requires_approval'] == false;
  return JoinClubInfo(
    code: preview['code'] as String? ?? '',
    name: _s(c['name']) ?? _s(pub['name']) ?? '',
    mono: _s(c['monogram']) ?? _s(pub['monogram']) ?? 'CLB',
    palette: paletteOf(_s(c['color']) ?? _s(pub['color'])),
    mode: open ? JoinMode.open : JoinMode.approve,
    since: '',
    tagline: _s(pub['description']) ?? '',
    members: _i(c['member_count']) ?? _i(pub['member_count']) ?? 0,
    elo: avg ?? 0,
    rank: avg == null ? '—' : tierOf(avg),
    fee: _i(pub['monthly_dues']) ?? 0,
    days: days,
    venue: _s(venue['name']) ?? '',
    // No home venue address → the club's district (`hcm_q7` → "Quận 7"), never the raw code.
    address: _s(venue['address']) ?? areaName(_s(c['area_code'])) ?? '',
    ownerInitials: initialsOf(owner),
    ownerName: owner,
    ownerElo: '',
    ownerTint: tintOf(owner),
    expiry: '',
    posts: const [], // TODO(api): public featured posts arrive with the feed (F09).
    pendingSince: _b(me['pending_request']) ? '' : null,
    clubId: _s(c['id']) ?? _s(pub['id']),
    isMember: _b(me['is_member']) || _b(pub['is_member']),
    questions: [for (final q in (pub['join_questions'] as List? ?? const [])) '$q'],
    myRating: _i(me['rating']),
  );
}

// ──────────────────────────────────────────────────────────────── join / invite

/// Outcome of joining (invite accept or join request).
enum JoinOutcome { joined, requested }

class ClubInviteData {
  const ClubInviteData({required this.info, required this.inviteId, required this.link, this.expiresAt, this.maxUses, this.club});
  final ClubInviteInfo info;
  final String? inviteId;
  final String link;
  final DateTime? expiresAt;
  final int? maxUses;

  /// For the join-mode / listed settings (PATCH /clubs/{id} with If-Match).
  final ClubDetail? club;

  ClubInviteData copyWith({
    ClubInviteInfo? info,
    String? inviteId,
    String? link,
    DateTime? expiresAt,
    bool clearExpiry = false,
    int? maxUses,
    bool clearMax = false,
    ClubDetail? club,
  }) => ClubInviteData(
    info: info ?? this.info,
    inviteId: inviteId ?? this.inviteId,
    link: link ?? this.link,
    expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
    maxUses: clearMax ? null : (maxUses ?? this.maxUses),
    club: club ?? this.club,
  );
}

/// InviteOut → (code, link, …) merged with the club it belongs to.
ClubInviteData clubInviteFromJson(Map<String, dynamic> j, ClubDetail club, {required String pendingWho}) => ClubInviteData(
  info: ClubInviteInfo(
    id: club.id,
    name: club.name,
    mono: club.monogram,
    palette: club.palette,
    code: j['code'] as String? ?? '',
    mode: club.joinMode,
    uses: _i(j['uses']) ?? 0,
    pending: _i(j['pending_requests']) ?? club.pendingJoinRequests,
    pendingWho: pendingWho,
  ),
  inviteId: _s(j['id']),
  link: _s(j['link']) ?? 'https://smashclub.app/c/${j['code']}',
  expiresAt: _dt(j['expires_at']),
  maxUses: _i(j['max_uses']),
  club: club,
);

/// A club query refused on the client because the signed-in user lacks [permission] (F04 §2.2): no request is
/// sent, so a role without access never sees a 403. Screens render it as a "no access" state, not an error.
class ClubNoPermission implements Exception {
  const ClubNoPermission(this.permission);
  final String permission;
  @override
  String toString() => 'ClubNoPermission($permission)';
}

/// One "Tìm CLB" card or onboarding suggestion (GET /clubs/search, GET /clubs/suggestions). The server ranks by the
/// BR-03-06 match score; the app only renders it.
class DiscoverResult {
  const DiscoverResult({
    required this.id,
    required this.name,
    required this.monogram,
    required this.palette,
    required this.members,
    required this.mode,
    required this.days,
    required this.matchScore,
    this.avgElo,
    this.venueName,
    this.areaCode,
    this.distanceM,
    this.reasons = const [],
    this.isMember = false,
  });
  final String id, name, monogram;
  final MonoPalette palette;
  final int members, matchScore;
  final int? avgElo, distanceM;
  final JoinMode mode;

  /// Weekday label → start time ("T3" → "19:30"), as [daysOfSchedules].
  final Map<String, String> days;
  final String? venueName, areaCode;

  /// Why the score is high: `elo` · `slot` · `near` · `area`.
  final List<String> reasons;
  final bool isMember;

  factory DiscoverResult.fromJson(Map<String, dynamic> j) => DiscoverResult(
    id: j['id'] as String,
    name: _s(j['name']) ?? '',
    monogram: _s(j['monogram']) ?? 'CLB',
    palette: paletteOf(_s(j['color'])),
    members: _i(j['member_count']) ?? 0,
    mode: joinModeOf(j['join_mode']),
    days: daysOfSchedules(j['schedules']),
    matchScore: _i(j['match_score']) ?? 0,
    avgElo: _i(j['avg_elo']),
    venueName: _s(_m(j['home_venue'])['name']),
    areaCode: _s(j['area_code']),
    distanceM: _i(j['distance_m']),
    reasons: [for (final r in (j['match_reasons'] as List? ?? const [])) '$r'],
    isMember: _b(j['is_member']),
  );
}

/// Filters of "Tìm CLB" (GET /clubs/search). Value type so it can key a provider family.
class ClubSearchQuery {
  const ClubSearchQuery({this.q = '', this.elo, this.slot, this.openOnly = false});
  final String q;

  /// "Cùng trình độ": my Elo (server keeps clubs whose average is within ±150).
  final int? elo;

  /// `early` · `noon` · `evening` · `weekend`.
  final String? slot;
  final bool openOnly;

  @override
  bool operator ==(Object other) => other is ClubSearchQuery && other.q == q && other.elo == elo && other.slot == slot && other.openOnly == openOnly;
  @override
  int get hashCode => Object.hash(q, elo, slot, openOnly);
}

