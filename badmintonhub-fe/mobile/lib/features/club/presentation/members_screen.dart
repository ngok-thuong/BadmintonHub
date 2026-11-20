// Thành viên CLB — mirrors prototype/pages/club/members.html (ClubTabBar `members`).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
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
    showRallyToast(context, 'Đã duyệt Lê Mai Trang vào CLB · ghi nhật ký', icon: Symbols.how_to_reg_rounded);
    await Future<void>.delayed(900.ms);
    if (mounted) setState(() => _collapsing = true);
  }

  Future<void> _reject() async {
    setState(() => _shake++);
    showRallyToast(context, 'Đã từ chối yêu cầu của Lê Mai Trang', icon: Symbols.person_remove_rounded);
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
      ClubBleed(child: ClubTabs(active: ClubTab.members, clubId: widget.id)),
      _summary(total, counts, plain),
      _planBanner(total),
      Column(children: [
        TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Tìm theo tên, vai trò, Elo…', prefixIcon: Icon(Symbols.search_rounded, color: AppColors.muted))),
        const SizedBox(height: 12),
        ClubSegmented<_F>(
          segments: const {_F.all: 'Tất cả', _F.admin: 'Quản trị', _F.debt: 'Đang nợ', _F.pending: 'Chờ duyệt'},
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
            Text('Không còn yêu cầu nào chờ duyệt', style: AppText.small, textAlign: TextAlign.center),
          ]),
        ),
      if (_f != _F.pending) _list(shown, all.length, total, q),
      ClubNote(
        icon: Symbols.info_rounded,
        child: Text.rich(TextSpan(children: [
          const TextSpan(text: 'CLB chỉ có '),
          const TextSpan(text: '1 Chủ nhiệm', style: TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: '. Người đang nợ quỹ không được giao vai trò quản trị. Mọi thay đổi quyền đều cần xác thực lại và được ghi vào '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => context.push('/clubs/${widget.id}/audit'),
              child: Text('Nhật ký bảo mật', style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.court600)),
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
        title: 'Thành viên',
        actions: [
          RallyIconButton(
            icon: Symbols.person_add_rounded,
            tooltip: 'Mời thành viên',
            onPressed: () => showRallyToast(context, 'Đã sao chép link mời vào ${club.name}', icon: Symbols.link_rounded),
          ),
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: 'Thêm', onPressed: () => showRallyToast(context, 'Tuỳ chọn thêm', icon: Symbols.more_horiz_rounded)),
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
              Text('TỔNG SỐ', style: AppText.micro),
              Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.end, children: [
                CountUpText(key: ValueKey(total), value: total, style: AppText.num(26)),
                Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('thành viên', style: AppText.smallStrong.copyWith(color: AppColors.muted))),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            AnimatedSwitcher(
              duration: AppMotion.base,
              child: _pendingLeft
                  ? const ClubChip(key: ValueKey('p'), label: '1 chờ duyệt', icon: Symbols.hourglass_top_rounded, tone: ChipTone.court)
                  : const ClubChip(key: ValueKey('d'), label: 'Không còn chờ', icon: Symbols.done_all_rounded, tone: ChipTone.court),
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
          stat(counts[ClubRole.chairman]!, 'Chủ nhiệm', AppColors.text),
          const SizedBox(width: 4),
          stat(counts[ClubRole.treasurer]!, 'Thủ quỹ', AppColors.court600),
          const SizedBox(width: 4),
          stat(counts[ClubRole.proCommittee]!, 'Ban chuyên môn', AppColors.text),
          const SizedBox(width: 4),
          stat(plain, 'Thành viên', AppColors.muted),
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
                        const TextSpan(text: 'Gói Miễn phí · '),
                        TextSpan(text: '$total/20', style: AppText.num(13, color: AppColors.coral600)),
                        const TextSpan(text: ' thành viên'),
                      ]),
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ]),
                Text('Đã vượt mức 20 người', style: AppText.small.copyWith(fontSize: 11.5)),
              ]),
            ),
            const SizedBox(width: 12),
            RallyButton(label: 'Nâng cấp Pro', icon: Symbols.workspace_premium_rounded, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/upgrade')),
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
                const Wrap(spacing: 6, runSpacing: 4, children: [
                  ClubChip(label: 'SĐT đã xác minh', icon: Symbols.verified_rounded, tone: ChipTone.limeSoft),
                  ClubChip(label: 'Chưa có Elo'),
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
              Expanded(flex: 10, child: RallyButton(label: 'Từ chối', icon: Symbols.close_rounded, variant: ButtonVariant.ghost, onPressed: _req == _Req.idle ? _reject : null)),
              const SizedBox(width: 8),
              Expanded(flex: 16, child: RallyButton(label: 'Duyệt vào CLB', icon: Symbols.check_rounded, onPressed: _req == _Req.idle ? _approve : null)),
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
                  child: const ClubChip(label: 'ĐÃ DUYỆT', tone: ChipTone.lime, large: true, leading: Icon(Symbols.check_circle_rounded, fill: 1, size: 16, color: AppColors.ink900)),
                ),
              ).animate().scaleXY(begin: 1.6, end: 1, duration: 450.ms, curve: AppMotion.spring).fadeIn(duration: 250.ms).rotate(begin: -.01, end: 0),
            ),
          ),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: 'Yêu cầu tham gia', icon: Symbols.how_to_reg_rounded, trailing: const ClubChip(label: '1', tone: ChipTone.court)),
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
      SectionHeader(title: 'Danh sách', icon: Symbols.group_rounded, trailing: Text(filtered ? '${shown.length} kết quả' : '${shown.length} / $total', style: AppText.small)),
      if (shown.isEmpty)
        RallyCard(tone: CardTone.flat, child: Center(child: Text('Không có thành viên khớp bộ lọc', style: AppText.small)))
      else
        RallyCard(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(children: [
            for (var i = 0; i < shown.length; i++) _row(shown[i], i > 0),
            if (!filtered)
              InkWell(
                onTap: () => showRallyToast(context, 'Thu Hà, Đức Thịnh, Gia Bảo, Khánh Linh, Phúc An… — tải thêm ở bản sau', icon: Symbols.group_rounded),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                  alignment: Alignment.center,
                  child: Text('Xem thêm ${total - loaded} thành viên', style: AppText.label.copyWith(fontSize: 13, color: AppColors.court600)),
                ),
              ),
          ]),
        ),
    ]);
  }

  Widget _row(Player p, bool divider) {
    final isNew = _newMember && p.id == Canon.pendingMember.id;
    final (chip, tab) = switch (p.role) {
      ClubRole.chairman => (const ClubChip(label: 'Chủ nhiệm', tone: ChipTone.gold, leading: Icon(Symbols.workspace_premium_rounded, fill: 1, size: 14, color: AppColors.goldText)), 'role'),
      ClubRole.treasurer => (const ClubChip(label: 'Thủ quỹ', icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court), 'finance'),
      ClubRole.proCommittee => (const ClubChip(label: 'Chuyên môn', icon: Symbols.sports_rounded, tone: ChipTone.ink), 'pro'),
      _ when isNew => (const ClubChip(label: 'Mới', icon: Symbols.fiber_new_rounded, tone: ChipTone.limeSoft), 'role'),
      _ => (const ClubChip(label: 'Thành viên'), 'role'),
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
                  if (p.isMe) TextSpan(text: ' (bạn)', style: AppText.bodyStrong.copyWith(color: AppColors.muted)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text.rich(
                TextSpan(style: AppText.small, children: [
                  if (p.elo == null) const TextSpan(text: 'Chưa có hạng · vừa tham gia') else ...[
                    TextSpan(text: '${p.tier} · '),
                    TextSpan(text: fmtElo(p.elo!), style: AppText.num(12)),
                  ],
                  if (p.role == ClubRole.treasurer) const TextSpan(text: ' · duyệt ≤ 2tr'),
                  if (p.debt > 0) TextSpan(text: ' · bị hạn chế', style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 6),
        if (p.debt > 0)
          Semantics(
            button: true,
            label: 'Xem công nợ ${p.name}',
            child: GestureDetector(
              onTap: () => _openAccess(p, tab: 'finance'),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(99)),
                child: ClubChip(label: 'Nợ ${fmtMoney(p.debt)}', tone: ChipTone.coral, leading: const Icon(Symbols.error_rounded, fill: 1, size: 14, color: AppColors.coral600)),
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
                  Text('Mời bằng QR', style: AppText.button.copyWith(fontSize: 13, color: Colors.white)),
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
