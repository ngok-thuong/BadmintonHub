// Tạo yêu cầu chi — mirrors prototype/pages/wallet/expense-create.html (route /clubs/:id/fund/expenses/new).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/money_words.dart';
import 'widgets/amount_keypad.dart';

class ExpenseCreateScreen extends ConsumerStatefulWidget {
  const ExpenseCreateScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ExpenseCreateScreen> createState() => _ExpenseCreateScreenState();
}

class _ExpenseCreateScreenState extends ConsumerState<ExpenseCreateScreen> {
  int _amount = 1240000;
  int _pop = 0;
  String _cat = 'Cầu';
  bool _linkSession = false;
  String _payee = 'shop';
  final _title = TextEditingController(text: 'Mua 2 hộp cầu Yonex AS40');
  final _note = TextEditingController(text: 'Cầu dùng cho các buổi giao lưu cuối tháng 11 và đầu tháng 12. Giá 620.000 ₫/hộp tại VNB Sports Q7.');
  int _titleShake = 0;
  // receipt: null = none, 0..1 = uploading, >1 = attached
  double? _upload;
  Timer? _uploadTimer;
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _uploadTimer?.cancel();
    super.dispose();
  }

  bool get _dual => _amount >= Canon.dualApprovalThreshold;

  void _add(int v) => setState(() {
        _amount = (_amount + v).clamp(0, 999999999);
        _pop++;
      });

  void _attach() {
    setState(() => _upload = 0);
    var step = 0;
    _uploadTimer = Timer.periodic(const Duration(milliseconds: 140), (t) {
      step++;
      final p = (step * .13).clamp(0.0, 1.0);
      if (!mounted) return t.cancel();
      setState(() => _upload = p >= 1 ? 2 : p);
      if (p >= 1) t.cancel();
    });
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _titleShake++);
      showRallyToast(context, 'Nhập tiêu đề cho khoản chi', icon: Symbols.edit_rounded);
      return;
    }
    setState(() => _sending = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    showRallyToast(context, _dual ? 'Đã gửi · chờ Lan Ngọc và Minh Hoàng duyệt' : 'Đã gửi #EXP-1042 · chờ Lan Ngọc duyệt', icon: Symbols.send_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (mounted) context.go('/clubs/${widget.id}/fund/approvals');
  }

  void _openKeypad() => showRallySheet<void>(
        context,
        title: 'Nhập số tiền',
        child: AmountKeypad(initial: _amount, onChanged: (v) => setState(() => _amount = v)),
      );

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider);
    final me = ref.watch(meProvider);
    final treasurer = members.firstWhere((p) => p.role == ClubRole.treasurer);
    final chairman = members.firstWhere((p) => p.role == ClubRole.chairman);
    final sections = <Widget>[
      _fundMini(),
      _amountCard(treasurer, chairman),
      _categories(),
      _details(),
      _payeeCard(me),
      _receipt(),
      _route(me, treasurer, chairman),
    ];
    return RallyPage(
      appBar: RallyAppBar(kicker: 'Quỹ ${Canon.smashers.name}', title: 'Tạo yêu cầu chi', showBack: true),
      bottomBar: ActionBar(children: [
        RallyButton(label: 'Lưu nháp', variant: ButtonVariant.ghost, onPressed: () => showRallyToast(context, 'Đã lưu bản nháp', icon: Symbols.bookmark_rounded)),
        Expanded(
          child: RallyButton(
            label: _sending ? 'Đang gửi…' : 'Gửi · ${fmtMoney(_amount)}',
            icon: Symbols.send_rounded,
            size: ButtonSize.lg,
            loading: _sending,
            onPressed: _amount > 0 ? _submit : null,
          ),
        ),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _fundMini() => RallyHeroCard(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          IconTile(icon: Symbols.account_balance_rounded, bg: AppColors.lime400.withValues(alpha: .14), fg: AppColors.lime400, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Khả dụng · ${Canon.bankMasked}', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white60)),
              CountUpText(value: Canon.fundAvailable, money: true, style: AppText.num(20, color: AppColors.lime400)),
            ]),
          ),
          RallyChip(label: 'Tạm giữ ${fmtInt(Canon.fundHeld)}', tone: ChipTone.glass),
        ]),
      );

  Widget _amountCard(Player treasurer, Player chairman) => RallyCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(children: [
          Text('SỐ TIỀN CẦN CHI', style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
          const SizedBox(height: 4),
          Semantics(
            button: true,
            label: 'Nhập số tiền',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openKeypad,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text(fmtInt(_amount), style: AppText.num(40, height: 44 / 40))
                      .animate(key: ValueKey(_pop))
                      .scaleXY(begin: _pop == 0 ? 1 : 1.08, end: 1, duration: 350.ms, curve: AppMotion.spring),
                  const SizedBox(width: 4),
                  Text('₫', style: AppText.num(24, color: AppColors.muted)),
                ]),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Symbols.record_voice_over_rounded, size: 15, color: AppColors.court600),
            const SizedBox(width: 4),
            Flexible(child: Text(moneyInWords(_amount), textAlign: TextAlign.center, style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.court600))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            for (final (i, a) in const [(50000, '+50k'), (100000, '+100k'), (500000, '+500k'), (1000000, '+1tr')].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: RallyButton(label: a.$2, size: ButtonSize.sm, variant: ButtonVariant.ghost, onPressed: () => _add(a.$1))),
            ],
          ]),
          AnimatedSize(
            duration: AppMotion.slow,
            curve: AppMotion.easeOut,
            child: !_dual
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(16)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const IconTile(icon: Symbols.group_rounded, bg: AppColors.gold400, fg: AppColors.ink900, size: 36, filled: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Cần 2 người duyệt', style: AppText.label.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800)),
                            Text.rich(TextSpan(style: AppText.small.copyWith(color: AppColors.ink700, height: 17 / 12), children: [
                              const TextSpan(text: 'Khoản từ 2.000.000 ₫ trở lên phải được '),
                              TextSpan(text: '${treasurer.name} (Thủ quỹ)', style: const TextStyle(fontWeight: FontWeight.w700)),
                              const TextSpan(text: ' và '),
                              TextSpan(text: '${chairman.name} (Chủ nhiệm)', style: const TextStyle(fontWeight: FontWeight.w700)),
                              const TextSpan(text: ' cùng duyệt.'),
                            ])),
                          ]),
                        ),
                      ]),
                    ).animate().slideX(begin: -.15, end: 0, duration: 500.ms, curve: AppMotion.spring).fadeIn(duration: 300.ms),
                  ),
          ),
          if (_amount > Canon.fundAvailable)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const Icon(Symbols.warning_rounded, size: 15, color: AppColors.coral600),
                const SizedBox(width: 4),
                Expanded(child: Text('Vượt số dư khả dụng. Thủ quỹ chỉ chi được khi quỹ đủ tiền.', style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600))),
              ]),
            ),
        ]),
      );

  Widget _categories() {
    const cats = [('Sân', Symbols.stadium_rounded), ('Cầu', Symbols.sports_tennis_rounded), ('Nước', Symbols.water_full_rounded), ('Khác', Symbols.more_horiz_rounded)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: 'Hạng mục', trailing: Text('Khớp cơ cấu chi của quỹ', style: AppText.small)),
      Row(children: [
        for (final (i, c) in cats.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _cat = c.$1),
              child: AnimatedContainer(
                duration: AppMotion.fast,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _cat == c.$1 ? AppColors.ink900 : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cat == c.$1 ? AppColors.ink900 : AppColors.line, width: 1.5),
                ),
                child: Column(children: [
                  AnimatedContainer(
                    duration: AppMotion.fast,
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: _cat == c.$1 ? AppColors.lime400 : AppColors.ink100, borderRadius: BorderRadius.circular(11)),
                    child: Icon(c.$2, size: 20, color: AppColors.ink900),
                  ),
                  const SizedBox(height: 6),
                  Text(c.$1, style: AppText.label.copyWith(color: _cat == c.$1 ? Colors.white : AppColors.ink700)),
                ]),
              ).animate(key: ValueKey('$_cat${c.$1}')).scaleXY(begin: _cat == c.$1 ? .92 : 1, end: 1, duration: 350.ms, curve: AppMotion.spring),
            ),
          ),
        ],
      ]),
    ]);
  }

  Widget _label(String text, Widget hint) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [Expanded(child: Text(text, style: AppText.label)), hint]),
      );

  Widget _details() => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label('Tiêu đề', Text('hiển thị trong sổ quỹ', style: AppText.small)),
          TextField(controller: _title, maxLength: 60, buildCounter: _noCounter, style: AppText.body)
              .animate(key: ValueKey('shake$_titleShake'))
              .shakeX(hz: _titleShake == 0 ? 0 : 6, amount: _titleShake == 0 ? 0 : 6, duration: 500.ms),
          const SizedBox(height: 16),
          ValueListenableBuilder(
            valueListenable: _note,
            builder: (_, v, _) => _label('Lý do / ghi chú', Text('${v.text.length}/200', style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500))),
          ),
          TextField(controller: _note, maxLength: 200, buildCounter: _noCounter, minLines: 3, maxLines: 5, style: AppText.body),
          const SizedBox(height: 16),
          _label('Gắn với buổi', Text('không bắt buộc', style: AppText.small)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            RallyChoiceChip(label: 'Không gắn', selected: !_linkSession, onTap: () => setState(() => _linkSession = false)),
            RallyChoiceChip(label: 'Giao lưu Thứ 5 · 19/11', icon: Symbols.event_rounded, selected: _linkSession, onTap: () => setState(() => _linkSession = true)),
          ]),
        ]),
      );

  static Widget? _noCounter(BuildContext _, {required int currentLength, required bool isFocused, required int? maxLength}) => null;

  Widget _payeeCard(Player me) => RallyCard(
        child: Column(children: [
          const SectionHeader(title: 'Người nhận tiền', icon: Symbols.payments_rounded),
          RallySegmented<String>(segments: const {'shop': 'Chuyển cho bên bán', 'me': 'Hoàn ứng cho tôi'}, value: _payee, onChanged: (v) => setState(() => _payee = v)),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            child: RallyCard(
              key: ValueKey(_payee),
              tone: CardTone.soft,
              child: Row(children: [
                if (_payee == 'shop')
                  const IconTile(icon: Symbols.storefront_rounded, bg: Colors.white, fg: Color(0xFF0E8C6B))
                else
                  RallyAvatar(initials: me.initials, me: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_payee == 'shop' ? 'VNB Sports Q7' : '${me.name} (bạn)', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                    Text.rich(TextSpan(style: AppText.small, children: [
                      TextSpan(text: _payee == 'shop' ? 'Vietcombank ' : 'Techcombank '),
                      TextSpan(text: _payee == 'shop' ? '•••• 3391' : '•••• 5520', style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500)),
                      TextSpan(text: _payee == 'shop' ? ' · đã xác minh tên' : ' · đã trả trước'),
                    ])),
                  ]),
                ),
                const Icon(Symbols.verified_rounded, fill: 1, color: AppColors.court600),
              ]),
            ),
          ),
        ]),
      );

  Widget _receipt() {
    final up = _upload;
    return RallyCard(
      child: Column(children: [
        const SectionHeader(title: 'Hoá đơn / chứng từ', icon: Symbols.receipt_long_rounded, trailing: RallyChip(label: 'Công khai trong CLB', tone: ChipTone.court)),
        if (up == null)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _attach,
            child: CustomPaint(
              painter: _DashedBorder(),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Symbols.add_a_photo_rounded, color: AppColors.court600),
                  const SizedBox(width: 8),
                  Text('Chụp hoặc chọn ảnh hoá đơn', style: AppText.label.copyWith(fontSize: 13.5, color: AppColors.court600)),
                ]),
              ),
            ),
          )
        else
          Row(children: [
            Container(
              width: 48,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, AppColors.ink100]),
              ),
              child: const Icon(Symbols.receipt_rounded, color: AppColors.ink400),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('hoadon_vnb_q7_1911.jpg', style: AppText.label.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (up > 1)
                  Text.rich(TextSpan(style: AppText.small, children: [
                    TextSpan(text: 'Đã đính kèm', style: AppText.smallStrong.copyWith(color: AppColors.limeText)),
                    const TextSpan(text: ' · 1,2 MB'),
                  ]))
                else
                  Text('Đang tải lên…', style: AppText.small),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: up > 1 ? 1 : up, minHeight: 6, color: up > 1 ? AppColors.lime500 : AppColors.court600, backgroundColor: AppColors.ink100),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Xoá ảnh',
              onPressed: () {
                _uploadTimer?.cancel();
                setState(() => _upload = null);
              },
              icon: const Icon(Symbols.delete_rounded, size: 18, color: AppColors.muted),
            ),
          ]),
      ]),
    );
  }

  Widget _route(Player me, Player treasurer, Player chairman) {
    Widget person(Player p, {bool isMe = false, String? label}) => Row(mainAxisSize: MainAxisSize.min, children: [
          RallyAvatar(initials: p.initials, tint: p.tint, me: isMe, size: AvatarSize.sm),
          const SizedBox(width: 6),
          Text(label ?? p.name, style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ]);
    const arrow = Icon(Symbols.arrow_forward_rounded, size: 18, color: AppColors.muted);
    return RallyCard(
      tone: CardTone.flat,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('LUỒNG DUYỆT', style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          person(me, isMe: true, label: 'Bạn gửi'),
          arrow,
          person(treasurer),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 500),
            opacity: _dual ? 1 : 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 500),
              curve: AppMotion.easeOut,
              offset: _dual ? Offset.zero : const Offset(-.08, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Symbols.add_rounded, size: 18, color: AppColors.muted),
                const SizedBox(width: 8),
                person(chairman),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text.rich(TextSpan(style: AppText.small.copyWith(height: 17 / 12), children: [
          const TextSpan(text: 'Bạn không thể tự duyệt yêu cầu do mình tạo. Sau khi được duyệt, Thủ quỹ chuyển khoản thật từ VietinBank '),
          TextSpan(text: '•••• 8012', style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500)),
          const TextSpan(text: ' và đính kèm biên lai vào sổ.'),
        ])),
      ]),
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rr.deflate(1));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.line;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
