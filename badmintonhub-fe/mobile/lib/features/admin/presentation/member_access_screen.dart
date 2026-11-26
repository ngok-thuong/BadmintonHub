// Quyền của thành viên — mirrors prototype/pages/admin/member-access.html (3 tab: Vai trò · Tài chính · Chuyên môn).
// Bất biến: đúng 1 Chủ nhiệm (đổi qua chuyển giao); người đang nợ không nhận vai trò quản trị.
// Lưu → xác thực lại (FaceID + OTP) → toast → Nhật ký bảo mật.
// Signed in: GET …/members/{mid}/access → PUT …/access (If-Match: version) → 403 STEP_UP_REQUIRED → OTP → retry
// with X-Step-Up-Token. "Mời khỏi CLB" = POST …/members/{mid}:remove (step-up `members.remove`).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../auth/data/auth_models.dart';
import '../../club/data/club_providers.dart';
import '../../club/presentation/widgets/club_async.dart';
import '../../club/presentation/widgets/club_controls.dart';
import '../../club/presentation/widgets/club_motion.dart';
import '../../club/presentation/widgets/feed_parts.dart';
import '../../club/presentation/widgets/step_up_sheet.dart';
import '../../wallet/data/fund_models.dart' show FinancePolicy;
import '../../wallet/data/fund_providers.dart' show ExpenseTab, expenseListProvider, financePolicyProvider;
import '../data/admin_mock.dart';
import '../data/admin_models.dart';
import '../data/admin_providers.dart';
import 'widgets/admin_diff_line.dart';
import 'widgets/admin_stepup_sheet.dart';
import '../../../l10n/l10n.dart';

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
  String? _tabParam;
  Object? _src;

  /// Server snapshot (null in preview mode → AdminMock).
  AccessView? _view;
  bool _permFlash = false;
  final _shakes = <AccessRole, int>{};
  int _diffShake = 0;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tabParam != null) return;
    try {
      _tabParam = GoRouterState.of(context).uri.queryParameters['tab'] ?? '';
    } catch (_) {
      _tabParam = '';
    }
  }

  /// (Re)initialises the editor from the server snapshot or the preview mock.
  void _initFrom(AccessView? view) {
    _src = view ?? this;
    _view = view;
    final tabParam = _tabParam;
    if (view != null) {
      _m = view.member;
    } else {
      final all = ref.read(accessMembersProvider);
      _m =
          all[widget.mid.toLowerCase()] ??
          all[switch (tabParam) {
            'finance' => 'qa',
            'pro' => 'tk',
            _ => 'ln',
          }]!;
    }
    if (!_ready) {
      _tab = switch (tabParam) {
        'finance' => _Tab.finance,
        'pro' => _Tab.pro,
        'role' => _Tab.role,
        _ => _m.debt > 0 ? _Tab.finance : (_m.role == AccessRole.referee ? _Tab.pro : _Tab.role),
      };
    }
    _init = _St(role: _m.role, limit: _m.limit ?? 1000000, scale: _m.scale ?? 0, eloAdj: _m.eloAdj, draw: _m.draw, reg: _m.debt == 0, ranked: true, feed: true);
    _st = _init.copy();
    _permFlash = false;
    _ready = true;
  }

  bool get _live => _view != null;

  /// Dual-approval threshold: the club's finance policy when signed in (model default while it loads), CANON in preview.
  int get _dualThreshold =>
      _live ? (ref.watch(financePolicyProvider(widget.id)).value ?? const FinancePolicy()).dualApprovalThreshold : Canon.dualApprovalThreshold;

  /// Pending expense requests the new limit would apply to: (code, amount).
  List<(String, int)> get _pendingExpenses => _live
      ? [for (final e in ref.watch(expenseListProvider((widget.id, ExpenseTab.pending))).value ?? const []) (e.code ?? '—', e.amount)]
      : [for (final e in ref.watch(pendingExpensesProvider)) (e.code, e.amount)];

  _Lock? _lockOf(AccessRole k) {
    final v = _view;
    if (v != null) {
      if (k == _m.role) return null;
      final reason = v.locks[k];
      if (reason == null) return null;
      final admin = k == AccessRole.treasurer || k == AccessRole.referee || k == AccessRole.chairman;
      return _Lock(reason.isEmpty ? context.l10n.memberAccessLockedGeneric : reason, debt: v.restricted && admin && k != AccessRole.chairman, transfer: k == AccessRole.chairman || _m.role == AccessRole.chairman);
    }
    if (_m.role == AccessRole.chairman && k != AccessRole.chairman) return _Lock(context.l10n.memberAccessLockChairmanTransfer);
    if (k == AccessRole.chairman && _m.role != AccessRole.chairman) return _Lock(context.l10n.memberAccessLockSingleChairman(AdminMock.chairmanName), transfer: true);
    if (k == AccessRole.chairman) return _Lock(context.l10n.memberAccessLockCurrentChairman, transfer: true);
    if (_m.debt > 0 && (k == AccessRole.treasurer || k == AccessRole.referee)) return _Lock(context.l10n.memberAccessLockDebt(fmtMoney(_m.debt)), debt: true);
    return null;
  }

  bool get _isPro => _st.role == AccessRole.referee || _st.role == AccessRole.chairman;

  List<(String, String, String)> get _changes {
    final l = context.l10n;
    String onOff(bool b) => b ? l.memberAccessOn : l.memberAccessOff;
    final c = <(String, String, String)>[];
    if (_st.role != _init.role) c.add((l.memberAccessFieldRole, _init.role.label, _st.role.label));
    if (_st.role == AccessRole.treasurer && (_init.role != AccessRole.treasurer || _st.limit != _init.limit)) {
      c.add((l.memberAccessFieldLimit, _init.role == AccessRole.treasurer ? fmtMoney(_init.limit) : l.memberAccessNone, fmtMoney(_st.limit)));
    }
    if (_isPro && _st.scale != _init.scale) c.add((l.memberAccessFieldScale, AdminMock.scales[_init.scale].name, AdminMock.scales[_st.scale].name));
    if (_isPro && _st.eloAdj != _init.eloAdj) c.add((l.memberAccessFieldEloAdj, onOff(_init.eloAdj), onOff(_st.eloAdj)));
    // TODO(api): draw permission and debt restrictions are not part of the access scope yet (F08) — preview only.
    if (_isPro && _st.draw != _init.draw && !_live) c.add((l.memberAccessFieldDraw, onOff(_init.draw), onOff(_st.draw)));
    if (_m.debt > 0 && !_live) {
      if (_st.reg != _init.reg) c.add((l.memberAccessFieldReg, onOff(_init.reg), onOff(_st.reg)));
      if (_st.ranked != _init.ranked) c.add((l.memberAccessFieldRanked, onOff(_init.ranked), onOff(_st.ranked)));
      if (_st.feed != _init.feed) c.add((l.memberAccessFieldFeed, onOff(_init.feed), onOff(_st.feed)));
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
      showRallyToast(context, context.l10n.memberAccessNoChanges, icon: Symbols.info_rounded);
      return;
    }
    if (_live) return _saveLive(c);
    final ok = await showStepUpSheet(context, name: _m.name, diffs: c);
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    showRallyToast(context, context.l10n.memberAccessSaved('AUD-88220'), icon: Symbols.verified_user_rounded);
    await Future<void>.delayed(1200.ms);
    if (!mounted) return;
    context.pushReplacement('/clubs/${widget.id}/audit');
  }

  Widget _diffSummary(List<(String, String, String)> c) => RallyCard(
    tone: CardTone.soft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.stepUpWillLog, style: AppText.micro),
        const SizedBox(height: 6),
        for (final d in c) Padding(padding: const EdgeInsets.only(bottom: 6), child: AdminDiffLine(field: d.$1, before: d.$2, after: d.$3)),
      ],
    ),
  );

  /// PUT …/access with If-Match; the first call answers STEP_UP_REQUIRED, the OTP sheet gets a token, then retry.
  Future<void> _saveLive(List<(String, String, String)> c) async {
    final view = _view!;
    final body = accessPutBody(role: _st.role, limit: _st.limit, scaleIndex: _st.scale, eloAdj: _st.eloAdj);
    setState(() => _saving = true);
    try {
      final saved = await runWithStepUp(
        context,
        clubId: widget.id,
        subtitle: context.l10n.stepUpSubtitle(_m.name),
        summary: _diffSummary(c),
        action: (token) => ref.read(adminActionsProvider).saveAccess(widget.id, view, body, stepUpToken: token),
      );
      if (!mounted) return;
      setState(() => _saving = false);
      if (saved == null) return;
      showRallyToast(context, context.l10n.memberAccessSavedLive, icon: Symbols.verified_user_rounded);
      context.pushReplacement('/clubs/${widget.id}/audit');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
      // 412 VERSION_CONFLICT: someone else changed this member meanwhile → reload the latest version.
      if (e.code == 'VERSION_CONFLICT' || e.status == 412) ref.invalidate(memberAccessProvider((widget.id, widget.mid)));
    }
  }

  /// "Mời khỏi CLB": reason (+ optional ban) → step-up `members.remove` → back to the directory.
  Future<void> _remove() async {
    final l = context.l10n;
    final reason = TextEditingController();
    var ban = false;
    final ok = await showRallySheet<bool>(
      context,
      title: l.memberAccessRemoveTitle(_m.name),
      child: StatefulBuilder(
        builder: (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.memberAccessRemoveBody, style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted)),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              maxLength: 200,
              decoration: InputDecoration(hintText: l.memberAccessRemoveReasonHint, counterText: ''),
            ),
            const SizedBox(height: 8),
            _ToggleRow(divider: false, icon: Symbols.block_rounded, title: l.memberAccessRemoveBan, subtitle: l.memberAccessRemoveBanSub, value: ban, onChanged: (v) => set(() => ban = v)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: RallyButton(label: l.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop(false))),
                const SizedBox(width: 8),
                Expanded(
                  child: RallyButton(
                    label: l.memberAccessRemove,
                    icon: Symbols.person_remove_rounded,
                    variant: ButtonVariant.danger,
                    onPressed: () => reason.text.trim().isEmpty ? null : Navigator.of(ctx).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final why = reason.text.trim();
    reason.dispose();
    if (ok != true || !mounted) return;
    try {
      final done = await runWithStepUp(
        context,
        clubId: widget.id,
        subtitle: l.memberAccessRemoveTitle(_m.name),
        action: (token) async {
          await ref.read(clubActionsProvider).removeMember(widget.id, widget.mid, reason: why, ban: ban, stepUpToken: token);
          return true;
        },
      );
      if (done != true || !mounted) return;
      showRallyToast(context, l.memberAccessRemovedToast(_m.name), icon: Symbols.person_remove_rounded);
      context.go('/clubs/${widget.id}/members');
    } on ApiException catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.id, widget.mid);
    final async = ref.watch(memberAccessProvider(key));
    if (async.hasValue && !identical(async.value ?? this, _src)) _initFrom(async.value);
    if (!_ready) {
      return Scaffold(
        appBar: RallyAppBar(title: context.l10n.memberAccessTitle, showBack: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (async.hasError) ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(memberAccessProvider(key))) else const ClubSkeleton(cards: 2),
          ],
        ),
      );
    }
    final clubName = _live ? (ref.watch(clubDetailProvider(widget.id)).value?.name ?? '') : null;
    final changes = _changes;
    final panel = switch (_tab) {
      _Tab.role => _rolePanel(),
      _Tab.finance => _financePanel(),
      _Tab.pro => _proPanel(),
    };
    final sections = <Widget>[
      _snapshot(),
      _TabSeg(value: _tab, onChanged: (t) => setState(() => _tab = t)),
      AnimatedSwitcher(
        duration: AppMotion.base,
        switchInCurve: AppMotion.easeOut,
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(a),
            child: c,
          ),
        ),
        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
        child: KeyedSubtree(key: ValueKey(_tab), child: panel),
      ),
      ClubShake(trigger: _diffShake, child: _diffCard(changes)),
      ClubNote(
        icon: Symbols.shield_lock_rounded,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: context.l10n.memberAccessNotePrefix),
              TextSpan(
                text: _live ? context.l10n.memberAccessNoteAuthOtp : context.l10n.memberAccessNoteAuth,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: context.l10n.memberAccessNoteMiddle),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GestureDetector(
                  onTap: () => context.push('/clubs/${widget.id}/audit'),
                  child: Text(
                    context.l10n.securityLogTitle,
                    style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.court600),
                  ),
                ),
              ),
              TextSpan(text: context.l10n.memberAccessNoteSuffix),
            ],
          ),
        ),
      ),
    ];
    return Scaffold(
      appBar: RallyAppBar(
        kicker: clubName == null ? context.l10n.memberAccessKicker : context.l10n.memberAccessKickerClub(clubName),
        title: context.l10n.memberAccessTitle,
        showBack: true,
        actions: [
          RallyIconButton(
            icon: Symbols.help_rounded,
            tooltip: context.l10n.memberAccessHelp,
            onPressed: () => showRallyToast(context, context.l10n.memberAccessHelpToast, icon: Symbols.help_rounded),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/members')),
          ),
          Expanded(
            flex: 2,
            child: _SaveButton(count: changes.length, loading: _saving, onPressed: _save),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < sections.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
              child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
            ),
        ],
      ),
    );
  }

  Widget _roleChip(AccessRole r) => switch (r) {
    AccessRole.chairman => ClubChip(label: context.l10n.adminRoleChairman, icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
    AccessRole.treasurer => ClubChip(label: context.l10n.adminRoleTreasurer, icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court),
    AccessRole.referee => ClubChip(label: context.l10n.adminRoleReferee, icon: Symbols.sports_rounded, tone: ChipTone.ink),
    AccessRole.member => ClubChip(label: context.l10n.commonMembers),
  };

  Widget _snapshot() => RallyCard(
    child: Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            RallyAvatar(initials: _m.initials, tint: _m.tint, me: _m.me, size: AvatarSize.lg),
            if (_m.debt > 0)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: AppColors.coral500,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: const Icon(Symbols.priority_high_rounded, size: 14, fill: 1, color: Colors.white),
                ),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  style: AppText.h3,
                  children: [
                    TextSpan(text: _m.name),
                    if (_m.me)
                      TextSpan(
                        text: context.l10n.memberAccessYouSuffix,
                        style: AppText.h3.copyWith(color: AppColors.muted, fontWeight: FontWeight.w600),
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
                    TextSpan(text: _m.tier),
                    if (_m.elo != null) ...[const TextSpan(text: ' · '), TextSpan(text: fmtElo(_m.elo!), style: AppText.num(12)), const TextSpan(text: ' Elo')],
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _roleChip(_m.role),
                  if (_m.debt > 0)
                    ClubChip(label: context.l10n.memberAccessRestrictedDebt(fmtMoney(_m.debt)), icon: Symbols.block_rounded, tone: ChipTone.coral)
                  else if (_view?.restricted == true)
                    ClubChip(label: context.l10n.memberAccessRestrictedTitle, icon: Symbols.block_rounded, tone: ChipTone.coral)
                  else if (_m.isNew)
                    ClubChip(label: context.l10n.memberAccessJustJoined, icon: Symbols.fiber_new_rounded, tone: ChipTone.limeSoft)
                  else
                    ClubChip(label: context.l10n.memberAccessNoDebtChip, icon: Symbols.check_circle_rounded, tone: ChipTone.limeSoft),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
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
        decoration: BoxDecoration(
          border: i > 0 ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
        ),
        child: Row(
          children: [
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
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 13.5, color: on ? AppColors.text : AppColors.muted),
                  children: [
                    TextSpan(text: p.name),
                    if (restricted)
                      TextSpan(
                        text: context.l10n.memberAccessRestrictedByDebt,
                        style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.coral600),
                      ),
                    if (p.note != null)
                      TextSpan(
                        text: ' · ${p.note}',
                        style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ),
            if (_permFlash && has && !was) ClubChip(label: context.l10n.memberAccessPermNew, tone: ChipTone.limeSoft),
            if (_permFlash && !has && was) ClubChip(label: context.l10n.memberAccessPermRemoved, tone: ChipTone.coral),
          ],
        ),
      );
      if (_permFlash && has != was) {
        row = row.animate(key: ValueKey('perm-$i-${_st.role.name}')).tint(color: AppColors.lime100, begin: .9, end: 0, duration: 700.ms);
      }
      rows.add(row);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: context.l10n.memberAccessPickRole,
          trailing: Text(context.l10n.memberAccessOneRole, style: AppText.small),
        ),
        for (final r in AccessRole.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClubShake(trigger: _shakes[r] ?? 0, child: _roleTile(r)),
          ),
        if (_live && !_m.me && _m.role != AccessRole.chairman) ...[
          RallyButton(label: context.l10n.memberAccessRemove, icon: Symbols.person_remove_rounded, variant: ButtonVariant.dangerSoft, size: ButtonSize.sm, onPressed: _remove),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(context.l10n.memberAccessRolePerms, style: AppText.section.copyWith(fontSize: 15))),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: ClubChip(key: ValueKey(n), label: context.l10n.memberAccessPermCount(n), tone: ChipTone.court),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ...rows,
            ],
          ),
        ),
      ],
    );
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
      label: locked ? context.l10n.memberAccessRoleLocked(r.label, lock.text) : r.label,
      child: ClubPressable(
        scale: .985,
        onTap: () => _pickRole(r),
        child: AnimatedContainer(
          duration: 250.ms,
          padding: const EdgeInsets.all(10.5),
          decoration: BoxDecoration(
            color: on ? AppColors.ink900 : (locked ? AppColors.ink50 : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? AppColors.ink900 : (locked ? AppColors.ink100 : AppColors.line), width: 1.5),
            boxShadow: on ? const [BoxShadow(color: Color(0xB30B1026), blurRadius: 30, spreadRadius: -16, offset: Offset(0, 14))] : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Opacity(
                        opacity: locked ? .55 : 1,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              r.label,
                              style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w800, color: on ? Colors.white : AppColors.text),
                            ),
                            if (r == _init.role) ...[
                              Container(
                                height: 20,
                                padding: const EdgeInsets.symmetric(horizontal: 7),
                                decoration: BoxDecoration(
                                  color: on ? Colors.white.withValues(alpha: .12) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(99),
                                  border: on ? null : Border.all(color: AppColors.line, width: 1.5),
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(context.l10n.memberAccessCurrent, style: AppText.smallStrong.copyWith(fontSize: 10.5, color: on ? Colors.white : AppColors.ink700)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Opacity(
                        opacity: locked ? .55 : 1,
                        child: Text(r.description, style: AppText.small.copyWith(color: on ? Colors.white.withValues(alpha: .65) : AppColors.muted)),
                      ),
                      if (lock != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: on ? Colors.white.withValues(alpha: .1) : (lock.debt ? AppColors.coral100 : AppColors.gold100), borderRadius: BorderRadius.circular(9)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(lock.debt ? Symbols.money_off_rounded : Symbols.lock_rounded, size: 14, color: on ? AppColors.gold400 : (lock.debt ? AppColors.coral600 : AppColors.goldText)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  lock.text,
                                  style: AppText.small.copyWith(
                                    fontSize: 11.5,
                                    height: 15 / 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: on ? AppColors.gold400 : (lock.debt ? AppColors.coral600 : AppColors.goldText),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (lock != null && lock.transfer && !_live) ...[
                        const SizedBox(height: 8),
                        RallyButton(
                          label: context.l10n.memberAccessStartTransfer,
                          icon: Symbols.swap_horiz_rounded,
                          size: ButtonSize.sm,
                          variant: on ? ButtonVariant.lime : ButtonVariant.outline,
                          onPressed: () => showRallyToast(context, context.l10n.memberAccessTransferToast, icon: Symbols.swap_horiz_rounded),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: locked ? const Icon(Symbols.lock_rounded, color: AppColors.ink300, size: 22) : ClubRadio(selected: on, color: AppColors.lime400),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Finance tab ──
  Widget _financePanel() {
    final isT = _st.role == AccessRole.treasurer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_m.debt > 0) ..._debtBox() else if (_view?.restricted == true) _restrictedCard() else _noDebt(),
        const SizedBox(height: 16),
        if (isT) _limitBox() else _lockedCard(context.l10n.memberAccessFieldLimit, _limitWhy(), showGoto: _st.role != AccessRole.chairman && _m.debt == 0),
      ],
    );
  }

  String _limitWhy() {
    if (_st.role == AccessRole.chairman) return context.l10n.memberAccessLimitWhyChairman(fmtMoney(_dualThreshold));
    if (_m.debt > 0) return context.l10n.memberAccessLimitWhyDebt(_m.name);
    return context.l10n.memberAccessLimitWhyRole;
  }

  /// API: the member is `restricted` but debt amounts only arrive with F08. TODO(api): show the ledger lines.
  Widget _restrictedCard() => RallyCard(
    child: Row(
      children: [
        const IconTile(icon: Symbols.block_rounded, bg: AppColors.coral100, fg: AppColors.coral600, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.memberAccessRestrictedTitle, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text(context.l10n.memberAccessRestrictedSub, style: AppText.small),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _noDebt() => RallyCard(
    child: Row(
      children: [
        const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.lime100, fg: AppColors.limeText, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.memberAccessNoDebtTitle, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text(_live ? context.l10n.memberAccessNoDebtLive : context.l10n.memberAccessDuesPaid(fmtMoney(Canon.monthlyDues)), style: AppText.small),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _debtBox() => [
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF4F2), Colors.white], stops: [0, .6]),
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.memberAccessFundDebt, style: AppText.micro.copyWith(color: AppColors.coral600)),
                    CountUpText(
                      value: _m.debt,
                      money: true,
                      style: AppText.num(30, color: AppColors.coral600, height: 36 / 30),
                    ),
                    Text(context.l10n.memberAccessRestrictedSince, style: AppText.small),
                  ],
                ),
              ),
              const IconTile(icon: Symbols.account_balance_wallet_rounded, bg: AppColors.coral100, fg: AppColors.coral600, filled: true),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.soft),
            child: Column(
              children: [
                for (var i = 0; i < AdminMock.debtLines.length; i++)
                  Container(
                    color: AppColors.surfaceSoft,
                    margin: EdgeInsets.only(top: i == 0 ? 0 : 1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(child: Text(AdminMock.debtLines[i].$1, style: AppText.body.copyWith(fontSize: 13))),
                        Text(fmtMoney(AdminMock.debtLines[i].$2), style: AppText.num(13)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _FitButton(
                  RallyButton(
                    label: context.l10n.memberAccessRemindVietQr,
                    icon: Symbols.qr_code_2_rounded,
                    variant: ButtonVariant.outline,
                    size: ButtonSize.sm,
                    onPressed: () => showRallyToast(context, context.l10n.memberAccessReminderSent(fmtMoney(_m.debt), _m.name, 'SMQ7 Q4N7XB'), icon: Symbols.qr_code_2_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FitButton(
                  RallyButton(label: context.l10n.memberAccessGrace7, icon: Symbols.event_upcoming_rounded, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/members/${widget.mid}/grace')),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    RallyCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(context.l10n.memberAccessDebtRestrictions, style: AppText.section.copyWith(fontSize: 15))),
              const SizedBox(width: 8),
              ClubChip(label: context.l10n.memberAccessTemporary, tone: ChipTone.coral),
            ],
          ),
          const SizedBox(height: 6),
          _ToggleRow(
            divider: false,
            icon: Symbols.event_available_rounded,
            title: context.l10n.memberAccessRegTitle,
            subtitle: context.l10n.memberAccessRegSubtitle,
            value: _st.reg,
            onChanged: (v) => setState(() => _st.reg = v),
          ),
          _ToggleRow(icon: Symbols.stars_rounded, title: context.l10n.memberAccessRankedTitle, subtitle: context.l10n.memberAccessRankedSubtitle, value: _st.ranked, onChanged: (v) => setState(() => _st.ranked = v)),
          _ToggleRow(icon: Symbols.forum_rounded, title: context.l10n.memberAccessFieldFeed, subtitle: context.l10n.memberAccessFeedSubtitle, value: _st.feed, onChanged: (v) => setState(() => _st.feed = v)),
          _ToggleRow(icon: Symbols.lock_clock_rounded, title: context.l10n.memberAccessPeakTitle, subtitle: context.l10n.memberAccessPeakSubtitle, value: false, subtitleColor: AppColors.coral600, dimTitle: true),
        ],
      ),
    ),
  ];

  Widget _limitBox() {
    final expenses = _pendingExpenses;
    const max = 5000000.0;
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.memberAccessLimitHeader, style: AppText.micro),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: _st.limit.toDouble()),
                      duration: 300.ms,
                      curve: AppMotion.easeOut,
                      builder: (_, v, _) => Text(
                        fmtMoney(v),
                        style: AppText.num(34, color: AppColors.court600, height: 38 / 34),
                      ),
                    ),
                    Text(
                      _st.limit != _init.limit || _init.role != AccessRole.treasurer ? context.l10n.memberAccessBefore(_init.role == AccessRole.treasurer ? fmtMoney(_init.limit) : context.l10n.memberAccessNone)
                          : context.l10n.memberAccessActive,
                      style: AppText.small,
                    ),
                  ],
                ),
              ),
              ClubChip(label: context.l10n.adminRoleTreasurer, icon: Symbols.account_balance_wallet_rounded, tone: ChipTone.court),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.court600,
              inactiveTrackColor: AppColors.line,
              thumbShape: const _RingThumb(AppColors.court600),
              overlayColor: AppColors.court600.withValues(alpha: .12),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              trackHeight: 6,
              showValueIndicator: ShowValueIndicator.never,
            ),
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
            padding: const EdgeInsets.symmetric(horizontal: 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i <= 5; i++)
                  Text(
                    i == 0 ? '0' : context.l10n.memberAccessMillionShort(i),
                    style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w700, color: _st.limit >= i * 1000000 ? AppColors.court600 : AppColors.muted),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final v in const [1000000, 2000000, 3000000]) FeedSelectChip(label: fmtMoney(v), selected: _st.limit == v, onTap: () => setState(() => _st.limit = v)),
            ],
          ),
          const SizedBox(height: 12),
          RallyCard(
            tone: CardTone.soft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.rule_rounded, size: 18, color: AppColors.gold600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppText.body.copyWith(fontSize: 12.5, height: 1.55),
                      children: [
                        TextSpan(text: context.l10n.memberAccessDualPrefix),
                        TextSpan(
                          text: fmtMoney(_dualThreshold),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: context.l10n.memberAccessDualMiddle),
                        TextSpan(
                          text: context.l10n.memberAccessDualApprovers,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: context.l10n.memberAccessDualSuffix),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (expenses.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(context.l10n.memberAccessPendingRequests, style: AppText.micro),
            const SizedBox(height: 6),
            for (final e in expenses) Padding(padding: const EdgeInsets.only(bottom: 6), child: _expensePreview(e.$1, e.$2)),
          ],
        ],
      ),
    );
  }

  Widget _expensePreview(String code, int amount) {
    final (text, tone) = amount >= _dualThreshold
        ? (context.l10n.memberAccessNeedsDual, ChipTone.gold)
        : amount <= _st.limit
        ? (context.l10n.memberAccessSelfApprove(_m.name), ChipTone.limeSoft)
        : (context.l10n.memberAccessOverLimit, ChipTone.coral);
    final (bg, fg) = switch (tone) {
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      _ => (AppColors.coral100, AppColors.coral600),
    };
    return Row(
      children: [
        Expanded(flex: 10, child: Text('#$code', style: AppText.num(12))),
        Expanded(
          flex: 11,
          child: Text(
            fmtMoney(amount),
            style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
          ),
        ),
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
      ],
    );
  }

  Widget _lockedCard(String title, String why, {bool showGoto = false, Widget? extra}) => RallyCard(
    tone: CardTone.flat,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Symbols.lock_rounded, color: AppColors.ink400, size: 20),
            const SizedBox(width: 8),
            Text(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 4),
        Text(why, style: AppText.small),
        if (showGoto) ...[
          const SizedBox(height: 12),
          RallyButton(label: context.l10n.memberAccessGotoRoleTab, icon: Symbols.badge_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => setState(() => _tab = _Tab.role)),
        ],
        if (extra != null) ...[const SizedBox(height: 12), extra],
      ],
    ),
  );

  // ── Pro tab ──
  Widget _proPanel() {
    if (!_isPro) {
      return _lockedCard(
        context.l10n.memberAccessProAuthority,
        _m.debt > 0 ? context.l10n.memberAccessProWhyDebt(_m.name, fmtMoney(_m.debt)) : context.l10n.memberAccessProWhyRole,
        showGoto: _m.debt == 0,
        extra: _m.debt > 0
            ? RallyButton(
                label: context.l10n.memberAccessGrace7,
                icon: Symbols.event_upcoming_rounded,
                variant: ButtonVariant.outline,
                size: ButtonSize.sm,
                onPressed: () => context.push('/clubs/${widget.id}/members/${widget.mid}/grace'),
              )
            : null,
      );
    }
    final s = AdminMock.scales[_st.scale];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RallyHeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(context.l10n.memberAccessMaxScale, style: AppText.micro.copyWith(color: AppColors.lime400)),
                  ),
                  const ClubChip(label: 'Giải T12', icon: Symbols.emoji_events_rounded, tone: ChipTone.glass),
                ],
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a),
                    child: c,
                  ),
                ),
                layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                child: Text(
                  s.name,
                  key: ValueKey(s.name),
                  style: AppText.h1.copyWith(color: Colors.white, fontSize: 28),
                ),
              ),
              Text(context.l10n.memberAccessScalePairs(s.pairs, s.pairs * 2), style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
              const SizedBox(height: 8),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: AppColors.lime400,
                  inactiveTrackColor: Colors.white.withValues(alpha: .14),
                  thumbShape: const _RingThumb(AppColors.court600),
                  overlayColor: AppColors.lime400.withValues(alpha: .15),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                  trackHeight: 6,
                ),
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
                padding: const EdgeInsets.symmetric(horizontal: 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < AdminMock.scales.length; i++)
                      Text('${AdminMock.scales[i].pairs}', style: AppText.num(10.5, color: i <= _st.scale ? AppColors.lime400 : Colors.white.withValues(alpha: .5))),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.l10n.memberAccessProPerms, style: AppText.section.copyWith(fontSize: 15)),
              const SizedBox(height: 6),
              _ToggleRow(
                divider: false,
                icon: Symbols.tune_rounded,
                iconColor: AppColors.court600,
                title: context.l10n.memberAccessFieldEloAdj,
                subtitle: context.l10n.memberAccessEloAdjSubtitle,
                value: _st.eloAdj,
                onChanged: (v) => setState(() => _st.eloAdj = v),
              ),
              _ToggleRow(
                icon: Symbols.shuffle_rounded,
                iconColor: AppColors.court600,
                title: context.l10n.memberAccessDrawTitle,
                subtitle: context.l10n.memberAccessDrawSubtitle,
                value: _st.draw,
                onChanged: _live ? null : (v) => setState(() => _st.draw = v),
              ),
              _ToggleRow(icon: Symbols.groups_rounded, iconColor: AppColors.court600, title: context.l10n.memberAccessPairingTitle, subtitle: context.l10n.memberAccessPairingSubtitle, value: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _diffCard(List<(String, String, String)> c) => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: context.l10n.memberAccessUnsaved,
          icon: Symbols.difference_rounded,
          trailing: Text(c.isEmpty ? '' : context.l10n.memberAccessItemCount(c.length), style: AppText.small),
        ),
        if (c.isEmpty)
          Text(context.l10n.memberAccessNoChangesHint, style: AppText.small)
        else
          for (final d in c)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AdminDiffLine(key: ValueKey(d.$1), field: d.$1, before: d.$2, after: d.$3),
            ),
      ],
    ),
  );
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.count, required this.loading, required this.onPressed});
  final int count;
  final bool loading;
  final VoidCallback onPressed;

  /// `.btn.btn-ink` with `[verified_user] Lưu thay đổi (n)` centred; the lime `.save-count` bumps ×1.35 on change.
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.l10n.memberAccessSaveSemantics(count),
    child: PressScale(
      scale: .965,
      onTap: loading ? null : onPressed,
      child: Container(
        height: 48,
        decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.button)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
            else
              const Icon(Symbols.verified_user_rounded, size: 22, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.l10n.memberAccessSaveChanges,
                overflow: TextOverflow.ellipsis,
                style: AppText.button.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(width: 8),
            Container(
                  constraints: const BoxConstraints(minWidth: 22),
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    '$count',
                    style: AppText.num(12, weight: FontWeight.w800, color: AppColors.ink900),
                  ),
                )
                .animate(key: ValueKey(count), autoPlay: count > 0, value: count > 0 ? 0 : 1)
                .custom(
                  duration: 300.ms,
                  curve: AppMotion.spring,
                  builder: (_, v, child) => Transform.scale(scale: 1 + .35 * (1 - v), child: child),
                ),
          ],
        ),
      ),
    ),
  );
}

