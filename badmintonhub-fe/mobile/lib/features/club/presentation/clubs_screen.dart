// CLB của tôi (tab CLB) — mirrors prototype/pages/club/clubs.html.
// Data: GET /me/clubs + /me/club-requests (signed in) or the CANON mock (preview). Long-press → PUT /me/primary-club.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/data/auth_providers.dart';
import '../data/club_mock.dart';
import '../data/club_models.dart';
import '../data/club_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_monogram.dart';
import 'widgets/club_motion.dart';

enum _Tab { managed, joined, pending, invites }

class ClubsScreen extends ConsumerStatefulWidget {
  const ClubsScreen({super.key});
  @override
  ConsumerState<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends ConsumerState<ClubsScreen> {
  _Tab _tab = _Tab.managed;
  bool _tabChosen = false;
  MyClubsData? _src;
  String? _mainId;
  var _managed = <MyClub>[];
  var _joined = <MyClub>[];
  var _pending = <MyPendingRequest>[];
  var _invites = <MyInvitation>[];
  final _acceptedIds = <String>{};
  final _removing = <String, double>{}; // id → slide direction
  String? _accepting;

  bool get _live => ref.read(clubLiveModeProvider) == true;

  /// Copies a fresh server/mock snapshot into the local (optimistically edited) lists.
  void _sync(MyClubsData d) {
    _src = d;
    _mainId = d.primaryId;
    _managed = d.clubs.where((c) => c.manages).toList();
    _joined = d.clubs.where((c) => !c.manages).toList();
    _pending = [...d.pending];
    _invites = [...d.invitations];
    _removing.clear();
    if (!_tabChosen && _managed.isEmpty && _joined.isNotEmpty) _tab = _Tab.joined;
  }

  int _count(_Tab t) => switch (t) {
    _Tab.managed => _managed.length,
    _Tab.joined => _joined.length,
    _Tab.pending => _pending.length,
    _Tab.invites => _invites.length,
  };

  String get _mainName => [..._managed, ..._joined].where((c) => c.id == _mainId).firstOrNull?.name.replaceFirst('CLB ', '') ?? '';

  void _toast(Object e) => showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);

  Future<void> _setMain(MyClub c) async {
    if (c.id == _mainId) return;
    HapticFeedback.mediumImpact();
    final prev = _mainId;
    setState(() => _mainId = c.id);
    showRallyToast(context, context.l10n.clubsSetMainToast(c.name.replaceFirst('CLB ', '')), icon: Symbols.verified_rounded);
    if (!_live) return;
    try {
      await ref.read(clubActionsProvider).setPrimary(c.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _mainId = prev);
      _toast(e);
    }
  }

  Future<void> _withdraw(MyPendingRequest r) async {
    if (_live) {
      try {
        await ref.read(clubActionsProvider).withdrawRequest(r.id);
      } on ApiException catch (e) {
        if (mounted) _toast(e);
        return;
      }
    }
    if (mounted) setState(() => _removing[r.id] = 1);
  }

  Future<void> _decline(MyInvitation i) async {
    if (_live) {
      try {
        await ref.read(clubActionsProvider).declineInvitation(i.id);
      } on ApiException catch (e) {
        if (mounted) _toast(e);
        return;
      }
    }
    if (mounted) setState(() => _removing[i.id] = -1);
  }

  Future<void> _accept(MyInvitation i) async {
    setState(() => _accepting = i.id);
    try {
      if (_live) {
        await ref.read(clubActionsProvider).acceptInvitation(i.id);
      } else {
        await Future<void>.delayed(500.ms);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _accepting = null);
      _toast(e);
      return;
    }
    if (!mounted) return;
    showClubConfetti(context);
    setState(() => _removing[i.id] = 1);
  }

