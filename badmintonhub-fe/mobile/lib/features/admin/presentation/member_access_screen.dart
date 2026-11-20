// Quyền của thành viên — mirrors prototype/pages/admin/member-access.html (3 tab: Vai trò · Tài chính · Chuyên môn).
// Bất biến: đúng 1 Chủ nhiệm (đổi qua chuyển giao); người đang nợ không nhận vai trò quản trị.
// Lưu → xác thực lại (FaceID + OTP) → toast → Nhật ký bảo mật.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../club/presentation/widgets/club_controls.dart';
import '../../club/presentation/widgets/club_motion.dart';
import '../data/admin_mock.dart';
import 'widgets/admin_diff_line.dart';
import 'widgets/admin_stepup_sheet.dart';

enum _Tab { role, finance, pro }

class _St {
  _St({required this.role, required this.limit, required this.scale, required this.eloAdj, required this.draw, required this.reg, required this.ranked, required this.feed});
  AccessRole role;
  int limit, scale;
  bool eloAdj, draw, reg, ranked, feed;
  _St copy() => _St(role: role, limit: limit, scale: scale, eloAdj: eloAdj, draw: draw, reg: reg, ranked: ranked, feed: feed);
}

class _Lock {
  const _Lock(this.text, {this.debt = false, this.transfer = false});
  final String text;
  final bool debt, transfer;
}

class MemberAccessScreen extends ConsumerStatefulWidget {
  const MemberAccessScreen({super.key, required this.id, required this.mid});
  final String id;
  final String mid;
  @override
  ConsumerState<MemberAccessScreen> createState() => _MemberAccessScreenState();
}

