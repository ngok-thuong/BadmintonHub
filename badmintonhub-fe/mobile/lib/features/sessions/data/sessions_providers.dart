// Riverpod providers for the sessions area. Signed in → backend (session_api.dart); signed out → CANON mock mapped
// into the same DTOs so the prototype keeps rendering by URL without an account.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/format.dart';
import '../../../core/mock/canon.dart';
import '../../auth/data/auth_providers.dart' show authControllerProvider;
import 'api_error.dart';
import 'session_api.dart';
import 'session_models.dart';
import 'sessions_mock.dart';

Duration? noRetry(int _, Object _) => null;

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// "Today" for the calendar: CANON's 19/11/2026 in the prototype, the real date when signed in.
final sessionsTodayProvider = Provider<DateTime>((ref) => ref.watch(signedInProvider) ? dayOf(DateTime.now()) : Canon.today);

// ───────────────────────── Mock → DTO ─────────────────────────

const mockVenue = VenueBrief(id: 'tan-phong', name: 'Sân Cầu Lông Tân Phong', address: '12 Nguyễn Thị Thập, Q7, TP.HCM', districtCode: 'Q7');

Registration _mockReg(Player p, int slot, {bool checkedIn = false}) => Registration(
  id: 'reg-${p.id}',
  sessionId: Canon.tonight.id,
  userId: p.id,
  fullName: p.name,
  status: checkedIn ? RegStatus.checkedIn : RegStatus.registered,
  slotNo: slot,
  rating: p.elo,
  me: p.isMe,
  star: p.role == ClubRole.chairman,
  roleLabel: p.role != ClubRole.member ? p.role.label : null,
  initialsOverride: p.initials,
  tintOverride: p.tint,
);

List<Registration> mockTonightRoster() => [
  for (final (i, r) in [for (final id in Canon.tonight.registered) RosterEntry(Canon.byId(id), checkedIn: id == 'MH')].indexed)
    _mockReg(r.player, i + 1, checkedIn: r.checkedIn),
];

SessionDto mockTonightSession() {
  final t = Canon.tonight;
  final roster = mockTonightRoster();
  return SessionDto(
    id: t.id,
    clubId: Canon.smashers.id,
    clubName: Canon.smashers.name,
    title: t.title,
    venue: mockVenue,
    courts: const [
      CourtBrief(id: 'c3', name: 'Sân 3'),
      CourtBrief(id: 'c4', name: 'Sân 4'),
    ],
    start: t.start,
    end: t.end,
    capacity: t.capacity,
    audience: 'members_and_guests',
    eloMin: 1250,
    eloMax: 1650,
    shuttleType: t.shuttle,
    fundSubsidy: t.subsidy,
    cancelFreeUntil: t.start.subtract(const Duration(hours: 4)),
    registeredCount: roster.length,
    checkedInCount: roster.where((r) => r.checkedIn).length,
    slotsLeft: t.capacity - roster.length,
    expensesTotal: t.totalCost,
    estFeePerHead: t.feePerPerson(t.capacity),
    myRegistration: roster.firstWhere((r) => r.me),
    expenses: [
      ExpenseLine(category: 'court', label: 'Tiền sân', amount: t.costCourt),
      ExpenseLine(category: 'shuttle', label: 'Cầu ${t.shuttle}', amount: t.costShuttle),
      ExpenseLine(category: 'water', label: 'Nước uống', amount: t.costWater),
    ],
    createdBy: 'MH',
  );
}

SettlementPreview mockTonightPreview() {
  final t = Canon.tonight;
  final s = mockTonightSession();
  return SettlementPreview(
    total: t.totalCost,
    subsidy: t.subsidy,
    net: t.totalCost - t.subsidy,
    costSplit: 'equal_checked_in',
    basis: 'capacity_estimate',
    estimated: true,
    chargeableCount: t.capacity,
    perHead: t.feePerPerson(t.capacity),
    items: s.expenses,
  );
}

