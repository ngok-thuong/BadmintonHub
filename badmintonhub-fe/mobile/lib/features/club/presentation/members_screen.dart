// Thành viên CLB — mirrors prototype/pages/club/members.html (ClubTabBar `members`).
// Data: GET /clubs/{id}/members (cursor), …/members/stats, …/join-requests?status=pending; approve / reject;
// "Tuỳ chọn thêm" → đặt CLB chính (PUT /me/primary-club) · rời CLB (DELETE …/members/me).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart';
import '../data/club_models.dart';
import '../data/club_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_motion.dart';

enum _F { all, admin, debt, pending }

enum _Req { idle, busy, approved, rejected }

class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  final _q = TextEditingController();
  _F _f = _F.all;
  final _req = <String, _Req>{};
  final _collapsing = <String>{};
  final _gone = <String>{};
  final _shake = <String, int>{};

  /// Preview only: the approved applicant is appended locally (the API re-reads the directory instead).
  Player? _newMember;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool get _live => ref.read(clubLiveModeProvider) == true;

  void _toast(Object e) => showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);

  Future<void> _approve(JoinRequestView r) async {
    if (_live) {
      setState(() => _req[r.id] = _Req.busy);
      try {
        await ref.read(clubActionsProvider).approve(widget.id, r.id, refresh: false);
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _req[r.id] = _Req.idle);
        return _toast(e);
      }
      if (!mounted) return;
    }
    setState(() => _req[r.id] = _Req.approved);
    showClubConfetti(context, count: 40);
    showRallyToast(context, context.l10n.membersApprovedToast(r.player.name), icon: Symbols.how_to_reg_rounded);
    await Future<void>.delayed(900.ms);
    if (mounted) setState(() => _collapsing.add(r.id));
  }

  Future<void> _reject(JoinRequestView r) async {
    if (_live) {
      setState(() => _req[r.id] = _Req.busy);
      try {
        await ref.read(clubActionsProvider).reject(widget.id, r.id, refresh: false);
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _req[r.id] = _Req.idle);
        return _toast(e);
      }
      if (!mounted) return;
    }
    setState(() => _shake[r.id] = (_shake[r.id] ?? 0) + 1);
    showRallyToast(context, context.l10n.membersRejectedToast(r.player.name), icon: Symbols.person_remove_rounded);
    await Future<void>.delayed(380.ms);
    if (!mounted) return;
    setState(() {
      _req[r.id] = _Req.rejected;
      _collapsing.add(r.id);
    });
  }

  void _collapsed(JoinRequestView r) {
    setState(() {
      if (_req[r.id] == _Req.approved && !_live) _newMember = r.player;
      _gone.add(r.id);
      _collapsing.remove(r.id);
    });
    if (_live) ref.read(clubActionsProvider).refreshClub(widget.id);
  }

  String _searchKey(ClubMember m) {
    final p = m.player;
    return '${p.name} ${m.roleLabel ?? p.role.label} ${p.elo ?? ''} ${m.restricted ? 'nợ' : ''} ${p.isMe ? 'bạn' : ''}'.toLowerCase();
  }

  bool _isAdmin(Player p) => p.role == ClubRole.chairman || p.role == ClubRole.treasurer || p.role == ClubRole.proCommittee;

  void _openAccess(ClubMember m, {String? tab}) => context.push('/clubs/${widget.id}/members/${m.memberId}/access${tab == null ? '' : '?tab=$tab'}');

  String _sentLine(JoinRequestView r) {
    if (r.mockSentLine != null) return r.mockSentLine!;
    final at = r.sentAt;
    final when = at == null
        ? ''
        : (DateUtils.isSameDay(at, DateTime.now())
              ? context.l10n.membersSentToday(DateFormat('HH:mm').format(at))
              : context.l10n.membersSentOn(fmtDateFull(at)));
    return r.viaInvite ? '$when${context.l10n.membersViaInviteSuffix}' : when;
  }

  Future<void> _more(ClubDetail? club) async {
    final l = context.l10n;
    final action = await showRallySheet<String>(
      context,
      title: l.membersMoreOptions,
      child: Builder(
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RallyListRow(
              divider: false,
              leading: const IconTile(icon: Symbols.verified_rounded, bg: AppColors.court100, fg: AppColors.court600),
              title: l.membersSetPrimary,
              subtitle: club?.isPrimary == true ? l.membersAlreadyPrimary : l.membersSetPrimarySub,
              onTap: club?.isPrimary == true ? null : () => Navigator.of(ctx).pop('primary'),
            ),
            RallyListRow(
              leading: const IconTile(icon: Symbols.logout_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
              title: l.membersLeaveClub,
              subtitle: l.membersLeaveClubSub,
              onTap: () => Navigator.of(ctx).pop('leave'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    final name = club?.name ?? '';
    if (action == 'primary') {
      try {
        if (_live) await ref.read(clubActionsProvider).setPrimary(widget.id);
        if (mounted) showRallyToast(context, l.clubsSetMainToast(name.replaceFirst('CLB ', '')), icon: Symbols.verified_rounded);
      } on ApiException catch (e) {
        if (mounted) _toast(e);
      }
      return;
    }
    final ok = await showRallySheet<bool>(
      context,
      title: l.membersLeaveConfirmTitle(name),
      child: Builder(
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.membersLeaveConfirmBody, style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: RallyButton(label: l.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop(false)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RallyButton(
                    label: l.membersLeaveClub,
                    icon: Symbols.logout_rounded,
                    variant: ButtonVariant.danger,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      if (_live) await ref.read(clubActionsProvider).leave(widget.id);
    } on ApiException catch (e) {
      // CHAIRMAN_MUST_TRANSFER: the server explains that the chairman has to hand over first.
      if (mounted) _toast(e);
      return;
    }
    if (!mounted) return;
    showRallyToast(context, l.membersLeftToast(name), icon: Symbols.logout_rounded);
    context.go('/clubs');
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(clubLiveModeProvider) == true;
    final membersAsync = ref.watch(clubMembersProvider(widget.id));
    final page = membersAsync.value;
    final club = ref.watch(clubDetailProvider(widget.id)).value;
    final stats = ref.watch(clubMemberStatsProvider(widget.id)).value;
    final reqs = (ref.watch(clubJoinRequestsProvider(widget.id)).value ?? const <JoinRequestView>[]).where((r) => !_gone.contains(r.id)).toList();
    final canAccess = club?.can('roles.assign') ?? false;
    // Tabs / buttons follow the caller's permissions (F04 §2.2) so no role opens something that answers 403.
    final canApprove = ref.watch(clubCanProvider((widget.id, 'members.approve')));
    final canInvite = ref.watch(clubCanProvider((widget.id, 'members.invite')));
    final canAudit = ref.watch(clubCanProvider((widget.id, 'audit.view')));
    if (!canApprove && _f == _F.pending) _f = _F.all;

    final List<Widget> body;
    if (page == null) {
      body = [
        if (membersAsync.hasError)
          ClubErrorView(error: membersAsync.error!, onRetry: () => ref.invalidate(clubMembersProvider(widget.id)))
        else
          const ClubSkeleton(hero: false),
      ];
    } else {
      final newcomer = _newMember == null ? null : ClubMember(player: _newMember!, userId: _newMember!.id);
      final all = [...page.items, ?newcomer];
      final total = (stats?.total ?? club?.memberCount ?? page.items.length) + (newcomer == null ? 0 : 1);
      final q = _q.text.trim().toLowerCase();
      final shown = all.where((m) {
        final tagOk = switch (_f) {
          _F.all => true,
          _F.admin => _isAdmin(m.player),
          _F.debt => m.restricted,
          _F.pending => false,
        };
        return tagOk && (q.isEmpty || _searchKey(m).contains(q));
      }).toList();
      final shownReqs = (_f == _F.all || _f == _F.pending)
          ? reqs.where((r) => q.isEmpty || r.player.name.toLowerCase().contains(q)).toList()
          : const <JoinRequestView>[];
      final counts = {
        for (final r in [ClubRole.chairman, ClubRole.treasurer, ClubRole.proCommittee]) r: stats?.byRole[r] ?? all.where((m) => m.player.role == r).length,
      };
      final plain = (total - counts.values.fold<int>(0, (a, b) => a + b)).clamp(0, 1 << 20);
      final limit = stats?.memberLimit ?? club?.memberLimit;
      body = [
        _summary(total, counts, plain, reqs.length, canApprove: canApprove, canInvite: canInvite),
        if (limit != null && total > limit) _planBanner(total, limit),
        Column(
          children: [
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.l10n.membersSearchHint,
                prefixIcon: const Icon(Symbols.search_rounded, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 12),
            ClubSegmented<_F>(
              segments: {
                _F.all: context.l10n.commonAll,
                _F.admin: context.l10n.membersFilterAdmin,
                _F.debt: context.l10n.membersFilterDebt,
                if (canApprove) _F.pending: context.l10n.commonPendingApproval,
              },
              value: _f,
              onChanged: (v) => setState(() => _f = v),
            ),
          ],
        ),
        if (shownReqs.isNotEmpty) _requests(shownReqs),
        if (_f == _F.pending && reqs.isEmpty)
          RallyCard(
            tone: CardTone.flat,
            child: Column(
              children: [
                const Icon(Symbols.inbox_rounded, color: AppColors.ink300),
                const SizedBox(height: 4),
                Text(context.l10n.membersNoPendingRequests, style: AppText.small, textAlign: TextAlign.center),
              ],
            ),
          ),
        if (_f != _F.pending) _list(shown, all.length, total, q, page, live: live, canAccess: canAccess || !live),
        ClubNote(
          icon: Symbols.info_rounded,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: context.l10n.membersNotePrefix),
                TextSpan(
                  text: context.l10n.membersNoteOneChairman,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: canAudit ? context.l10n.membersNoteBody : context.l10n.membersNoteBodyNoLog),
                if (canAudit) WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () => context.push('/clubs/${widget.id}/audit'),
                    child: Text(
                      context.l10n.membersSecurityLog,
                      style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.court600),
                    ),
                  ),
                ),
                if (canAudit) const TextSpan(text: '.'),
              ],
            ),
          ),
        ),
      ];
    }
    final sections = <Widget>[ClubTabBar(active: ClubTab.members, clubId: widget.id, bleed: true), ...body];
    final name = club?.name ?? '';

    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
        appBar: RallyAppBar(
          kicker: name,
          title: context.l10n.commonMembers,
          actions: [
            if (canInvite) RallyIconButton(
              icon: Symbols.person_add_rounded,
              tooltip: context.l10n.membersInviteTooltip,
              onPressed: () => live
                  ? context.push('/clubs/${widget.id}/invite')
                  : showRallyToast(context, context.l10n.membersInviteLinkCopied(name), icon: Symbols.link_rounded),
            ),
            RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: context.l10n.commonMore, onPressed: () => _more(club)),
          ],
        ),
        children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
      ),
    );
  }

  Widget _summary(int total, Map<ClubRole, int> counts, int plain, int pending, {required bool canApprove, required bool canInvite}) {
    final segs = <(int, Color)>[
      (counts[ClubRole.chairman]!, AppColors.gold400),
      (counts[ClubRole.treasurer]!, AppColors.court600),
      (counts[ClubRole.proCommittee]!, AppColors.ink900),
      (plain, AppColors.line),
    ];
    Widget stat(int n, String l, Color c) => Expanded(
      child: Column(
        children: [
          Text(
            '$n',
            style: AppText.num(17, color: c, height: 24 / 17),
          ),
          Text(
            l,
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 12 / 10.5),
          ),
        ],
      ),
    );
    return RallyCard(
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.membersTotal, style: AppText.micro),
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        CountUpText(key: ValueKey(total), value: total, style: AppText.num(26)),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(context.l10n.membersUnit, style: AppText.smallStrong.copyWith(color: AppColors.muted)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (canApprove) AnimatedSwitcher(
                    duration: AppMotion.base,
                    child: pending > 0
                        ? ClubChip(
                            key: const ValueKey('p'),
                            label: context.l10n.membersPendingCount(pending),
                            icon: Symbols.hourglass_top_rounded,
                            tone: ChipTone.court,
                          )
                        : ClubChip(key: const ValueKey('d'), label: context.l10n.membersNoneWaiting, icon: Symbols.done_all_rounded, tone: ChipTone.court),
                  ),
                  if (canApprove && canInvite) const SizedBox(height: 6),
                  if (canInvite) _InkQrButton(onTap: () => context.push('/clubs/${widget.id}/invite')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (var i = 0; i < segs.length; i++)
                    if (segs[i].$1 > 0) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: segs[i].$1,
                        child: Container(color: segs[i].$2)
                            .animate(delay: (80 * i).ms)
                            .scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 900.ms, curve: AppMotion.easeOut),
                      ),
                    ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stat(counts[ClubRole.chairman]!, context.l10n.clubsRoleChairman, AppColors.text),
              const SizedBox(width: 4),
              stat(counts[ClubRole.treasurer]!, context.l10n.membersRoleTreasurer, AppColors.court600),
              const SizedBox(width: 4),
              stat(counts[ClubRole.proCommittee]!, context.l10n.clubsRoleCommittee, AppColors.text),
              const SizedBox(width: 4),
              stat(plain, context.l10n.commonMembers, AppColors.muted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _planBanner(int total, int limit) => GestureDetector(
    onTap: () => context.push('/clubs/${widget.id}/upgrade'),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F7),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.coral200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.group_off_rounded, fill: 1, size: 15, color: AppColors.coral500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: AppText.label,
                          children: [
                            TextSpan(text: context.l10n.membersFreePlanPrefix),
                            TextSpan(
                              text: '$total/$limit',
                              style: AppText.num(13, color: AppColors.coral600),
                            ),
                            TextSpan(text: context.l10n.membersUnitSuffix),
                          ],
                        ),
                        softWrap: false,
                        overflow: TextOverflow.visible,
                      ),
                    ),
                  ],
                ),
                Text(context.l10n.membersOverLimit(limit), style: AppText.small.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RallyButton(
            label: context.l10n.membersUpgradePro,
            icon: Symbols.workspace_premium_rounded,
            size: ButtonSize.sm,
            onPressed: () => context.push('/clubs/${widget.id}/upgrade'),
          ),
        ],
      ),
    ),
  );

  Widget _requests(List<JoinRequestView> reqs) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: context.l10n.membersJoinRequests,
        icon: Symbols.how_to_reg_rounded,
        trailing: ClubChip(label: '${reqs.length}', tone: ChipTone.court),
      ),
      for (var i = 0; i < reqs.length; i++)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: _request(reqs[i]),
        ),
    ],
  );

  Widget _request(JoinRequestView r) {
    final st = _req[r.id] ?? _Req.idle;
    final approved = st == _Req.approved;
    final card = AnimatedContainer(
      duration: AppMotion.base,
      decoration: BoxDecoration(
        color: approved ? AppColors.lime100 : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: approved ? AppColors.lime500 : Colors.transparent, width: 1.5),
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(16),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RallyAvatar(initials: r.player.initials, tint: r.mockSentLine != null ? 5 : r.player.tint, size: AvatarSize.lg),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.player.name, style: AppText.h3),
                        Text(_sentLine(r), style: AppText.small),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (r.phoneVerified) ClubChip(label: context.l10n.membersPhoneVerified, icon: Symbols.verified_rounded, tone: ChipTone.limeSoft),
                            ClubChip(label: r.player.elo == null ? context.l10n.membersNoElo : '${r.player.tier} · ${fmtElo(r.player.elo!)}'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (r.message.isNotEmpty) ...[
                const SizedBox(height: 12),
                RallyCard(
                  tone: CardTone.soft,
                  child: Text(r.message, style: AppText.body.copyWith(fontSize: 13, color: AppColors.ink700)),
                ),
              ],
              const SizedBox(height: 12),
              AnimatedOpacity(
                duration: AppMotion.fast,
                opacity: st == _Req.idle || st == _Req.busy ? 1 : 0,
                child: Row(
                  children: [
                    Expanded(
                      flex: 10,
                      child: RallyButton(
                        label: context.l10n.commonReject,
                        icon: Symbols.close_rounded,
                        variant: ButtonVariant.ghost,
                        onPressed: st == _Req.idle ? () => _reject(r) : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 16,
                      child: RallyButton(
                        label: context.l10n.membersApproveIntoClub,
                        icon: Symbols.check_rounded,
                        loading: st == _Req.busy,
                        onPressed: st == _Req.idle ? () => _approve(r) : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (approved)
            Positioned.fill(
              child: Center(
                child: Transform.rotate(
                  angle: -.1,
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), boxShadow: AppShadows.lime),
                    child: ClubChip(
                      label: context.l10n.membersApprovedStamp,
                      tone: ChipTone.lime,
                      large: true,
                      leading: const Icon(Symbols.check_circle_rounded, fill: 1, size: 16, color: AppColors.ink900),
                    ),
                  ),
                ).animate().scaleXY(begin: 1.6, end: 1, duration: 450.ms, curve: AppMotion.spring).fadeIn(duration: 250.ms).rotate(begin: -.01, end: 0),
              ),
            ),
        ],
      ),
    );
    return ClubRemovable(
      key: ValueKey('req-${r.id}'),
      removing: _collapsing.contains(r.id),
      direction: st == _Req.rejected ? -1 : 0,
      onRemoved: () => _collapsed(r),
      child: ClubShake(trigger: _shake[r.id] ?? 0, child: card),
    );
  }

  Widget _list(List<ClubMember> shown, int loaded, int total, String q, MembersPage page, {required bool live, required bool canAccess}) {
    final filtered = _f != _F.all || q.isNotEmpty;
    final more = total - loaded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.membersList,
          icon: Symbols.group_rounded,
          trailing: Text(filtered ? context.l10n.membersResults(shown.length) : '${shown.length} / $total', style: AppText.small),
        ),
        if (shown.isEmpty)
          RallyCard(
            tone: CardTone.flat,
            child: Center(child: Text(context.l10n.membersNoMatch, style: AppText.small)),
          )
        else
          RallyCard(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++) _row(shown[i], i > 0, live: live, canAccess: canAccess),
                if (!filtered && more > 0 && (!live || page.hasMore))
                  InkWell(
                    onTap: page.loadingMore
                        ? null
                        : () => live
                              ? ref.read(clubMembersProvider(widget.id).notifier).loadMore().catchError((Object e) => _toast(e))
                              : showRallyToast(
                                  context,
                                  context.l10n.membersLoadMoreToast('Thu Hà, Đức Thịnh, Gia Bảo, Khánh Linh, Phúc An…'),
                                  icon: Symbols.group_rounded,
                                ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.ink100)),
                      ),
                      alignment: Alignment.center,
                      child: page.loadingMore
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.court600))
                          : Text(context.l10n.membersShowMore(more), style: AppText.label.copyWith(fontSize: 13, color: AppColors.court600)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _row(ClubMember m, bool divider, {required bool live, required bool canAccess}) {
    final p = m.player;
    final isNew = _newMember != null && p.id == _newMember!.id;
    final debt = p.debt > 0;
    final (chip, tab) = switch (p.role) {
      ClubRole.chairman => (
        ClubChip(
          label: context.l10n.clubsRoleChairman,
          tone: ChipTone.gold,
          leading: const Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText),
        ),
        'role',
      ),
      ClubRole.treasurer => (ClubChip(label: context.l10n.membersRoleTreasurer, icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court), 'finance'),
      ClubRole.proCommittee => (ClubChip(label: context.l10n.membersRolePro, icon: Symbols.sports_rounded, tone: ChipTone.ink), 'pro'),
      _ when isNew => (ClubChip(label: context.l10n.membersNew, icon: Symbols.fiber_new_rounded, tone: ChipTone.limeSoft), 'role'),
      _ => (ClubChip(label: context.l10n.commonMembers), 'role'),
    };
    void openProfile() => p.isMe ? context.go('/me') : context.push('/players/${live ? m.userId : p.id}');
    return _HoverRow(
      onTap: canAccess ? () => _openAccess(m, tab: m.restricted ? 'finance' : tab) : openProfile,
      divider: divider,
      flashNew: isNew,
      child: Row(
        children: [
          GestureDetector(
            onTap: openProfile,
            child: RallyAvatar(initials: _protoInitials[p.name] ?? p.initials, tint: _protoTint[p.name] ?? p.tint, me: p.isMe, online: p.isMe),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: openProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                      children: [
                        TextSpan(text: p.name),
                        if (p.isMe)
                          TextSpan(
                            text: context.l10n.membersYouSuffix,
                            style: AppText.bodyStrong.copyWith(color: AppColors.muted),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text.rich(
                    TextSpan(
                      style: AppText.small,
                      children: [
                        if (p.elo == null)
                          TextSpan(text: context.l10n.membersUnrankedNew)
                        else ...[
                          TextSpan(text: '${p.tier} · '),
                          TextSpan(text: fmtElo(p.elo!), style: AppText.num(12)),
                        ],
                        if (p.role == ClubRole.treasurer && !live) TextSpan(text: context.l10n.membersTreasurerLimit),
                        if (m.restricted)
                          TextSpan(
                            text: context.l10n.membersRestricted,
                            style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // TODO(api): debt amounts arrive with F08 (Sprint 4); the API only flags `restricted`.
          if (debt)
            Semantics(
              button: true,
              label: context.l10n.membersViewDebt(p.name),
              child: GestureDetector(
                onTap: canAccess ? () => _openAccess(m, tab: 'finance') : null,
                child:
                    Container(
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(99)),
                          child: ClubChip(
                            label: context.l10n.membersDebt(fmtMoney(p.debt)),
                            tone: ChipTone.coral,
                            leading: const Icon(Symbols.error_rounded, fill: 1, size: 14, color: AppColors.coral600),
                          ),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .boxShadow(
                          begin: BoxShadow(color: AppColors.coral500.withValues(alpha: 0)),
                          end: BoxShadow(color: AppColors.coral500.withValues(alpha: .16), spreadRadius: 4),
                          borderRadius: BorderRadius.circular(99),
                          duration: 1200.ms,
                        ),
              ),
            )
          else
            chip,
          const SizedBox(width: 12),
          const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
        ],
      ),
    );
  }
}

/// Avatar colours/initials as written in prototype members.html (`av-5` Lan Ngọc, `av-4` Minh Quân, "HoN").
const _protoTint = {'Lan Ngọc': 4, 'Minh Quân': 3};
const _protoInitials = {'Hoàng Nam': 'HoN'};

/// `.btn.btn-ink.btn-sm` with a lime QR icon (`text-lime-400`).
class _InkQrButton extends StatefulWidget {
  const _InkQrButton({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_InkQrButton> createState() => _InkQrButtonState();
}

class _InkQrButtonState extends State<_InkQrButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? .97 : 1,
        duration: AppMotion.fast,
        curve: AppMotion.spring,
        child: AnimatedOpacity(
          opacity: _down ? .88 : 1,
          duration: AppMotion.fast,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.buttonSm)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.qr_code_2_rounded, size: 18, color: AppColors.lime400),
                const SizedBox(width: 6),
                Text(context.l10n.membersInviteByQr, style: AppText.button.copyWith(fontSize: 13, color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// `.list-row[data-href]`: 12px vertical padding, hairline divider, hover tint (pointer devices), tap → [onTap].
/// [flashNew] plays `@keyframes newrow` (lime wash + drop-in, 1.8s) once.
class _HoverRow extends StatefulWidget {
  const _HoverRow({required this.child, required this.onTap, required this.divider, this.flashNew = false});
  final Widget child;
  final VoidCallback onTap;
  final bool divider;
  final bool flashNew;
  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    Widget body(Color? bg) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        border: widget.divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: widget.child,
    );
    Widget content = AnimatedContainer(
      duration: AppMotion.fast,
      decoration: BoxDecoration(color: _hover ? AppColors.ink900.withValues(alpha: .03) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
      child: body(null),
    );
    if (widget.flashNew) {
      content = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: 1800.ms,
        builder: (_, t, _) {
          final rise = AppMotion.easeOut.transform((t / .3).clamp(0, 1));
          final wash = 1 - AppMotion.easeOut.transform(t);
          return Opacity(
            opacity: rise,
            child: Transform.translate(offset: Offset(0, -8 * (1 - rise)), child: body(Color.lerp(Colors.transparent, AppColors.lime100, wash))),
          );
        },
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: content),
    );
  }
}
