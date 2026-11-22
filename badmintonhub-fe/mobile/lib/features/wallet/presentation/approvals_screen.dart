// Trung tâm phê duyệt — mirrors prototype/pages/wallet/approvals.html (route /clubs/:id/fund/approvals).
// Signed in → [LiveApprovals] (approvals_live.dart): GET /funds/{fid}/expense-requests per tab, approve with the
// OTP step-up (`expense.approve:<id>`), reject with a reason code, mark paid with a receipt (`expense.pay:<id>`).
// Signed out → the CANON card stack below (#EXP-1042 / #EXP-1043, simulated Face ID).
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubLiveModeProvider;
import '../data/approvals_mock.dart';
import 'approvals_live.dart';
import 'widgets/approval_sheets.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovedResult {
  const _ApprovedResult(this.code, this.step, this.amount, this.payee);
  final String code, step, payee;
  final int amount;
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  late final List<ApprovalRequest> _queue = [...ref.read(approvalRequestsProvider)];
  String _role = 'LN';
  int _available = Canon.fundAvailable;
  String _tab = 'pending';
  int _flyDir = 0; // -1 reject · 1 approve (button path)
  double _drag = 0; // swipe offset in px, signed
  bool _dragging = false;
  bool _busy = false;
  _ApprovedResult? _result;

  ApprovalRequest? get _top => _queue.isEmpty ? null : _queue.first;

  String _denyReason(ApprovalRequest? r) {
    if (r == null) return '';
    if (r.creatorId == _role) return context.l10n.approvalsDenySelf;
    if (_role == 'TK') return context.l10n.approvalsDenyRole;
    return '';
  }

  void _switchRole() {
    setState(() => _role = _role == 'LN' ? 'TK' : 'LN');
    showRallyToast(
      context,
      _role == 'LN' ? context.l10n.approvalsViewAsTreasurer : context.l10n.approvalsViewAsCreator('EXP-1042'),
      icon: Symbols.badge_rounded,
    );
  }

  Future<bool> _confirmApprove(ApprovalRequest r) async {
    if (_denyReason(r).isNotEmpty) return false;
    setState(() => _busy = true);
    final ok = await showRallySheet<bool>(
      context,
      title: context.l10n.approvalsReauthTitle,
      subtitle: '#${r.code} · ${fmtMoney(r.amount)}',
      child: const FaceIdSheet(deviceOwner: 'Lan Ngọc'),
    );
    if (mounted) setState(() => _busy = false);
    return ok ?? false;
  }

  Future<bool> _confirmReject(ApprovalRequest r) async {
    if (_denyReason(r).isNotEmpty) return false;
    final ok = await showRallySheet<(String, String?)>(
      context,
      title: context.l10n.approvalsRejectTitle,
      subtitle: '#${r.code} · ${fmtMoney(r.amount)}',
      child: const RejectSheet(),
    );
    return ok != null;
  }

  void _complete(ApprovalRequest r, bool approved) {
    setState(() {
      _queue.remove(r);
      _flyDir = 0;
      _drag = 0;
      if (approved) {
        final step = context.l10n.approvalsStepFull(r.need == 2 ? 2 : 1, r.need == 2 ? 2 : 1);
        _available -= r.amount;
        _result = _ApprovedResult(r.code, step, r.amount, r.payeeFull);
      }
    });
    if (approved) {
      showRallyToast(
        context,
        context.l10n.approvalsApprovedToast(r.code, context.l10n.approvalsStepFull(r.need == 2 ? 2 : 1, r.need == 2 ? 2 : 1)),
        icon: Symbols.verified_rounded,
      );
    } else {
      showRallyToast(context, context.l10n.approvalsRejectedToast(r.code), icon: Symbols.cancel_rounded);
    }
  }

  Future<void> _tap(bool approve) async {
    final r = _top;
    if (r == null || _flyDir != 0) return;
    final ok = approve ? await _confirmApprove(r) : await _confirmReject(r);
    if (!ok || !mounted) return;
    setState(() => _flyDir = approve ? 1 : -1);
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (mounted) _complete(r, approve);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(clubLiveModeProvider) == true) return LiveApprovals(clubId: widget.id);
    final members = ref.watch(membersProvider);
    final roleP = members.firstWhere((p) => p.id == _role);
    final sections = <Widget>[
      _roleBar(roleP),
      _policy(),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WalletSeg<String>(
            items: {
              'pending': WalletSegItem(context.l10n.commonPendingApproval, badge: _CountChip(_queue.length)),
              'done': WalletSegItem(context.l10n.approvalsTabApproved),
              'rej': WalletSegItem(context.l10n.commonReject),
            },
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            child: switch (_tab) {
              'done' => _approvedList(),
              'rej' => _rejectedList(),
              _ => _pendingPanel(members),
            },
          ),
        ],
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.approvalsKicker(Canon.smashers.name),
        title: context.l10n.approvalsTitle,
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: context.l10n.commonMore, onPressed: () => context.push('/clubs/${widget.id}/audit')),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _roleBar(Player p) => RallyCard(
    tone: CardTone.soft,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, size: AvatarSize.sm),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.approvalsViewingAsDemo, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
              Text('${p.name} · ${p.role.label}', style: AppText.label.copyWith(fontSize: 13.5)),
            ],
          ),
        ),
        GestureDetector(
          onTap: _switchRole,
          child: RallyChip(label: _role == 'LN' ? 'Tuấn Kiệt' : 'Lan Ngọc', icon: Symbols.swap_horiz_rounded, tone: ChipTone.outline, large: true),
        ),
      ],
    ),
  );

  Widget _policy() => const ApprovalPolicyCard(threshold: Canon.dualApprovalThreshold);

  Widget _pendingPanel(List<Player> members) {
    final top = _top;
    final why = _denyReason(top);
    final visible = _queue.take(3).toList();
    return Padding(
      key: const ValueKey('pending'),
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_result != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: _resultCard(_result!)),
          if (top == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 64, filled: true),
                  const SizedBox(height: 12),
                  Text(context.l10n.approvalsEmptyTitle, style: AppText.h3),
                  Text(context.l10n.approvalsEmptyBody, style: AppText.small),
                  const SizedBox(height: 16),
                  RallyButton(
                    label: context.l10n.approvalsBackToFund,
                    icon: Symbols.account_balance_wallet_rounded,
                    variant: ButtonVariant.outline,
                    size: ButtonSize.sm,
                    onPressed: () => context.go('/clubs/${widget.id}/fund'),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 400.ms).scaleXY(begin: .95, end: 1, curve: AppMotion.spring)
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Symbols.swipe_rounded, size: 15, color: AppColors.muted),
                const SizedBox(width: 4),
                Text(context.l10n.approvalsSwipeHint, style: AppText.small),
              ],
            ),
            const SizedBox(height: 8),
            // `.stack`: back cards peek 16px each (translateY(i·16) scale(1 − .05i)), their bodies hidden;
            // only the top card carries the lifted shadow and can be dragged.
            AnimatedSize(
              duration: const Duration(milliseconds: 450),
              curve: AppMotion.easeOut,
              alignment: Alignment.topCenter,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = visible.length - 1; i >= 1; i--)
                    Positioned.fill(
                      bottom: (visible.length - 1).clamp(0, 2) * 16.0,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: AppMotion.spring,
                        transform: Matrix4.translationValues(0, i * 16.0, 0)..scaleByDouble(1 - i * .05, 1 - i * .05, 1, 1),
                        transformAlignment: Alignment.center,
                        child: const IgnorePointer(child: RallyCard(child: SizedBox.expand())),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.only(bottom: (visible.length - 1).clamp(0, 2) * 16.0),
                    child: _topCard(top, members, why.isNotEmpty),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: RallyButton(
                    label: context.l10n.commonReject,
                    icon: Symbols.close_rounded,
                    variant: ButtonVariant.dangerSoft,
                    size: ButtonSize.lg,
                    onPressed: why.isEmpty && !_busy ? () => _tap(false) : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RallyButton(
                    label: context.l10n.commonApprove,
                    icon: Symbols.verified_user_rounded,
                    size: ButtonSize.lg,
                    onPressed: why.isEmpty && !_busy ? () => _tap(true) : null,
                  ),
                ),
              ],
            ),
            if (why.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  why,
                  textAlign: TextAlign.center,
                  style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600),
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _dragEnd() {
    final dx = _drag;
    setState(() {
      _dragging = false;
      _drag = 0; // springs back like `.req` (transform .5s spring) before the sheet opens
    });
    if (dx > 110) {
      _tap(true);
    } else if (dx < -110) {
      _tap(false);
    }
  }

  Widget _topCard(ApprovalRequest r, List<Player> members, bool locked) {
    final flying = _flyDir != 0;
    final card = Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: const [
              BoxShadow(color: Color(0x0F0B1026), blurRadius: 4, offset: Offset(0, 2)),
              BoxShadow(color: Color(0x590B1026), blurRadius: 44, spreadRadius: -20, offset: Offset(0, 22)),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: _ReqBody(req: r, members: members, available: _available),
        ),
        Positioned(top: 20, left: 18, child: _Stamp(ok: true, opacity: (_drag / 100).clamp(0, 1))),
        Positioned(top: 20, right: 18, child: _Stamp(ok: false, opacity: (-_drag / 100).clamp(0, 1))),
      ],
    );
    final w = MediaQuery.sizeOf(context).width - 32;
    final dx = flying ? _flyDir * 1.4 * w : _drag;
    final rot = flying ? _flyDir * 22.0 : _drag / 18;
    final canDrag = !locked && !_busy && !flying;
    return GestureDetector(
      onHorizontalDragStart: canDrag ? (_) => setState(() => _dragging = true) : null,
      onHorizontalDragUpdate: canDrag ? (d) => setState(() => _drag += d.delta.dx) : null,
      onHorizontalDragEnd: canDrag ? (_) => _dragEnd() : null,
      onHorizontalDragCancel: () => setState(() {
        _dragging = false;
        _drag = 0;
      }),
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(end: Offset(dx, rot)),
        duration: _dragging ? Duration.zero : Duration(milliseconds: flying ? 550 : 500),
        curve: flying ? const Cubic(.3, .1, .3, 1) : AppMotion.spring,
        builder: (_, v, child) => Transform.translate(
          offset: Offset(v.dx, 0),
          child: Transform.rotate(angle: v.dy * math.pi / 180, child: child),
        ),
        child: AnimatedOpacity(duration: const Duration(milliseconds: 500), opacity: flying ? 0 : 1, child: card),
      ),
    );
  }

  Widget _resultCard(_ApprovedResult r) =>
      RallyHeroCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RallyChip(label: context.l10n.approvalsTabApproved, icon: Symbols.check_rounded, tone: ChipTone.lime),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '#${r.code} · ${r.step}',
                        style: AppText.num(12, color: Colors.white60, weight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: AppText.body.copyWith(fontSize: 13.5, color: Colors.white.withValues(alpha: .85)),
                    children: [
                      TextSpan(text: context.l10n.approvalsNextStepPrefix),
                      TextSpan(
                        text: fmtMoney(r.amount),
                        style: AppText.num(13.5, color: AppColors.lime400),
                      ),
                      TextSpan(text: context.l10n.approvalsNextStepFrom(Canon.bankMasked)),
                      TextSpan(
                        text: r.payee,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: context.l10n.approvalsNextStepSuffix),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: RallyButton(
                        label: context.l10n.approvalsAttachReceipt,
                        icon: Symbols.attach_file_rounded,
                        variant: ButtonVariant.lime,
                        size: ButtonSize.sm,
                        onPressed: () => showRallyToast(context, context.l10n.approvalsAttachReceiptToast, icon: Symbols.attach_file_rounded),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RallyButton(
                        label: context.l10n.approvalsViewRecord,
                        icon: Symbols.history_edu_rounded,
                        variant: ButtonVariant.glass,
                        size: ButtonSize.sm,
                        onPressed: () => context.push('/clubs/${widget.id}/audit/AUD-88219'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
          .animate()
          .fadeIn(duration: 600.ms, curve: AppMotion.spring)
          .moveY(begin: -14, end: 0, duration: 600.ms, curve: AppMotion.spring)
          .scaleXY(begin: .96, end: 1, duration: 600.ms, curve: AppMotion.spring);

  Widget _approvedList() => Padding(
    key: const ValueKey('done'),
    padding: const EdgeInsets.only(top: 12),
    child: RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          RallyListRow(
            divider: false,
            onTap: () => context.push('/clubs/${widget.id}/audit/EXP-1041'),
            leading: const IconTile(icon: Symbols.water_full_rounded, bg: AppColors.court100, fg: AppColors.court600),
            title: 'Tiền nước buổi 18/11',
            subtitle: context.l10n.approvalsDoneSubtitle('EXP-1041', 'Lan Ngọc', '18/11'),
            trailing: Text('−${fmtMoney(120000)}', style: AppText.num(14)),
          ),
          RallyListRow(
            onTap: () => context.push('/clubs/${widget.id}/audit/EXP-1040'),
            leading: const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
            title: 'Tiền sân buổi 17/11',
            subtitle: context.l10n.approvalsDoneSubtitle('EXP-1040', 'Lan Ngọc', '17/11'),
            trailing: Text('−${fmtMoney(520000)}', style: AppText.num(14)),
          ),
        ],
      ),
    ),
  );

  Widget _rejectedList() => Padding(
    key: const ValueKey('rej'),
    padding: const EdgeInsets.only(top: 12),
    child: RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(icon: Symbols.cancel_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mua lưới thi đấu mới', style: AppText.label.copyWith(fontSize: 13.5)),
                    Text(context.l10n.approvalsCreatedSubtitle('EXP-1038', 'Văn Đức', '10/11'), style: AppText.small),
                  ],
                ),
              ),
              Text(
                fmtMoney(450000),
                style: AppText.num(14, color: AppColors.muted).copyWith(decoration: TextDecoration.lineThrough),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: RallyCard(
              tone: CardTone.soft,
              padding: const EdgeInsets.all(10),
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 12.5),
                  children: const [
                    TextSpan(
                      text: 'Lan Ngọc: ',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: 'Thiếu hoá đơn. Bổ sung ảnh hoá đơn của cửa hàng rồi gửi lại.'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.ok, required this.opacity});
  final bool ok;
  final double opacity;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: (ok ? -12 : 12) * math.pi / 180,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: (ok ? AppColors.lime100 : AppColors.coral100).withValues(alpha: .9),
            border: Border.all(color: ok ? AppColors.lime500 : AppColors.coral500, width: 3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            ok ? context.l10n.approvalsStampApprove : context.l10n.approvalsStampReject,
            style: AppText.h3.copyWith(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.08, color: ok ? AppColors.limeText : AppColors.coral600),
          ),
        ),
      ),
    ),
  );
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: Text('$n', style: AppText.smallStrong.copyWith(fontSize: 11.5, height: 1, color: AppColors.coral600)),
  );
}