// ───────────────────────── Calendar ─────────────────────────

typedef DayRange = ({DateTime from, DateTime to});

String _venueLabel(SessionDto s) {
  final v = s.venue?.shortName ?? '';
  final c = s.courtNumbers;
  return c.isEmpty ? v : '$v · sân ${c.toLowerCase()}';
}

/// API session → calendar card model.
CalSession calSessionOf(SessionDto s, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final mine = s.myRegistration;
  final CalKind kind;
  if (s.end.isBefore(n) || s.isCancelled) {
    kind = CalKind.past;
  } else if (mine != null && mine.holdsSlot) {
    kind = CalKind.mine;
  } else if (s.isFull) {
    kind = CalKind.full;
  } else if (s.audience == 'public' && mine == null) {
    kind = CalKind.open;
  } else {
    kind = s.clubId != null ? CalKind.club : CalKind.other;
  }
  return CalSession(
    kind: kind,
    club: s.clubName ?? '',
    title: s.title,
    time: fmtTimeRange(s.start, s.end),
    venue: _venueLabel(s),
    addr: s.venue?.address ?? '',
    dist: '',
    filled: s.registeredCount,
    cap: s.capacity,
    wait: s.waitlistCount,
    fee: s.feeEstimate,
    elo: s.hasElo ? '${s.eloMin != null ? fmtElo(s.eloMin!) : '…'} – ${s.eloMax != null ? fmtElo(s.eloMax!) : '…'}' : null,
    id: s.id,
    venueId: s.venue?.id,
    slotNo: mine?.slotNo,
    clubId: s.clubId,
    clubFlag: s.clubId != null && s.audience != 'public',
    waitlisted: mine?.status == RegStatus.waitlisted,
    live: true,
  );
}

/// Sessions per local day in [range] (inclusive).
final calendarProvider = FutureProvider.family<Map<DateTime, List<CalSession>>, DayRange>((ref, range) async {
  final from = dayOf(range.from), to = dayOf(range.to);
  if (!ref.watch(signedInProvider)) {
    return {for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) d: sessionsOn(d)};
  }
  final list = await ref.watch(sessionRepositoryProvider).mySessions(from: from, to: to);
  final out = <DateTime, List<CalSession>>{};
  for (final s in list) {
    out.putIfAbsent(dayOf(s.start), () => []).add(calSessionOf(s));
  }
  return out;
}, retry: noRetry);

// ───────────────────────── Session detail ─────────────────────────

class SessionDetailData {
  const SessionDetailData({required this.session, required this.roster, this.mock = false});
  final SessionDto session;
  final List<Registration> roster;
  final bool mock;

  List<Registration> get slots => [...roster.where((r) => r.holdsSlot)]..sort((a, b) => (a.slotNo ?? 99).compareTo(b.slotNo ?? 99));
  List<Registration> get waitlist =>
      [...roster.where((r) => r.status == RegStatus.waitlisted)]..sort((a, b) => (a.waitlistPos ?? 99).compareTo(b.waitlistPos ?? 99));
  List<Registration> get pending => roster.where((r) => r.status == RegStatus.pendingApproval).toList();
  Registration? get mine => session.myRegistration;
  int get checkedIn => roster.where((r) => r.checkedIn).length;

  SessionDetailData copyWith({SessionDto? session, List<Registration>? roster}) =>
      SessionDetailData(session: session ?? this.session, roster: roster ?? this.roster, mock: mock);
}

/// Outcome of "Đăng ký": a slot, the waitlist (server-side when full, BR-05-13) or pending approval.
class RegisterOutcome {
  const RegisterOutcome(this.registration);
  final Registration registration;
  bool get waitlisted => registration.status == RegStatus.waitlisted;
  bool get pending => registration.status == RegStatus.pendingApproval;
}

class SessionDetailController extends AsyncNotifier<SessionDetailData> {
  SessionDetailController(this.id);
  final String id;

