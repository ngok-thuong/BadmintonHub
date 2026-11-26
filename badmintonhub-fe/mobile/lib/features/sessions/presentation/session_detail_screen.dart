// Port of prototype/pages/sessions/session-detail.html (route /sessions/:id).
// Hero + countdown, slot grid with check-in ticks, QR invite CTA, roster / waitlist, venue map,
// transparent cost split (ERD §12), organiser entry to match setup, status dock with register / check-in / cancel.
// Data: sessionDetailProvider (GET /sessions/{id} + /registrations) and sessionCostProvider (settlement preview);
// CANON mock when signed out.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../matches/presentation/widgets/session_matches.dart';
import '../../wallet/presentation/widgets/fund_sheets.dart' show showReasonSheet;
import '../../wallet/presentation/widgets/session_settle.dart';
import '../data/api_error.dart';
import '../data/session_models.dart';
import '../data/sessions_providers.dart';
import 'widgets/async_states.dart';
import 'widgets/session_widgets.dart';

/// "15:30 hôm nay" / "15:30 21/11".
String deadlineLabel(AppLocalizations l, DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return dayOf(t) == dayOf(n) ? l.sessionTimeToday(fmtTime(t)) : '${fmtTime(t)} ${fmtDate(t)}';
}

class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  bool _checking = false, _busy = false;
  String _roster = 'reg';
  Timer? _tick;
  DateTime? _start, _end;
  // Raw countdown: 'hh:mm:ss' before start, or the sentinels 'live' / 'ended' (rendered via l10n in build).
  String _countdown = '';
  final _scroll = ScrollController();

  SessionDetailController get _ctl => ref.read(sessionDetailProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _updateCountdown() {
    final s = _start, e = _end;
    if (s == null || e == null) return;
    final now = DateTime.now();
    String l;
    if (now.isBefore(s)) {
      final x = s.difference(now).inSeconds;
      String p(int n) => n.toString().padLeft(2, '0');
      l = x >= 86400 ? 'd${x ~/ 86400}' : '${p(x ~/ 3600)}:${p(x % 3600 ~/ 60)}:${p(x % 60)}';
    } else if (now.isBefore(e)) {
      l = 'live';
    } else {
      l = 'ended';
    }
    if (mounted && l != _countdown) setState(() => _countdown = l);
  }

  Future<void> _checkIn(SessionDetailData d) async {
    final l = context.l10n;
    if (d.mine?.checkedIn ?? false) return showRallyToast(context, l.sessionDetailAlreadyCheckedIn, icon: Symbols.where_to_vote_rounded);
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final already = await _ctl.checkIn();
      if (!mounted) return;
      if (already) return showRallyToast(context, l.sessionDetailAlreadyCheckedIn, icon: Symbols.where_to_vote_rounded);
      showConfetti(context, count: 70);
      showRallyToast(context, d.mock ? l.sessionDetailCheckInSuccess : l.sessionCheckInDone, icon: Symbols.where_to_vote_rounded);
    } on ApiException catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _register() async {
    final l = context.l10n;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await _ctl.register();
      if (!mounted) return;
      if (r.waitlisted) {
        showRallyToast(context, l.sessionWaitlistedToast(r.registration.waitlistPos ?? 1), icon: Symbols.queue_rounded);
      } else if (r.pending) {
        showRallyToast(context, l.sessionRegisterPendingToast, icon: Symbols.hourglass_top_rounded);
      } else {
        showConfetti(context);
        showRallyToast(context, l.sessionRegisteredToast(r.registration.slotNo ?? 0), icon: Symbols.confirmation_number_rounded);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'SESSION_FULL' && e.details['waitlist_available'] == true) {
        _offerWaitlist(e.message);
      } else {
        showRallyToast(context, e.message, icon: Symbols.error_rounded);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _offerWaitlist(String message) {
    final l = context.l10n;
    showRallySheet<void>(
      context,
      title: l.sessionFullTitle,
      child: Builder(
        builder: (ctx) => Column(
          children: [
            const IconTile(icon: Symbols.hourglass_top_rounded, bg: AppColors.gold100, fg: AppColors.goldText, size: 56),
            const SizedBox(height: 10),
            Text(message, style: AppText.small.copyWith(fontSize: 13, height: 1.45), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(l.sessionFullWaitlistHint, style: AppText.small, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: RallyButton(label: l.sessionJoinLater, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RallyButton(
                    label: l.sessionDetailJoinWaitlist,
                    icon: Symbols.queue_rounded,
                    variant: ButtonVariant.ink,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _register();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _cancel(SessionDetailData d) {
    final l = context.l10n;
    final mine = d.mine;
    final slot = '${mine?.slotNo ?? 4}';
    final waiting = mine?.status == RegStatus.waitlisted;
    final freeUntil = d.session.cancelFreeUntil;
    final free = d.mock || freeUntil == null || DateTime.now().isBefore(freeUntil) || waiting;
    showRallySheet<void>(
      context,
      title: waiting ? l.sessionLeaveWaitlistTitle : l.sessionDetailCancelTitle(slot),
      child: Builder(
        builder: (ctx) => Column(
          children: [
            const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600, size: 56),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                style: AppText.small.copyWith(fontSize: 13, height: 1.45),
                children: d.mock
                    ? [
                        TextSpan(text: l.sessionDetailCancelBodyPrefix),
                        TextSpan(text: l.sessionDetailCancelBodyFree, style: AppText.smallStrong.copyWith(fontSize: 13)),
                        TextSpan(text: l.sessionDetailCancelBodySuffix),
                      ]
                    : [
                        TextSpan(
                          text: free
                              ? l.sessionCancelBodyFreePrefix(freeUntil != null ? deadlineLabel(l, freeUntil) : '—')
                              : l.sessionCancelBodyLatePrefix(deadlineLabel(l, freeUntil)),
                        ),
                        TextSpan(text: free ? l.sessionDetailCancelBodyFree : l.sessionCancelBodyLate, style: AppText.smallStrong.copyWith(fontSize: 13)),
                        TextSpan(text: l.sessionCancelBodySuffix),
                      ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: RallyButton(label: l.sessionDetailKeepSpot, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RallyButton(
                    label: l.sessionDetailConfirmCancel,
                    variant: ButtonVariant.danger,
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      if (d.mock) {
                        showRallyToast(context, l.sessionDetailCancelled(slot), icon: Symbols.event_busy_rounded);
                        context.go('/sessions');
                        return;
                      }
                      try {
                        final waived = await _ctl.cancelMine();
                        if (mounted) showRallyToast(context, waived ? l.sessionCancelledFree : l.sessionCancelledLate, icon: Symbols.event_busy_rounded);
                      } on ApiException catch (e) {
                        if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "⋯" when signed in: the invite page, and for the organiser "Huỷ buổi" (POST /sessions/{id}/cancel, UC-05-04).
  /// Editing a session (PATCH) has no screen yet, so it says "sắp ra mắt".
  void _options(SessionDetailData d) {
    final l = context.l10n;
    final s = d.session;
    final mine = s.createdBy != null && s.createdBy == ref.read(sessionMeIdProvider);
    final cancellable = mine && const {'draft', 'open', 'full', 'closed'}.contains(s.status);
    showRallySheet<void>(
      context,
      title: l.sessionDetailTitle,
      child: Builder(
        builder: (ctx) => Column(
          children: [
            RallyListRow(
              divider: false,
              leading: const IconTile(icon: Symbols.qr_code_2_rounded, bg: AppColors.court100, fg: AppColors.court600),
              title: l.sessionOptionsInvite,
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/sessions/${widget.id}/invite');
              },
            ),
            if (mine)
              RallyListRow(
                key: const Key('session_option_edit'),
                leading: const IconTile(icon: Symbols.edit_rounded, bg: AppColors.ink100, fg: AppColors.ink900),
                title: l.sessionDetailEditSession,
                subtitle: l.sessionOptionsEditSoon,
                onTap: () {
                  Navigator.of(ctx).pop();
                  comingSoon(context, l.sessionDetailEditSession);
                },
              ),
            if (cancellable)
              RallyListRow(
                key: const Key('session_option_cancel'),
                leading: const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
                title: l.sessionOptionsCancelSession,
                subtitle: l.sessionOptionsCancelSessionSub,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _cancelSession();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelSession() async {
    final l = context.l10n;
    final reason = await showReasonSheet(
      context,
      title: l.sessionOptionsCancelSession,
      subtitle: l.sessionOptionsCancelSessionBody,
      hint: l.sessionOptionsCancelReasonHint,
      confirm: l.sessionOptionsCancelSession,
    );
    if (reason == null || !mounted) return;
    try {
      await _ctl.cancelSession(reason);
      if (mounted) showRallyToast(context, l.sessionOptionsCancelledToast, icon: Symbols.event_busy_rounded);
    } on ApiException catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(sessionDetailProvider(widget.id));
    final d = async.value;
    PreferredSizeWidget bar({String? kicker}) => RallyAppBar(
      kicker: kicker,
      title: l.sessionDetailTitle,
      showBack: true,
      onBack: () => context.canPop() ? context.pop() : context.go('/sessions'),
      actions: [
        RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: l.commonShare, onPressed: () => context.push('/sessions/${widget.id}/invite')),
        RallyIconButton(
          key: const Key('session_options'),
          icon: Symbols.more_vert_rounded,
          tooltip: l.commonOptions,
          onPressed: () => d == null || d.mock ? comingSoon(context, l.sessionDetailEditSession) : _options(d),
        ),
      ],
    );
    if (d == null) {
      return Scaffold(
        appBar: bar(),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (async.hasError)
              SessionsError(error: async.error!, onRetry: () => ref.invalidate(sessionDetailProvider(widget.id)))
            else
              const SessionsLoading(cards: 3),
          ],
        ),
      );
    }
    final session = d.session;
    if (d.mock) {
      // The prototype counts down to "tonight" on whatever day it is opened.
      final n = DateTime.now();
      _start = DateTime(n.year, n.month, n.day, session.start.hour, session.start.minute);
      _end = DateTime(n.year, n.month, n.day, session.end.hour, session.end.minute);
    } else {
      _start = session.start;
      _end = session.end;
    }
    if (_countdown.isEmpty) _updateCountdown();
    final countdown = switch (_countdown) {
      'live' => l.sessionDetailLive,
      'ended' => l.sessionDetailEnded,
      final t when t.startsWith('d') => l.sessionCountdownDays(int.parse(t.substring(1))),
      final t => l.sessionDetailCountdown(t),
    };
    final creator = d.roster.where((r) => r.userId != null && r.userId == session.createdBy).firstOrNull;
    final sections = <Widget>[
      _Hero(session: session, countdown: countdown, creator: creator, mock: d.mock),
      _Slots(data: d),
      _QrCta(data: d),
      _Roster(data: d, tab: _roster, onTab: (v) => setState(() => _roster = v)),
      if (session.venue != null) _Venue(venue: session.venue!, mock: d.mock),
      _CostSection(id: widget.id, data: d),
      if (SessionSettleCard.visible(ref, clubId: session.clubId, status: session.status, mock: d.mock))
        SessionSettleCard(
          sessionId: widget.id,
          clubId: session.clubId!,
          status: session.status,
          version: session.version,
          preview: ref.watch(sessionCostProvider(widget.id)).value,
          onSettled: () {
            unawaited(_ctl.refresh().catchError((_) {}));
            ref.invalidate(sessionCostProvider(widget.id));
          },
        ),
      RallyCard(
        // F06: match setup loads the bench / pairing from the API when signed in (match_setup_screen.dart).
        onTap: () => context.push('/sessions/${widget.id}/matches/new'),
        child: Row(
          children: [
            const IconTile(icon: Symbols.shuffle_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.sessionDetailPairing, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                  Text(l.sessionDetailPairingHint, style: AppText.small),
                ],
              ),
            ),
            const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
          ],
        ),
      ),
      // T-8: the session's matches (live / waiting for confirmation / disputed …), signed in only.
      if (!d.mock) SessionMatchesCard(sessionId: widget.id),
      RallyCard(
        tone: CardTone.flat,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: l.sessionDetailRules, icon: Symbols.rule_rounded),
            InfoLine(
              icon: Symbols.sports_rounded,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: l.sessionDetailRuleWarmUpPrefix),
                    TextSpan(
                      text: fmtTime(session.start.subtract(const Duration(minutes: 10))),
                      style: AppText.num(12.5, color: AppColors.ink900),
                    ),
                    TextSpan(text: l.sessionDetailRuleWarmUpSuffix),
                  ],
                ),
              ),
            ),
            if (session.shuttleType != null)
              InfoLine(
                icon: Symbols.sports_tennis_rounded,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: l.sessionDetailRuleShuttlePrefix),
                      TextSpan(
                        text: session.shuttleType,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: l.sessionDetailRuleShuttleSuffix),
                    ],
                  ),
                ),
              ),
            if (!d.mock && (session.notes?.trim().isNotEmpty ?? false))
              InfoLine(icon: Symbols.sticky_note_2_rounded, child: Text(session.notes!.trim()))
            else
              InfoLine(
                icon: Symbols.steps_rounded,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: l.sessionDetailRuleShoesPrefix),
                      const TextSpan(
                        text: 'non-marking',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: l.sessionDetailRuleShoesSuffix),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
    // In the iOS shell the nav bar is extendBody → its height arrives here as bottom padding.
    final safeB = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: bar(kicker: session.clubName),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () async {
              if (d.mock) return;
              try {
                await _ctl.refresh();
              } on ApiException catch (e) {
                if (context.mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
              }
              ref.invalidate(sessionCostProvider(widget.id));
            },
            child: ListView.separated(
              controller: _scroll,
              // .app-main bottom padding (nav + 24) + the sticky dock (~68 + 8).
              padding: EdgeInsets.fromLTRB(16, 8, 16, safeB + 24 + 76),
              itemCount: sections.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sectionGap),
              itemBuilder: (_, i) => sections[i]
                  .animate(delay: AppMotion.stagger * (i < 4 ? i : 0))
                  .fadeIn(duration: 600.ms, curve: AppMotion.easeOut)
                  .moveY(begin: 14, end: 0, duration: 700.ms, curve: AppMotion.easeOut),
            ),
          ),
          // .dock { position: sticky; bottom: nav + 8px } — drags on it still scroll the page.
          Positioned(
            left: 16,
            right: 16,
            bottom: safeB + 8,
            child: DragToScroll(
              controller: _scroll,
              child: _Dock(data: d, checking: _checking, busy: _busy, onCancel: () => _cancel(d), onCheckIn: () => _checkIn(d), onRegister: _register),
            ),
          ),
        ],
      ),
    );
  }
}

String _eloRange(SessionDto s) => '${s.eloMin != null ? fmtElo(s.eloMin!) : '…'} – ${s.eloMax != null ? fmtElo(s.eloMax!) : '…'}';

class _Hero extends StatelessWidget {
  const _Hero({required this.session, required this.countdown, required this.creator, required this.mock});
  final SessionDto session;
  final String countdown;
  final Registration? creator;
  final bool mock;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final statusLabel = switch (session.status) {
      'full' => l.sessionStatusFull,
      'closed' => l.sessionStatusClosed,
      'ongoing' => l.sessionDetailLive,
      'finished' || 'settled' => l.sessionDetailEnded,
      'cancelled' => l.sessionStatusCancelled,
      _ => l.sessionDetailOpenRegistration,
    };
    final name = mock ? 'Minh Hoàng' : creator?.name;
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RallyChip(
                  label: statusLabel,
                  tone: session.isCancelled ? ChipTone.coral : ChipTone.stripe,
                  leading: session.status == 'open' ? LiveDot(color: AppColors.ink900, size: 8) : null,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GlassNumChip(label: countdown, icon: Symbols.schedule_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(session.title, style: AppText.h1.copyWith(color: Colors.white)),
            if (name != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: FittedBox(
                      child: RallyAvatar(initials: mock ? 'MH' : creator!.initials, tint: mock ? 0 : creator!.tint, size: AvatarSize.sm),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        style: AppText.small.copyWith(color: Colors.white70, fontSize: 12.5, height: 1.5),
                        children: [
                          TextSpan(text: l.sessionDetailCreatedBy),
                          TextSpan(
                            text: name,
                            style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 12.5),
                          ),
                          if (mock) TextSpan(text: l.sessionDetailChairmanSuffix),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GlassInfo(
                    label: l.sessionDetailTime,
                    value: '${fmtWeekday(session.start)}, ${fmtDate(session.start)}',
                    sub: fmtTimeRange(session.start, session.end),
                    subLime: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GlassInfo(
                    label: l.sessionDetailCourt,
                    value: session.courts.isEmpty ? (session.venue?.shortName ?? '—') : l.sessionDetailCourts(session.courtNumbers),
                    sub: session.shuttleType != null ? l.sessionDetailShuttle(session.shuttleType!) : session.venue?.shortName,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GlassInfo(
                    label: l.sessionDetailMatch,
                    value: session.rankedDefault ? l.sessionDetailRanked : l.sessionUnranked,
                    sub: 'K = 32',
                    subNum: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GlassInfo(
                    label: l.sessionDetailGuests,
                    value: session.audience == 'club_members'
                        ? l.sessionAudienceMembersOnly
                        : (session.hasElo ? 'Elo ${_eloRange(session)}' : l.sessionGuestsAnyElo),
                    sub: session.audience == 'club_members' ? l.sessionAudienceNoGuests : l.sessionDetailRegistrationOpen,
                  ),
                ),
              ],
            ),
            if (session.isCancelled && (session.cancelReason?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 12),
              GlassPanel(
                child: Text(l.sessionCancelledReason(session.cancelReason!), style: AppText.small.copyWith(color: Colors.white70)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Slots extends StatelessWidget {
  const _Slots({required this.data});
  final SessionDetailData data;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cap = data.session.capacity;
    final regs = data.slots;
    final bySlot = {for (final r in regs) r.slotNo ?? 0: r};
    // Registrations without a slot number (shouldn't happen) fill the first free tiles.
    final loose = regs.where((r) => r.slotNo == null || r.slotNo! > cap).toList();
    final tiles = <Widget>[];
    for (var k = 1; k <= cap; k++) {
      final r = bySlot[k] ?? (loose.isNotEmpty ? loose.removeAt(0) : null);
      if (r == null) {
        tiles.add(EmptySlotTile(no: k, label: l.sessionDetailInviteFriend, onTap: () => context.push('/sessions/${data.session.id}/invite')));
        continue;
      }
      tiles.add(
        SlotTile(
          no: k,
          initials: r.initials,
          name: r.me ? l.sessionDetailYou : r.shortName,
          elo: r.rating ?? 0,
          tint: r.tint,
          me: r.me,
          checkedIn: r.checkedIn,
          star: r.star,
          onTap: () => showRallyToast(
            context,
            '${r.name} · ${r.tier}${r.rating != null ? ' · ${fmtElo(r.rating!)} Elo' : ''}${r.checkedIn ? l.sessionDetailCheckedInSuffix : ''}',
            icon: Symbols.person_rounded,
          ),
        ),
      );
    }
    return RallyHeroCard(
      // .card-dark !p-4 (court-line motif + glows)
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Symbols.grid_view_rounded, color: AppColors.lime400, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l.sessionDetailSlots,
                  style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
              RallyChip(label: l.sessionDetailSlotsChip(regs.length, cap, data.checkedIn), tone: ChipTone.glass),
            ],
          ),
          const SizedBox(height: 12),
          SlotGrid(children: tiles),
          const SizedBox(height: 12),
          DefaultTextStyle.merge(
            style: AppText.small.copyWith(color: Colors.white54, fontSize: 11, height: 1.5),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(l.sessionDetailCheckedIn),
                  ],
                ),
                if (data.mock)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.star_rounded, size: 14, color: AppColors.gold400, fill: 1),
                      const SizedBox(width: 4),
                      Text(l.sessionDetailChairman),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CustomPaint(painter: DashedRRectPainter(color: AppColors.lime400, radius: 6, strokeWidth: 1, dash: 2, gap: 2)),
                    ),
                    const SizedBox(width: 4),
                    Text(l.sessionDetailEmptySlot),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QrCta extends StatefulWidget {
  const _QrCta({required this.data});
  final SessionDetailData data;
  @override
  State<_QrCta> createState() => _QrCtaState();
}

class _QrCtaState extends State<_QrCta> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.data.session;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.court600.withValues(alpha: .18), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x240B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8))],
      ),
      child: RallyCard(
        onTap: () => context.push('/sessions/${s.id}/invite'),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(14)),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Symbols.qr_code_2_rounded, color: AppColors.lime400, size: 30),
                  AnimatedBuilder(
                    animation: _c,
                    builder: (_, _) => Positioned(
                      left: 6,
                      right: 6,
                      top: 8 + 30 * Curves.easeInOut.transform(_c.value),
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          color: AppColors.lime400,
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .6), blurRadius: 8, spreadRadius: 2)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          l.sessionDetailInviteQr,
                          style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (widget.data.mock)
                        RallyChip(label: l.sessionDetailOneSlotLeft, tone: ChipTone.limeSoft)
                      else
                        RallyChip(
                          label: s.isFull ? l.sessionStatusFull : l.sessionSlotsLeftChip(s.slotsLeft),
                          tone: s.isFull ? ChipTone.coral : ChipTone.limeSoft,
                        ),
                    ],
                  ),
                  if (widget.data.mock)
                    Text.rich(
                      TextSpan(
                        style: AppText.small,
                        children: [
                          TextSpan(text: l.sessionDetailCodePrefix),
                          TextSpan(
                            text: '8QXK2M',
                            style: AppText.num(12, color: AppColors.ink900),
                          ),
                          TextSpan(text: l.sessionDetailCodeSuffix),
                        ],
                      ),
                    )
                  else
                    Text(l.sessionDetailInviteHint, style: AppText.small),
                ],
              ),
            ),
            const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
          ],
        ),
      ),
    );
  }
}

