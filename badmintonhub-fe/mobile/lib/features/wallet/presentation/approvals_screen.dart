// Trung tâm phê duyệt — mirrors prototype/pages/wallet/approvals.html (route /clubs/:id/fund/approvals).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/approvals_mock.dart';
import 'widgets/approval_sheets.dart';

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
  double _drag = 0; // swipe progress, signed
  bool _busy = false;
  _ApprovedResult? _result;

  ApprovalRequest? get _top => _queue.isEmpty ? null : _queue.first;

  String _denyReason(ApprovalRequest? r) {
    if (r == null) return '';
    if (r.creatorId == _role) return 'Bạn là người tạo yêu cầu này, không thể tự duyệt.';
    if (_role == 'TK') return 'Chỉ Thủ quỹ và Chủ nhiệm được duyệt chi.';
    return '';
  }

  void _switchRole() {
    setState(() => _role = _role == 'LN' ? 'TK' : 'LN');
    showRallyToast(context, _role == 'LN' ? 'Đang xem với vai trò Thủ quỹ' : 'Đang xem với vai trò người tạo #EXP-1042', icon: Symbols.badge_rounded);
  }

  Future<bool> _confirmApprove(ApprovalRequest r) async {
    if (_denyReason(r).isNotEmpty) return false;
    setState(() => _busy = true);
    final ok = await showRallySheet<bool>(
      context,
      title: 'Xác thực lại để duyệt',
      subtitle: '#${r.code} · ${fmtMoney(r.amount)}',
      child: const FaceIdSheet(deviceOwner: 'Lan Ngọc'),
    );
    if (mounted) setState(() => _busy = false);
    return ok ?? false;
  }

  Future<bool> _confirmReject(ApprovalRequest r) async {
    if (_denyReason(r).isNotEmpty) return false;
    final ok = await showRallySheet<bool>(context, title: 'Từ chối yêu cầu', subtitle: '#${r.code} · ${fmtMoney(r.amount)}', child: const RejectSheet());
    return ok ?? false;
  }

  void _complete(ApprovalRequest r, bool approved) {
    setState(() {
      _queue.remove(r);
      _flyDir = 0;
      _drag = 0;
      if (approved) {
        final step = r.need == 2 ? 'Đủ 2/2 người duyệt' : 'Đủ 1/1 người duyệt';
        _available -= r.amount;
        _result = _ApprovedResult(r.code, step, r.amount, r.payeeFull);
      }
    });
    if (approved) {
      showRallyToast(context, 'Đã duyệt #${r.code} · ${r.need == 2 ? 'Đủ 2/2 người duyệt' : 'Đủ 1/1 người duyệt'}', icon: Symbols.verified_rounded);
    } else {
      showRallyToast(context, 'Đã từ chối #${r.code} · đã báo người tạo', icon: Symbols.cancel_rounded);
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
    final members = ref.watch(membersProvider);
    final roleP = members.firstWhere((p) => p.id == _role);
    final sections = <Widget>[
      _roleBar(roleP),
      _policy(),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RallySegmented<String>(
          segments: {'pending': 'Chờ duyệt (${_queue.length})', 'done': 'Đã duyệt', 'rej': 'Từ chối'},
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
      ]),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Quỹ ${Canon.smashers.name}',
        title: 'Trung tâm phê duyệt',
        showBack: true,
        actions: [RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: 'Thêm', onPressed: () => context.push('/clubs/${widget.id}/audit'))],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _roleBar(Player p) => RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, size: AvatarSize.sm),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Đang xem với vai trò (bản demo)', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
              Text('${p.name} · ${p.role.label}', style: AppText.label.copyWith(fontSize: 13.5)),
            ]),
          ),
          GestureDetector(onTap: _switchRole, child: RallyChip(label: _role == 'LN' ? 'Tuấn Kiệt' : 'Lan Ngọc', icon: Symbols.swap_horiz_rounded, tone: ChipTone.outline, large: true)),
        ]),
      );

  Widget _policy() {
    Widget box(String a, IconData ic, String b, String c, {bool gold = false}) => Expanded(
          child: RallyCard(
            tone: CardTone.soft,
            color: gold ? AppColors.gold100 : null,
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: gold ? AppColors.gold600 : AppColors.muted)),
              Row(children: [
                Icon(ic, size: 18, color: gold ? AppColors.gold600 : AppColors.court600),
                const SizedBox(width: 4),
                Text(b, style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
              ]),
              Text(c, style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ),
        );
    return RallyCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Symbols.gavel_rounded, size: 15, color: AppColors.court600),
          const SizedBox(width: 4),
          Text('QUY CHẾ DUYỆT CHI', style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          box('Dưới ${fmtMoney(Canon.dualApprovalThreshold)}', Symbols.person_rounded, '1 người duyệt', 'Thủ quỹ'),
          const SizedBox(width: 8),
          box('Từ ${fmtMoney(Canon.dualApprovalThreshold)}', Symbols.group_rounded, '2 người duyệt', 'Thủ quỹ + Chủ nhiệm', gold: true),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Symbols.block_rounded, size: 15, color: AppColors.muted),
          const SizedBox(width: 4),
          Text('Người tạo yêu cầu không được tự duyệt.', style: AppText.small),
        ]),
      ]),
    );
  }

  Widget _pendingPanel(List<Player> members) {
    final top = _top;
    final why = _denyReason(top);
    final visible = _queue.take(3).toList();
    return Padding(
      key: const ValueKey('pending'),
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_result != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: _resultCard(_result!)),
        if (top == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(children: [
              const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 64, filled: true),
              const SizedBox(height: 12),
              Text('Đã xử lý hết yêu cầu', style: AppText.h3),
              Text('Không còn khoản chi nào chờ bạn duyệt.', style: AppText.small),
              const SizedBox(height: 16),
              RallyButton(label: 'Về Quỹ CLB', icon: Symbols.account_balance_wallet_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => context.go('/clubs/${widget.id}/fund')),
            ]),
          ).animate().fadeIn(duration: 400.ms).scaleXY(begin: .95, end: 1, curve: AppMotion.spring)
        else ...[
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Symbols.swipe_rounded, size: 15, color: AppColors.muted),
            const SizedBox(width: 4),
            Text('Vuốt phải để duyệt · vuốt trái để từ chối', style: AppText.small),
          ]),
          const SizedBox(height: 8),
          Stack(clipBehavior: Clip.none, children: [
            // back cards (peek 16px each)
            for (var i = visible.length - 1; i >= 1; i--)
              Positioned.fill(
                bottom: (visible.length - 1 - i) * 16.0,
                child: AnimatedContainer(
                  duration: AppMotion.base,
                  curve: AppMotion.easeOut,
                  transform: Matrix4.translationValues(0, i * 16.0, 0)..scaleByDouble(1 - i * .05, 1 - i * .05, 1, 1),
                  transformAlignment: Alignment.bottomCenter,
                  child: IgnorePointer(
                    child: RallyCard(
                      child: ClipRect(child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: _ReqBody(req: visible[i], members: members, available: _available))),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: (visible.length - 1).clamp(0, 2) * 16.0),
              child: _topCard(top, members, why.isNotEmpty),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: 'Từ chối', icon: Symbols.close_rounded, variant: ButtonVariant.dangerSoft, size: ButtonSize.lg, onPressed: why.isEmpty && !_busy ? () => _tap(false) : null)),
            const SizedBox(width: 10),
            Expanded(child: RallyButton(label: 'Duyệt', icon: Symbols.verified_user_rounded, size: ButtonSize.lg, onPressed: why.isEmpty && !_busy ? () => _tap(true) : null)),
          ]),
          if (why.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(why, textAlign: TextAlign.center, style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600)),
            ),
        ],
      ]),
    );
  }

  Widget _topCard(ApprovalRequest r, List<Player> members, bool locked) {
    final card = Stack(children: [
      RallyCard(child: _ReqBody(req: r, members: members, available: _available)),
      Positioned(top: 18, left: 18, child: _Stamp(label: 'DUYỆT', color: AppColors.limeText, opacity: (_drag / .4).clamp(0, 1), angle: -.2)),
      Positioned(top: 18, right: 18, child: _Stamp(label: 'TỪ CHỐI', color: AppColors.coral600, opacity: (-_drag / .4).clamp(0, 1), angle: .2)),
    ]);
    return AnimatedSlide(
      duration: const Duration(milliseconds: 550),
      curve: const Cubic(.3, .1, .3, 1),
      offset: Offset(_flyDir * 1.4, 0),
      child: AnimatedRotation(
        duration: const Duration(milliseconds: 550),
        curve: const Cubic(.3, .1, .3, 1),
        turns: _flyDir * 22 / 360,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: _flyDir == 0 ? 1 : 0,
          child: Dismissible(
            key: ValueKey(r.code),
            direction: locked || _flyDir != 0 ? DismissDirection.none : DismissDirection.horizontal,
            dismissThresholds: const {DismissDirection.startToEnd: .3, DismissDirection.endToStart: .3},
            onUpdate: (d) {
              final v = d.direction == DismissDirection.startToEnd ? d.progress : -d.progress;
              if ((v - _drag).abs() > .02) setState(() => _drag = v);
            },
            confirmDismiss: (dir) async {
              final ok = dir == DismissDirection.startToEnd ? await _confirmApprove(r) : await _confirmReject(r);
              if (!ok && mounted) setState(() => _drag = 0);
              return ok;
            },
            onDismissed: (dir) => _complete(r, dir == DismissDirection.startToEnd),
            child: card,
          ),
        ),
      ),
    );
  }

  Widget _resultCard(_ApprovedResult r) => RallyHeroCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const RallyChip(label: 'Đã duyệt', icon: Symbols.check_rounded, tone: ChipTone.lime),
            const SizedBox(width: 8),
            Expanded(child: Text('#${r.code} · ${r.step}', style: AppText.num(12, color: Colors.white60, weight: FontWeight.w500))),
          ]),
          const SizedBox(height: 8),
          Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 13.5, color: Colors.white.withValues(alpha: .85)), children: [
            const TextSpan(text: 'Bước tiếp theo: Thủ quỹ chuyển khoản '),
            TextSpan(text: fmtMoney(r.amount), style: AppText.num(13.5, color: AppColors.lime400)),
            TextSpan(text: ' từ ${Canon.bankMasked} tới '),
            TextSpan(text: r.payee, style: const TextStyle(fontWeight: FontWeight.w700)),
            const TextSpan(text: ', rồi đính kèm biên lai để ghi sổ.'),
          ])),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: RallyButton(
                label: 'Đính kèm biên lai',
                icon: Symbols.attach_file_rounded,
                variant: ButtonVariant.lime,
                size: ButtonSize.sm,
                onPressed: () => showRallyToast(context, 'Đã đính kèm biên lai chuyển khoản (giả lập)', icon: Symbols.attach_file_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: RallyButton(label: 'Xem bản ghi', icon: Symbols.history_edu_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: () => context.push('/clubs/${widget.id}/audit/AUD-88219'))),
          ]),
        ]),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: -.15, end: 0, duration: 500.ms, curve: AppMotion.spring);

  Widget _approvedList() => Padding(
        key: const ValueKey('done'),
        padding: const EdgeInsets.only(top: 12),
        child: RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            RallyListRow(
              divider: false,
              onTap: () => context.push('/clubs/${widget.id}/audit/EXP-1041'),
              leading: const IconTile(icon: Symbols.water_full_rounded, bg: AppColors.court100, fg: AppColors.court600),
              title: 'Tiền nước buổi 18/11',
              subtitle: '#EXP-1041 · Lan Ngọc duyệt 18/11 · có biên lai',
              trailing: Text('−${fmtMoney(120000)}', style: AppText.num(14)),
            ),
            RallyListRow(
              onTap: () => context.push('/clubs/${widget.id}/audit/EXP-1040'),
              leading: const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
              title: 'Tiền sân buổi 17/11',
              subtitle: '#EXP-1040 · Lan Ngọc duyệt 17/11 · có biên lai',
              trailing: Text('−${fmtMoney(520000)}', style: AppText.num(14)),
            ),
          ]),
        ),
      );

  Widget _rejectedList() => Padding(
        key: const ValueKey('rej'),
        padding: const EdgeInsets.only(top: 12),
        child: RallyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const IconTile(icon: Symbols.cancel_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Mua lưới thi đấu mới', style: AppText.label.copyWith(fontSize: 13.5)),
                  Text('#EXP-1038 · Văn Đức tạo · 10/11', style: AppText.small),
                ]),
              ),
              Text(fmtMoney(450000), style: AppText.num(14, color: AppColors.muted).copyWith(decoration: TextDecoration.lineThrough)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: RallyCard(
                tone: CardTone.soft,
                padding: const EdgeInsets.all(10),
                child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 12.5), children: const [
                  TextSpan(text: 'Lan Ngọc: ', style: TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: 'Thiếu hoá đơn. Bổ sung ảnh hoá đơn của cửa hàng rồi gửi lại.'),
                ])),
              ),
            ),
          ]),
        ),
      );
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color, required this.opacity, required this.angle});
  final String label;
  final Color color;
  final double opacity;
  final double angle;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(
            angle: angle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), border: Border.all(color: color, width: 3), borderRadius: BorderRadius.circular(10)),
              child: Text(label, style: AppText.num(20, color: color, weight: FontWeight.w700)),
            ),
          ),
        ),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RallyAvatar(initials: creator.initials, tint: creator.tint, me: creator.isMe),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), children: [
              TextSpan(text: creator.name),
              TextSpan(text: ' · ${creator.role.label}', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            ])),
            Text('#${req.code} · ${req.when}', style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500)),
          ]),
        ),
        RallyChip(label: '${req.need} người duyệt', tone: req.need == 2 ? ChipTone.gold : ChipTone.court),
      ]),
      const SizedBox(height: 12),
      Text(req.expense.title, style: AppText.h3),
      const SizedBox(height: 4),
      Row(children: [
        Expanded(child: Text(fmtMoney(req.amount), style: AppText.num(30, height: 36 / 30))),
        RallyChip(label: req.category, icon: req.categoryIcon == 'court' ? Symbols.stadium_rounded : Symbols.sports_tennis_rounded),
      ]),
      const SizedBox(height: 12),
      RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            const Icon(Symbols.storefront_rounded, size: 18, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(req.payeeName, style: AppText.body.copyWith(fontSize: 12.5))),
            Text(req.payeeBank, style: AppText.num(12.5)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Container(
              width: 36,
              height: 44,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.line)),
              child: Icon(req.fileName.endsWith('.pdf') ? Symbols.picture_as_pdf_rounded : Symbols.receipt_rounded, size: 18, color: AppColors.ink400),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(req.fileName, style: AppText.smallStrong.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(req.fileMeta, style: AppText.small.copyWith(fontSize: 11.5)),
              ]),
            ),
            RallyButton(
              label: 'Xem',
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, req.fileToast, icon: req.fileName.endsWith('.pdf') ? Symbols.picture_as_pdf_rounded : Symbols.image_rounded),
            ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      for (final (i, s) in req.steps.indexed) _stepRow(s, last: i == req.steps.length - 1),
      const SizedBox(height: 8),
      Row(children: [
        Icon(after >= 0 ? Symbols.account_balance_wallet_rounded : Symbols.warning_rounded, size: 15, color: after >= 0 ? AppColors.lime600 : AppColors.coral500),
        const SizedBox(width: 4),
        Expanded(
          child: after >= 0
              ? Text.rich(TextSpan(style: AppText.small.copyWith(fontWeight: FontWeight.w600), children: [
                  const TextSpan(text: 'Khả dụng sau khi chi: '),
                  TextSpan(text: fmtMoney(after), style: AppText.num(12)),
                ]))
              : Text('Thiếu ${fmtMoney(-after)} so với khả dụng · chuyển khoản sau khi thu quỹ T12', style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600)),
        ),
      ]),
    ]);
  }

  Widget _stepRow(ApprovalStep s, {required bool last}) {
    final p = _p(s.approverId);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 20,
          child: Column(children: [
            const SizedBox(height: 8),
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: s.done ? AppColors.lime400 : Colors.white,
                border: s.done ? null : Border.all(color: AppColors.gold500, width: 2.5),
              ),
              child: s.done ? const Icon(Symbols.check_rounded, size: 12, color: AppColors.ink900) : null,
            ),
            if (!last) Expanded(child: Container(width: 2, color: AppColors.line)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 10),
            child: Row(children: [
              RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.sm),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.label, style: AppText.label),
                  Text(s.note, style: AppText.small.copyWith(fontSize: 11.5)),
                ]),
              ),
              s.done ? const RallyChip(label: 'Đã duyệt', tone: ChipTone.limeSoft) : const RallyChip(label: 'Đang chờ', tone: ChipTone.gold),
            ]),
          ),
        ),
      ]),
    );
  }
}
