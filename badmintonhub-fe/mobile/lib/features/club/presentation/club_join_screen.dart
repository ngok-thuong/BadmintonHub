// Lời mời vào CLB (trang đích /c/:code) — mirrors prototype/pages/club/club-join.html.
// States: preview (công khai) → sent (timeline) · member · expired/invalid. TDCLUB/VPTRUA = CLB mở, vào ngay.
// Signed in: GET /invites/{code} + GET /clubs/{id}/public → POST /invites/{code}/accept (Idempotency-Key).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart' show ClubRole, ClubRoleLabel, tierOf;
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/data/auth_providers.dart';
import '../data/club_api.dart' show newIdempotencyKey;
import '../data/club_mock.dart';
import '../data/club_models.dart';
import '../data/club_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_monogram.dart';
import 'widgets/club_motion.dart';

enum _View { preview, sent, member, expired }

class ClubJoinScreen extends ConsumerStatefulWidget {
  const ClubJoinScreen({super.key, required this.code}) : clubId = null;

  /// Reached from "Tìm CLB" / onboarding suggestions (no invite code): `/discover/clubs/:id`. Listed clubs only;
  /// joining goes through POST /clubs/{id}/join-requests (open → joined, approval → request).
  const ClubJoinScreen.byId({super.key, required String this.clubId}) : code = '';
  final String code;
  final String? clubId;
  @override
  ConsumerState<ClubJoinScreen> createState() => _ClubJoinScreenState();
}

class _ClubJoinScreenState extends ConsumerState<ClubJoinScreen> {
  late final String _code = widget.code.toUpperCase();
  InvitePreviewResult? _src;
  JoinClubInfo? _c;
  bool _codeExpired = false;
  _View _view = _View.preview;
  String? _pendingSince;
  String? _requestId;
  String? _clubId;
  final _msg = TextEditingController();
  final _q2 = TextEditingController();
  var _answers = <TextEditingController>[];
  final _q1 = <String>{};
  bool _busy = false;
  bool _joined = false;
  int _shake = 0;
  int _anim = 0;

  /// One key per attempt: a double tap / network retry never sends two requests.
  String _idemKey = newIdempotencyKey();

  bool get _live => ref.read(clubLiveModeProvider) == true;
  bool get _byId => widget.clubId != null;

  @override
  void dispose() {
    _msg.dispose();
    _q2.dispose();
    for (final c in _answers) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(InvitePreviewResult r, bool live) {
    _src = r;
    _c = r.info;
    _codeExpired = r.expired;
    _clubId = r.info?.clubId;
    _pendingSince = r.info?.pendingSince;
    _view = _c == null ? _View.expired : (_c!.isMember ? _View.member : (_pendingSince != null ? _View.sent : _View.preview));
    if (!live && _msg.text.isEmpty) _msg.text = 'Em chơi đôi nam ở Q7 được 2 năm, Elo 1.385. Muốn tham gia lịch tối trong tuần ạ.';
    _q1
      ..clear()
      ..addAll(_c?.days.keys.take(2) ?? const []);
    for (final c in _answers) {
      c.dispose();
    }
    _answers = [for (final _ in _c?.questions ?? const <String>[]) TextEditingController()];
  }

  void _set(_View v) => setState(() {
    _view = v;
    _anim++;
  });

  void _toast(Object e) => showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);

