// DTOs for the F05 sessions / F10 session-invite API (hand-written fromJson; OpenAPI is the source of truth).
// The same classes double as view models: the signed-out prototype preview maps CANON mock data into them.
import '../../../core/mock/canon.dart' show tierOf;

DateTime? _dt(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
int? _int(Object? v) => v is num ? v.toInt() : null;
String? _str(Object? v) => v is String ? v : null;
List<Map<String, dynamic>> _list(Object? v) => [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

/// "Tuấn Kiệt" → "TK", "Gia" → "GI".
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Stable avatar tint (0–5) for an id.
int tintOf(String? id) => id == null ? 0 : id.codeUnits.fold<int>(0, (a, b) => a + b) % 6;

class CourtBrief {
  const CourtBrief({required this.id, required this.name});
  final String id, name;
  factory CourtBrief.fromJson(Map<String, dynamic> j) => CourtBrief(id: j['id'] as String, name: j['name'] as String);

  /// "Sân 3" → "3".
  String get number => name.replaceAll(RegExp(r'^[Ss]ân\s*'), '').trim();
}

class VenueBrief {
  const VenueBrief({required this.id, required this.name, required this.address, this.districtCode});
  final String id, name, address;
  final String? districtCode;
  factory VenueBrief.fromJson(Map<String, dynamic> j) =>
      VenueBrief(id: j['id'] as String, name: j['name'] as String, address: (j['address'] as String?) ?? '', districtCode: _str(j['district_code']));

  /// "Sân Cầu Lông Tân Phong" → "Sân Tân Phong".
  String get shortName => name.replaceFirst('Sân Cầu Lông ', 'Sân ');
}

class ExpenseLine {
  const ExpenseLine({this.id, required this.category, required this.label, required this.amount});
  final String? id;
  final String category; // court | shuttle | water | other
  final String label;
  final int amount;
  factory ExpenseLine.fromJson(Map<String, dynamic> j) =>
      ExpenseLine(id: _str(j['id']), category: j['category'] as String, label: (j['label'] as String?) ?? '', amount: _int(j['amount']) ?? 0);
  Map<String, dynamic> toJson() => {'category': category, 'label': label, 'amount': amount};
}

enum RegStatus { pendingApproval, registered, waitlisted, checkedIn, noShow, cancelled }

RegStatus _regStatus(String? s) => switch (s) {
  'pending_approval' => RegStatus.pendingApproval,
  'waitlisted' => RegStatus.waitlisted,
  'checked_in' => RegStatus.checkedIn,
  'no_show' => RegStatus.noShow,
  'cancelled' => RegStatus.cancelled,
  _ => RegStatus.registered,
};

class Registration {
  const Registration({
    required this.id,
    required this.sessionId,
    this.userId,
    this.displayName,
    this.fullName,
    this.guestName,
    this.isGuest = false,
    required this.status,
    this.slotNo,
    this.waitlistPos,
    this.source = 'manual',
    this.checkedInAt,
    this.createdAt,
    this.cancelFeeWaived = false,
    this.rating,
    this.me = false,
    this.star = false,
    this.roleLabel,
    this.initialsOverride,
    this.tintOverride,
  });

  final String id, sessionId;
  final String? userId, displayName, fullName, guestName;
  final bool isGuest;
  final RegStatus status;
  final int? slotNo, waitlistPos;
  final String source;
  final DateTime? checkedInAt, createdAt;
  final bool cancelFeeWaived;
  final int? rating;

  /// Derived on the client (current user / chairman / role badge) — not part of the wire format.
  final bool me, star;
  final String? roleLabel;
  final String? initialsOverride;
  final int? tintOverride;

  factory Registration.fromJson(Map<String, dynamic> j, {String? meId}) => Registration(
    id: j['id'] as String,
    sessionId: j['session_id'] as String,
    userId: _str(j['user_id']),
    displayName: _str(j['display_name']),
    fullName: _str(j['full_name']),
    guestName: _str(j['guest_name']),
    isGuest: j['is_guest'] as bool? ?? false,
    status: _regStatus(_str(j['status'])),
    slotNo: _int(j['slot_no']),
    waitlistPos: _int(j['waitlist_pos']),
    source: (j['source'] as String?) ?? 'manual',
    checkedInAt: _dt(j['checked_in_at']),
    createdAt: _dt(j['created_at']),
    cancelFeeWaived: j['cancel_fee_waived'] as bool? ?? false,
    rating: _int(j['rating']),
    me: meId != null && j['user_id'] == meId,
  );

  Registration copyWith({RegStatus? status, DateTime? checkedInAt, bool? me}) => Registration(
    id: id,
    sessionId: sessionId,
    userId: userId,
    displayName: displayName,
    fullName: fullName,
    guestName: guestName,
    isGuest: isGuest,
    status: status ?? this.status,
    slotNo: slotNo,
    waitlistPos: waitlistPos,
    source: source,
    checkedInAt: checkedInAt ?? this.checkedInAt,
    createdAt: createdAt,
    cancelFeeWaived: cancelFeeWaived,
    rating: rating,
    me: me ?? this.me,
    star: star,
    roleLabel: roleLabel,
    initialsOverride: initialsOverride,
    tintOverride: tintOverride,
  );

  String get name => (fullName?.trim().isNotEmpty ?? false) ? fullName!.trim() : (displayName ?? guestName ?? '—');
  String get shortName => name.split(' ').last;
  String get initials => initialsOverride ?? initialsOf(name);
  int get tint => tintOverride ?? tintOf(userId ?? id);
  String get tier => tierOf(rating);
  bool get checkedIn => status == RegStatus.checkedIn;

  /// Holds a slot (registered or already checked in).
  bool get holdsSlot => status == RegStatus.registered || status == RegStatus.checkedIn;
  bool get active => status != RegStatus.cancelled && status != RegStatus.noShow;
}

class SessionDto {
  const SessionDto({
    required this.id,
    this.clubId,
    this.clubName,
    required this.title,
    this.venue,
    this.courts = const [],
    required this.start,
    required this.end,
    required this.capacity,
    this.audience = 'club_members',
    this.eloMin,
    this.eloMax,
    this.allowWaitlist = true,
    this.waitlistMax = 4,
    this.guestsNeedApproval = false,
    this.shuttleType,
    this.fundSubsidy = 0,
    this.costSplit = 'equal_checked_in',
    this.fixedFee,
    this.registrationClosesAt,
    this.cancelFreeHours = 4,
    this.cancelFreeUntil,
    this.status = 'open',
    this.cancelReason,
    this.rankedDefault = true,
    this.notes,
    this.version = 1,
    this.registeredCount = 0,
    this.checkedInCount = 0,
    this.waitlistCount = 0,
    this.pendingCount = 0,
    this.slotsLeft = 0,
    this.expensesTotal = 0,
    this.estFeePerHead,
    this.myRegistration,
    this.expenses = const [],
    this.createdBy,
  });

  final String id, title;
  final String? clubId, clubName;
  final VenueBrief? venue;
  final List<CourtBrief> courts;
  final DateTime start, end;
  final int capacity;
  final String audience; // club_members | members_and_guests | public
  final int? eloMin, eloMax;
  final bool allowWaitlist;
  final int waitlistMax;
  final bool guestsNeedApproval;
  final String? shuttleType;
  final int fundSubsidy;
  final String costSplit; // equal_checked_in | equal_registered | fixed
  final int? fixedFee;
  final DateTime? registrationClosesAt;
  final int cancelFreeHours;
  final DateTime? cancelFreeUntil;
  final String status; // draft | open | full | closed | ongoing | finished | settled | cancelled
  final String? cancelReason;
  final bool rankedDefault;
  final String? notes;
  final int version;
  final int registeredCount, checkedInCount, waitlistCount, pendingCount, slotsLeft;
  final int expensesTotal;
  final int? estFeePerHead;
  final Registration? myRegistration;
  final List<ExpenseLine> expenses;
  final String? createdBy;

  factory SessionDto.fromJson(Map<String, dynamic> j, {String? meId}) {
    final mine = j['my_registration'];
    return SessionDto(
      id: j['id'] as String,
      clubId: _str(j['club_id']),
      clubName: _str(j['club_name']),
      title: (j['title'] as String?) ?? '',
      venue: j['venue'] is Map ? VenueBrief.fromJson(Map<String, dynamic>.from(j['venue'] as Map)) : null,
      courts: [for (final c in _list(j['courts'])) CourtBrief.fromJson(c)],
      start: _dt(j['start_at'])!,
      end: _dt(j['end_at'])!,
      capacity: _int(j['capacity']) ?? 0,
      audience: (j['audience'] as String?) ?? 'club_members',
      eloMin: _int(j['elo_min']),
      eloMax: _int(j['elo_max']),
      allowWaitlist: j['allow_waitlist'] as bool? ?? true,
      waitlistMax: _int(j['waitlist_max']) ?? 0,
      guestsNeedApproval: j['guests_need_approval'] as bool? ?? false,
      shuttleType: _str(j['shuttle_type']),
      fundSubsidy: _int(j['fund_subsidy']) ?? 0,
      costSplit: (j['cost_split'] as String?) ?? 'equal_checked_in',
      fixedFee: _int(j['fixed_fee']),
      registrationClosesAt: _dt(j['registration_closes_at']),
      cancelFreeHours: _int(j['cancel_free_hours']) ?? 4,
      cancelFreeUntil: _dt(j['cancel_free_until']),
      status: (j['status'] as String?) ?? 'open',
      cancelReason: _str(j['cancel_reason']),
      rankedDefault: j['ranked_default'] as bool? ?? true,
      notes: _str(j['notes']),
      version: _int(j['version']) ?? 1,
      registeredCount: _int(j['registered_count']) ?? 0,
      checkedInCount: _int(j['checked_in_count']) ?? 0,
      waitlistCount: _int(j['waitlist_count']) ?? 0,
      pendingCount: _int(j['pending_count']) ?? 0,
      slotsLeft: _int(j['slots_left']) ?? 0,
      expensesTotal: _int(j['expenses_total']) ?? 0,
      estFeePerHead: _int(j['est_fee_per_head']),
      myRegistration: mine is Map ? Registration.fromJson(Map<String, dynamic>.from(mine), meId: meId).copyWith(me: true) : null,
      expenses: [for (final e in _list(j['expenses'])) ExpenseLine.fromJson(e)],
      createdBy: _str(j['created_by']),
    );
  }

  SessionDto withMine(Registration? r, {int? registeredDelta, int? waitlistDelta, int? checkedInDelta}) => SessionDto(
    id: id,
    clubId: clubId,
    clubName: clubName,
    title: title,
    venue: venue,
    courts: courts,
    start: start,
    end: end,
    capacity: capacity,
    audience: audience,
    eloMin: eloMin,
    eloMax: eloMax,
    allowWaitlist: allowWaitlist,
    waitlistMax: waitlistMax,
    guestsNeedApproval: guestsNeedApproval,
    shuttleType: shuttleType,
    fundSubsidy: fundSubsidy,
    costSplit: costSplit,
    fixedFee: fixedFee,
    registrationClosesAt: registrationClosesAt,
    cancelFreeHours: cancelFreeHours,
    cancelFreeUntil: cancelFreeUntil,
    status: status,
    cancelReason: cancelReason,
    rankedDefault: rankedDefault,
    notes: notes,
    version: version,
    registeredCount: registeredCount + (registeredDelta ?? 0),
    checkedInCount: checkedInCount + (checkedInDelta ?? 0),
    waitlistCount: waitlistCount + (waitlistDelta ?? 0),
    pendingCount: pendingCount,
    slotsLeft: (slotsLeft - (registeredDelta ?? 0)).clamp(0, capacity),
    expensesTotal: expensesTotal,
    estFeePerHead: estFeePerHead,
    myRegistration: r,
    expenses: expenses,
    createdBy: createdBy,
  );

  /// "3 & 4" from ["Sân 3", "Sân 4"].
  String get courtNumbers => courts.map((c) => c.number).join(' & ');
  bool get hasElo => eloMin != null || eloMax != null;
  bool get isCancelled => status == 'cancelled';
  bool get isFull => slotsLeft <= 0;
  bool get isPast => end.isBefore(DateTime.now());

  /// Best fee we can show before settlement: fixed fee, else the server's per-head estimate.
  int get feeEstimate => costSplit == 'fixed' ? (fixedFee ?? 0) : (estFeePerHead ?? 0);
  int get subsidyApplied => fundSubsidy > expensesTotal ? expensesTotal : fundSubsidy;
}

class SettlementPreview {
  const SettlementPreview({
    required this.total,
    required this.subsidy,
    required this.net,
    required this.costSplit,
    required this.basis,
    required this.estimated,
    required this.chargeableCount,
    required this.perHead,
    required this.items,
  });
  final int total, subsidy, net, chargeableCount, perHead;
  final String costSplit, basis;
  final bool estimated;
  final List<ExpenseLine> items;

  factory SettlementPreview.fromJson(Map<String, dynamic> j) => SettlementPreview(
    total: _int(j['total']) ?? 0,
    subsidy: _int(j['subsidy']) ?? 0,
    net: _int(j['net']) ?? 0,
    costSplit: (j['cost_split'] as String?) ?? 'equal_checked_in',
    basis: (j['basis'] as String?) ?? 'capacity_estimate',
    estimated: j['estimated'] as bool? ?? true,
    chargeableCount: _int(j['chargeable_count']) ?? 0,
    perHead: _int(j['per_head']) ?? 0,
    items: [for (final e in _list(j['items'])) ExpenseLine.fromJson(e)],
  );
}

class CheckInResult {
  const CheckInResult({required this.registration, required this.already, this.distanceM});
  final Registration registration;
  final bool already;
  final int? distanceM;
  factory CheckInResult.fromJson(Map<String, dynamic> j, {String? meId}) => CheckInResult(
    registration: Registration.fromJson(Map<String, dynamic>.from(j['registration'] as Map), meId: meId),
    already: j['already'] as bool? ?? false,
    distanceM: _int(j['distance_m']),
  );
}

class CheckInQr {
  const CheckInQr({required this.token, required this.payload, required this.rotateS, required this.expiresAt});
  final String token, payload;
  final int rotateS;
  final DateTime expiresAt;
  factory CheckInQr.fromJson(Map<String, dynamic> j) =>
      CheckInQr(token: j['token'] as String, payload: j['payload'] as String, rotateS: _int(j['rotate_s']) ?? 30, expiresAt: _dt(j['expires_at'])!);
}

class InviteDto {
  const InviteDto({
    required this.id,
    required this.code,
    required this.targetType,
    required this.targetId,
    required this.status,
    required this.link,
    this.audience,
    this.requiresApproval = false,
    this.eloMin,
    this.eloMax,
    this.uses = 0,
    this.scans = 0,
    this.expiresAt,
    this.allowWaitlist,
    this.capacity,
    this.slotsLeft,
    this.occurrenceDate,
  });
  final String id, code, targetType, targetId, status, link;
  final String? audience;
  final bool requiresApproval;
  final int? eloMin, eloMax;
  final int uses, scans;
  final DateTime? expiresAt;
  final bool? allowWaitlist;
  final int? capacity, slotsLeft;
  final String? occurrenceDate;

  factory InviteDto.fromJson(Map<String, dynamic> j) => InviteDto(
    id: j['id'] as String,
    code: j['code'] as String,
    targetType: (j['target_type'] as String?) ?? 'session',
    targetId: (j['target_id'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'active',
    link: (j['link'] as String?) ?? 'https://smashclub.app/s/${j['code']}',
    audience: _str(j['audience']),
    requiresApproval: j['requires_approval'] as bool? ?? false,
    eloMin: _int(j['elo_min']),
    eloMax: _int(j['elo_max']),
    uses: _int(j['uses']) ?? 0,
    scans: _int(j['scans']) ?? 0,
    expiresAt: _dt(j['expires_at']),
    allowWaitlist: j['allow_waitlist'] as bool?,
    capacity: _int(j['capacity']),
    slotsLeft: _int(j['slots_left']),
    occurrenceDate: _str(j['occurrence_date']),
  );
}

/// A club the user manages (GET /me/clubs?group=managed) — host picker of "Tạo buổi".
class ManagedClub {
  const ManagedClub({
    required this.id,
    required this.name,
    required this.monogram,
    required this.memberCount,
    required this.roleLabel,
    this.homeVenueId,
    this.homeVenueName,
  });
  final String id, name, monogram, roleLabel;
  final int memberCount;
  final String? homeVenueId, homeVenueName;
  factory ManagedClub.fromJson(Map<String, dynamic> j) {
    final hv = j['home_venue'];
    return ManagedClub(
      id: j['club_id'] as String,
      name: (j['name'] as String?) ?? '',
      monogram: (j['monogram'] as String?) ?? '',
      memberCount: _int(j['member_count']) ?? 0,
      roleLabel: (j['role_label'] as String?) ?? '',
      homeVenueId: hv is Map ? _str(hv['id']) : null,
      homeVenueName: hv is Map ? _str(hv['name']) : null,
    );
  }
}

/// Body of POST /clubs/{id}/sessions.
class SessionCreateInput {
  const SessionCreateInput({
    required this.title,
    required this.venueId,
    required this.courtIds,
    required this.start,
    required this.end,
    this.capacity = 8,
    this.audience = 'club_members',
    this.eloMin,
    this.eloMax,
    this.allowWaitlist = true,
    this.cancelFreeHours,
    this.fundSubsidy = 0,
    this.rankedDefault = true,
    this.shuttleType,
    this.notes,
    this.rrule,
    this.expenses = const [],
  });
  final String title, venueId;
  final List<String> courtIds;
  final DateTime start, end;
  final int capacity;
  final String audience;
  final int? eloMin, eloMax, cancelFreeHours;
  final bool allowWaitlist, rankedDefault;
  final int fundSubsidy;
  final String? shuttleType, notes, rrule;
  final List<ExpenseLine> expenses;

  Map<String, dynamic> toJson() => {
    'title': title,
    'venue_id': venueId,
    'court_ids': courtIds,
    'start_at': start.toUtc().toIso8601String(),
    'end_at': end.toUtc().toIso8601String(),
    'capacity': capacity,
    'audience': audience,
    'elo_min': ?eloMin,
    'elo_max': ?eloMax,
    'allow_waitlist': allowWaitlist,
    'cancel_free_hours': ?cancelFreeHours,
    'fund_subsidy': fundSubsidy,
    'ranked_default': rankedDefault,
    'shuttle_type': ?shuttleType,
    'notes': ?notes,
    'rrule': ?rrule,
    'expenses': [for (final e in expenses) e.toJson()],
  };
}