class _ReqBody extends StatelessWidget {
  const _ReqBody({required this.req, required this.members, required this.available});
  final ApprovalRequest req;
  final List<Player> members;
  final int available;

  Player _p(String id) => members.firstWhere((p) => p.id == id);

  @override
  Widget build(BuildContext context) {
    final creator = _p(req.creatorId);
    final after = available - req.amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RallyAvatar(initials: creator.initials, tint: creator.tint, me: creator.isMe),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                      children: [
                        TextSpan(text: creator.name),
                        TextSpan(
                          text: ' · ${creator.role.label}',
                          style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '#${req.code} · ${req.when}',
                    style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            RallyChip(label: context.l10n.approvalsApproverCount(req.need), tone: req.need == 2 ? ChipTone.gold : ChipTone.court),
          ],
        ),
        const SizedBox(height: 12),
        Text(req.expense.title, style: AppText.h3),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(fmtMoney(req.amount), style: AppText.num(30, height: 36 / 30)),
            ),
            RallyChip(label: req.category, icon: req.categoryIcon == 'court' ? Symbols.stadium_rounded : Symbols.sports_tennis_rounded),
          ],
        ),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Symbols.storefront_rounded, size: 18, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(req.payeeName, style: AppText.body.copyWith(fontSize: 12.5))),
                  Text(req.payeeBank, style: AppText.num(12.5)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const ReceiptThumb(width: 40, height: 48, stamp: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(req.fileName, style: AppText.smallStrong.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(req.fileMeta, style: AppText.small.copyWith(fontSize: 11.5)),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 32, // `btn-sm !h-8`
                    child: RallyButton(
                      label: 'Xem',
                      size: ButtonSize.sm,
                      variant: ButtonVariant.ghost,
                      onPressed: () =>
                          showRallyToast(context, req.fileToast, icon: req.fileName.endsWith('.pdf') ? Symbols.picture_as_pdf_rounded : Symbols.image_rounded),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ApprovalTimeline(rows: [for (final st in req.steps) _stepRow(context, st)], dots: [for (final st in req.steps) st.done]),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              after >= 0 ? Symbols.account_balance_wallet_rounded : Symbols.warning_rounded,
              size: 15,
              color: after >= 0 ? AppColors.lime600 : AppColors.coral500,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: after >= 0
                  ? Text.rich(
                      TextSpan(
                        style: AppText.small.copyWith(fontWeight: FontWeight.w600),
                        children: [
                          TextSpan(text: context.l10n.approvalsAvailableAfter),
                          TextSpan(text: fmtMoney(after), style: AppText.num(12)),
                        ],
                      ),
                    )
                  : Text(
                      context.l10n.approvalsShortfall(fmtMoney(-after), 'T12'),
                      style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stepRow(BuildContext context, ApprovalStep s) {
    final p = _p(s.approverId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.sm),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.label, style: AppText.label),
                Text(s.note, style: AppText.small.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          s.done
              ? RallyChip(label: context.l10n.approvalsTabApproved, tone: ChipTone.limeSoft)
              : RallyChip(label: context.l10n.approvalsWaiting, tone: ChipTone.gold),
        ],
      ),
    );
  }
}

/// `.tl`: 26px gutter, dashed ink300 rail (4/4) from 22px to bottom − 22px, 22px dots —
/// done = lime with check, waiting = white ring (court) with a pulsing 8px court core.
class ApprovalTimeline extends StatelessWidget {
  const ApprovalTimeline({super.key, required this.rows, required this.dots});
  final List<Widget> rows;
  final List<bool> dots;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(left: 10, top: 22, bottom: 22, width: 2, child: CustomPaint(painter: _DashPainter())),
      Padding(
        padding: const EdgeInsets.only(left: 26),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  rows[i],
                  Positioned(left: -26, child: dots[i] ? const _DoneDot() : const _WaitDot()),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppColors.ink300;
    for (double y = 0; y < size.height; y += 8) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, math.min(4, size.height - y)), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DoneDot extends StatelessWidget {
  const _DoneDot();
  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: const BoxDecoration(color: AppColors.lime500, shape: BoxShape.circle),
    child: const Icon(Symbols.check_rounded, size: 16, color: AppColors.ink900),
  );
}

class _WaitDot extends StatelessWidget {
  const _WaitDot();
  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.court600, width: 2),
    ),
    child:
        Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle),
            )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .custom(
              duration: 700.ms,
              curve: Curves.easeInOut,
              builder: (_, v, child) => Opacity(
                opacity: 1 - .5 * v,
                child: Transform.scale(scale: 1 - .45 * v, child: child),
              ),
            ),
  );
}