  /// POST /invites/{code}/accept (or POST /clubs/{id}/join-requests without a code); maps the business errors onto
  /// the page states.
  Future<JoinOutcome?> _accept({String? message, List<String> answers = const []}) async {
    try {
      if (_byId) {
        _clubId = widget.clubId;
        return await ref.read(clubActionsProvider).requestJoin(widget.clubId!, message: message, answers: answers);
      }
      final (outcome, clubId, requestId) = await ref
          .read(clubActionsProvider)
          .acceptInvite(_code, message: message, answers: answers, idempotencyKey: _idemKey);
      _clubId = clubId ?? _clubId;
      _requestId = requestId;
      return outcome;
    } on ApiException catch (e) {
      _idemKey = newIdempotencyKey();
      if (!mounted) return null;
      setState(() => _busy = false);
      switch (e.code) {
        case 'ALREADY_MEMBER':
          _set(_View.member);
        case 'JOIN_REQUEST_EXISTS':
          _pendingSince = '';
          _set(_View.sent);
        case 'INVITE_EXPIRED':
        case 'INVITE_NOT_FOUND':
        case 'CLUB_INVITE_ONLY':
        case 'CLUB_NOT_FOUND':
          _c = null;
          _codeExpired = e.code == 'INVITE_EXPIRED';
          _set(_View.expired);
        default: // MEMBER_BANNED, JOIN_REQUEST_COOLDOWN, ELO_OUT_OF_RANGE, INVITE_MAX_USES…
          HapticFeedback.heavyImpact();
      }
      _toast(e);
      return null;
    }
  }

  List<String> get _answerTexts => [for (final c in _answers) c.text.trim()];