class _Roster extends StatelessWidget {
  const _Roster({required this.data, required this.tab, required this.onTab});
  final SessionDetailData data;
  final String tab;
  final ValueChanged<String> onTab;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reg = [...data.slots, ...data.pending];
    final wait = data.waitlist;
    final s = data.session;
    return RallyCard(
      child: Column(
        children: [
          RichSegmented<String>(
            segments: [
              ('reg', null, l.sessionDetailRegistered, _CountChip('${data.slots.length}/${s.capacity}', court: true)),
              ('wait', null, l.sessionDetailWaitlist, _CountChip('${wait.length}')),
            ],
            value: tab,
            onChanged: onTab,
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: AppMotion.base,
            curve: AppMotion.easeOut,
            child: tab == 'reg'
                ? (reg.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(l.sessionRosterEmpty, style: AppText.small, textAlign: TextAlign.center),
                        )
                      : Column(
                          children: [for (var i = 0; i < reg.length; i++) _RosterRow(entry: reg[i], divider: i > 0)],
                        ))
                : wait.isNotEmpty
                ? Column(
                    children: [for (var i = 0; i < wait.length; i++) _RosterRow(entry: wait[i], divider: i > 0)],
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        const IconTile(icon: Symbols.hourglass_empty_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 56),
                        const SizedBox(height: 8),
                        Text(l.sessionDetailWaitlistEmpty, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: Text(
                            data.mock
                                ? l.sessionDetailWaitlistEmptyHint
                                : (s.allowWaitlist ? l.sessionWaitlistEmptyHint(s.capacity, s.waitlistMax) : l.sessionWaitlistOff),
                            style: AppText.small,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 10),
                        RallyButton(
                          label: l.sessionDetailNotifyMe,
                          icon: Symbols.notifications_rounded,
                          variant: ButtonVariant.ghost,
                          size: ButtonSize.sm,
                          // TODO(api): no "notify me" subscription endpoint yet (F11 push prefs).
                          onPressed: () => showRallyToast(context, l.sessionDetailNotifyMeToast, icon: Symbols.notifications_active_rounded),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Venue extends StatelessWidget {
  const _Venue({required this.venue, required this.mock});
  final VenueBrief venue;
  final bool mock;
  @override
  Widget build(BuildContext context) => RallyCard(
    onTap: () => context.push('/venues/${venue.id}'),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(venue.name, style: AppText.h3),
                  Text(venue.address, style: AppText.small),
                  if (mock) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Symbols.star_rounded, size: 14, color: AppColors.gold500, fill: 1),
                        Text(' 4,7 (312) · 6 sân', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (mock) const RallyChip(label: '1,2 km', tone: ChipTone.court),
          ],
        ),
        const SizedBox(height: 12),
        MiniMap(
          action: RallyButton(
            label: context.l10n.sessionDetailDirections,
            icon: Symbols.near_me_rounded,
            variant: ButtonVariant.ink,
            size: ButtonSize.sm,
            onPressed: () => showRallyToast(context, context.l10n.sessionDetailOpenMaps(venue.shortName), icon: Symbols.near_me_rounded),
          ),
        ),
      ],
    ),
  );
}

class _CostSection extends ConsumerWidget {
  const _CostSection({required this.id, required this.data});
  final String id;
  final SessionDetailData data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sessionCostProvider(id));
    final p = async.value;
    if (p != null) return _Cost(preview: p, data: data);
    if (async.hasError) return SessionsError(error: async.error!, onRetry: () => ref.invalidate(sessionCostProvider(id)));
    return const SessionsLoading(cards: 1, hero: false);
  }
}

class _Cost extends StatelessWidget {
  const _Cost({required this.preview, required this.data});
  final SettlementPreview preview;
  final SessionDetailData data;