/// `QUY CHẾ DUYỆT CHI`: 1 approver below the threshold, Thủ quỹ + Chủ nhiệm from it, no self-approval.
class ApprovalPolicyCard extends StatelessWidget {
  const ApprovalPolicyCard({super.key, required this.threshold});
  final int threshold;

  @override
  Widget build(BuildContext context) {
    Widget box(String a, IconData ic, String b, String c, {bool gold = false}) => Expanded(
      child: RallyCard(
        tone: CardTone.soft,
        color: gold ? AppColors.gold100 : null,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              a,
              style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: gold ? AppColors.gold600 : AppColors.muted),
            ),
            Row(
              children: [
                Icon(ic, size: 18, color: gold ? AppColors.gold600 : AppColors.court600),
                const SizedBox(width: 4),
                Text(b, style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
            Text(c, style: AppText.small.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );
    return RallyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.gavel_rounded, size: 15, color: AppColors.court600),
              const SizedBox(width: 4),
              Text(context.l10n.approvalsPolicyTitle, style: AppText.micro.copyWith(letterSpacing: .84)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              box(
                context.l10n.approvalsPolicyBelow(fmtMoney(threshold)),
                Symbols.person_rounded,
                context.l10n.approvalsApproverCount(1),
                context.l10n.approvalsRoleTreasurer,
              ),
              const SizedBox(width: 8),
              box(
                context.l10n.approvalsPolicyFrom(fmtMoney(threshold)),
                Symbols.group_rounded,
                context.l10n.approvalsApproverCount(2),
                context.l10n.approvalsRoleTreasurerChair,
                gold: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Symbols.block_rounded, size: 15, color: AppColors.muted),
              const SizedBox(width: 4),
              Text(context.l10n.approvalsNoSelfApprove, style: AppText.small),
            ],
          ),
        ],
      ),
    );
  }
}