  void _removed(String id) {
    final inv = _invites.where((i) => i.id == id).firstOrNull;
    final req = _pending.where((r) => r.id == id).firstOrNull;
    setState(() {
      _removing.remove(id);
      _pending.removeWhere((r) => r.id == id);
      _invites.removeWhere((i) => i.id == id);
    });
    if (req != null) showRallyToast(context, context.l10n.clubsWithdrawnToast(req.name), icon: Symbols.undo_rounded);
    if (inv != null && _accepting == inv.id) {
      setState(() {
        _accepting = null;
        _acceptedIds.add(inv.id);
        _joined.insert(
          0,
          MyClub(
            id: inv.id,
            name: inv.name,
            monogram: inv.mono,
            palette: MonoPalettes.night,
            role: ClubRole.member,
            roleLabel: ClubRole.member.label,
            memberCount: inv.members + 1,
            venue: inv.area,
            days: const {},
            isPrimary: false,
            joinMode: JoinMode.approve,
            chairman: inv.fromName,
            fund: 0,
          ),
        );
        _tab = _Tab.joined;
      });
      showRallyToast(context, context.l10n.clubsWelcomeToast(inv.name), icon: Symbols.celebration_rounded);
      // The accepted club now has a real id on the server: re-read the list so its card links to it.
      if (_live) ref.read(clubActionsProvider).refreshMyClubs();
    } else if (inv != null) {
      showRallyToast(context, context.l10n.clubsDeclinedToast(inv.name), icon: Symbols.close_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myClubListProvider);
    final data = async.value;
    if (data != null && !identical(data, _src)) _sync(data);
    final live = ref.watch(clubLiveModeProvider) == true;
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final me = ref.watch(meProvider);
    final kicker = live ? (user?.displayName ?? '') : '${me.name} · ${me.tier}';

    final List<Widget> sections;
    if (data == null && async.hasError) {
      sections = [ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(myClubListProvider))];
    } else if (data == null) {
      sections = [const ClubSkeleton(cards: 2)];
    } else {
      final total = _managed.length + _joined.length;
      final nothing = total == 0 && _pending.isEmpty && _invites.isEmpty;
      sections = [
        _Summary(
          mainName: _mainName,
          total: total,
          counts: {for (final t in _Tab.values) t: _count(t)},
          active: _tab,
          onTap: (t) => setState(() {
            _tab = t;
            _tabChosen = true;
          }),
        ),
        const _Actions(),
        if (nothing)
          const _NoClubs()
        else
          // `section.flex-col.gap-3`: segmented (`.seg-4`) + panel + hint.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClubSegmented<_Tab>(
                segments: {
                  _Tab.managed: context.l10n.clubsTabManaged,
                  _Tab.joined: context.l10n.clubsTabJoined,
                  _Tab.pending: context.l10n.commonPendingApproval,
                  _Tab.invites: context.l10n.clubsTabInvites,
                },
                badges: {_Tab.pending: _pending.length, _Tab.invites: _invites.length},
                value: _tab,
                fontSize: 12,
                onChanged: (t) => setState(() {
                  _tab = t;
                  _tabChosen = true;
                }),
              ),
              const SizedBox(height: 12),
              KeyedSubtree(key: ValueKey(_tab), child: _panel()),
              if ([..._managed, ..._joined, ..._pending].isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Symbols.touch_app_rounded, size: 16, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(context.l10n.clubsLongPressHint, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 11.5)),
                    ),
                  ],
                ),
              ],
            ],
          ),
      ];
    }
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
        appBar: RallyAppBar(
          kicker: kicker,
          title: context.l10n.clubsTitle,
          actions: [
            RallyIconButton(icon: Symbols.qr_code_scanner_rounded, tooltip: context.l10n.clubsScanQr, onPressed: () => context.push('/scan')),
            RallyIconButton(
              icon: Symbols.notifications_rounded,
              tooltip: context.l10n.commonNotifications,
              badge: true,
              onPressed: () => context.go('/notifications'),
            ),
          ],
        ),
        children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
      ),
    );
  }

  Widget _panel() {
    final cards = <Widget>[];
    switch (_tab) {
      case _Tab.managed:
        for (final c in _managed) {
          cards.add(_managedCard(c));
        }
      case _Tab.joined:
        for (final c in _joined) {
          cards.add(_acceptedIds.contains(c.id) ? _newJoinedCard(c) : _joinedCard(c));
        }
      case _Tab.pending:
        for (final r in _pending) {
          cards.add(
            ClubRemovable(
              key: ValueKey(r.id),
              removing: _removing.containsKey(r.id),
              direction: _removing[r.id] ?? 1,
              onRemoved: () => _removed(r.id),
              child: _pendingCard(r),
            ),
          );
        }
      case _Tab.invites:
        for (final i in _invites) {
          cards.add(
            ClubRemovable(
              key: ValueKey(i.id),
              removing: _removing.containsKey(i.id),
              direction: _removing[i.id] ?? 1,
              onRemoved: () => _removed(i.id),
              child: _inviteCard(i),
            ),
          );
        }
    }
    if (cards.isEmpty) return _Empty(tab: _tab);
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: ClubCardIn(index: i, child: cards[i]),
          ),
      ],
    );
  }

  // ── Cards ──

  /// `.club-card` shell: `.card` + 2px outer ring when main (court) / just joined (lime), 3D tilt for club cards
  /// (`data-tilt="4"`), press-and-hold → set as main club (`.is-pressing` scale .98).
  Widget _shell({required MyClub? club, required Widget child, VoidCallback? onTap, bool highlightNew = false}) {
    final isMain = club != null && club.id == _mainId;
    final ring = isMain ? AppColors.court600 : (highlightNew ? AppColors.lime500 : null);
    final card = ClubPressable(
      scale: .98,
      onTap: onTap,
      onLongPress: club == null ? null : () => _setMain(club),
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.easeOut,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: ring == null
              ? AppShadows.card
              : [
                  BoxShadow(color: ring, spreadRadius: 2),
                  BoxShadow(
                    color: (isMain ? AppColors.court600 : const Color(0xFF7FA300)).withValues(alpha: isMain ? .5 : .55),
                    blurRadius: 40,
                    spreadRadius: -18,
                    offset: const Offset(0, 18),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
    return club == null ? card : RallyTilt(maxDeg: 4, borderRadius: AppRadius.card, child: card);
  }

  Widget _head({
    required String mono,
    required MonoPalette palette,
    required List<Widget> chips,
    required String name,
    required List<(IconData, String)> meta,
    bool more = true,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClubMonogram(text: mono, palette: palette),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 6, runSpacing: 4, children: chips),
            const SizedBox(height: 4),
            Text(name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            ClubMeta([
              for (final m in meta)
                if (m.$2.isNotEmpty) m,
            ]),
          ],
        ),
      ),
      if (more) ...[
        const SizedBox(width: 12),
        // `.icon-btn.-mr-2.-mt-1`: 42px hit area pulled 8px right / 4px up.
        SizedBox(
          width: 34,
          height: 38,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: -4,
                width: 42,
                height: 42,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: context.l10n.commonOptions,
                  onPressed: () => showRallyToast(context, context.l10n.clubsLongPressCardHint, icon: Symbols.touch_app_rounded),
                  icon: const Icon(Symbols.more_vert_rounded, size: 22, weight: 500, color: AppColors.ink900),
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  /// Schedule + fund strip. TODO(api): fund balance arrives with F08 (Sprint 4) — "—" when signed in.
  Widget _softGrid(MyClub c) {
    final (days, time) = scheduleText(c.days);
    return RallyCard(
      tone: CardTone.soft,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.clubsFixedSchedule, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(days, style: AppText.label.copyWith(height: 1.5)),
                    if (time != null) Text(' $time', style: AppText.num(13, color: AppColors.muted, height: 1.5)),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(context.l10n.clubsFund, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
              Text(c.fund == null ? '—' : fmtMoney(c.fund!), style: AppText.num(15, color: AppColors.court600, height: 1.5)),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _mainChip(MyClub c) => [
    if (c.id == _mainId)
      ClubChip(
        label: context.l10n.clubsMainChip,
        tone: ChipTone.court,
        leading: const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: AppColors.court600),
      ).animate(key: ValueKey('main-${c.id}')).scaleXY(begin: .5, end: 1, duration: 450.ms, curve: AppMotion.spring),
  ];

  Widget _roleChip(MyClub c) => c.role == ClubRole.chairman
      ? ClubChip(
          label: context.l10n.clubsRoleChairman,
          tone: ChipTone.ink,
          leading: const Icon(Symbols.shield_person_rounded, fill: 1, size: 14, color: AppColors.lime400),
        )
      : ClubChip(
          label: c.roleLabel.isEmpty ? context.l10n.clubsRoleCommittee : c.roleLabel,
          tone: ChipTone.gold,
          leading: const Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText),
        );

  /// Managed club (chairman / treasurer / pro committee): to-dos + invite.
  Widget _managedCard(MyClub c) => _shell(
    club: c,
    onTap: () => context.go('/clubs/${c.id}'),
    child: Column(
      children: [
        _head(
          mono: c.monogram,
          palette: c.palette,
          chips: [
            _roleChip(c),
            if (c.foundedLabel != null) ClubChip(label: c.foundedLabel!),
            ..._mainChip(c),
          ],
          name: c.name,
          meta: [(Symbols.groups_rounded, context.l10n.clubsMemberCount(c.memberCount)), (Symbols.location_on_rounded, c.venue)],
        ),
        const SizedBox(height: 12),
        _softGrid(c),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // TODO(api): pending expense approvals arrive with F08 (Sprint 4); preview count only.
                  if (c.pendingExpenses > 0)
                    _Todo(n: c.pendingExpenses, label: context.l10n.clubsTodoExpenses, onTap: () => context.push('/clubs/${c.id}/fund/approvals')),
                  if (c.pendingJoinRequests > 0)
                    _Todo(n: c.pendingJoinRequests, label: context.l10n.clubsTodoRequests, court: true, onTap: () => context.go('/clubs/${c.id}/members')),
                  if (c.pendingExpenses == 0 && c.joinMode == JoinMode.approve)
                    ClubChip(label: context.l10n.clubsApprovalMode, icon: Symbols.lock_person_rounded),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RallyButton(
              label: context.l10n.clubsInvite,
              icon: Symbols.qr_code_2_rounded,
              variant: ButtonVariant.ghost,
              size: ButtonSize.sm,
              onPressed: () => context.push('/clubs/${c.id}/invite'),
            ),
          ],
        ),
      ],
    ),
  );

  /// Plain membership: read-only fund, next session, share.
  Widget _joinedCard(MyClub c) => _shell(
    club: c,
    onTap: () => context.go('/clubs/${c.id}'),
    child: Column(
      children: [
        _head(
          mono: c.monogram,
          palette: c.palette,
          chips: [
            ClubChip(label: context.l10n.commonMembers),
            ClubChip(label: context.l10n.clubsFundReadOnly, tone: ChipTone.outline),
            ..._mainChip(c),
          ],
          name: c.name,
          meta: [
            (Symbols.groups_rounded, context.l10n.clubsMemberCount(c.memberCount)),
            c.chairman != null ? (Symbols.person_rounded, context.l10n.clubsChairmanShort(c.chairman!)) : (Symbols.location_on_rounded, c.venue),
          ],
        ),
        const SizedBox(height: 12),
        _softGrid(c),
        const SizedBox(height: 12),
        Row(
          children: [
            // TODO(api): next session comes from the sessions feature; preview label only.
            Expanded(
              child: c.nextSessionLabel == null
                  ? const SizedBox.shrink()
                  : ClubChip(label: c.nextSessionLabel!, icon: Symbols.event_available_rounded, tone: ChipTone.limeSoft),
            ),
            const SizedBox(width: 8),
            RallyButton(
              label: context.l10n.commonShare,
              icon: Symbols.ios_share_rounded,
              variant: ButtonVariant.ghost,
              size: ButtonSize.sm,
              onPressed: () => showRallyToast(context, context.l10n.clubsReferralCopied(c.name), icon: Symbols.link_rounded),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _newJoinedCard(MyClub c) => _shell(
    club: c,
    highlightNew: true,
    onTap: () => _live ? context.go('/clubs') : showRallyToast(context, context.l10n.clubsPageComingSoon(c.name), icon: Symbols.groups_rounded),
    child: Column(
      children: [
        _head(
          mono: c.monogram,
          palette: MonoPalettes.night,
          chips: [
            ClubChip(label: context.l10n.commonMembers),
            ClubChip(
              label: context.l10n.clubsNewcomer,
              tone: ChipTone.limeSoft,
              leading: const Icon(Symbols.celebration_rounded, fill: 1, size: 14, color: AppColors.limeText),
            ),
            ..._mainChip(c),
          ],
          name: c.name,
          meta: [
            (Symbols.groups_rounded, context.l10n.clubsMemberCount(c.memberCount)),
            (Symbols.person_rounded, context.l10n.clubsInvitedBy(c.chairman ?? '')),
          ],
          more: false,
        ),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          child: Row(
            children: [
              const Icon(Symbols.event_repeat_rounded, size: 18, color: AppColors.court600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.l10n.clubsNewcomerNote, style: AppText.body.copyWith(fontSize: 12.5, color: AppColors.ink700)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _pendingCard(MyPendingRequest r) => _shell(
    club: null,
    onTap: () => showRallyToast(context, context.l10n.clubsPendingToast(r.name), icon: Symbols.hourglass_top_rounded),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _head(
          mono: r.mono,
          palette: r.palette,
          chips: [ClubChip(label: context.l10n.commonPendingApproval, icon: Symbols.hourglass_top_rounded, tone: ChipTone.gold)],
          name: r.name,
          meta: [(Symbols.groups_rounded, context.l10n.clubsMemberCount(r.members)), (Symbols.location_on_rounded, r.place)],
          more: false,
        ),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: _MiniTimeline(
            items: [
              (_Dot.done, context.l10n.clubsRequestSent, r.sentAt.isEmpty ? '' : ' · ${r.sentAt}'),
              (_Dot.now, context.l10n.clubsAwaitingChairman, ''),
              if (r.expiresAt.isNotEmpty) (_Dot.todo, '', context.l10n.clubsAutoExpire(r.expiresAt)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: Text(context.l10n.clubsApprovalMode, style: AppText.small)),
            const SizedBox(width: 8),
            RallyButton(
              label: context.l10n.clubsWithdrawRequest,
              icon: Symbols.undo_rounded,
              variant: ButtonVariant.dangerSoft,
              size: ButtonSize.sm,
              onPressed: () => _withdraw(r),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _inviteCard(MyInvitation i) => _shell(
    club: null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            RallyAvatar(initials: i.fromInitials, tint: i.fromTint, size: AvatarSize.sm),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                  children: [
                    TextSpan(text: i.fromName, style: AppText.smallStrong),
                    TextSpan(text: context.l10n.clubsInvitedYouOn(i.date)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _head(
          mono: i.mono,
          palette: i.palette,
          chips: const [],
          name: i.name,
          meta: [
            (Symbols.groups_rounded, context.l10n.clubsMemberCount(i.members)),
            // Preview-only flavour line (the API has no play-time tag for clubs yet).
            if (i.area.isNotEmpty) (Symbols.dark_mode_rounded, 'Chơi buổi tối'),
            (Symbols.location_on_rounded, i.area),
          ],
          more: false,
        ),
        if (i.quote.isNotEmpty) ...[
          const SizedBox(height: 12),
          RallyCard(
            tone: CardTone.soft,
            child: Text(i.quote, style: AppText.body.copyWith(fontSize: 13, color: AppColors.ink700)),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 10,
              child: RallyButton(
                label: context.l10n.commonReject,
                icon: Symbols.close_rounded,
                variant: ButtonVariant.ghost,
                onPressed: _accepting == null ? () => _decline(i) : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 16,
              child: RallyButton(
                label: _accepting == i.id ? context.l10n.clubsJoining : context.l10n.clubsAccept,
                icon: Symbols.check_rounded,
                loading: _accepting == i.id,
                onPressed: _accepting == null ? () => _accept(i) : null,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Signed in, no club / request / invitation yet: create one or enter an invite code.
class _NoClubs extends StatelessWidget {
  const _NoClubs();
  @override
  Widget build(BuildContext context) => RallyCard(
    tone: CardTone.flat,
    child: RallyStateView(
      icon: Symbols.groups_rounded,
      title: context.l10n.clubsNoClubsTitle,
      message: context.l10n.clubsNoClubsMessage,
      primaryLabel: context.l10n.clubsCreate,
      onPrimary: () => context.push('/new/club'),
      secondaryLabel: context.l10n.clubsEnterCode,
      onSecondary: () => context.push('/scan'),
    ),
  );
}

// ── Pieces ──

class _Summary extends StatelessWidget {
  const _Summary({required this.mainName, required this.total, required this.counts, required this.active, required this.onTap});
  final String mainName;
  final int total;
  final Map<_Tab, int> counts;
  final _Tab active;
  final ValueChanged<_Tab> onTap;
  @override
  Widget build(BuildContext context) {
    final tiles = <(_Tab, String, Color)>[
      (_Tab.managed, context.l10n.clubsSummaryManaged, AppColors.lime400),
      (_Tab.joined, context.l10n.clubsSummaryJoined, Colors.white),
      (_Tab.pending, context.l10n.clubsSummaryPending, Colors.white),
      (_Tab.invites, context.l10n.clubsSummaryInvites, AppColors.gold400),
    ];
    return RallyHeroCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Flexible(
                flex: 0,
                child: AnimatedSwitcher(
                  duration: AppMotion.base,
                  child: ClubChip(
                    key: ValueKey(mainName),
                    label: total == 0 ? context.l10n.clubsNoMainClub : context.l10n.clubsMainClubName(mainName),
                    tone: ChipTone.glass,
                    leading: Icon(total == 0 ? Symbols.info_rounded : Symbols.verified_rounded, fill: 1, size: 14, color: AppColors.lime400),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  total > 0 ? context.l10n.clubsYouAreIn(total) : context.l10n.clubsNoneYet,
                  textAlign: TextAlign.right,
                  style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white60),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: ClubPressable(
                    scale: .94,
                    onTap: () => onTap(tiles[i].$1),
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
                      decoration: BoxDecoration(
                        color: active == tiles[i].$1 ? AppColors.lime400.withValues(alpha: .14) : Colors.white.withValues(alpha: .07),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: active == tiles[i].$1 ? AppColors.lime400.withValues(alpha: .35) : Colors.transparent),
                      ),
                      child: Column(
                        children: [
                          Text(
                                '${counts[tiles[i].$1]}',
                                style: AppText.num(24, color: tiles[i].$3, height: 28 / 24),
                              )
                              .animate(key: ValueKey('${tiles[i].$1}-${counts[tiles[i].$1]}'))
                              .scaleXY(begin: 1.35, end: 1, duration: 400.ms, curve: AppMotion.spring),
                          Text(
                            tiles[i].$2,
                            textAlign: TextAlign.center,
                            style: AppText.small.copyWith(
                              fontSize: 10.5,
                              height: 13 / 10.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: .62),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions();
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, Color, String)>[
      (Symbols.add_circle_rounded, context.l10n.clubsCreate, AppColors.ink900, AppColors.lime400, '/new/club'),
      (Symbols.travel_explore_rounded, context.l10n.clubsFind, AppColors.court100, AppColors.court600, '/discover/clubs'),
      (Symbols.qr_code_scanner_rounded, context.l10n.clubsScanOrCodeTile, AppColors.lime100, AppColors.limeText, '/scan'),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: ClubPressable(
                scale: .94,
                onTap: () => context.push(items[i].$5),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.card),
                  child: Column(
                    children: [
                      IconTile(icon: items[i].$1, bg: items[i].$3, fg: items[i].$4),
                      const SizedBox(height: 7),
                      Text(
                        items[i].$2,
                        textAlign: TextAlign.center,
                        style: AppText.label.copyWith(fontSize: 12, height: 15 / 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.todo` pill with a pulsing count.
class _Todo extends StatelessWidget {
  const _Todo({required this.n, required this.label, required this.onTap, this.court = false});
  final int n;
  final String label;
  final VoidCallback onTap;
  final bool court;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = court ? (AppColors.court100, AppColors.court700, AppColors.court600) : (AppColors.coral100, AppColors.coral600, AppColors.coral500);
    return ClubPressable(
      scale: .94,
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.fromLTRB(4, 0, 10, 0),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  child: Text('$n', style: AppText.num(11.5, color: Colors.white)),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .boxShadow(
                  begin: BoxShadow(color: dot.withValues(alpha: .45)),
                  end: BoxShadow(color: dot.withValues(alpha: 0), spreadRadius: 5),
                  borderRadius: BorderRadius.circular(99),
                  duration: 1100.ms,
                ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppText.smallStrong.copyWith(color: fg),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Dot { done, now, todo }

class _MiniTimeline extends StatelessWidget {
  const _MiniTimeline({required this.items});
  final List<(_Dot, String, String)> items;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < items.length; i++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                // `.tl li::before` at left −22 (13px dot), `::after` 1.5px rail at left −16.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: switch (items[i].$1) {
                          _Dot.done => AppColors.court600,
                          _Dot.now => AppColors.gold400,
                          _Dot.todo => Colors.white,
                        },
                        border: items[i].$1 == _Dot.todo ? Border.all(color: AppColors.ink300, width: 2) : null,
                        boxShadow: items[i].$1 == _Dot.now ? [BoxShadow(color: AppColors.gold400.withValues(alpha: .25), spreadRadius: 4)] : null,
                      ),
                    ),
                    if (i < items.length - 1)
                      Expanded(
                        child: Container(width: 1.5, margin: const EdgeInsets.only(left: 6, top: 2), color: AppColors.line),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: i < items.length - 1 ? 10 : 0),
                  child: Text.rich(
                    TextSpan(
                      style: AppText.body.copyWith(fontSize: 12.5, height: 17 / 12.5, color: items[i].$1 == _Dot.todo ? AppColors.muted : AppColors.text),
                      children: [
                        if (items[i].$2.isNotEmpty)
                          TextSpan(
                            text: items[i].$2,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        TextSpan(text: items[i].$3),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.tab});
  final _Tab tab;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (icon, title, desc, cta, ctaIcon, route, primary) = switch (tab) {
      _Tab.managed => (
        Symbols.shield_person_rounded,
        l.clubsEmptyManagedTitle,
        l.clubsEmptyManagedDesc,
        l.clubsCreate,
        Symbols.add_circle_rounded,
        '/new/club',
        true,
      ),
      _Tab.joined => (
        Symbols.groups_rounded,
        l.clubsEmptyJoinedTitle,
        l.clubsEmptyJoinedDesc,
        l.clubsFind,
        Symbols.travel_explore_rounded,
        '/discover/clubs',
        true,
      ),
      _Tab.pending => (
        Symbols.hourglass_empty_rounded,
        l.clubsEmptyPendingTitle,
        l.clubsEmptyPendingDesc,
        l.clubsFind,
        Symbols.travel_explore_rounded,
        '/discover/clubs',
        false,
      ),
      _Tab.invites => (
        Symbols.mark_email_read_rounded,
        l.clubsEmptyInvitesTitle,
        l.clubsEmptyInvitesDesc,
        l.clubsScanOrCode,
        Symbols.qr_code_scanner_rounded,
        '/scan',
        false,
      ),
    };
    return ClubCardIn(
      index: 0,
      duration: 600,
      child: RallyCard(
        tone: CardTone.flat,
        padding: const EdgeInsets.fromLTRB(18, 28, 18, 22),
        child: Column(
          children: [
            // `.empty-art`: 92px tile, two dashed rings (inset −10 / −22) spinning in opposite directions; rings overflow the box.
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: -22,
                    top: -22,
                    right: -22,
                    bottom: -22,
                    child: const _DashedRing(size: 136, opacity: .5).animate(onPlay: (c) => c.repeat()).rotate(begin: 0, end: -1, duration: 26.seconds),
                  ),
                  Positioned(
                    left: -10,
                    top: -10,
                    right: -10,
                    bottom: -10,
                    child: const _DashedRing(size: 112).animate(onPlay: (c) => c.repeat()).rotate(begin: 0, end: 1, duration: 18.seconds),
                  ),
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(30)),
                    child: Icon(icon, size: 40, color: AppColors.ink400),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: AppText.h3, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(desc, style: AppText.small.copyWith(fontSize: 12.5, height: 1.45), textAlign: TextAlign.center),
            ),
            const SizedBox(height: 16),
            RallyButton(
              label: cta,
              icon: ctaIcon,
              size: ButtonSize.sm,
              variant: primary ? ButtonVariant.primary : ButtonVariant.ghost,
              onPressed: () => context.push(route),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRing extends StatelessWidget {
  const _DashedRing({required this.size, this.opacity = 1});
  final double size;
  final double opacity;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: opacity,
    child: CustomPaint(size: Size.square(size), painter: _DashPainter()),
  );
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.ink300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = size.width / 2 - 1;
    const n = 40;
    for (var i = 0; i < n; i++) {
      final a = i / n * 6.283185307;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a, 6.283185307 / n * .55, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