  static (Color, Color) _colors(String category) => switch (category) {
    'court' => (AppColors.court600, AppColors.court600),
    'shuttle' => (AppColors.lime400, AppColors.lime500),
    'water' => (AppColors.gold400, AppColors.gold400),
    _ => (AppColors.ink300, AppColors.ink400),
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = data.session;
    final items = preview.items.isNotEmpty ? preview.items : s.expenses;
    final total = preview.total;
    final parts = [
      for (final e in items)
        (
          _colors(e.category).$1,
          _colors(e.category).$2,
          data.mock && e.category == 'court' ? l.sessionDetailCourtFee : e.label,
          data.mock && e.category == 'court' ? l.sessionDetailCourtFormula(2, 2, '120.000') : null,
          e.amount,
        ),
    ];
    final maxPart = parts.isEmpty ? 1 : parts.map((p) => p.$5).reduce((a, b) => a > b ? a : b);
    final n = preview.chargeableCount;
    final freeUntil = s.cancelFreeUntil;
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: l.sessionDetailCostTransparency,
            icon: Symbols.receipt_long_rounded,
            trailing: RallyChip(label: l.sessionDetailSettleAfter, tone: ChipTone.limeSoft),
          ),
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Container(
                height: 14,
                color: const Color(0xFFE9ECF3),
                child: LayoutBuilder(
                  builder: (_, c) => OverflowBox(
                    maxWidth: double.infinity,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var k = 0; k < parts.length; k++) ...[
                          if (k > 0) const SizedBox(width: 2),
                          DelayedFill(
                            delay: 150 + k * 120,
                            ms: 1200,
                            builder: (t) => Container(width: c.maxWidth * parts[k].$5 / total * t, color: parts[k].$1),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Text(l.sessionNoExpenses, style: AppText.small),
          const SizedBox(height: 12),
          for (var i = 0; i < parts.length; i++) ...[
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: parts[i].$1,
                    shape: BoxShape.circle,
                    border: parts[i].$1 == AppColors.lime400 ? Border.all(color: AppColors.lime600) : null,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(parts[i].$3, style: AppText.body.copyWith(fontSize: 13, height: 1.5), overflow: TextOverflow.ellipsis),
                ),
                if (parts[i].$4 != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      parts[i].$4!,
                      style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const Spacer(),
                Text(fmtMoney(parts[i].$5), style: AppText.num(13)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 6,
                color: AppColors.ink100,
                alignment: Alignment.centerLeft,
                child: DelayedFill(
                  delay: 150 + (3 + i) * 120,
                  ms: 1100,
                  builder: (t) => FractionallySizedBox(
                    widthFactor: parts[i].$5 / maxPart * t,
                    child: Container(
                      decoration: BoxDecoration(color: parts[i].$2, borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          RallyCard(
            tone: CardTone.soft,
            child: Column(
              children: [
                _line(l.sessionDetailTotalCost, Text(fmtMoney(total), style: AppText.num(13))),
                const SizedBox(height: 6),
                _line(l.sessionDetailClubSubsidy, Text('− ${fmtMoney(preview.subsidy)}', style: AppText.num(13, color: AppColors.limeText))),
                const Divider(height: 16, color: AppColors.line),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.sessionDetailPerPerson, style: AppText.bodyStrong.copyWith(fontSize: 13, fontWeight: FontWeight.w700, height: 1.5)),
                          Text(
                            preview.costSplit == 'fixed' ? l.sessionFixedFeeNote : l.sessionDetailPerSlot(fmtInt(preview.net), n),
                            style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    CountUpText(
                      value: preview.perHead,
                      money: true,
                      style: AppText.num(24, color: AppColors.court600),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: AppText.small,
              children: [
                TextSpan(text: l.sessionDetailSplitPrefix),
                TextSpan(text: data.mock || freeUntil == null ? l.sessionDetailSplitDeadline : deadlineLabel(l, freeUntil), style: AppText.smallStrong),
                TextSpan(text: data.mock ? l.sessionDetailSplitSuffix : l.sessionSplitSuffix(s.cancelFreeHours)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // The club's VietQR top-up (F08). A session without a club (signed in) has no fund to top up.
          if (data.mock || s.clubId != null)
            RallyButton(
              key: const Key('session_topup'),
              label: l.sessionDetailTopUp,
              icon: Symbols.qr_code_2_rounded,
              variant: ButtonVariant.outline,
              expand: true,
              onPressed: () => context.push('/clubs/${s.clubId ?? 'smashers-q7'}/fund/topup'),
            ),
        ],
      ),
    );
  }

  Widget _line(String label, Widget v) => Row(
    children: [
      Expanded(child: Text(label, style: AppText.small.copyWith(fontSize: 13, height: 1.5))),
      v,
    ],
  );
}

class _Dock extends StatelessWidget {
  const _Dock({required this.data, required this.checking, required this.busy, required this.onCancel, required this.onCheckIn, required this.onRegister});
  final SessionDetailData data;
  final bool checking, busy;
  final VoidCallback onCancel, onCheckIn, onRegister;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = data.session;
    final mine = data.mine;
    final closed = s.isCancelled || s.status == 'finished' || s.status == 'settled';
    final checkedIn = mine?.checkedIn ?? false;
    final String status;
    final Color dot;
    final List<Widget> actions;
    if (mine == null) {
      status = closed ? (s.isCancelled ? l.sessionStatusCancelled : l.sessionDetailEnded) : (s.isFull ? l.sessionStatusFull : l.sessionNotRegistered);
      dot = AppColors.ink300;
      actions = closed
          ? const []
          : [
              RallyButton(
                key: const Key('session_register'),
                label: s.isFull ? l.sessionDetailJoinWaitlist : l.sessionDetailRegister,
                icon: s.isFull ? Symbols.queue_rounded : Symbols.add_task_rounded,
                variant: s.isFull ? ButtonVariant.ink : ButtonVariant.primary,
                size: ButtonSize.sm,
                loading: busy,
                onPressed: s.isFull && !s.allowWaitlist ? null : onRegister,
              ),
            ];
    } else if (mine.status == RegStatus.waitlisted) {
      status = l.sessionWaitlistPos(mine.waitlistPos ?? 1);
      dot = AppColors.gold400;
      actions = [RallyButton(label: l.sessionLeaveWaitlist, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: closed ? null : onCancel)];
    } else if (mine.status == RegStatus.pendingApproval) {
      status = l.commonPendingApproval;
      dot = AppColors.gold400;
      actions = [RallyButton(label: l.sessionDetailCancelTicket, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: closed ? null : onCancel)];
    } else {
      final slot = '${mine.slotNo ?? 4}';
      status = checkedIn ? l.sessionDetailPresent(slot) : l.sessionDetailHeld(slot);
      dot = checkedIn ? AppColors.lime500 : AppColors.court600;
      actions = [
        if (!checkedIn) RallyButton(label: l.sessionDetailCancelTicket, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: closed ? null : onCancel),
        if (!checkedIn) const SizedBox(width: 8),
        AnimatedSwitcher(
          duration: AppMotion.base,
          transitionBuilder: (c, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: AppMotion.spring),
            child: c,
          ),
          child: checkedIn
              ? RallyButton(
                  key: const ValueKey('done'),
                  label: l.sessionDetailCheckedIn,
                  icon: Symbols.where_to_vote_rounded,
                  variant: ButtonVariant.lime,
                  size: ButtonSize.sm,
                  onPressed: onCheckIn,
                )
              : RallyButton(
                  key: const ValueKey('ci'),
                  label: checking ? l.sessionDetailLocating : l.sessionDetailCheckIn,
                  icon: Symbols.near_me_rounded,
                  size: ButtonSize.sm,
                  loading: checking,
                  onPressed: closed ? null : onCheckIn,
                ),
        ),
      ];
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: const [
          BoxShadow(color: Color(0x0F0B1026), blurRadius: 4, offset: Offset(0, 2)),
          BoxShadow(color: Color(0x660B1026), blurRadius: 40, spreadRadius: -16, offset: Offset(0, 18)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Kicker(l.sessionDetailYourStatus),
                AnimatedSwitcher(
                  duration: AppMotion.base,
                  child: Row(
                    key: ValueKey(status),
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          status,
                          style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.text, {this.court = false});
  final String text;
  final bool court;
  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: court ? AppColors.court100 : AppColors.ink100, borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: AppText.num(11.5, color: court ? AppColors.court700 : AppColors.ink700)),
  );
}

/// Roster `.list-row`: name + "Bạn" chip + "· role" on one line, tier · Elo below, status chip on the right.
class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.entry, required this.divider});
  final Registration entry;
  final bool divider;
  @override
  Widget build(BuildContext context) {
    final p = entry;
    final l = context.l10n;
    final chip = switch (p.status) {
      RegStatus.checkedIn => FlatChip(
        key: const ValueKey('in'),
        label: l.sessionDetailCheckedIn,
        icon: Symbols.where_to_vote_rounded,
        filledIcon: true,
        bg: AppColors.lime100,
        fg: AppColors.limeText,
      ),
      RegStatus.waitlisted => FlatChip(key: const ValueKey('wait'), label: '#${p.waitlistPos ?? '–'}', bg: AppColors.gold100, fg: AppColors.goldText),
      RegStatus.pendingApproval => FlatChip(key: const ValueKey('pending'), label: l.commonPendingApproval, bg: AppColors.gold100, fg: AppColors.goldText),
      _ => FlatChip(key: const ValueKey('reg'), label: l.sessionDetailRegistered),
    };
    return InkWell(
      onTap: p.userId == null ? null : () => context.push('/players/${p.userId}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
        ),
        child: Row(
          children: [
            RallyAvatar(initials: p.initials, tint: p.tint, me: p.me, online: p.checkedIn),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // CSS flex-shrink: name and "· role" shrink in proportion to their natural width (name wraps, role truncates).
                  LayoutBuilder(
                    builder: (context, c) {
                      final nameStyle = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700);
                      final roleStyle = AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5);
                      final role = p.roleLabel != null ? '· ${p.roleLabel}' : (p.isGuest ? '· ${l.sessionGuest}' : null);
                      double w(String t, TextStyle st) => (TextPainter(
                        text: TextSpan(text: t, style: st),
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                      )..layout()).width;
                      final nameW = w(p.name, nameStyle), roleW = role == null ? 0.0 : w(role, roleStyle);
                      final fixed = (p.me ? 6 + 40.0 : 0) + (role != null ? 6 : 0);
                      final k = ((c.maxWidth - fixed) / (nameW + roleW)).clamp(0.0, 1.0);
                      final minName = p.name.split(' ').map((x) => w(x, nameStyle)).reduce((a, b) => a > b ? a : b);
                      final nW = (nameW * k).clamp(minName, nameW) + .5;
                      return Row(
                        children: [
                          SizedBox(
                            width: nW,
                            child: Text(p.name, style: nameStyle),
                          ),
                          if (p.me) ...[
                            const SizedBox(width: 6),
                            Container(
                              height: 20,
                              width: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                              child: Text(l.sessionDetailYou, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.court700)),
                            ),
                          ],
                          if (role != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, style: roleStyle),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  Text.rich(
                    TextSpan(
                      style: AppText.small,
                      children: [
                        TextSpan(
                          text: p.tier,
                          style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink700),
                        ),
                        if (p.rating != null) ...[
                          const TextSpan(text: ' · '),
                          TextSpan(
                            text: fmtElo(p.rating!),
                            style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: AppMotion.base,
              transitionBuilder: (c, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: AppMotion.spring),
                child: c,
              ),
              child: chip,
            ),
          ],
        ),
      ),
    );
  }
}
