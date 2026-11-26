// Port of prototype/pages/sessions/session-join.html (route /s/:code, optional ?state=…&date=sat).
// States: default (Gia Bảo, còn slot), full, nonmember (Phúc An), elo, debt (Lê Quốc Anh), registered (Tuấn Kiệt slot #4), expired.
// Unknown codes always land on "expired". A demo switcher at the bottom swaps state in place.
// Live mode (any non-demo code, or any code once signed in): GET /invites/{code} drives the state and
// POST /invites/{code}/accept holds the slot / waitlist / guest request (F10 UC-10-03).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:uuid/uuid.dart';

import '../../../core/areas.dart';
import '../../../core/mock/canon.dart';
import '../../club/data/club_models.dart' show clubRoleOf;
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../invite/data/invite_api.dart';
import '../data/api_error.dart';
import '../data/session_api.dart' show signedInProvider;
import '../data/session_models.dart';
import '../data/sessions_mock.dart';
import '../data/sessions_providers.dart';
import 'session_detail_screen.dart' show deadlineLabel;
import 'widgets/async_states.dart';
import 'widgets/session_widgets.dart';

String _range(int? a, int? b) => '${a != null ? fmtElo(a) : '…'} – ${b != null ? fmtElo(b) : '…'}';

/// Public preview → the per-date model the page renders.
InviteDate liveJoinDate(AppLocalizations l, SessionPreviewDto s) => InviteDate(
      key: 'tonight',
      code: '',
      title: s.title,
      kicker: '',
      dayShort: '${fmtWeekdayShort(s.start)} · ${fmtDate(s.start)}',
      dayLong: '${fmtWeekday(s.start)}, ${fmtDate(s.start)}',
      time: '${fmtWeekdayShort(s.start)} ${fmtDate(s.start)} · ${fmtTimeRange(s.start, s.end)}',
      short: '',
      court: s.venue ?? '',
      courtShort: (s.venue ?? '').contains(' · ') ? s.venue!.split(' · ').last : (s.venue ?? '—'),
      start: s.start,
      fixedDeadline: s.registrationClosesAt ?? s.start,
      fixedLabel: fmtTime(s.registrationClosesAt ?? s.start),
      fixedText: deadlineLabel(l, s.registrationClosesAt ?? s.start),
      deadlineMode: 'fixed',
      cap: s.capacity,
      filled: s.filled,
      scans: 0,
      regs: 0,
      freeUntil: s.cancelFreeUntil != null ? deadlineLabel(l, s.cancelFreeUntil!) : '—',
      costNote: l.sessionInviteCostEstimate,
    );

enum _Cond { ok, warn, bad }

class SessionJoinScreen extends ConsumerStatefulWidget {
  const SessionJoinScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<SessionJoinScreen> createState() => _SessionJoinScreenState();
}

class _SessionJoinScreenState extends ConsumerState<SessionJoinScreen> {
  late final String _code = widget.code.toUpperCase().substring(0, widget.code.length.clamp(0, 6));
  JoinState _state = JoinState.normal;
  String _date = 'tonight';
  bool _init = false;
  bool _claiming = false, _claimed = false, _waiting = false, _waited = false, _guestSent = false;
  bool _demoOpen = true;
  int? _claimedNo;

  // ── Live mode ──
  InvitePreview? _live;
  String? _liveSig;
  String? _expiredMsg;

  /// MEMBER_HAS_DEBT on accept (signed in): the club whose fund I owe, and the server's message.
  String? _debtClubId, _debtMsg;

  /// Signed in, or showing a real invite: never fall back to the sample inviter / session.
  bool get _real => _isLive || ref.read(signedInProvider);
  String? _acceptKey;
  bool _redirecting = false;
  bool get _isLive => _live != null;
  SessionPreviewDto get _ls => _live!.session!;
  int get _cap => _isLive ? _ls.capacity : 8;

  /// State from the server's view of me (BR-10-08 order: membership → Elo → slots).
  JoinState _derive(InvitePreview p) {
    final s = p.session!, me = p.me;
    if (p.status != 'active' || s.status == 'cancelled') return JoinState.expired;
    if (me?.registration != null && me!.registration!.holdsSlot) return JoinState.registered;
    if (me != null && !me.isMember && !s.guestsAllowed) return JoinState.nonmember;
    final r = me?.rating;
    if (me != null && !me.isMember && r != null && ((s.eloMin != null && r < s.eloMin!) || (s.eloMax != null && r > s.eloMax!))) return JoinState.elo;
    if (me != null && !me.isMember && s.guestsAllowed) return s.slotsLeft <= 0 ? JoinState.full : JoinState.nonmember;
    return s.slotsLeft <= 0 ? JoinState.full : JoinState.normal;
  }

  void _bind(InvitePreview p) {
    final sig = '${p.code}|${p.session?.slotsLeft}|${p.me?.registration?.status}|${p.me?.isMember}';
    _live = p;
    if (sig == _liveSig) return;
    _liveSig = sig;
    _date = 'tonight';
    if (_claimed || _waited || _guestSent) return; // keep the just-done local outcome
    _state = _derive(p);
    final reg = p.me?.registration;
    if (reg != null && reg.status == RegStatus.waitlisted) _waited = true;
    if (reg != null && reg.status == RegStatus.pendingApproval) _guestSent = true;
    if (p.me?.pendingRequest ?? false) _guestSent = true;
  }

