// Thành viên CLB — mirrors prototype/pages/club/members.html (ClubTabBar `members`).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/club_mock.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_motion.dart';

enum _F { all, admin, debt, pending }

enum _Req { idle, approved, rejected, gone }

class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  final _q = TextEditingController();
  _F _f = _F.all;
  _Req _req = _Req.idle;
  bool _collapsing = false;
  bool _newMember = false;
  int _shake = 0;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool get _pendingLeft => _req != _Req.gone;

  Future<void> _approve() async {
    setState(() => _req = _Req.approved);
    showClubConfetti(context, count: 40);
    showRallyToast(context, context.l10n.membersApprovedToast('Lê Mai Trang'), icon: Symbols.how_to_reg_rounded);
    await Future<void>.delayed(900.ms);
    if (mounted) setState(() => _collapsing = true);
  }

  Future<void> _reject() async {
    setState(() => _shake++);
    showRallyToast(context, context.l10n.membersRejectedToast('Lê Mai Trang'), icon: Symbols.person_remove_rounded);
    await Future<void>.delayed(380.ms);
    if (!mounted) return;
    setState(() {
      _req = _Req.rejected;
      _collapsing = true;
    });
  }

  void _collapsed() => setState(() {
        if (_req == _Req.approved) _newMember = true;
        _req = _Req.gone;
        _collapsing = false;
      });

  String _searchKey(Player p) => '${p.name} ${p.role.label} ${p.elo ?? ''} ${p.debt > 0 ? 'nợ' : ''} ${p.isMe ? 'bạn' : ''}'.toLowerCase();

  bool _isAdmin(Player p) => p.role == ClubRole.chairman || p.role == ClubRole.treasurer || p.role == ClubRole.proCommittee;

  void _openAccess(Player p, {String? tab}) => context.push('/clubs/${widget.id}/members/${p.id}/access${tab == null ? '' : '?tab=$tab'}');

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider);
    final req = ref.watch(clubJoinRequestProvider);
    final club = ref.watch(myClubsProvider).firstWhere((c) => c.id == widget.id, orElse: () => Canon.smashers);
    final total = club.members + (_newMember ? 1 : 0);
    final all = [...members, if (_newMember) req.player];
    final q = _q.text.trim().toLowerCase();
    final shown = all.where((p) {
      final tagOk = switch (_f) { _F.all => true, _F.admin => _isAdmin(p), _F.debt => p.debt > 0, _F.pending => false };
      return tagOk && (q.isEmpty || _searchKey(p).contains(q));
    }).toList();
    final showReq = (_f == _F.all || _f == _F.pending) && _pendingLeft && (q.isEmpty || 'lê mai trang'.contains(q));
    final counts = {
      ClubRole.chairman: members.where((p) => p.role == ClubRole.chairman).length,
      ClubRole.treasurer: members.where((p) => p.role == ClubRole.treasurer).length,
      ClubRole.proCommittee: members.where((p) => p.role == ClubRole.proCommittee).length,
    };
    final plain = club.members - counts.values.fold<int>(0, (a, b) => a + b);

    final sections = <Widget>[
      ClubTabBar(active: ClubTab.members, clubId: widget.id, bleed: true),
      _summary(total, counts, plain),
      _planBanner(total),
      Column(children: [
        TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: context.l10n.membersSearchHint, prefixIcon: const Icon(Symbols.search_rounded, color: AppColors.muted))),
        const SizedBox(height: 12),
        ClubSegmented<_F>(
          segments: {_F.all: context.l10n.commonAll, _F.admin: context.l10n.membersFilterAdmin, _F.debt: context.l10n.membersFilterDebt, _F.pending: context.l10n.commonPendingApproval},
          value: _f,
          onChanged: (v) => setState(() => _f = v),
        ),
      ]),
      if (showReq) _request(req),
      if (_f == _F.pending && !_pendingLeft)
        RallyCard(
          tone: CardTone.flat,
          child: Column(children: [
            const Icon(Symbols.inbox_rounded, color: AppColors.ink300),
            const SizedBox(height: 4),
            Text(context.l10n.membersNoPendingRequests, style: AppText.small, textAlign: TextAlign.center),
          ]),
        ),
      if (_f != _F.pending) _list(shown, all.length, total, q),
      ClubNote(
        icon: Symbols.info_rounded,
        child: Text.rich(TextSpan(children: [
          TextSpan(text: context.l10n.membersNotePrefix),
          TextSpan(text: context.l10n.membersNoteOneChairman, style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: context.l10n.membersNoteBody),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => context.push('/clubs/${widget.id}/audit'),
              child: Text(context.l10n.membersSecurityLog, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.court600)),
            ),
          ),
          const TextSpan(text: '.'),
        ])),
      ),
    ];

    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
      appBar: RallyAppBar(
        kicker: club.name,
        title: context.l10n.commonMembers,
        actions: [
          RallyIconButton(
            icon: Symbols.person_add_rounded,
            tooltip: context.l10n.membersInviteTooltip,
            onPressed: () => showRallyToast(context, context.l10n.membersInviteLinkCopied(club.name), icon: Symbols.link_rounded),
          ),
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: context.l10n.commonMore, onPressed: () => showRallyToast(context, context.l10n.membersMoreOptions, icon: Symbols.more_horiz_rounded)),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    ),
    );
  }

  Widget _summary(int total, Map<ClubRole, int> counts, int plain) {
    final segs = <(int, Color)>[(counts[ClubRole.chairman]!, AppColors.gold400), (counts[ClubRole.treasurer]!, AppColors.court600), (counts[ClubRole.proCommittee]!, AppColors.ink900), (plain, AppColors.line)];
    Widget stat(int n, String l, Color c) => Expanded(
          child: Column(children: [
            Text('$n', style: AppText.num(17, color: c, height: 24 / 17)),
            Text(l, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 12 / 10.5)),
          ]),
        );
    return RallyCard(
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.membersTotal, style: AppText.micro),
              Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.end, children: [
                CountUpText(key: ValueKey(total), value: total, style: AppText.num(26)),
                Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(context.l10n.membersUnit, style: AppText.smallStrong.copyWith(color: AppColors.muted))),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            AnimatedSwitcher(
              duration: AppMotion.base,
              child: _pendingLeft
                  ? ClubChip(key: const ValueKey('p'), label: context.l10n.membersPendingCount(1), icon: Symbols.hourglass_top_rounded, tone: ChipTone.court)
                  : ClubChip(key: const ValueKey('d'), label: context.l10n.membersNoneWaiting, icon: Symbols.done_all_rounded, tone: ChipTone.court),
            ),
            const SizedBox(height: 6),
            _InkQrButton(onTap: () => context.push('/clubs/${widget.id}/invite')),
          ]),
        ]),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              for (var i = 0; i < segs.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  flex: segs[i].$1,
                  child: Container(color: segs[i].$2).animate(delay: (80 * i).ms).scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 900.ms, curve: AppMotion.easeOut),
                ),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          stat(counts[ClubRole.chairman]!, context.l10n.clubsRoleChairman, AppColors.text),
          const SizedBox(width: 4),
          stat(counts[ClubRole.treasurer]!, context.l10n.membersRoleTreasurer, AppColors.court600),
          const SizedBox(width: 4),
          stat(counts[ClubRole.proCommittee]!, context.l10n.clubsRoleCommittee, AppColors.text),
          const SizedBox(width: 4),
          stat(plain, context.l10n.commonMembers, AppColors.muted),
        ]),
      ]),
    );
  }

  Widget _planBanner(int total) => GestureDetector(
        onTap: () => context.push('/clubs/${widget.id}/upgrade'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFF8F7), borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.coral200)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Symbols.group_off_rounded, fill: 1, size: 15, color: AppColors.coral500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text.rich(
                      TextSpan(style: AppText.label, children: [
                        TextSpan(text: context.l10n.membersFreePlanPrefix),
                        TextSpan(text: '$total/20', style: AppText.num(13, color: AppColors.coral600)),
                        TextSpan(text: context.l10n.membersUnitSuffix),
                      ]),
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ]),
                Text(context.l10n.membersOverLimit(20), style: AppText.small.copyWith(fontSize: 11.5)),
              ]),
            ),
            const SizedBox(width: 12),
            RallyButton(label: context.l10n.membersUpgradePro, icon: Symbols.workspace_premium_rounded, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/upgrade')),
          ]),
        ),
      );

  Widget _request(ClubJoinRequest r) {
    final approved = _req == _Req.approved;
    final card = AnimatedContainer(
      duration: AppMotion.base,
      decoration: BoxDecoration(
        color: approved ? AppColors.lime100 : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: approved ? AppColors.lime500 : Colors.transparent, width: 1.5),
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(16),
      child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            RallyAvatar(initials: r.player.initials, tint: 5, size: AvatarSize.lg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.player.name, style: AppText.h3),
                Text(r.sentLine, style: AppText.small),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  ClubChip(label: context.l10n.membersPhoneVerified, icon: Symbols.verified_rounded, tone: ChipTone.limeSoft),
                  ClubChip(label: context.l10n.membersNoElo),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          RallyCard(tone: CardTone.soft, child: Text(r.message, style: AppText.body.copyWith(fontSize: 13, color: AppColors.ink700))),
          const SizedBox(height: 12),
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: _req == _Req.idle ? 1 : 0,
            child: Row(children: [
              Expanded(flex: 10, child: RallyButton(label: context.l10n.commonReject, icon: Symbols.close_rounded, variant: ButtonVariant.ghost, onPressed: _req == _Req.idle ? _reject : null)),
              const SizedBox(width: 8),
              Expanded(flex: 16, child: RallyButton(label: context.l10n.membersApproveIntoClub, icon: Symbols.check_rounded, onPressed: _req == _Req.idle ? _approve : null)),
            ]),
          ),
        ]),
        if (approved)
          Positioned.fill(
            child: Center(
              child: Transform.rotate(
                angle: -.1,
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), boxShadow: AppShadows.lime),
                  child: ClubChip(label: context.l10n.membersApprovedStamp, tone: ChipTone.lime, large: true, leading: const Icon(Symbols.check_circle_rounded, fill: 1, size: 16, color: AppColors.ink900)),
                ),
              ).animate().scaleXY(begin: 1.6, end: 1, duration: 450.ms, curve: AppMotion.spring).fadeIn(duration: 250.ms).rotate(begin: -.01, end: 0),
            ),
          ),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.membersJoinRequests, icon: Symbols.how_to_reg_rounded, trailing: const ClubChip(label: '1', tone: ChipTone.court)),
      ClubRemovable(
        removing: _collapsing,
        direction: _req == _Req.rejected ? -1 : 0,
        onRemoved: _collapsed,
        child: ClubShake(trigger: _shake, child: card),
      ),
    ]);
  }

  Widget _list(List<Player> shown, int loaded, int total, String q) {
    final filtered = _f != _F.all || q.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: context.l10n.membersList, icon: Symbols.group_rounded, trailing: Text(filtered ? context.l10n.membersResults(shown.length) : '${shown.length} / $total', style: AppText.small)),
      if (shown.isEmpty)
        RallyCard(tone: CardTone.flat, child: Center(child: Text(context.l10n.membersNoMatch, style: AppText.small)))
      else
        RallyCard(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(children: [
            for (var i = 0; i < shown.length; i++) _row(shown[i], i > 0),
            if (!filtered)
              InkWell(
                onTap: () => showRallyToast(context, context.l10n.membersLoadMoreToast('Thu Hà, Đức Thịnh, Gia Bảo, Khánh Linh, Phúc An…'), icon: Symbols.group_rounded),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                  alignment: Alignment.center,
                  child: Text(context.l10n.membersShowMore(total - loaded), style: AppText.label.copyWith(fontSize: 13, color: AppColors.court600)),
                ),
              ),
          ]),
        ),
    ]);
  }

  Widget _row(Player p, bool divider) {
    final isNew = _newMember && p.id == Canon.pendingMember.id;
    final (chip, tab) = switch (p.role) {
      ClubRole.chairman => (ClubChip(label: context.l10n.clubsRoleChairman, tone: ChipTone.gold, leading: const Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText)), 'role'),
      ClubRole.treasurer => (ClubChip(label: context.l10n.membersRoleTreasurer, icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court), 'finance'),
      ClubRole.proCommittee => (ClubChip(label: context.l10n.membersRolePro, icon: Symbols.sports_rounded, tone: ChipTone.ink), 'pro'),
      _ when isNew => (ClubChip(label: context.l10n.membersNew, icon: Symbols.fiber_new_rounded, tone: ChipTone.limeSoft), 'role'),
      _ => (ClubChip(label: context.l10n.commonMembers), 'role'),
    };
    void openProfile() => p.isMe ? context.go('/me') : context.push('/players/${p.id}');
    final row = _HoverRow(
      onTap: () => _openAccess(p, tab: p.debt > 0 ? 'finance' : tab),
      divider: divider,
      flashNew: isNew,
      child: Row(children: [
        GestureDetector(onTap: openProfile, child: RallyAvatar(initials: _protoInitials[p.name] ?? p.initials, tint: _protoTint[p.name] ?? p.tint, me: p.isMe, online: p.isMe)),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: openProfile,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                TextSpan(style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), children: [
                  TextSpan(text: p.name),
                  if (p.isMe) TextSpan(text: context.l10n.membersYouSuffix, style: AppText.bodyStrong.copyWith(color: AppColors.muted)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text.rich(
                TextSpan(style: AppText.small, children: [
                  if (p.elo == null) TextSpan(text: context.l10n.membersUnrankedNew) else ...[
                    TextSpan(text: '${p.tier} · '),
                    TextSpan(text: fmtElo(p.elo!), style: AppText.num(12)),
                  ],
                  if (p.role == ClubRole.treasurer) TextSpan(text: context.l10n.membersTreasurerLimit),
                  if (p.debt > 0) TextSpan(text: context.l10n.membersRestricted, style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 6),
        if (p.debt > 0)
          Semantics(
            button: true,
            label: context.l10n.membersViewDebt(p.name),
            child: GestureDetector(
              onTap: () => _openAccess(p, tab: 'finance'),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(99)),
                child: ClubChip(label: context.l10n.membersDebt(fmtMoney(p.debt)), tone: ChipTone.coral, leading: const Icon(Symbols.error_rounded, fill: 1, size: 14, color: AppColors.coral600)),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .boxShadow(begin: BoxShadow(color: AppColors.coral500.withValues(alpha: 0)), end: BoxShadow(color: AppColors.coral500.withValues(alpha: .16), spreadRadius: 4), borderRadius: BorderRadius.circular(99), duration: 1200.ms),
            ),
          )
        else
          chip,
        const SizedBox(width: 12),
        const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
      ]),
    );
    return row;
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
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Symbols.qr_code_2_rounded, size: 18, color: AppColors.lime400),
                  const SizedBox(width: 6),
                  Text(context.l10n.membersInviteByQr, style: AppText.button.copyWith(fontSize: 13, color: Colors.white)),
                ]),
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
          decoration: BoxDecoration(color: bg, border: widget.divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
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