  /// Reused when a register call failed on the network, so a retry can't double-book (Idempotency-Key).
  String? _pendingKey;

  SessionRepository get _repo => ref.read(sessionRepositoryProvider);

  @override
  Future<SessionDetailData> build() async {
    if (!ref.watch(signedInProvider)) return SessionDetailData(session: mockTonightSession(), roster: mockTonightRoster(), mock: true);
    return _load();
  }

  Future<SessionDetailData> _load() async {
    final repo = ref.read(sessionRepositoryProvider);
    final s = await repo.get(id);
    List<Registration> roster;
    try {
      roster = await repo.registrations(id);
    } on ApiError catch (e) {
      if (e.isNetwork) rethrow;
      roster = [?s.myRegistration]; // not allowed to see the roster (guest) → just me
    }
    return SessionDetailData(session: s, roster: roster);
  }

  Future<void> refresh() async {
    final prev = state.value;
    try {
      state = AsyncData(await _load());
    } catch (e, st) {
      state = prev != null ? AsyncData(prev) : AsyncError(e, st);
      if (prev != null) rethrow;
    }
  }

  /// Registers me. Throws [ApiError] (SESSION_FULL, WAITLIST_FULL, REGISTRATION_CLOSED, ELO_OUT_OF_RANGE, MEMBER_RESTRICTED…).
  Future<RegisterOutcome> register() async {
    final cur = state.requireValue;
    if (cur.mock) {
      final me = Canon.me;
      final r = _mockReg(me, cur.slots.length + 1);
      state = AsyncData(cur.copyWith(session: cur.session.withMine(r, registeredDelta: 1), roster: [...cur.roster, r]));
      return RegisterOutcome(r);
    }
    final key = _pendingKey ??= const Uuid().v4();
    try {
      final r = await _repo.register(id, idempotencyKey: key);
      _pendingKey = null;
      final mine = r.copyWith(me: true);
      state = AsyncData(
        cur.copyWith(
          session: cur.session.withMine(mine, registeredDelta: mine.holdsSlot ? 1 : 0, waitlistDelta: mine.status == RegStatus.waitlisted ? 1 : 0),
          roster: [...cur.roster.where((x) => x.id != r.id), mine],
        ),
      );
      _refreshQuietly();
      return RegisterOutcome(mine);
    } on ApiError catch (e) {
      if (!e.isNetwork) _pendingKey = null;
      rethrow;
    }
  }

  /// Cancels my registration (free before `cancel_free_until`, BR-05-15). Returns whether the fee is waived.
  Future<bool> cancelMine() async {
    final cur = state.requireValue;
    final mine = cur.mine;
    if (cur.mock) {
      state = AsyncData(cur.copyWith(session: cur.session.withMine(null, registeredDelta: -1), roster: cur.roster.where((r) => !r.me).toList()));
      return true;
    }
    final r = await _repo.cancelMine(id);
    state = AsyncData(
      cur.copyWith(
        session: cur.session.withMine(null, registeredDelta: (mine?.holdsSlot ?? false) ? -1 : 0, waitlistDelta: mine?.status == RegStatus.waitlisted ? -1 : 0),
        roster: cur.roster.where((x) => x.id != r.id).toList(),
      ),
    );
    _refreshQuietly();
    return r.cancelFeeWaived;
  }

  /// Organiser cancels the whole session (UC-05-04, `session.cancel`). Throws [ApiError] (SESSION_LOCKED…).
  Future<void> cancelSession(String reason) async {
    final cur = state.requireValue;
    if (cur.mock) return;
    final s = await _repo.cancel(id, reason);
    state = AsyncData(cur.copyWith(session: s));
    _refreshQuietly();
  }