/// `.seg` (44px, 4px inset) — icon 18 + 13px/700 label centred in each cell; white thumb springs between tabs.
class _TabSeg extends StatelessWidget {
  const _TabSeg({required this.value, required this.onChanged});
  final _Tab value;
  final ValueChanged<_Tab> onChanged;
  static List<(_Tab, IconData, String)> _itemsOf(AppLocalizations l) => [
    (_Tab.role, Symbols.badge_rounded, l.memberAccessTabRole),
    (_Tab.finance, Symbols.payments_rounded, l.memberAccessTabFinance),
    (_Tab.pro, Symbols.sports_rounded, l.memberAccessTabPro),
  ];
  @override
  Widget build(BuildContext context) {
    final items = _itemsOf(context.l10n);
    final idx = items.indexWhere((e) => e.$1 == value);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: AppMotion.base,
            curve: AppMotion.spring,
            alignment: Alignment(-1 + idx.toDouble(), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (t, icon, label) in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: t == value,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(t),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 18, color: t == value ? AppColors.ink900 : AppColors.muted),
                          const SizedBox(width: 5),
                          Flexible(
                            child: AnimatedDefaultTextStyle(
                              duration: 250.ms,
                              style: AppText.label.copyWith(color: t == value ? AppColors.ink900 : AppColors.muted),
                              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `.toggle-row` with the Rally `.toggle` (court when on, 45% when disabled).
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    this.onChanged,
    this.iconColor = AppColors.muted,
    this.subtitleColor,
    this.dimTitle = false,
    this.divider = true,
  });
  final IconData icon;
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color iconColor;
  final Color? subtitleColor;
  final bool dimTitle, divider;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onChanged == null ? null : () => onChanged!(!value),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, color: dimTitle ? AppColors.muted : null),
                ),
                Text(
                  subtitle,
                  style: AppText.small.copyWith(height: 20 / 12, color: subtitleColor, fontWeight: subtitleColor != null ? FontWeight.w600 : null),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RallyToggle(value: value, onChanged: onChanged),
        ],
      ),
    ),
  );
}

/// `.range::-webkit-slider-thumb` — 24px white disc, 3px court ring, soft court shadow.
class _RingThumb extends SliderComponentShape {
  const _RingThumb(this.ring);
  final Color ring;
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.square(24);
  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final c = context.canvas;
    c.drawCircle(
      center + const Offset(0, 4),
      11,
      Paint()
        ..color = ring.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    c.drawCircle(center, 12, Paint()..color = ring);
    c.drawCircle(center, 9, Paint()..color = Colors.white);
  }
}

/// Grid button that fills its column, but scales its content down instead of ellipsizing (CSS `.btn` never truncates).
class _FitButton extends StatelessWidget {
  const _FitButton(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: c.maxWidth),
        child: child,
      ),
    ),
  );
}