  Future<void> _accept({String? message}) async {
    final l = context.l10n;
    if (_live?.me == null) {
      context.push('/login');
      return;
    }
    if (_claiming || _waiting) return;
    final waitIntent = _state == JoinState.full;
    setState(() => waitIntent ? _waiting = true : _claiming = true);
    final key = _acceptKey ??= const Uuid().v4();
    try {
      final r = await ref.read(inviteAcceptProvider)(_code, idempotencyKey: key, occurrenceDate: _ls.occurrenceDate, message: message);
      _acceptKey = null;
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      final reg = r.registration;
      setState(() {
        _claiming = _waiting = false;
        switch (r.result) {
          case 'waitlisted':
            _waited = true;
          case 'requested':
            _guestSent = true;
          case 'already_registered':
            if (reg != null && reg.status == RegStatus.waitlisted) {
              _waited = true;
            } else {
              _state = JoinState.registered;
            }
          default:
            _claimed = true;
            _claimedNo = reg?.slotNo;
        }
      });
      switch (r.result) {
        case 'waitlisted':
          showRallyToast(context, l.sessionJoinWaitlistedToast, icon: Symbols.queue_rounded);
        case 'requested':
          showRallyToast(context, l.sessionJoinGuestSentToast(_live?.inviterName ?? _ls.club ?? ''), icon: Symbols.send_rounded);
        case 'already_registered':
          showRallyToast(context, l.sessionJoinAlreadyHeld, icon: Symbols.info_rounded);
        default:
          showRallyToast(context, l.sessionJoinHeldToast(reg?.slotNo ?? 0, _ls.title), icon: Symbols.confirmation_number_rounded);
      }
    } on ApiException catch (e) {
      if (!e.isNetwork) _acceptKey = null;
      if (!mounted) return;
      setState(() {
        _claiming = _waiting = false;
        if (e.code == 'ELO_OUT_OF_RANGE') _state = JoinState.elo;
        if (e.code == 'SESSION_FULL') _state = JoinState.full;
        if (e.code == 'SESSION_MEMBERS_ONLY') _state = JoinState.nonmember;
        if (e.code == 'INVITE_EXPIRED') _state = JoinState.expired;
        if (e.code == 'MEMBER_HAS_DEBT') {
          _state = JoinState.debt;
          _debtClubId = e.details['club_id'] as String?;
          _debtMsg = e.message;
        }
      });
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  Future<void> _cancelLive({bool leaveWaitlist = false}) async {
    final l = context.l10n;
    try {
      await ref.read(sessionActionsProvider).cancelMine(_ls.id);
      if (!mounted) return;
      ref.invalidate(invitePreviewProvider(_code));
      showRallyToast(context, leaveWaitlist ? l.sessionJoinLeftWaitlistToast : l.sessionCancelledFree, icon: leaveWaitlist ? Symbols.logout_rounded : Symbols.event_busy_rounded);
      context.go('/sessions');
    } on ApiException catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  int? get _mySlot => _claimedNo ?? _live?.me?.registration?.slotNo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final q = GoRouterState.of(context).uri.queryParameters;
    _state = JoinState.values.firstWhere((s) => s.name == q['state'] || (q['state'] == 'default' && s == JoinState.normal), orElse: () => JoinState.normal);
    if (!knownSessionCodes.containsKey(_code)) _state = JoinState.expired;
    _date = q['date'] == 'sat' || knownSessionCodes[_code] == 'sat' ? 'sat' : 'tonight';
  }

  JoinPersona get _p {
    if (!_isLive) return joinPersonas[_state]!;
    final r = _live!.me?.rating;
    return JoinPersona('', r ?? 0, tierOf(r), member: _live!.me?.isMember ?? true);
  }

  InviteDate get _d => _isLive ? liveJoinDate(context.l10n, _ls) : ref.read(inviteDatesProvider).firstWhere((d) => d.key == _date);
  bool get _tonight => _date == 'tonight';
  bool get _registeredHere => _state == JoinState.registered && _tonight;

  List<Player> _people() {
    if (_isLive) {
      final roster = ref.read(joinRosterProvider(_ls.id)).value;
      final holders = roster?.where((r) => r.holdsSlot && !(r.me && _claimed)).toList();
      if (holders != null) {
        holders.sort((a, b) => (a.slotNo ?? 99).compareTo(b.slotNo ?? 99));
        return [for (final r in holders) Player(id: r.userId ?? r.id, name: r.name, initials: r.initials, elo: r.rating, tint: r.tint, isMe: r.me)];
      }
      // BR-10-14: the public preview hides who is playing — anonymous taken slots.
      final n = _ls.filled - (_claimed ? 1 : 0);
      return [for (var i = 0; i < n; i++) Player(id: '_', name: context.l10n.sessionJoinTakenSlot, initials: '•', tint: i % 6)];
    }
    final list = _tonight ? [for (final id in Canon.tonight.registered) Canon.byId(id)] : [...ref.read(satRosterProvider)];
    if (_state == JoinState.full && _tonight) list.add(Canon.byId('HoN'));
    return list;
  }

  void _setState(JoinState s) => setState(() {
        _state = s;
        _date = 'tonight';
        _claiming = _claimed = _waiting = _waited = _guestSent = false;
        _claimedNo = null;
      });

  void _switchDate(String k) {
    if (_claimed || _waited) return showRallyToast(context, context.l10n.sessionJoinAlreadyHeld, icon: Symbols.info_rounded);
    if (k == _date) return;
    setState(() => _date = k);
    showRallyToast(context, context.l10n.sessionJoinViewingDate(k == 'tonight' ? 'tối nay 19/11' : 'Thứ 7 22/11 · 07:00'), icon: Symbols.event_repeat_rounded);
  }

  void _claim() {
    if (_isLive) {
      _accept();
      return;
    }
    if (_claiming || _claimed) return;
    setState(() => _claiming = true);
    Future.delayed(750.ms, () {
      if (!mounted) return;
      final no = _people().length + 1;
      HapticFeedback.mediumImpact();
      setState(() {
        _claiming = false;
        _claimed = true;
        _claimedNo = no;
      });
      showRallyToast(context, context.l10n.sessionJoinHeldToast(no, _d.title), icon: Symbols.confirmation_number_rounded);
    });
  }

  void _wait() {
    if (_isLive) {
      _accept();
      return;
    }
    if (_waiting || _waited) return;
    setState(() => _waiting = true);
    Future.delayed(650.ms, () {
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _waiting = false;
        _waited = true;
      });
      showRallyToast(context, context.l10n.sessionJoinWaitlistedToast, icon: Symbols.queue_rounded);
    });
  }