  /// Self check-in (`manual` until device QR/geo lands). Returns true if I was already checked in.
  Future<bool> checkIn({String method = 'manual', String? token}) async {
    final cur = state.requireValue;
    Registration updated;
    var already = false;
    if (cur.mock) {
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final me = cur.mine!;
      already = me.checkedIn;
      updated = me.copyWith(status: RegStatus.checkedIn, checkedInAt: DateTime.now());
    } else {
      final res = await _repo.checkIn(id, method: method, token: token);
      already = res.already;
      updated = res.registration.copyWith(me: true);
    }
    final cs = state.requireValue;
    state = AsyncData(
      cs.copyWith(
        session: cs.session.withMine(updated, checkedInDelta: already ? 0 : 1),
        roster: [for (final r in cs.roster) r.id == updated.id || r.me ? updated : r],
      ),
    );
    return already;
  }

  /// Reconciles the optimistic state with the server and refreshes list views showing this session.
  void _refreshQuietly() {
    ref.invalidate(calendarProvider);
    ref.invalidate(nextSessionProvider);
    ref.invalidate(openSessionsLiveProvider);
    Future<void>(() async {
      try {
        final fresh = await _load();
        if (ref.mounted) state = AsyncData(fresh);
      } catch (_) {
        // keep the optimistic state; the next pull-to-refresh / retry reconciles
      }
    });
  }
}

/// The signed-in user's id (null signed out): "is this my session" checks on the detail screen.
final sessionMeIdProvider = Provider<String?>((ref) => ref.watch(signedInProvider) ? ref.watch(authControllerProvider.select((s) => s.user?.id)) : null);

final sessionDetailProvider = AsyncNotifierProvider.family<SessionDetailController, SessionDetailData, String>(SessionDetailController.new, retry: noRetry);

/// GET /sessions/{id}/settlement/preview — cost transparency card (ERD §12).
final sessionCostProvider = FutureProvider.family<SettlementPreview, String>((ref, id) async {
  if (!ref.watch(signedInProvider)) return mockTonightPreview();
  return ref.watch(sessionRepositoryProvider).settlementPreview(id);
}, retry: noRetry);

// ───────────────────────── Invite (organiser) ─────────────────────────

class SessionInviteData {
  const SessionInviteData({required this.session, required this.invite, required this.roster});
  final SessionDto session;
  final InviteDto invite;
  final List<Registration> roster;

  SessionInviteData withInvite(InviteDto i) => SessionInviteData(session: session, invite: i, roster: roster);
}

/// Live invite for the organiser screen (GET /sessions/{id} + /invite + /registrations); null in the prototype
/// (the screen then uses inviteDatesProvider).
class SessionInviteController extends AsyncNotifier<SessionInviteData?> {
  SessionInviteController(this.id);
  final String id;

  SessionRepository get _repo => ref.read(sessionRepositoryProvider);

  @override
  Future<SessionInviteData?> build() async {
    if (!ref.watch(signedInProvider)) return null;
    final repo = ref.watch(sessionRepositoryProvider);
    final results = await Future.wait<Object>([repo.get(id), repo.sessionInvite(id)]);
    List<Registration> roster;
    try {
      roster = await repo.registrations(id);
    } on ApiError catch (e) {
      if (e.isNetwork) rethrow;
      roster = const [];
    }
    return SessionInviteData(session: results[0] as SessionDto, invite: results[1] as InviteDto, roster: roster);
  }

  /// POST /invites/{id}:regenerate — revokes the old code (BR-10-06).
  Future<InviteDto> regenerate() async {
    final cur = state.requireValue!;
    final inv = await _repo.regenerateInvite(cur.invite.id);
    state = AsyncData(cur.withInvite(inv));
    return inv;
  }

  /// PATCH /invites/{id} — session-code settings write through to the session (BR-10-09).
  Future<InviteDto> updateSettings(Map<String, dynamic> body) async {
    final cur = state.requireValue!;
    final inv = await _repo.patchInvite(cur.invite.id, body);
    state = AsyncData(cur.withInvite(inv));
    ref.invalidate(sessionDetailProvider(id));
    return inv;
  }
}