class _MemberAccessScreenState extends ConsumerState<MemberAccessScreen> {
  late _Tab _tab;
  late AccessMember _m;
  late _St _init;
  late _St _st;
  bool _ready = false;
  bool _permFlash = false;
  final _shakes = <AccessRole, int>{};
  int _diffShake = 0;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    String? tabParam;
    try {
      tabParam = GoRouterState.of(context).uri.queryParameters['tab'];
    } catch (_) {}
    final all = ref.read(accessMembersProvider);
    _m = all[widget.mid.toLowerCase()] ?? all[switch (tabParam) { 'finance' => 'qa', 'pro' => 'tk', _ => 'ln' }]!;
    _tab = switch (tabParam) {
      'finance' => _Tab.finance,
      'pro' => _Tab.pro,
      'role' => _Tab.role,
      _ => _m.debt > 0 ? _Tab.finance : (_m.role == AccessRole.referee ? _Tab.pro : _Tab.role),
    };
    _init = _St(role: _m.role, limit: _m.limit ?? 1000000, scale: _m.scale ?? 0, eloAdj: _m.eloAdj, draw: _m.draw, reg: _m.debt == 0, ranked: true, feed: true);
    _st = _init.copy();
  }

  _Lock? _lockOf(AccessRole k) {
    if (_m.role == AccessRole.chairman && k != AccessRole.chairman) return const _Lock('Chủ nhiệm phải chuyển giao cho người khác trước khi đổi vai trò');
    if (k == AccessRole.chairman && _m.role != AccessRole.chairman) return const _Lock('CLB chỉ có 1 Chủ nhiệm (${AdminMock.chairmanName}). Muốn đổi phải qua luồng chuyển giao.', transfer: true);
    if (k == AccessRole.chairman) return const _Lock('Chủ nhiệm hiện tại · đổi qua luồng chuyển giao', transfer: true);
    if (_m.debt > 0 && (k == AccessRole.treasurer || k == AccessRole.referee)) return _Lock('Đang nợ ${fmtMoney(_m.debt)} — tất toán trước khi nhận vai trò quản trị', debt: true);
    return null;
  }

  bool get _isPro => _st.role == AccessRole.referee || _st.role == AccessRole.chairman;

  List<(String, String, String)> get _changes {
    String onOff(bool b) => b ? 'Bật' : 'Tắt';
    final c = <(String, String, String)>[];
    if (_st.role != _init.role) c.add(('Vai trò', _init.role.label, _st.role.label));
    if (_st.role == AccessRole.treasurer && (_init.role != AccessRole.treasurer || _st.limit != _init.limit)) {
      c.add(('Hạn mức duyệt chi', _init.role == AccessRole.treasurer ? fmtMoney(_init.limit) : 'Không có', fmtMoney(_st.limit)));
    }
    if (_isPro && _st.scale != _init.scale) c.add(('Quy mô giải', AdminMock.scales[_init.scale].name, AdminMock.scales[_st.scale].name));
    if (_isPro && _st.eloAdj != _init.eloAdj) c.add(('Chỉnh Elo sau trận', onOff(_init.eloAdj), onOff(_st.eloAdj)));
    if (_isPro && _st.draw != _init.draw) c.add(('Bốc thăm & xếp lịch', onOff(_init.draw), onOff(_st.draw)));
    if (_m.debt > 0) {
      if (_st.reg != _init.reg) c.add(('Đăng ký buổi', onOff(_init.reg), onOff(_st.reg)));
      if (_st.ranked != _init.ranked) c.add(('Trận xếp hạng', onOff(_init.ranked), onOff(_st.ranked)));
      if (_st.feed != _init.feed) c.add(('Đăng bài & bình luận', onOff(_init.feed), onOff(_st.feed)));
    }
    return c;
  }

  void _pickRole(AccessRole r) {
    if (_lockOf(r) != null) {
      HapticFeedback.vibrate();
      setState(() => _shakes[r] = (_shakes[r] ?? 0) + 1);
      return;
    }
    if (r == _st.role) return;
    HapticFeedback.selectionClick();
    setState(() {
      _st.role = r;
      _permFlash = true;
    });
  }

  Future<void> _save() async {
    final c = _changes;
    if (c.isEmpty) {
      setState(() => _diffShake++);
      showRallyToast(context, 'Chưa có thay đổi nào để lưu', icon: Symbols.info_rounded);
      return;
    }
    final ok = await showStepUpSheet(context, name: _m.name, diffs: c);
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    showRallyToast(context, 'Đã lưu · ghi nhật ký #AUD-88220', icon: Symbols.verified_user_rounded);
    await Future<void>.delayed(1200.ms);
    if (!mounted) return;
    context.pushReplacement('/clubs/${widget.id}/audit');
  }

  @override
  Widget build(BuildContext context) {
    final changes = _changes;
    final panel = switch (_tab) { _Tab.role => _rolePanel(), _Tab.finance => _financePanel(), _Tab.pro => _proPanel() };
    final sections = <Widget>[
      _snapshot(),
      ClubSegmented<_Tab>(
        segments: const {_Tab.role: 'Vai trò', _Tab.finance: 'Tài chính', _Tab.pro: 'Chuyên môn'},
        icons: const {_Tab.role: Symbols.badge_rounded, _Tab.finance: Symbols.payments_rounded, _Tab.pro: Symbols.sports_rounded},
        value: _tab,
        onChanged: (t) => setState(() => _tab = t),
      ),
      AnimatedSwitcher(
        duration: AppMotion.base,
        switchInCurve: AppMotion.easeOut,
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(a), child: c)),
        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
        child: KeyedSubtree(key: ValueKey(_tab), child: panel),
      ),
      ClubShake(trigger: _diffShake, child: _diffCard(changes)),
      ClubNote(
        icon: Symbols.shield_lock_rounded,
        child: Text.rich(TextSpan(children: [
          const TextSpan(text: 'Bấm Lưu sẽ yêu cầu '),
          const TextSpan(text: 'FaceID + mã OTP', style: TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: '. Thay đổi được ghi vào '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => context.push('/clubs/${widget.id}/audit'),
              child: Text('Nhật ký bảo mật', style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.court600)),
            ),
          ),
          const TextSpan(text: ', nối hash với bản ghi trước; không ai sửa hay xoá được.'),
        ])),
      ),
    ];
    return Scaffold(
      appBar: RallyAppBar(
        kicker: 'CLB Smashers Q7 · Phân quyền',
        title: 'Quyền của thành viên',
        showBack: true,
        actions: [
          RallyIconButton(
            icon: Symbols.help_rounded,
            tooltip: 'Trợ giúp',
            onPressed: () => showRallyToast(context, 'Chỉ Chủ nhiệm được gán vai trò. Người đang nợ không nhận vai trò quản trị.', icon: Symbols.help_rounded),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(children: [
        Expanded(child: RallyButton(label: 'Huỷ', variant: ButtonVariant.ghost, onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/members'))),
        Expanded(
          flex: 2,
          child: _SaveButton(count: changes.length, loading: _saving, onPressed: _save),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
            child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
          ),
      ]),
    );
  }

  Widget _roleChip(AccessRole r) => switch (r) {
        AccessRole.chairman => const ClubChip(label: 'Chủ nhiệm', icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
        AccessRole.treasurer => const ClubChip(label: 'Thủ quỹ', icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court),
        AccessRole.referee => const ClubChip(label: 'Ban chuyên môn', icon: Symbols.sports_rounded, tone: ChipTone.ink),
        AccessRole.member => const ClubChip(label: 'Thành viên'),
      };

  Widget _snapshot() => RallyCard(
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            RallyAvatar(initials: _m.initials, tint: _m.tint, me: _m.me, size: AvatarSize.lg),
            if (_m.debt > 0)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)),
                  child: const Icon(Symbols.priority_high_rounded, size: 14, fill: 1, color: Colors.white),
                ),
              ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                TextSpan(style: AppText.h3, children: [TextSpan(text: _m.name), if (_m.me) TextSpan(text: ' (bạn)', style: AppText.h3.copyWith(color: AppColors.muted, fontWeight: FontWeight.w600))]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text.rich(TextSpan(style: AppText.small, children: [
                TextSpan(text: _m.tier),
                if (_m.elo != null) ...[const TextSpan(text: ' · '), TextSpan(text: fmtElo(_m.elo!), style: AppText.num(12)), const TextSpan(text: ' Elo')],
              ])),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _roleChip(_m.role),
                if (_m.debt > 0)
                  ClubChip(label: 'Bị hạn chế · nợ ${fmtMoney(_m.debt)}', icon: Symbols.block_rounded, tone: ChipTone.coral)
                else if (_m.isNew)
                  const ClubChip(label: 'Vừa tham gia', icon: Symbols.fiber_new_rounded, tone: ChipTone.limeSoft)
                else
                  const ClubChip(label: 'Không nợ', icon: Symbols.check_circle_rounded, tone: ChipTone.limeSoft),
              ]),
            ]),
          ),
        ]),
      );

  // ── Role tab ──
  Widget _rolePanel() {
    final perms = ref.watch(accessPermsProvider);
    var n = 0;
    final rows = <Widget>[];
    for (var i = 0; i < perms.length; i++) {
      final p = perms[i];
      final has = p.roles.contains(_st.role);
      final was = p.roles.contains(_init.role);
      if (has) n++;
      final restricted = _m.debt > 0 && p.name.startsWith('Đăng ký buổi') && !_st.reg;
      final on = has && !restricted;
      Widget row = Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
        child: Row(children: [
          SizedBox(
            width: 22,
            child: on
                ? Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(6)),
                    child: const Icon(Symbols.check_rounded, size: 15, color: Colors.white),
                  )
                : Icon(restricted ? Symbols.block_rounded : Symbols.lock_rounded, size: 18, color: AppColors.ink300),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 13.5, color: on ? AppColors.text : AppColors.muted), children: [
              TextSpan(text: p.name),
              if (restricted) TextSpan(text: ' · đang hạn chế do nợ', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.coral600)),
              if (p.note != null) TextSpan(text: ' · ${p.note}', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ])),
          ),
          if (_permFlash && has && !was) const ClubChip(label: '+ mới', tone: ChipTone.limeSoft),
          if (_permFlash && !has && was) const ClubChip(label: '− bỏ', tone: ChipTone.coral),
        ]),
      );
      if (_permFlash && has != was) {
        row = row.animate(key: ValueKey('perm-$i-${_st.role.name}')).tint(color: AppColors.lime100, begin: .9, end: 0, duration: 700.ms);
      }
      rows.add(row);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(title: 'Chọn vai trò', trailing: Text('1 vai trò / người', style: AppText.small)),
      for (final r in AccessRole.values) Padding(padding: const EdgeInsets.only(bottom: 8), child: ClubShake(trigger: _shakes[r] ?? 0, child: _roleTile(r))),
      const SizedBox(height: 8),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Quyền đi kèm vai trò', style: AppText.section.copyWith(fontSize: 15))),
            AnimatedSwitcher(duration: AppMotion.fast, child: ClubChip(key: ValueKey(n), label: '$n quyền', tone: ChipTone.court)),
          ]),
          const SizedBox(height: 4),
          ...rows,
        ]),
      ),
    ]);
  }

  Widget _roleTile(AccessRole r) {
    final lock = _lockOf(r);
    final on = _st.role == r;
    final locked = lock != null && !on;
    final icon = switch (r) {
      AccessRole.chairman => Symbols.workspace_premium_rounded,
      AccessRole.treasurer => Symbols.account_balance_wallet_rounded,
      AccessRole.referee => Symbols.sports_rounded,
      AccessRole.member => Symbols.person_rounded,
    };
    return Semantics(
      button: true,
      selected: on,
      label: locked ? '${r.label}, bị khoá: ${lock.text}' : r.label,
      child: ClubPressable(
        scale: .985,
        onTap: () => _pickRole(r),
        child: AnimatedContainer(
          duration: 250.ms,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: on ? AppColors.ink900 : (locked ? AppColors.ink50 : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? AppColors.ink900 : (locked ? AppColors.ink100 : AppColors.line), width: 1.5),
            boxShadow: on ? const [BoxShadow(color: Color(0xB30B1026), blurRadius: 30, spreadRadius: -16, offset: Offset(0, 14))] : null,
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: 250.ms,
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: on ? AppColors.lime400 : AppColors.ink100, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 20, fill: on ? 1 : 0, color: AppColors.ink900),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Opacity(
                opacity: locked ? .9 : 1,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Opacity(
                    opacity: locked ? .55 : 1,
                    child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(r.label, style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w800, color: on ? Colors.white : AppColors.text)),
                      if (r == _init.role) ...[
                        Container(
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: on ? Colors.white.withValues(alpha: .12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(99),
                            border: on ? null : Border.all(color: AppColors.line, width: 1.5),
                          ),
                          child: Text('Hiện tại', style: AppText.smallStrong.copyWith(fontSize: 10.5, color: on ? Colors.white : AppColors.ink700)),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 2),
                  Opacity(opacity: locked ? .55 : 1, child: Text(r.description, style: AppText.small.copyWith(color: on ? Colors.white.withValues(alpha: .65) : AppColors.muted))),
                  if (lock != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: on ? Colors.white.withValues(alpha: .1) : (lock.debt ? AppColors.coral100 : AppColors.gold100),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Icon(lock.debt ? Symbols.money_off_rounded : Symbols.lock_rounded, size: 14, color: on ? AppColors.gold400 : (lock.debt ? AppColors.coral600 : AppColors.goldText)),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(lock.text, style: AppText.small.copyWith(fontSize: 11.5, height: 15 / 11.5, fontWeight: FontWeight.w600, color: on ? AppColors.gold400 : (lock.debt ? AppColors.coral600 : AppColors.goldText))),
                        ),
                      ]),
                    ),
                  ],
                  if (lock != null && lock.transfer) ...[
                    const SizedBox(height: 8),
                    RallyButton(
                      label: 'Bắt đầu chuyển giao',
                      icon: Symbols.swap_horiz_rounded,
                      size: ButtonSize.sm,
                      variant: on ? ButtonVariant.lime : ButtonVariant.outline,
                      onPressed: () => showRallyToast(context, 'Chuyển giao Chủ nhiệm: người nhận phải đồng ý và cả hai cùng xác thực lại', icon: Symbols.swap_horiz_rounded),
                    ),
                  ],
                ]),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: locked ? const Icon(Symbols.lock_rounded, color: AppColors.ink300, size: 22) : ClubRadio(selected: on, color: AppColors.lime400),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Finance tab ──
  Widget _financePanel() {
    final isT = _st.role == AccessRole.treasurer;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_m.debt > 0) ..._debtBox() else _noDebt(),
      const SizedBox(height: 16),
      if (isT) _limitBox() else _lockedCard('Hạn mức duyệt chi', _limitWhy(), showGoto: _st.role != AccessRole.chairman && _m.debt == 0),
    ]);
  }

  String _limitWhy() {
    if (_st.role == AccessRole.chairman) return 'Chủ nhiệm không có hạn mức riêng: là người duyệt thứ hai cho mọi khoản từ ${fmtMoney(Canon.dualApprovalThreshold)}.';
    if (_m.debt > 0) return 'Hạn mức chỉ dành cho Thủ quỹ. ${_m.name} đang nợ nên không thể nhận vai trò này.';
    return 'Hạn mức duyệt chi chỉ áp dụng cho Thủ quỹ. Đổi vai trò ở tab Vai trò để cấp hạn mức.';
  }

  Widget _noDebt() => RallyCard(
        child: Row(children: [
          const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.lime100, fg: AppColors.limeText, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Không có công nợ', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text('Đã đóng quỹ tháng 11 · ${fmtMoney(Canon.monthlyDues)}', style: AppText.small),
            ]),
          ),
        ]),
      );

  List<Widget> _debtBox() => [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF4F2), Colors.white], stops: [0, .6]),
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.card,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('CÔNG NỢ QUỸ', style: AppText.micro.copyWith(color: AppColors.coral600)),
                  CountUpText(value: _m.debt, money: true, style: AppText.num(30, color: AppColors.coral600, height: 36 / 30)),
                  Text('Bị hạn chế quyền từ 13/11 · tự gỡ khi tất toán', style: AppText.small),
                ]),
              ),
              const IconTile(icon: Symbols.account_balance_wallet_rounded, bg: AppColors.coral100, fg: AppColors.coral600, filled: true),
            ]),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.soft),
              child: Column(children: [
                for (var i = 0; i < AdminMock.debtLines.length; i++)
                  Container(
                    color: AppColors.surfaceSoft,
                    margin: EdgeInsets.only(top: i == 0 ? 0 : 1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(children: [
                      Expanded(child: Text(AdminMock.debtLines[i].$1, style: AppText.body.copyWith(fontSize: 13))),
                      Text(fmtMoney(AdminMock.debtLines[i].$2), style: AppText.num(13)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: RallyButton(
                  label: 'Nhắc qua VietQR',
                  icon: Symbols.qr_code_2_rounded,
                  variant: ButtonVariant.outline,
                  size: ButtonSize.sm,
                  onPressed: () => showRallyToast(context, 'Đã gửi VietQR nhắc nợ ${fmtMoney(_m.debt)} cho ${_m.name} (nội dung SMQ7 Q4N7XB)', icon: Symbols.qr_code_2_rounded),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(label: 'Gia hạn nợ 7 ngày', icon: Symbols.event_upcoming_rounded, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/members/${widget.mid}/grace')),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        RallyCard(
          child: Column(children: [
            Row(children: [
              Expanded(child: Text('Hạn chế khi đang nợ', style: AppText.section.copyWith(fontSize: 15))),
              const SizedBox(width: 8),
              const ClubChip(label: 'tạm thời', tone: ChipTone.coral),
            ]),
            const SizedBox(height: 6),
            ClubToggleRow(icon: Symbols.event_available_rounded, title: 'Đăng ký buổi giao lưu', subtitle: 'Tắt: không giữ slot của người đã đóng quỹ', value: _st.reg, onChanged: (v) => setState(() => _st.reg = v)),
            ClubToggleRow(icon: Symbols.stars_rounded, title: 'Trận xếp hạng Elo', subtitle: 'Vẫn được ghép khi có người mời', value: _st.ranked, onChanged: (v) => setState(() => _st.ranked = v)),
            ClubToggleRow(icon: Symbols.forum_rounded, title: 'Đăng bài & bình luận', subtitle: 'Trên Bảng tin CLB', value: _st.feed, onChanged: (v) => setState(() => _st.feed = v)),
            const ClubToggleRow(icon: Symbols.lock_clock_rounded, title: 'Giữ sân giờ cao điểm', subtitle: 'Tự khoá khi nợ trên 300.000 ₫', value: false, subtitleColor: AppColors.coral600, dimTitle: true),
          ]),
        ),
      ];

  Widget _limitBox() {
    final expenses = ref.watch(pendingExpensesProvider);
    const max = 5000000.0;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('HẠN MỨC TỰ DUYỆT / KHOẢN', style: AppText.micro),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                tween: Tween(end: _st.limit.toDouble()),
                duration: 300.ms,
                curve: AppMotion.easeOut,
                builder: (_, v, _) => Text(fmtMoney(v), style: AppText.num(34, color: AppColors.court600, height: 38 / 34)),
              ),
              Text(_st.limit != _init.limit || _init.role != AccessRole.treasurer ? 'Trước: ${_init.role == AccessRole.treasurer ? fmtMoney(_init.limit) : 'Không có'}' : 'Đang áp dụng', style: AppText.small),
            ]),
          ),
          const ClubChip(label: 'Thủ quỹ', icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court),
        ]),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(activeTrackColor: AppColors.court600, inactiveTrackColor: AppColors.line, thumbColor: Colors.white, overlayColor: AppColors.court600.withValues(alpha: .12), trackHeight: 6),
          child: Slider(
            value: _st.limit.toDouble(),
            max: max,
            divisions: 20,
            label: fmtMoney(_st.limit),
            onChanged: (v) {
              if (v.round() != _st.limit) HapticFeedback.selectionClick();
              setState(() => _st.limit = v.round());
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i <= 5; i++) Text(i == 0 ? '0' : '${i}tr', style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w700, color: _st.limit >= i * 1000000 ? AppColors.court600 : AppColors.muted)),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final v in const [1000000, 2000000, 3000000]) RallyChoiceChip(label: fmtMoney(v), selected: _st.limit == v, onTap: () => setState(() => _st.limit = v)),
        ]),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.rule_rounded, size: 18, color: AppColors.gold600),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 12.5, height: 1.55), children: [
                const TextSpan(text: 'Khoản từ '),
                TextSpan(text: fmtMoney(Canon.dualApprovalThreshold), style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: ' luôn cần '),
                const TextSpan(text: '2 người duyệt', style: TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: ' (Thủ quỹ + Chủ nhiệm). Người tạo yêu cầu không được tự duyệt.'),
              ])),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text('ÁP VÀO YÊU CẦU ĐANG CHỜ', style: AppText.micro),
        const SizedBox(height: 6),
        for (final e in expenses) Padding(padding: const EdgeInsets.only(bottom: 6), child: _expensePreview(e)),
      ]),
    );
  }

  Widget _expensePreview(ExpenseSummary e) {
    final (text, tone) = e.amount >= Canon.dualApprovalThreshold
        ? ('Cần 2 người duyệt: Thủ quỹ + Chủ nhiệm', ChipTone.gold)
        : e.amount <= _st.limit
            ? ('${_m.name} tự duyệt được', ChipTone.limeSoft)
            : ('Vượt hạn mức → chuyển Chủ nhiệm', ChipTone.coral);
    final (bg, fg) = switch (tone) { ChipTone.gold => (AppColors.gold100, AppColors.goldText), ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText), _ => (AppColors.coral100, AppColors.coral600) };
    return Row(children: [
      Expanded(flex: 10, child: Text('#${e.code}', style: AppText.num(12))),
      Expanded(flex: 11, child: Text(fmtMoney(e.amount), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted))),
      Expanded(
        flex: 22,
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          child: Container(
            key: ValueKey(text),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Text(text, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: fg)),
          ),
        ),
      ),
    ]);
  }

  Widget _lockedCard(String title, String why, {bool showGoto = false, Widget? extra}) => RallyCard(
        tone: CardTone.flat,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Symbols.lock_rounded, color: AppColors.ink400, size: 20),
            const SizedBox(width: 8),
            Text(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text(why, style: AppText.small),
          if (showGoto) ...[
            const SizedBox(height: 12),
            RallyButton(label: 'Sang tab Vai trò', icon: Symbols.badge_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => setState(() => _tab = _Tab.role)),
          ],
          if (extra != null) ...[const SizedBox(height: 12), extra],
        ]),
      );

  // ── Pro tab ──
  Widget _proPanel() {
    if (!_isPro) {
      return _lockedCard(
        'Thẩm quyền chuyên môn',
        _m.debt > 0 ? '${_m.name} đang nợ ${fmtMoney(_m.debt)} nên không thể nhận vai trò Ban chuyên môn.' : 'Chỉ Ban chuyên môn và Chủ nhiệm có quyền điều hành giải và chỉnh Elo.',
        showGoto: _m.debt == 0,
        extra: _m.debt > 0
            ? RallyButton(label: 'Gia hạn nợ 7 ngày', icon: Symbols.event_upcoming_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/members/${widget.mid}/grace'))
            : null,
      );
    }
    final s = AdminMock.scales[_st.scale];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RallyHeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('QUY MÔ GIẢI TỐI ĐA ĐƯỢC ĐIỀU HÀNH', style: AppText.micro.copyWith(color: AppColors.lime400))),
            const ClubChip(label: 'Giải T12', icon: Symbols.emoji_events_rounded, tone: ChipTone.glass),
          ]),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: c)),
            child: Text(s.name, key: ValueKey(s.name), style: AppText.h1.copyWith(color: Colors.white, fontSize: 28)),
          ),
          Text('tối đa ${s.pairs} cặp · ${s.pairs * 2} VĐV', style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(activeTrackColor: AppColors.lime400, inactiveTrackColor: Colors.white.withValues(alpha: .14), thumbColor: AppColors.lime400, overlayColor: AppColors.lime400.withValues(alpha: .15), trackHeight: 6),
            child: Slider(
              value: _st.scale.toDouble(),
              max: 3,
              divisions: 3,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                setState(() => _st.scale = v.round());
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < AdminMock.scales.length; i++)
                Text('${AdminMock.scales[i].pairs}', style: AppText.num(10.5, color: i <= _st.scale ? AppColors.lime400 : Colors.white.withValues(alpha: .5))),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Quyền chuyên môn', style: AppText.section.copyWith(fontSize: 15)),
          const SizedBox(height: 6),
          ClubToggleRow(icon: Symbols.tune_rounded, iconColor: AppColors.court600, title: 'Chỉnh Elo sau trận', subtitle: 'Cần biên bản xác nhận của cả 2 đội · K = 32', value: _st.eloAdj, onChanged: (v) => setState(() => _st.eloAdj = v)),
          ClubToggleRow(icon: Symbols.shuffle_rounded, iconColor: AppColors.court600, title: 'Bốc thăm & xếp lịch giải', subtitle: 'Chia bảng cân bằng theo Elo', value: _st.draw, onChanged: (v) => setState(() => _st.draw = v)),
          const ClubToggleRow(icon: Symbols.groups_rounded, iconColor: AppColors.court600, title: 'Ghép cặp buổi giao lưu', subtitle: 'Luôn bật với Ban chuyên môn', value: true),
        ]),
      ),
    ]);
  }

  Widget _diffCard(List<(String, String, String)> c) => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(title: 'Thay đổi chưa lưu', icon: Symbols.difference_rounded, trailing: Text(c.isEmpty ? '' : '${c.length} mục', style: AppText.small)),
          if (c.isEmpty)
            Text('Chưa có thay đổi. Chọn vai trò, kéo hạn mức hoặc bật tắt quyền để bắt đầu.', style: AppText.small)
          else
            for (final d in c) Padding(padding: const EdgeInsets.only(bottom: 6), child: AdminDiffLine(key: ValueKey(d.$1), field: d.$1, before: d.$2, after: d.$3)),
        ]),
      );
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.count, required this.loading, required this.onPressed});
  final int count;
  final bool loading;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.centerRight, children: [
        RallyButton(label: 'Lưu thay đổi', icon: Symbols.verified_user_rounded, variant: ButtonVariant.ink, expand: true, loading: loading, onPressed: onPressed),
        Positioned(
          right: 14,
          child: IgnorePointer(
            child: Container(
              constraints: const BoxConstraints(minWidth: 22),
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99)),
              child: Text('$count', style: AppText.num(12, color: AppColors.ink900)),
            ).animate(key: ValueKey(count)).scaleXY(begin: 1.35, end: 1, duration: 300.ms, curve: AppMotion.spring),
          ),
        ),
      ]);
}