  void _openCancel() {
    showRallySheet<void>(
      context,
      title: context.l10n.sessionJoinCancelTitle(_isLive ? (_mySlot ?? 0) : 4),
      child: Builder(
        builder: (ctx) => Column(children: [
          const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600, size: 56),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 13, height: 1.45), children: [
              TextSpan(text: context.l10n.sessionJoinCancelBody1),
              TextSpan(text: context.l10n.sessionJoinCancelBodyStrong, style: AppText.smallStrong.copyWith(fontSize: 13)),
              TextSpan(text: context.l10n.sessionJoinCancelBody2(_isLive ? (_mySlot ?? 0) : 4)),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: RallyButton(label: context.l10n.sessionJoinKeepSlot, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: context.l10n.sessionJoinConfirmCancel,
                variant: ButtonVariant.danger,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (_isLive) {
                    _cancelLive();
                    return;
                  }
                  showRallyToast(context, context.l10n.sessionJoinCancelledToast(4), icon: Symbols.event_busy_rounded);
                  context.go('/sessions');
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  void _openGuest() {
    final msg = TextEditingController(text: _isLive ? '' : 'Chào anh Hoàng, mình xin đánh giao lưu tối nay nhé!');
    final range = _isLive ? _range(_ls.eloMin, _ls.eloMax) : '1.250 – 1.650';
    showRallySheet<void>(
      context,
      title: context.l10n.sessionJoinGuestTitle,
      subtitle: context.l10n.sessionJoinGuestSubtitle,
      child: Builder(
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RallyCard(
            tone: CardTone.soft,
            child: Row(children: [
              RallyAvatar(initials: _isLive ? '•' : 'PA', tint: 4),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.sessionJoinYouGuest, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  Text.rich(TextSpan(style: AppText.small, children: [
                    TextSpan(text: '${_p.tier} · '),
                    TextSpan(text: 'Elo ${fmtElo(_p.elo)}', style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted)),
                    if (!_isLive || _ls.eloMin != null || _ls.eloMax != null) TextSpan(text: context.l10n.sessionJoinInRange(range)),
                  ])),
                ]),
              ),
              const Icon(Symbols.check_circle_rounded, color: AppColors.lime600, fill: 1),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: Text(context.l10n.sessionJoinMessageLabel, style: AppText.label)), Text(context.l10n.sessionJoinOptionalLower, style: AppText.small)]),
          const SizedBox(height: 6),
          TextField(
            controller: msg,
            minLines: 2,
            maxLines: 4,
            style: AppText.body,
            decoration: InputDecoration(
              hintText: context.l10n.sessionJoinMessageHint,
              filled: true,
              fillColor: AppColors.surface,
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.court600, width: 2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: context.l10n.sessionJoinLater, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: context.l10n.sessionJoinSendRequest,
                icon: Symbols.send_rounded,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (_isLive) {
                    _accept(message: msg.text.trim().isEmpty ? null : msg.text.trim());
                    return;
                  }
                  setState(() => _guestSent = true);
                  showRallyToast(context, context.l10n.sessionJoinGuestSentToast('Minh Hoàng'), icon: Symbols.send_rounded);
                },
              ),
            ),
          ]),
        ]),
      ),
    ).whenComplete(msg.dispose);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteDatesProvider);
    final async = ref.watch(invitePreviewProvider(_code));
    final l = context.l10n;
    final err = async.error;
    if (async.isLoading && !async.hasValue && err == null) {
      return RallyPage(appBar: RallyAppBar(kicker: l.sessionJoinKicker, title: l.sessionJoinTitle, showBack: true), children: const [SessionsLoading(cards: 2)]);
    }
    if (err != null && !async.isLoading) {
      if (err is ApiException && (err.code == 'INVITE_EXPIRED' || err.code == 'INVITE_NOT_FOUND')) {
        _state = JoinState.expired;
        _expiredMsg = err.message;
      } else {
        return RallyPage(
          appBar: RallyAppBar(kicker: l.sessionJoinKicker, title: l.sessionJoinTitle, showBack: true),
          children: [SessionsError(error: err, onRetry: () => ref.invalidate(invitePreviewProvider(_code)))],
        );
      }
    }
    final preview = async.value;
    if (preview != null && !preview.isSession) {
      // A club code typed into /s/ → the club join page.
      if (!_redirecting) {
        _redirecting = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.pushReplacement('/c/$_code');
        });
      }
      return RallyPage(appBar: RallyAppBar(kicker: l.sessionJoinKicker, title: l.sessionJoinTitle, showBack: true), children: const [SessionsLoading(cards: 1)]);
    }
    if (preview != null) {
      _bind(preview);
      ref.watch(joinRosterProvider(preview.session!.id));
    }
    final liveExpired = err != null;
    final expired = _state == JoinState.expired;
    final sections = <Widget>[
      if (!_real || _isLive) _inviter(),
      if (expired) _expired() else ...[
        _hero(),
        if (!_isLive) _dates(),
        ?_notice(),
        _slots(),
        _conditions(),
        _cost(),
        RallyCard(
          onTap: _isLive ? null : () => context.push('/venues/tan-phong'),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_isLive ? (_ls.venue ?? '—').split(' · ').first : 'Sân Cầu Lông Tân Phong', style: AppText.h3),
                  Text(_isLive ? (areaName(_ls.districtCode) ?? '') : ref.read(tonightSessionProvider).address, style: AppText.small),
                ]),
              ),
              if (!_isLive) const FlatChip(label: '1,2 km', num: true, bg: AppColors.court100, fg: AppColors.court700),
            ]),
            const SizedBox(height: 12),
            const MiniMap(height: 120),
          ]),
        ),
      ],
      if (!_isLive && !liveExpired) _demo(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.sessionJoinKicker,
        title: expired ? context.l10n.sessionJoinTitleExpired : context.l10n.sessionJoinTitle,
        showBack: true,
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: context.l10n.commonShare,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'https://$inviteHost/s/$_code'));
              showRallyToast(context, context.l10n.sessionInviteLinkCopied, icon: Symbols.link_rounded);
            },
          ),
        ],
      ),
      bottomBar: _actionBar(),
      children: [
        for (var i = 0; i < sections.length; i++)
          KeyedSubtree(
            key: ValueKey('$_state$i'),
            child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
          ),
      ],
    );
  }

  String get _inviterName => _isLive ? (_live!.inviterName ?? _ls.club ?? '—') : (_real ? context.l10n.sessionJoinOrganiser : 'Minh Hoàng');

  /// The inviter's real club role (`inviter.role` of GET /invites/{code}); the preview inviter is the chairman.
  String get _inviterRole => (_isLive ? clubRoleOf(_live!.inviterRole) : ClubRole.chairman).label;

  Widget _inviter() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
        child: Row(children: [
          RallyAvatar(initials: initialsOf(_inviterName), tint: 0, size: AvatarSize.sm),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
              TextSpan(text: _inviterName, style: AppText.smallStrong.copyWith(fontSize: 12.5)),
              TextSpan(text: context.l10n.sessionJoinInvitedBy(_inviterRole)),
            ])),
          ),
          RallyChip(label: _code, icon: Symbols.qr_code_2_rounded, tone: ChipTone.court),
        ]),
      );

  Widget _expired() => RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(children: [
          SizedBox(
            width: 132,
            height: 132,
            child: Stack(clipBehavior: Clip.none, children: [
              const CustomPaint(size: Size(132, 132), painter: _DeadQrPainter()),
              Positioned(
                right: -6,
                bottom: -6,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 5)),
                  child: const Icon(Symbols.timer_off_rounded, color: Colors.white, size: 26),
                ).animate(delay: 400.ms).scaleXY(begin: 0, end: 1, duration: 600.ms, curve: AppMotion.spring),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(style: AppText.h2, children: [
              TextSpan(text: context.l10n.sessionJoinExpiredCodePrefix),
              TextSpan(text: _code, style: AppText.num(20)),
              TextSpan(text: context.l10n.sessionJoinExpiredCodeSuffix),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: _isLive || _expiredMsg != null
                ? Text(_expiredMsg ?? context.l10n.sessionJoinExpiredGeneric, style: AppText.small, textAlign: TextAlign.center)
                : Text.rich(
                    TextSpan(style: AppText.small, children: [
                      TextSpan(text: context.l10n.sessionJoinExpiredBodyPrefix),
                      TextSpan(text: Canon.tonight.title, style: AppText.smallStrong),
                      TextSpan(text: context.l10n.sessionJoinExpiredBodySuffix('18:30')),
                    ]),
                    textAlign: TextAlign.center,
                  ),
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            child: Row(children: [
              const IconTile(icon: Symbols.lightbulb_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 12.5, height: 1.5), children: [
                  TextSpan(text: context.l10n.sessionJoinExpiredTipPrefix),
                  TextSpan(text: _isLive || _expiredMsg != null ? context.l10n.sessionJoinOrganiser : 'Minh Hoàng', style: AppText.bodyStrong.copyWith(fontSize: 12.5, height: 1.5)),
                  TextSpan(text: context.l10n.sessionJoinExpiredTipSuffix),
                ])),
              ),
            ]),
          ),
        ]),
      );

  Widget _hero() {
    final n = _people().length + (_claimed ? 1 : 0);
    final left = _cap - n;
    final Widget status;
    if (_registeredHere || _claimed) {
      status = RallyChip(label: context.l10n.sessionJoinHasSlot('${_registeredHere ? (_isLive ? _mySlot ?? '' : 4) : _claimedNo}'), icon: Symbols.check_circle_rounded, tone: ChipTone.stripe);
    } else if (left <= 0) {
      status = Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: AppColors.coral500.withValues(alpha: .2), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Symbols.block_rounded, size: 14, color: Color(0xFFFFB4AD)),
          const SizedBox(width: 4),
          Text(context.l10n.sessionJoinFullOpenWaitlist, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: const Color(0xFFFFB4AD))),
        ]),
      );
    } else {
      status = RallyChip(label: _isLive ? context.l10n.sessionJoinSlotsLeftCap(left, _cap) : context.l10n.sessionJoinSlotsLeftBadge(left), tone: ChipTone.stripe, leading: const LiveDot(color: AppColors.ink900, size: 6));
    }
    final d = _d;
    return RallyHeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [RallyChip(label: _isLive ? (_ls.club ?? '—') : 'CLB Smashers Q7', icon: Symbols.groups_rounded, tone: ChipTone.glass), status]),
        const SizedBox(height: 12),
        AnimatedSwitcher(duration: AppMotion.base, child: Text(d.title, key: ValueKey(d.key), style: AppText.h1.copyWith(color: Colors.white))),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GlassInfo(label: context.l10n.sessionJoinTime, value: d.dayLong, sub: d.time.split(' · ').last, subLime: true)),
          const SizedBox(width: 8),
          Expanded(child: GlassInfo(label: context.l10n.sessionJoinCourt, value: d.courtShort, sub: _isLive ? [d.court.split(' · ').first, areaName(_ls.districtCode)].whereType<String>().join(' · ') : 'Tân Phong · Q7')),
        ]),
      ]),
    );
  }

  Widget _dates() {
    final n = _people().length + (_claimed && _tonight ? 1 : 0);
    final left = 8 - n;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.sessionJoinPickDate, icon: Symbols.event_repeat_rounded, trailing: RallyChip(label: context.l10n.sessionJoinWeekly, tone: ChipTone.court)),
      Row(children: [
        Expanded(
          child: DateOption(
            compact: true,
            kicker: context.l10n.sessionJoinTonight,
            title: 'Thứ 5 · 19/11',
            sub: _tonight
                ? '19:30 · ${left <= 0 ? context.l10n.sessionJoinDateFull : context.l10n.sessionJoinDateLeft(left)}'
                : '19:30 · ${context.l10n.sessionJoinDateLeft(8 - Canon.tonight.registered.length - (_state == JoinState.full ? 1 : 0))}',
            active: _tonight,
            onTap: () => _switchDate('tonight'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: DateOption(compact: true, kicker: context.l10n.sessionJoinNextSession, title: 'Thứ 7 · 22/11', sub: '07:00 · ${context.l10n.sessionJoinDateLeft(5)}', active: !_tonight, onTap: () => _switchDate('sat'))),
      ]),
    ]);
  }

  Widget? _notice() {
    if (_claimed) return _Ticket(no: _claimedNo ?? 0, sub: context.l10n.sessionJoinFreeCancelBefore(_d.freeUntil), d: _d, fee: _fee, venue: _venueShort);
    if (!_tonight) return null;
    return switch (_state) {
      JoinState.full => RallyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _noticeHead(Symbols.hourglass_top_rounded, AppColors.gold100, AppColors.goldText, context.l10n.sessionJoinFullTitle,
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  TextSpan(text: context.l10n.sessionJoinFullBody1),
                  TextSpan(text: context.l10n.sessionJoinFullBodyStrong, style: AppText.smallStrong.copyWith(fontSize: 12.5)),
                  const TextSpan(text: '.'),
                ]))),
            const SizedBox(height: 12),
            _step(1, context.l10n.sessionJoinFullStep1),
            _step(2, context.l10n.sessionJoinFullStep2),
            _step(3, context.l10n.sessionJoinFullStep3),
          ]),
        ),
      JoinState.nonmember => RallyCard(
          child: Column(children: [
            _noticeHead(Symbols.lock_person_rounded, AppColors.court100, AppColors.court600, context.l10n.sessionJoinMembersOnlyTitle,
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  TextSpan(text: context.l10n.sessionJoinMembersOnlyBody1(_clubName)),
                  TextSpan(text: context.l10n.sessionJoinMembersOnlyBodyStrong, style: AppText.smallStrong.copyWith(fontSize: 12.5)),
                  TextSpan(text: _isLive && !_ls.guestsAllowed ? '.' : context.l10n.sessionJoinMembersOnlyBody2(_eloText)),
                ]))),
            const SizedBox(height: 12),
            RallyCard(
              tone: CardTone.soft,
              onTap: () => context.push(_isLive ? '/discover/clubs' : '/c/Q7SMSH'),
              child: Row(children: [
                const IconTile(icon: Symbols.groups_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_clubName, style: AppText.label),
                    if (_isLive)
                      Text(context.l10n.sessionJoinFindClub, style: AppText.small.copyWith(fontSize: 11.5, height: 1.5))
                    else
                      Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, height: 1.5), children: [
                        TextSpan(text: context.l10n.sessionJoinClubMeta(24)),
                        TextSpan(text: 'Q7SMSH', style: AppText.num(11.5, color: AppColors.muted)),
                      ])),
                  ]),
                ),
                const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
              ]),
            ),
          ]),
        ),
      JoinState.elo => RallyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _noticeHead(Symbols.trending_down_rounded, AppColors.coral100, AppColors.coral600, context.l10n.sessionJoinEloTitle,
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  TextSpan(text: context.l10n.sessionJoinEloBody1),
                  TextSpan(text: _eloText, style: AppText.num(12.5, color: AppColors.ink900)),
                  TextSpan(text: context.l10n.sessionJoinEloBody2),
                  TextSpan(text: fmtElo(_p.elo), style: AppText.num(12.5, color: AppColors.ink900)),
                  TextSpan(text: context.l10n.sessionJoinEloBody3),
                  TextSpan(text: '${(_eloMin - _p.elo).abs()}', style: AppText.num(12.5, color: AppColors.coral600)),
                  TextSpan(text: context.l10n.sessionJoinEloBody4),
                ]))),
            const SizedBox(height: 16),
            _Band(me: _p.elo, min: _eloMin, max: _eloMax),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (final t in ['900', fmtElo(_eloMin), fmtElo(_eloMax), '2.000']) Text(t, style: AppText.num(10.5, weight: FontWeight.w600, color: AppColors.muted)),
            ]),
            const SizedBox(height: 12),
            InfoLine(icon: Symbols.info_rounded, child: Text(context.l10n.sessionJoinEloHint, style: AppText.small)),
          ]),
        ),
      // Live: the preview does not expose my debt — only the server's MEMBER_HAS_DEBT answer, without the lines.
      JoinState.debt when _real => Container(
          key: const Key('join_debt_live'),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.coral200, width: 1.5)),
          child: RallyCard(
            child: _noticeHead(
              Symbols.account_balance_wallet_rounded,
              AppColors.coral100,
              AppColors.coral600,
              context.l10n.sessionJoinDebtTitle,
              Text(_debtMsg ?? context.l10n.sessionJoinDebtBody, style: AppText.small.copyWith(fontSize: 12.5, height: 1.5)),
            ),
          ),
        ),
      JoinState.debt => Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.coral200, width: 1.5)),
          child: RallyCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _noticeHead(Symbols.account_balance_wallet_rounded, AppColors.coral100, AppColors.coral600, context.l10n.sessionJoinDebtTitle, Text(context.l10n.sessionJoinDebtBody, style: AppText.small.copyWith(fontSize: 12.5, height: 1.5))),
              const SizedBox(height: 12),
              RallyCard(
                tone: CardTone.soft,
                child: Column(children: [
                  _moneyRow('Quỹ tháng 10', 150000),
                  _moneyRow('Quỹ tháng 11', 150000),
                  _moneyRow('Buổi 12/11', 50000),
                  const Divider(height: 14, color: AppColors.line),
                  Row(children: [
                    Expanded(child: Text(context.l10n.sessionJoinTotalDue, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700))),
                    Text(fmtMoney(350000), style: AppText.num(22, color: AppColors.coral600)),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
              Text(context.l10n.sessionJoinDebtPayHint(Canon.bankMasked), style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
            ]),
          ),
        ),
      JoinState.registered => _isLive
          ? _Ticket(no: _mySlot ?? 0, sub: _liveRegisteredSub(), d: _d, fee: _fee, venue: _venueShort)
          : _Ticket(no: 4, sub: context.l10n.sessionJoinRegisteredSub(context.l10n.sessionJoinRegisteredAt('08:12', '17/11'), '15:30'), d: _d, fee: _fee, venue: _venueShort),
      _ => null,
    };
  }

  String get _clubName => _isLive ? (_ls.club ?? '—') : 'CLB Smashers Q7';
  int get _eloMin => _isLive ? (_ls.eloMin ?? 900) : 1250;
  int get _eloMax => _isLive ? (_ls.eloMax ?? 2000) : 1650;
  String get _eloText => _isLive ? _range(_ls.eloMin, _ls.eloMax) : '1.250 – 1.650';
  int get _fee => _isLive ? (_ls.estFee ?? 0) : Canon.tonight.feePerPerson(8);
  String get _venueShort => _isLive ? (_ls.venue ?? '—').split(' · ').first : 'Sân Tân Phong';

  String _liveRegisteredSub() {
    final reg = _live?.me?.registration;
    final at = reg?.createdAt;
    final registered = at != null ? context.l10n.sessionJoinRegisteredAt(fmtTime(at), fmtDate(at)) : context.l10n.sessionDetailRegistered;
    return context.l10n.sessionJoinRegisteredSub(registered, _d.freeUntil);
  }

  Widget _noticeHead(IconData icon, Color bg, Color fg, String title, Widget body) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(icon: icon, bg: bg, fg: fg),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)), body])),
      ]);

  Widget _step(int n, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RallyChip(label: '$n', tone: ChipTone.court),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: AppText.body.copyWith(fontSize: 12.5, height: 1.5))),
        ]),
      );

  Widget _moneyRow(String l, int v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [Expanded(child: Text(l, style: AppText.small.copyWith(fontSize: 12.5, height: 1.5))), Text(fmtMoney(v), style: AppText.num(12.5))]),
      );

  Widget _slots() {
    final list = _people();
    final myIdx = _isLive ? (_registeredHere ? list.indexWhere((p) => p.isMe) : -1) : (_registeredHere ? 3 : -1);
    final cap = _cap;
    final full = list.length >= cap;
    final shown = list.length + (_claimed ? 1 : 0);
    final tiles = <Widget>[
      for (var k = 0; k < list.length; k++)
        SlotTile(
          no: k + 1,
          initials: list[k].initials,
          name: k == myIdx ? context.l10n.sessionInviteYou : list[k].name.split(' ').last,
          elo: list[k].elo ?? 0,
          showElo: list[k].elo != null,
          tint: list[k].tint,
          me: list[k].isMe && k == myIdx,
          inkAvatar: list[k].isMe,
        ),
      for (var k = list.length; k < cap; k++)
        if (_claimed && k == list.length)
          SlotTile(no: k + 1, initials: _isLive ? '•' : 'GB', name: context.l10n.sessionInviteYou, elo: _p.elo, showElo: _p.elo > 0, tint: 5, highlight: true).animate().scaleXY(begin: .7, end: 1, duration: 800.ms, curve: AppMotion.spring)
        else
          EmptySlotTile(no: k + 1, label: k == list.length && _state == JoinState.normal ? context.l10n.sessionJoinSlotYours : context.l10n.sessionJoinSlotEmpty, blink: k == list.length, dim: k != list.length),
    ];
    return RallyHeroCard( // .card-dark !p-4 (court-line motif + glows)
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          const Icon(Symbols.grid_view_rounded, color: AppColors.lime400, size: 20),
          const SizedBox(width: 6),
          Expanded(child: Text(context.l10n.sessionJoinSlotHeader, style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
          RallyChip(label: '$shown/$cap${full ? context.l10n.sessionJoinWaitlistSuffix(_waited ? 1 : 0) : ''}', tone: ChipTone.glass),
        ]),
        const SizedBox(height: 12),
        SlotGrid(
          footer: full
              ? CustomPaint(
                  painter: DashedRRectPainter(color: AppColors.gold400.withValues(alpha: .6)),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _waited ? AppColors.gold400.withValues(alpha: .12) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Symbols.hourglass_top_rounded, size: 18, color: AppColors.gold400, fill: _waited ? 1 : 0),
                      const SizedBox(width: 6),
                      Text(_waited ? context.l10n.sessionJoinWaitlistedFooter : context.l10n.sessionJoinWaitlistFooter, style: AppText.smallStrong.copyWith(color: AppColors.gold400, fontSize: 11.5)),
                    ]),
                  ),
                )
              : null,
          children: tiles,
        ),
        const SizedBox(height: 12),
        FullProgress(key: ValueKey('sb$shown$_date'), value: cap == 0 ? 0 : (shown / cap).clamp(0, 1), color: AppColors.lime400, track: Colors.white.withValues(alpha: .12), height: 6),
      ]),
    );
  }

  Widget _conditions() {
    final n = _people().length;
    final cap = _cap;
    final full = n >= cap;
    final p = _p;
    final l = context.l10n;
    final signedOut = _isLive && _live!.me == null;
    final c = <(_Cond, String, String)>[
      if (signedOut)
        (_Cond.warn, l.sessionJoinCondSignIn, l.sessionJoinCondSignInSub)
      else ...[
        p.member
            ? (_Cond.ok, l.sessionJoinCondMember(_clubName), l.sessionJoinCondMemberSub)
            : (_Cond.warn, l.sessionJoinCondNotMember(_clubName), l.sessionJoinCondNotMemberSub),
        if (!_isLive || p.elo > 0)
          _state == JoinState.elo
              ? (_Cond.bad, l.sessionJoinCondElo(fmtElo(p.elo), p.tier), l.sessionJoinCondEloLow(fmtElo(_eloMin), (_eloMin - p.elo).abs()))
              : (_Cond.ok, l.sessionJoinCondElo(fmtElo(p.elo), p.tier), p.member ? l.sessionJoinCondEloMember : l.sessionJoinCondEloGuest(_eloText)),
        // Live: debt is checked by the server on accept (MEMBER_HAS_DEBT) — the public preview doesn't expose it.
        if (!_isLive)
          p.debt ? (_Cond.bad, l.sessionJoinCondDebt(fmtMoney(350000)), l.sessionJoinCondDebtSub) : (_Cond.ok, l.sessionJoinCondNoDebt, l.sessionJoinCondNoDebtSub),
      ],
      if (_claimed)
        (_Cond.ok, l.sessionJoinHasSlot('$_claimedNo'), l.sessionJoinCondJustRegistered(_code))
      else if (_registeredHere)
        (_Cond.ok, l.sessionJoinHasSlot('${_isLive ? _mySlot ?? '' : 4}'), _isLive ? _liveRegisteredSub() : l.sessionJoinRegisteredAt('08:12', '17/11'))
      else if (full)
        (_Cond.warn, l.sessionJoinCondFull, l.sessionJoinCondFullSub)
      else
        (_Cond.ok, _isLive ? l.sessionJoinCondSlotsLeftCap(cap - n, cap) : l.sessionJoinCondSlotsLeft(8 - n), l.sessionJoinCondSlotsLeftSub),
    ];
    final bad = c.any((x) => x.$1 == _Cond.bad), warn = c.any((x) => x.$1 == _Cond.warn);
    return RallyCard(
      child: Column(children: [
        SectionHeader(
          title: context.l10n.sessionJoinConditionsTitle,
          icon: Symbols.verified_user_rounded,
          trailing: bad
              ? RallyChip(label: context.l10n.sessionJoinNotEligible, icon: Symbols.block_rounded, tone: ChipTone.coral)
              : warn
                  ? RallyChip(label: context.l10n.sessionJoinNeedsAttention, icon: Symbols.info_rounded, tone: ChipTone.gold)
                  : RallyChip(label: context.l10n.sessionJoinEligible, icon: Symbols.check_rounded, tone: ChipTone.limeSoft),
        ),
        for (var i = 0; i < c.length; i++) _condRow(c[i], i > 0),
      ]),
    );
  }

  Widget _condRow((_Cond, String, String) c, bool divider) {
    final (bg, fg, icon) = switch (c.$1) {
      _Cond.ok => (AppColors.lime100, AppColors.limeText, Symbols.check_rounded),
      _Cond.bad => (AppColors.coral100, AppColors.coral600, Symbols.close_rounded),
      _Cond.warn => (AppColors.gold100, AppColors.goldText, Symbols.priority_high_rounded),
    };
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
      child: Row(children: [
        Container(width: 28, height: 28, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: 17, color: fg, fill: 1, weight: 700)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.$2, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
            Text(c.$3, style: AppText.small),
          ]),
        ),
      ]),
    );
    return c.$1 == _Cond.bad ? row.animate(delay: 600.ms).shake(hz: 6, offset: const Offset(5, 0), duration: 500.ms) : row;
  }

  Widget _cost() {
    final s = ref.read(tonightSessionProvider);
    final fee = _fee;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.sessionJoinCostTitle, icon: Symbols.receipt_long_rounded, trailing: RallyChip(label: context.l10n.sessionJoinSettleAfter, tone: ChipTone.limeSoft)),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CountUpText(value: fee, money: true, style: AppText.money.copyWith(color: AppColors.court600)),
              Text(context.l10n.sessionJoinPerPerson(_d.costNote), style: AppText.small),
            ]),
          ),
          const IconTile(icon: Symbols.savings_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 48),
        ]),
        const SizedBox(height: 12),
        // Live: the public preview only carries the per-head estimate (BR-10-14), no expense breakdown.
        if (!_isLive) RallyCard(
          tone: CardTone.soft,
          child: Column(children: [
            _kv(Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
              TextSpan(text: context.l10n.sessionJoinCostCourtPrefix),
              TextSpan(text: context.l10n.sessionJoinCostCourtCalc(2, 2, '120.000'), style: AppText.num(12.5, weight: FontWeight.w500, color: AppColors.muted)),
            ])), fmtMoney(s.costCourt)),
            _kv(Text(context.l10n.sessionJoinCostShuttle(s.shuttle), style: AppText.small.copyWith(fontSize: 12.5, height: 1.5)), fmtMoney(s.costShuttle + s.costWater)),
            _kv(Text(context.l10n.sessionJoinCostSubsidy, style: AppText.small.copyWith(fontSize: 12.5, height: 1.5)), '− ${fmtMoney(s.subsidy)}', color: AppColors.limeText),
            const Divider(height: 12, color: AppColors.line),
            _kv(Text(context.l10n.sessionJoinCostSplit(s.capacity), style: AppText.bodyStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5)), '${fmtInt(s.totalCost - s.subsidy)} / ${s.capacity}'),
          ]),
        ),
        const SizedBox(height: 12),
        InfoLine(icon: Symbols.how_to_reg_rounded, child: Text.rich(TextSpan(children: [
          TextSpan(text: context.l10n.sessionJoinNoChargeYet, style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: context.l10n.sessionJoinSplitAfter),
        ]))),
        InfoLine(icon: Symbols.account_balance_wallet_rounded, child: Text(context.l10n.sessionJoinPayFromFund)),
        InfoLine(
          icon: Symbols.event_busy_rounded,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: context.l10n.sessionJoinCancelBeforePrefix),
            if (!_isLive) TextSpan(text: context.l10n.sessionJoinCancelBeforeHours, style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: context.l10n.sessionJoinCancelBeforeSuffix(_d.freeUntil)),
          ])),
        ),
      ]),
    );
  }

  Widget _kv(Widget l, String v, {Color color = AppColors.text}) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [Expanded(child: l), Text(v, style: AppText.num(12.5, color: color))]),
      );

  Widget _demo() => CustomPaint(
        foregroundPainter: const DashedRRectPainter(color: AppColors.ink300),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _demoOpen = !_demoOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  const Icon(Symbols.science_rounded, size: 18, color: AppColors.court600),
                  const SizedBox(width: 8),
                  Text(context.l10n.sessionJoinDemoToggle, style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  const RallyChip(label: 'demo'),
                  const Spacer(),
                  AnimatedRotation(turns: _demoOpen ? 0 : .5, duration: AppMotion.base, curve: AppMotion.spring, child: const Icon(Symbols.expand_less_rounded)),
                ]),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.base,
              curve: AppMotion.easeOut,
              child: _demoOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final s in JoinState.values)
                            SelectChip(
                              label: joinStateLabels[s]!,
                              selected: s == _state,
                              onTap: () {
                                if (s == JoinState.expired) {
                                  _setState(s);
                                } else if (!knownSessionCodes.containsKey(_code)) {
                                  context.go(s == JoinState.normal ? '/s/8QXK2M' : '/s/8QXK2M?state=${s.name}');
                                } else {
                                  _setState(s);
                                }
                              },
                            ),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          const Icon(Symbols.person_rounded, size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(child: Text(context.l10n.sessionJoinDemoSimulating(_p.label), style: AppText.small.copyWith(fontSize: 11, height: 1.5))),
                        ]),
                      ]),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
        ),
      );

  Widget _actionBar() {
    final n = _people().length;
    final detail = _isLive ? '/sessions/${_ls.id}' : (_real ? '/sessions' : '/sessions/tonight');
    List<Widget> row;
    bool col = false;
    if (_isLive && _live!.me == null && _state != JoinState.expired) {
      row = [
        Expanded(
          child: RallyButton(
            key: const Key('join_sign_in'),
            label: context.l10n.sessionJoinSignInToHold,
            icon: Symbols.login_rounded,
            size: ButtonSize.lg,
            expand: true,
            onPressed: () => context.push(ref.read(signedInProvider) ? detail : '/login'),
          ),
        ),
      ];
    } else if (_claimed) {
      row = [Expanded(child: RallyButton(label: context.l10n.sessionJoinViewDetail, icon: Symbols.confirmation_number_rounded, trailingIcon: Symbols.arrow_forward_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push(detail)))];
    } else if (_waited) {
      row = [
        RallyButton(
          label: context.l10n.sessionJoinLeaveWaitlist,
          variant: ButtonVariant.ghost,
          size: ButtonSize.lg,
          onPressed: () {
            if (_isLive) {
              _cancelLive(leaveWaitlist: true);
              return;
            }
            showRallyToast(context, context.l10n.sessionJoinLeftWaitlistToast, icon: Symbols.logout_rounded);
            context.go('/sessions');
          },
        ),
        Expanded(child: RallyButton(label: context.l10n.sessionJoinWaitingPos, icon: Symbols.notifications_active_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, onPressed: () => _isLive ? context.push(detail) : context.go('/sessions'))),
      ];
    } else if (_registeredHere) {
      row = [
        RallyButton(label: context.l10n.commonCancel, icon: Symbols.event_busy_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: _openCancel),
        Expanded(child: RallyButton(label: context.l10n.sessionJoinViewDetail, icon: Symbols.confirmation_number_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push(detail))),
      ];
    } else if (_state == JoinState.expired) {
      row = [
        RallyButton(label: context.l10n.sessionJoinScanOther, icon: Symbols.qr_code_scanner_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: () => context.push('/scan')),
        Expanded(
          child: RallyButton(
            label: context.l10n.sessionJoinMessageOwner,
            icon: Symbols.chat_rounded,
            size: ButtonSize.lg,
            expand: true,
            onPressed: () => showRallyToast(context, context.l10n.sessionJoinChatNewCodeToast(_inviterName), icon: Symbols.chat_rounded),
          ),
        ),
      ];
    } else if (_state == JoinState.debt && _real) {
      row = [
        Expanded(
          child: RallyButton(
            key: const Key('join_debt_pay'),
            label: context.l10n.sessionDetailTopUp,
            icon: Symbols.qr_code_2_rounded,
            variant: ButtonVariant.danger,
            size: ButtonSize.lg,
            expand: true,
            onPressed: _debtClubId == null ? null : () => context.push('/clubs/$_debtClubId/fund/topup'),
          ),
        ),
      ];
    } else if (_state == JoinState.debt) {
      row = [
        RallyButton(label: context.l10n.sessionJoinRequestGrace, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => context.push('/clubs/smashers-q7/members/QA/grace')),
        Expanded(child: RallyButton(label: context.l10n.sessionJoinPay(fmtMoney(350000)), icon: Symbols.qr_code_2_rounded, variant: ButtonVariant.danger, size: ButtonSize.lg, expand: true, onPressed: () => context.push('/clubs/smashers-q7/fund/topup'))),
      ];
    } else if (_state == JoinState.elo) {
      row = [
        RallyButton(label: context.l10n.sessionJoinMessage, icon: Symbols.chat_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: () => showRallyToast(context, context.l10n.sessionJoinChatAddToast(_inviterName), icon: Symbols.chat_rounded)),
        Expanded(child: RallyButton(label: context.l10n.sessionJoinFindSession, icon: Symbols.search_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.go('/sessions'))),
      ];
    } else if (_state == JoinState.nonmember) {
      col = true;
      row = _guestSent
          ? [
              RallyButton(label: context.l10n.sessionJoinJoinClub, variant: ButtonVariant.outline, expand: true, onPressed: () => context.push(_isLive ? '/discover/clubs' : '/c/Q7SMSH')),
              RallyButton(label: context.l10n.sessionJoinSentPending, icon: Symbols.hourglass_top_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, expand: true, onPressed: () => showRallyToast(context, context.l10n.sessionJoinPendingToast, icon: Symbols.hourglass_top_rounded)),
            ]
          : [
              RallyButton(label: context.l10n.sessionJoinJoinClub, icon: Symbols.group_add_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push(_isLive ? '/discover/clubs' : '/c/Q7SMSH')),
              if (!_isLive || _ls.guestsAllowed)
                RallyButton(label: context.l10n.sessionJoinGuestPending, icon: Symbols.person_add_rounded, variant: ButtonVariant.outline, expand: true, onPressed: _openGuest)
              else
                RallyButton(label: context.l10n.sessionJoinFindSession, icon: Symbols.search_rounded, variant: ButtonVariant.outline, expand: true, onPressed: () => context.go('/sessions')),
            ];
    } else if (n >= _cap) {
      row = [Expanded(child: RallyButton(label: _waiting ? context.l10n.sessionJoinQueueing : context.l10n.sessionJoinJoinWaitlist, icon: Symbols.queue_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, loading: _waiting, onPressed: _wait))];
    } else {
      row = [
        Expanded(
          child: RallyButton(
            key: const Key('join_claim'),
            label: _claiming ? context.l10n.sessionJoinClaiming : context.l10n.sessionJoinClaim(n + 1, fmtMoney(_fee)),
            icon: Symbols.add_task_rounded,
            size: ButtonSize.lg,
            expand: true,
            loading: _claiming,
            onPressed: _claim,
          ),
        ),
      ];
    }
    final key = ValueKey('$_state$_claimed$_waited$_guestSent$_date');
    if (col) {
      return Container(
        key: key,
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        color: AppColors.paper,
        child: Column(mainAxisSize: MainAxisSize.min, children: [row[0], const SizedBox(height: 8), row[1]]),
      ).animate().fadeIn(duration: 300.ms).slideY(begin: .2, end: 0, duration: 450.ms, curve: AppMotion.spring);
    }
    return KeyedSubtree(key: key, child: ActionBar(children: row).animate().fadeIn(duration: 300.ms).slideY(begin: .2, end: 0, duration: 450.ms, curve: AppMotion.spring));
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.no, required this.sub, required this.d, required this.fee, required this.venue});
  final int no;
  final String sub;
  final InviteDate d;
  final int fee;
  final String venue;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.ink900,
            gradient: RadialGradient(center: Alignment(1, -1), radius: 1.1, colors: [Color(0x47D4FF3A), AppColors.ink900]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Kicker(context.l10n.sessionJoinTicketKicker, color: AppColors.lime400),
                  Text(context.l10n.sessionJoinHasSlot('$no'), style: AppText.h2.copyWith(color: Colors.white)),
                  Text(sub, style: AppText.small.copyWith(color: Colors.white70, fontSize: 12.5, height: 1.5)),
                ]),
              ),
              Column(children: [
                Text('#$no', style: AppText.num(44, color: AppColors.lime400, height: 1)),
                Text(context.l10n.sessionJoinTicketSlot, style: AppText.micro.copyWith(color: Colors.white54)),
              ]),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: SizedBox(height: 2, width: double.infinity, child: CustomPaint(painter: _DashLine())),
            ),
            Row(children: [
              Expanded(child: _kv(context.l10n.sessionJoinTicketDate, d.dayLong.split(', ').last, false)),
              Expanded(child: _kv(context.l10n.sessionJoinTicketTime, d.time.split(' · ').last.split(' ').first, false)),
              Expanded(child: _kv(context.l10n.sessionJoinTicketEstimate, fmtMoney(fee), true)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: RallyButton(
                  label: context.l10n.sessionJoinAddToCalendar,
                  icon: Symbols.calendar_add_on_rounded,
                  variant: ButtonVariant.lime,
                  size: ButtonSize.sm,
                  onPressed: () => showRallyToast(context, context.l10n.sessionJoinAddedToCalendar(d.title), icon: Symbols.event_available_rounded),
                ),
              ),
              const SizedBox(width: 8),
              RallyButton(label: context.l10n.sessionJoinDirections, icon: Symbols.near_me_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: () => showRallyToast(context, context.l10n.sessionJoinDirectionsToast(venue), icon: Symbols.near_me_rounded)),
            ]),
          ]),
        ),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: .2, end: 0, duration: 700.ms, curve: AppMotion.spring).rotate(begin: -.004, end: 0).scaleXY(begin: .94, end: 1);

  Widget _kv(String k, String v, bool lime) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white54, height: 1.5)),
        Text(v, style: AppText.num(12.5, color: lime ? AppColors.lime400 : Colors.white)),
      ]);
}