  Future<void> _send() async {
    if (_msg.text.trim().isEmpty) {
      setState(() => _shake++);
      HapticFeedback.heavyImpact();
      showRallyToast(context, context.l10n.clubJoinMessageRequired, icon: Symbols.edit_rounded);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    if (_live) {
      final r = await _accept(message: _msg.text.trim(), answers: _answerTexts);
      if (r == null || !mounted) return;
      if (r == JoinOutcome.joined) return _welcome();
    } else {
      await Future<void>.delayed(700.ms);
    }
    if (!mounted) return;
    _busy = false;
    _pendingSince = null;
    _set(_View.sent);
    showRallyToast(context, context.l10n.clubJoinSentToast(_c!.name), icon: Symbols.send_rounded);
  }

  Future<void> _withdraw() async {
    if (_live && _clubId != null) {
      try {
        await ref.read(clubActionsProvider).withdrawForClub(_clubId!, requestId: _requestId);
      } on ApiException catch (e) {
        if (mounted) _toast(e);
        return;
      }
      if (!mounted) return;
    }
    showRallyToast(context, context.l10n.clubJoinWithdrawnToast(_c!.name), icon: Symbols.undo_rounded);
    _pendingSince = null;
    _requestId = null;
    _idemKey = newIdempotencyKey();
    _set(_View.preview);
  }

  Future<void> _join() async {
    setState(() => _busy = true);
    if (_live) {
      final r = await _accept();
      if (r == null || !mounted) return;
      if (r == JoinOutcome.requested) {
        _busy = false;
        _set(_View.sent);
        return;
      }
    } else {
      await Future<void>.delayed(600.ms);
    }
    if (!mounted) return;
    await _welcome();
  }

  Future<void> _welcome() async {
    showClubConfetti(context, count: 120);
    showRallyToast(context, context.l10n.clubJoinWelcomeToast(_c!.name), icon: Symbols.celebration_rounded);
    setState(() {
      _busy = false;
      _joined = true;
    });
    await Future<void>.delayed(1500.ms);
    if (!mounted) return;
    _set(_View.member);
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(clubLiveModeProvider) == true;
    final async = _byId ? ref.watch(clubJoinByIdProvider(widget.clubId!)) : ref.watch(invitePreviewProvider(_code));
    final data = async.value;
    if (data != null && !identical(data, _src)) _init(data, live);
    final appBar = RallyAppBar(
      kicker: _byId ? context.l10n.clubDiscoverTitle : 'smashclub.app/c/$_code',
      title: context.l10n.clubJoinTitle,
      showBack: true,
      onBack: () => context.canPop() ? context.pop() : context.go('/clubs'),
    );
    if (data == null) {
      return Scaffold(
        appBar: appBar,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (async.hasError)
              ClubErrorView(
                error: async.error!,
                onRetry: () => _byId ? ref.invalidate(clubJoinByIdProvider(widget.clubId!)) : ref.invalidate(invitePreviewProvider(_code)),
              )
            else
              const ClubSkeleton(cards: 1),
          ],
        ),
      );
    }
    final children = switch (_view) {
      _View.preview => _preview(),
      _View.sent => _sent(),
      _View.member => _member(),
      _View.expired => _expired(),
    };
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: Scaffold(
        appBar: appBar,
        bottomNavigationBar: ActionBar(children: _bar())
            .animate(key: ValueKey('bar$_anim'))
            .slideY(begin: .4, end: 0, duration: 450.ms, curve: AppMotion.spring)
            .fadeIn(),
        body: ListView(
          key: ValueKey(_anim),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (var i = 0; i < children.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
                child: children[i]
                    .animate(delay: (70 * i).ms)
                    .fadeIn(duration: 600.ms, curve: AppMotion.easeOut)
                    .moveY(begin: 18, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
              ),
          ],
        ),
      ),
    );
  }

  String get _clubRoute => _live && _clubId != null ? '/clubs/$_clubId' : '/clubs';

  List<Widget> _bar() => switch (_view) {
    _View.preview => [
      Expanded(
        child: _c!.mode == JoinMode.open
            ? RallyButton(
                label: _joined ? context.l10n.clubJoinJoined : (_busy ? context.l10n.clubJoinJoining : context.l10n.clubJoinJoinNow),
                icon: _joined ? Symbols.check_circle_rounded : Symbols.bolt_rounded,
                variant: ButtonVariant.lime,
                size: ButtonSize.lg,
                loading: _busy,
                onPressed: _joined || _busy ? null : _join,
              )
            : RallyButton(
                label: _busy ? context.l10n.clubJoinSending : context.l10n.clubJoinSendRequest,
                icon: Symbols.send_rounded,
                size: ButtonSize.lg,
                loading: _busy,
                onPressed: _busy ? null : _send,
              ),
      ),
    ],
    _View.sent => [
      Expanded(
        child: RallyButton(
          label: context.l10n.clubJoinWithdraw,
          icon: Symbols.undo_rounded,
          variant: ButtonVariant.dangerSoft,
          size: ButtonSize.lg,
          onPressed: _withdraw,
        ),
      ),
      Expanded(
        flex: 14,
        child: RallyButton(
          label: context.l10n.clubJoinMyClubs,
          icon: Symbols.groups_rounded,
          variant: ButtonVariant.ink,
          size: ButtonSize.lg,
          onPressed: () => context.go('/clubs'),
        ),
      ),
    ],
    _View.member => [
      Expanded(
        child: RallyButton(
          label: context.l10n.clubJoinEnterClub,
          icon: Symbols.arrow_forward_rounded,
          size: ButtonSize.lg,
          onPressed: () => context.go(_clubRoute),
        ),
      ),
    ],
    _View.expired => [
      Expanded(
        child: RallyButton(
          label: context.l10n.clubJoinMessageOwner,
          icon: Symbols.chat_rounded,
          variant: ButtonVariant.ghost,
          size: ButtonSize.lg,
          onPressed: () => showRallyToast(context, context.l10n.clubJoinOwnerChatOpened, icon: Symbols.chat_rounded),
        ),
      ),
      Expanded(
        child: RallyButton(
          label: context.l10n.clubJoinFindOtherClub,
          icon: Symbols.travel_explore_rounded,
          size: ButtonSize.lg,
          onPressed: () => context.push('/discover/clubs'),
        ),
      ),
    ],
  };

  // ── Preview ──
  List<Widget> _preview() {
    final c = _c!;
    final live = _live;
    final user = ref.read(authControllerProvider).user;
    final guestName = live ? (user?.displayName ?? '') : ClubMock.guestName;
    final guestElo = live ? c.myRating : ClubMock.guestElo;
    return [
      RallyTilt(
        maxDeg: 4,
        child: RallyHeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  c.mode == JoinMode.open
                      ? ClubChip(label: context.l10n.clubDiscoverOpenJoinNow, icon: Symbols.lock_open_rounded, tone: ChipTone.lime)
                      : ClubChip(label: context.l10n.clubJoinNeedsApproval, icon: Symbols.how_to_reg_rounded, tone: ChipTone.glass),
                  if (c.since.isNotEmpty) ClubChip(label: context.l10n.clubJoinFounded(c.since), tone: ChipTone.glass),
                  if (!_byId) ClubChip(label: _code, icon: Symbols.key_rounded, tone: ChipTone.glass),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ClubMonogram(text: c.mono, palette: c.palette, size: 68, onDark: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: AppText.h2.copyWith(color: Colors.white, height: 1.2)),
                        if (c.tagline.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(c.tagline, style: AppText.body.copyWith(fontSize: 12.5, color: Colors.white60)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ClubGlassStat(
                      icon: Symbols.groups_rounded,
                      label: context.l10n.commonMembers,
                      value: CountUpText(
                        value: c.members,
                        style: AppText.num(22, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClubGlassStat(
                      icon: Symbols.equalizer_rounded,
                      label: context.l10n.clubDiscoverAvgElo,
                      value: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(c.elo == 0 ? '—' : fmtElo(c.elo), style: AppText.num(22, color: Colors.white)),
                          if (c.elo > 0) ...[const SizedBox(width: 6), RallyChip(label: c.rank, tone: ChipTone.gold)],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ClubGlassStat(
                      icon: Symbols.event_repeat_rounded,
                      label: context.l10n.clubJoinSchedule,
                      value: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${c.days.length}', style: AppText.num(22, color: Colors.white)),
                          const SizedBox(width: 4),
                          Text(
                            context.l10n.clubJoinPerWeek,
                            style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClubGlassStat(
                      icon: Symbols.payments_rounded,
                      label: context.l10n.clubJoinMonthlyFee,
                      value: Text(fmtMoney(c.fee), style: AppText.num(18, color: AppColors.lime400)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                label: context.l10n.clubCreateScheduleLabel,
                child: ClubDayPills(days: c.days, limeOn: true),
              ),
            ],
          ),
        ),
      ),
      if (c.venue.isNotEmpty || c.ownerName.isNotEmpty)
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              if (c.venue.isNotEmpty)
                _infoRow(
                  const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.court100, fg: AppColors.court600),
                  context.l10n.clubCreateHomeVenueLabel,
                  c.venue,
                  c.address,
                  divider: false,
                ),
              if (c.ownerName.isNotEmpty)
                _infoRow(
                  RallyAvatar(initials: c.ownerInitials, tint: c.ownerTint, me: c.ownerIsMe),
                  context.l10n.clubJoinOwner,
                  c.ownerName,
                  c.ownerElo.isEmpty ? '' : 'Elo ${c.ownerElo}',
                  divider: c.venue.isNotEmpty,
                  trailing: RallyButton(
                    label: context.l10n.clubJoinMessage,
                    icon: Symbols.chat_rounded,
                    variant: ButtonVariant.ghost,
                    size: ButtonSize.sm,
                    onPressed: () => showRallyToast(context, context.l10n.clubJoinMessageOwnerHint(c.ownerName), icon: Symbols.chat_rounded),
                  ),
                ),
            ],
          ),
        ),
      if (c.posts.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: context.l10n.clubJoinFeaturedPosts,
              icon: Symbols.auto_awesome_rounded,
              trailing: Text(context.l10n.clubJoinPublicPosts(c.posts.length), style: AppText.small),
            ),
            RallyCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [for (var i = 0; i < c.posts.length; i++) _post(c.posts[i], i > 0)]),
            ),
          ],
        ),
      ClubNote(
        icon: Symbols.lock_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: context.l10n.clubJoinPublicNotePrefix),
                  TextSpan(
                    text: context.l10n.clubJoinPublicNoteBold,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: context.l10n.clubJoinPublicNoteTail),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                style: const TextStyle(color: AppColors.muted),
                children: [
                  TextSpan(text: context.l10n.clubJoinClubWillSee),
                  TextSpan(
                    text: guestName,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink900),
                  ),
                  if (guestElo != null) ...[
                    const TextSpan(text: ' · Elo '),
                    TextSpan(text: fmtElo(guestElo), style: AppText.num(12.5)),
                    TextSpan(text: ' · ${tierOf(guestElo)}'),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      if (c.mode != JoinMode.open) _form(c),
    ];
  }

  Widget _infoRow(Widget leading, String kicker, String title, String sub, {Widget? trailing, bool divider = true}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
    ),
    child: Row(
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(kicker, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
              Text(
                title,
                style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (sub.isNotEmpty) Text(sub, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );

  Widget _post(JoinPost p, bool divider) {
    final (icon, bg, fg, kind) = switch (p.kind) {
      JoinPostKind.pin => (Symbols.campaign_rounded, const [AppColors.ink900, Color(0xFF1E2C66)], AppColors.lime400, context.l10n.clubJoinPostPinned),
      JoinPostKind.video => (Symbols.play_arrow_rounded, const [AppColors.court600, AppColors.ink900], Colors.white, context.l10n.clubJoinPostMoment),
      JoinPostKind.find => (Symbols.person_search_rounded, const [AppColors.lime100, AppColors.lime100], AppColors.limeText, context.l10n.clubJoinPostFindGame),
      JoinPostKind.qa => (Symbols.help_rounded, const [AppColors.gold100, AppColors.gold100], AppColors.goldText, context.l10n.clubJoinPostQa),
    };
    return InkWell(
      onTap: () => showRallyToast(context, context.l10n.clubJoinPostLocked, icon: Symbols.lock_rounded),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: bg),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, fill: 1, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind.toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .84)),
                  const SizedBox(height: 2),
                  Text(
                    p.title,
                    style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 18 / 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(p.who, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(JoinClubInfo c) => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const IconTile(icon: Symbols.how_to_reg_rounded, bg: AppColors.court100, fg: AppColors.court600),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.clubJoinSendRequest, style: AppText.h3),
                  Text(
                    c.expiry.isEmpty ? context.l10n.clubJoinApproveModeShort : context.l10n.clubJoinApproveModeExpiry(c.expiry.toLowerCase()),
                    style: AppText.small,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ClubFieldLabel(
          context.l10n.clubJoinMessageLabel,
          trailing: Text(
            '${_msg.text.length}/200',
            style: AppText.num(11, weight: FontWeight.w600, color: AppColors.muted),
          ),
        ),
        ClubShake(
          trigger: _shake,
          child: TextField(
            key: const ValueKey('join-message'),
            controller: _msg,
            maxLength: 200,
            minLines: 3,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: context.l10n.clubJoinMessageHint, counterText: ''),
          ),
        ),
        if (!_live) ...[
          // Preview: the prototype's two sample questions.
          const SizedBox(height: 14),
          ClubFieldLabel(context.l10n.clubJoinQuestionDays),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in c.days.entries)
                RallyChoiceChip(
                  label: '${d.key} · ${d.value}',
                  selected: _q1.contains(d.key),
                  onTap: () => setState(() => _q1.contains(d.key) ? _q1.remove(d.key) : _q1.add(d.key)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ClubFieldLabel(context.l10n.clubJoinQuestionReferrer, hint: context.l10n.clubJoinOptionalLower),
          TextField(
            controller: _q2,
            decoration: InputDecoration(hintText: context.l10n.clubJoinReferrerHint),
          ),
        ] else
          // The club's own join questions (BR-03-03), answered in order.
          for (var i = 0; i < c.questions.length && i < _answers.length; i++) ...[
            const SizedBox(height: 14),
            ClubFieldLabel(c.questions[i], hint: context.l10n.clubJoinOptionalLower),
            TextField(
              controller: _answers[i],
              maxLength: 200,
              decoration: const InputDecoration(counterText: ''),
            ),
          ],
      ],
    ),
  );

  // ── Sent ──
  List<Widget> _sent() {
    final c = _c!;
    final viaSearch = _pendingSince != null && _pendingSince!.isNotEmpty;
    final now = _live ? DateTime.now() : null;
    return [
      RallyCard(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 18),
        child: Column(
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: 1000.ms,
                builder: (_, t, _) => CustomPaint(painter: _CheckPainter(t)),
              ),
            ),
            const SizedBox(height: 12),
            Text(context.l10n.clubDiscoverRequestSent, style: AppText.h1),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: AppText.small,
                children: [
                  TextSpan(text: context.l10n.clubJoinToPrefix),
                  TextSpan(text: c.name, style: AppText.smallStrong),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ClubChip(label: context.l10n.clubJoinAwaitingApproval, icon: Symbols.hourglass_top_rounded, tone: ChipTone.gold),
          ],
        ),
      ),
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _JoinTimeline(
              steps: [
                (
                  _Step.done,
                  context.l10n.clubJoinStepSend,
                  viaSearch || _byId
                      ? context.l10n.clubJoinViaSearch(viaSearch ? _pendingSince! : fmtDateFull(now ?? DateTime.now()))
                      : context.l10n.clubJoinViaCode(now == null ? '19/11/2026' : fmtDateFull(now), _code),
                ),
                (_Step.now, context.l10n.commonPendingApproval, context.l10n.clubJoinStepWaitDesc(c.ownerName)),
                (_Step.todo, context.l10n.clubJoinEnterClub, context.l10n.clubJoinStepEnterDesc),
              ],
            ),
            const SizedBox(height: 16),
            RallyCard(
              tone: CardTone.soft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.schedule_rounded, size: 18, color: AppColors.court600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.l10n.clubJoinExpiryNote(now != null ? fmtDateFull(now.add(const Duration(days: 14))) : (viaSearch ? '01/12/2026' : '03/12/2026')),
                      style: AppText.body.copyWith(fontSize: 12, color: AppColors.ink700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  // ── Member ──
  List<Widget> _member() {
    final c = _c!;
    final live = _live;
    return [
      RallyCard(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(
          children: [
            ClubMonogram(text: c.mono, palette: c.palette, size: 68).animate().scaleXY(begin: .5, end: 1, duration: 600.ms, curve: AppMotion.spring),
            const SizedBox(height: 16),
            Text(context.l10n.clubJoinAlreadyMember, style: AppText.h1, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: AppText.small,
                children: [
                  TextSpan(text: context.l10n.clubJoinOfPrefix),
                  TextSpan(text: c.name, style: AppText.smallStrong),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _soft(context.l10n.clubJoinRole, live ? (c.myRoleLabel ?? ClubRole.member.label) : 'Ban chuyên môn')),
                const SizedBox(width: 8),
                // TODO(api): next session comes from the sessions feature.
                Expanded(child: _soft(context.l10n.clubJoinNextSession, live ? '—' : 'Tối nay 19:30')),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _soft(String k, String v) => RallyCard(
    tone: CardTone.soft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
        Text(v, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  // ── Expired / invalid ──
  List<Widget> _expired() {
    final invalid = _c == null && !_codeExpired;
    return [
      Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          children: [
            SizedBox(
              width: 148,
              height: 148,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 148,
                    height: 148,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: AppColors.coral200, width: 2),
                    ),
                  ).animate(onPlay: (c) => c.repeat()).rotate(begin: 0, end: 1, duration: 24.seconds),
                  Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(40)),
                        child: Icon(invalid ? Symbols.search_off_rounded : Symbols.link_off_rounded, size: 54, color: AppColors.coral600),
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -8, duration: 2500.ms, curve: Curves.easeInOut)
                      .rotate(begin: 0, end: 2 / 360, duration: 2500.ms, curve: Curves.easeInOut), // @keyframes float (5s)
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _byId ? context.l10n.clubJoinUnlistedTitle : (invalid ? context.l10n.clubJoinCodeNotFound : context.l10n.clubJoinCodeExpired),
              style: AppText.h1,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: _byId
                  ? Text(context.l10n.clubJoinUnlistedBody, style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted), textAlign: TextAlign.center)
                  : Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted),
                  children: [
                    TextSpan(text: context.l10n.clubJoinCodePrefix),
                    TextSpan(text: _code, style: AppText.num(13.5)),
                    TextSpan(text: invalid ? context.l10n.clubJoinCodeInvalidTail : context.l10n.clubJoinCodeExpiredTail),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
      RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            RallyListRow(
              divider: false,
              leading: const IconTile(icon: Symbols.qr_code_scanner_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
              title: context.l10n.clubJoinScanOther,
              subtitle: context.l10n.clubJoinScanOtherSub,
              trailing: const Icon(Symbols.chevron_right_rounded, color: AppColors.ink300),
              onTap: () => context.push('/scan'),
            ),
            RallyListRow(
              leading: const IconTile(icon: Symbols.travel_explore_rounded, bg: AppColors.court100, fg: AppColors.court600),
              title: context.l10n.clubJoinFindOtherClub,
              subtitle: context.l10n.clubJoinFindOtherSub,
              trailing: const Icon(Symbols.chevron_right_rounded, color: AppColors.ink300),
              onTap: () => context.push('/discover/clubs'),
            ),
          ],
        ),
      ),
    ];
  }
}

enum _Step { done, now, todo }

class _JoinTimeline extends StatelessWidget {
  const _JoinTimeline({required this.steps});
  final List<(_Step, String, String)> steps;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < steps.length; i++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 30,
                child: Column(
                  children: [
                    _dot(steps[i].$1),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: steps[i].$1 == _Step.done ? AppColors.court600 : AppColors.line,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 18 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$2,
                        style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: steps[i].$1 == _Step.todo ? AppColors.muted : null),
                      ),
                      Text(steps[i].$3, style: AppText.small),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ).animate(delay: (150 * i).ms).fadeIn(duration: 400.ms).slideX(begin: .05, end: 0),
    ],
  );

  Widget _dot(_Step s) => switch (s) {
    _Step.done => Container(
      width: 20,
      height: 20,
      decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle),
      child: const Icon(Symbols.check_rounded, size: 14, color: Colors.white),
    ),
    _Step.now =>
      Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(color: AppColors.gold400, shape: BoxShape.circle),
          )
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .boxShadow(
            begin: BoxShadow(color: AppColors.gold400.withValues(alpha: .25), spreadRadius: 5),
            end: BoxShadow(color: AppColors.gold400.withValues(alpha: 0), spreadRadius: 9),
            borderRadius: BorderRadius.circular(99),
            duration: 900.ms,
          ),
    _Step.todo => Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.ink300, width: 2),
      ),
    ),
  };
}

/// Self-drawing check (circle 0–.8, tick .55–1).
class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 96;
    final p = Paint()
      ..color = AppColors.court600
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final ct = AppMotion.easeOut.transform((t / .8).clamp(0, 1));
    canvas.drawArc(Rect.fromCircle(center: Offset(48 * s, 48 * s), radius: 44 * s), -1.5708, 6.2832 * ct, false, p..strokeWidth = 6 * s);
    final kt = AppMotion.easeOut.transform(((t - .55) / .45).clamp(0, 1));
    if (kt > 0) {
      final path = Path()
        ..moveTo(30 * s, 49 * s)
        ..lineTo(42 * s, 61 * s)
        ..lineTo(66 * s, 35 * s);
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * kt), p..strokeWidth = 7 * s);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}