final sessionInviteProvider = AsyncNotifierProvider.family<SessionInviteController, SessionInviteData?, String>(SessionInviteController.new, retry: noRetry);

/// POST /clubs/{id}/sessions, then refresh list views.
final sessionCreatorProvider = Provider<Future<SessionDto> Function(String clubId, SessionCreateInput input)>((ref) {
  return (clubId, input) async {
    final s = await ref.read(sessionRepositoryProvider).create(clubId, input);
    ref.invalidate(calendarProvider);
    ref.invalidate(nextSessionProvider);
    return s;
  };
});

// ───────────────────────── Home / explore ─────────────────────────

class NextSession {
  const NextSession({required this.session, required this.roster});
  final SessionDto session;
  final List<Registration> roster;
}

/// Next upcoming session I hold a slot in (or wait for) — home hero. Null → empty state.
final nextSessionProvider = FutureProvider<NextSession?>((ref) async {
  if (!ref.watch(signedInProvider)) return NextSession(session: mockTonightSession(), roster: mockTonightRoster());
  final repo = ref.watch(sessionRepositoryProvider);
  final now = DateTime.now();
  final list = await repo.mySessions(from: dayOf(now), to: dayOf(now).add(const Duration(days: 30)), filter: 'registered');
  final upcoming = list.where((s) => s.end.isAfter(now) && !s.isCancelled && s.myRegistration != null).toList()..sort((a, b) => a.start.compareTo(b.start));
  if (upcoming.isEmpty) return null;
  final s = upcoming.firstWhere((s) => s.myRegistration!.holdsSlot, orElse: () => upcoming.first);
  List<Registration> roster;
  try {
    roster = await repo.registrations(s.id);
  } on ApiError {
    roster = [?s.myRegistration];
  }
  return NextSession(session: s, roster: roster);
}, retry: noRetry);

/// Open sessions with free slots in my Elo range (explore "Kèo mở"); null in the prototype (mock cards).
final openSessionsLiveProvider = FutureProvider<List<SessionDto>?>((ref) async {
  if (!ref.watch(signedInProvider)) return null;
  final now = DateTime.now();
  final list = await ref.watch(sessionRepositoryProvider).mySessions(from: dayOf(now), to: dayOf(now).add(const Duration(days: 13)), filter: 'available');
  return list.where((s) => s.start.isAfter(now) && s.myRegistration == null).toList()..sort((a, b) => a.start.compareTo(b.start));
}, retry: noRetry);

// ───────────────────────── Create ─────────────────────────

/// Clubs I can create sessions for (chairman / pro committee).
final managedClubsProvider = FutureProvider<List<ManagedClub>?>((ref) async {
  if (!ref.watch(signedInProvider)) return null;
  return ref.watch(sessionRepositoryProvider).managedClubs();
}, retry: noRetry);

// ───────────────────────── Card actions ─────────────────────────

/// Register / cancel from list cards (calendar, explore); refreshes every view of the session afterwards.
class SessionActions {
  SessionActions(this._ref);
  final Ref _ref;

  SessionRepository get _repo => _ref.read(sessionRepositoryProvider);

  Future<RegisterOutcome> register(String id) async {
    final r = await _repo.register(id);
    invalidate(id);
    return RegisterOutcome(r);
  }

  Future<bool> cancelMine(String id) async {
    final r = await _repo.cancelMine(id);
    invalidate(id);
    return r.cancelFeeWaived;
  }

  void invalidate([String? id]) {
    _ref.invalidate(calendarProvider);
    _ref.invalidate(nextSessionProvider);
    _ref.invalidate(openSessionsLiveProvider);
    if (id != null) _ref.invalidate(sessionDetailProvider(id));
  }
}

final sessionActionsProvider = Provider<SessionActions>(SessionActions.new);