class _DashLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .18)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Band extends StatelessWidget {
  const _Band({required this.me, this.min = 1250, this.max = 1650});
  final int me, min, max;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        double x(num v) => (v - 900) / 1100 * c.maxWidth;
        return SizedBox(
          height: 40,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: 18, child: Container(height: 8, decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(9)))),
            Positioned(left: x(min.clamp(900, 2000)), width: (x(max.clamp(900, 2000)) - x(min.clamp(900, 2000))).clamp(0, double.infinity), top: 18, child: Container(height: 8, decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(9)))),
            Positioned(
              left: x(me.clamp(900, 2000)) - 1.5,
              top: 6,
              child: Column(children: [
                Container(width: 3, height: 32, decoration: BoxDecoration(color: AppColors.coral500, borderRadius: BorderRadius.circular(3))),
              ]),
            ).animate(delay: 300.ms).fadeIn(duration: 300.ms).moveY(begin: -14, end: 0, duration: 900.ms, curve: AppMotion.spring),
            Positioned(left: x(me.clamp(900, 2000)) - 30, top: -12, width: 60, child: Center(child: Text(context.l10n.sessionJoinYouElo(fmtElo(me)), style: AppText.num(10.5, color: AppColors.coral600)))),
          ]),
        );
      });
}

class _DeadQrPainter extends CustomPainter {
  const _DeadQrPainter();
  @override
  void paint(Canvas canvas, Size size) {
    RRect r(double x, double y, double w, double rad) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, w), Radius.circular(rad));
    canvas.drawRRect(r(4, 4, 124, 28), Paint()..color = AppColors.ink100);
    final g = Paint()..color = AppColors.ink300;
    for (final (x, y) in const [(22.0, 22.0), (80.0, 22.0), (22.0, 80.0)]) {
      canvas.drawRRect(r(x, y, 30, 7), g);
      canvas.drawRRect(r(x + 8, y + 8, 14, 3), Paint()..color = Colors.white);
    }
    for (final (x, y) in const [(62.0, 24.0), (62.0, 44.0), (62.0, 64.0), (82.0, 64.0), (62.0, 84.0), (82.0, 100.0), (24.0, 62.0), (42.0, 62.0)]) {
      canvas.drawRRect(r(x, y, 10, 3), g);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
