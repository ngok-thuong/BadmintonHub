// Tạo yêu cầu chi — mirrors prototype/pages/wallet/expense-create.html (route /clubs/:id/fund/expenses/new).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/money_words.dart';
import 'widgets/amount_keypad.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class ExpenseCreateScreen extends ConsumerStatefulWidget {
  const ExpenseCreateScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ExpenseCreateScreen> createState() => _ExpenseCreateScreenState();
}

class _ExpenseCreateScreenState extends ConsumerState<ExpenseCreateScreen> {
  int _amount = 1240000;
  int _pop = 0;
  String _cat = 'shuttle';
  int _catPop = 0;
  bool _linkSession = false;
  String _payee = 'shop';
  final _title = TextEditingController(text: 'Mua 2 hộp cầu Yonex AS40');
  final _note = TextEditingController(text: 'Cầu dùng cho các buổi giao lưu cuối tháng 11 và đầu tháng 12. Giá 620.000 ₫/hộp tại VNB Sports Q7.');
  int _titleShake = 0;
  // receipt: null = none, 0..1 = uploading, >1 = attached
  double? _upload;
  Timer? _uploadTimer;
  final _rnd = math.Random();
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
    var p = 0.0;
    _uploadTimer = Timer.periodic(const Duration(milliseconds: 140), (t) {
      if (!mounted) return t.cancel();
      p = math.min(1, p + .09 + _rnd.nextDouble() * .14); // like the prototype: +9…23% per tick
      setState(() => _upload = p >= 1 ? 2 : p);
      if (p >= 1) t.cancel();
    });
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _titleShake++);
      showRallyToast(context, context.l10n.expenseCreateTitleRequired, icon: Symbols.edit_rounded);
      return;
    }
    setState(() => _sending = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    showRallyToast(context, _dual ? context.l10n.expenseCreateSentDual('Lan Ngọc', 'Minh Hoàng') : context.l10n.expenseCreateSentSingle('EXP-1042', 'Lan Ngọc'), icon: Symbols.send_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (mounted) context.go('/clubs/${widget.id}/fund/approvals');
  }

  void _openKeypad() => showRallySheet<void>(
    context,
    title: context.l10n.expenseCreateEnterAmount,
    child: AmountKeypad(initial: _amount, onChanged: (v) => setState(() => _amount = v)),
  );

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider);
    final me = ref.watch(meProvider);
    final treasurer = members.firstWhere((p) => p.role == ClubRole.treasurer);
    final chairman = members.firstWhere((p) => p.role == ClubRole.chairman);
    final sections = <Widget>[_fundMini(), _amountCard(treasurer, chairman), _categories(), _details(), _payeeCard(me), _receipt(), _route(me, treasurer, chairman)];
    return RallyPage(
      appBar: RallyAppBar(kicker: context.l10n.approvalsKicker(Canon.smashers.name), title: context.l10n.expenseCreateTitle, showBack: true),
      bottomBar: ActionBar(
        children: [
          RallyButton(
            label: context.l10n.expenseCreateSaveDraft,
            variant: ButtonVariant.ghost,
            onPressed: () => showRallyToast(context, context.l10n.expenseCreateDraftSaved, icon: Symbols.bookmark_rounded),
          ),
          Expanded(
            child: RallyButton(
              label: _sending ? context.l10n.expenseCreateSending : context.l10n.expenseCreateSend(fmtMoney(_amount)),
              icon: Symbols.send_rounded,
              size: ButtonSize.lg,
              loading: _sending,
              onPressed: _amount > 0 ? _submit : null,
            ),
          ),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _fundMini() => RallyHeroCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        IconTile(icon: Symbols.account_balance_rounded, bg: AppColors.lime400.withValues(alpha: .14), fg: AppColors.lime400, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.expenseCreateAvailableBank(Canon.bankMasked),
                style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white60),
              ),
              CountUpText(
                value: Canon.fundAvailable,
                money: true,
                style: AppText.num(20, color: AppColors.lime400),
              ),
            ],
          ),
        ),
        RallyChip(label: context.l10n.expenseCreateHeld(fmtInt(Canon.fundHeld)), tone: ChipTone.glass),
      ],
    ),
  );

  Widget _amountCard(Player treasurer, Player chairman) => RallyCard(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    child: Column(
      children: [
        Text(context.l10n.expenseCreateAmountLabel, style: AppText.micro.copyWith(letterSpacing: .84)),
        const SizedBox(height: 4),
        Semantics(
          button: true,
          label: context.l10n.expenseCreateEnterAmount,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            highlightColor: AppColors.ink50,
            splashColor: Colors.transparent,
            onTap: _openKeypad,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  PopOnChange(
                    trigger: _pop,
                    child: Text(fmtInt(_amount), style: AppText.num(40, height: 44 / 40)),
                  ),
                  const SizedBox(width: 4),
                  Text('₫', style: AppText.num(24, color: AppColors.muted)),
                ],
              ),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Symbols.record_voice_over_rounded, size: 15, color: AppColors.court600),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                moneyInWords(_amount),
                textAlign: TextAlign.center,
                style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.court600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final (i, a) in const [(50000, '+50k'), (100000, '+100k'), (500000, '+500k'), (1000000, '+1tr')].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: RallyButton(label: a.$2, size: ButtonSize.sm, variant: ButtonVariant.ghost, onPressed: () => _add(a.$1)),
              ),
            ],
          ],
        ),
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
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const IconTile(icon: Symbols.group_rounded, bg: AppColors.gold400, fg: AppColors.ink900, size: 36, filled: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.l10n.expenseCreateNeedsTwo, style: AppText.label.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800)),
                              Text.rich(
                                TextSpan(
                                  style: AppText.small.copyWith(color: AppColors.ink700, height: 17 / 12),
                                  children: [
                                    TextSpan(text: context.l10n.expenseCreateDualPrefix('2.000.000 ₫')),
                                    TextSpan(
                                      text: context.l10n.expenseCreateDualTreasurer(treasurer.name),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    TextSpan(text: context.l10n.expenseCreateDualAnd),
                                    TextSpan(
                                      text: context.l10n.expenseCreateDualChair(chairman.name),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    TextSpan(text: context.l10n.expenseCreateDualSuffix),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ).animate().moveX(begin: -24, end: 0, duration: 500.ms, curve: AppMotion.spring).fadeIn(duration: 350.ms),
                ),
        ),
        if (_amount > Canon.fundAvailable)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Icon(Symbols.warning_rounded, size: 15, color: AppColors.coral600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    context.l10n.expenseCreateOverBalance,
                    style: AppText.smallStrong.copyWith(fontWeight: FontWeight.w600, color: AppColors.coral600),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _categories() {
    const cats = [('court', Symbols.stadium_rounded), ('shuttle', null), ('water', Symbols.water_full_rounded), ('other', Symbols.more_horiz_rounded)];
    String catLabel(String c) => switch (c) {
          'court' => context.l10n.expenseCreateCatCourt,
          'shuttle' => context.l10n.expenseCreateCatShuttle,
          'water' => context.l10n.expenseCreateCatWater,
          _ => context.l10n.commonOther,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.expenseCreateCategory,
          trailing: Text(context.l10n.expenseCreateCategoryHint, style: AppText.small),
        ),
        Row(
          children: [
            for (final (i, c) in cats.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _cat == c.$1,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _cat = c.$1;
                      _catPop++;
                    }),
                    child: PopOnChange(
                      trigger: _cat == c.$1 ? _catPop : -1,
                      peak: 1.08,
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                        decoration: BoxDecoration(
                          color: _cat == c.$1 ? AppColors.ink900 : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: _cat == c.$1 ? null : Border.all(color: AppColors.line, width: 1.5),
                          boxShadow: _cat == c.$1 ? const [BoxShadow(color: Color(0x990B1026), blurRadius: 22, spreadRadius: -12, offset: Offset(0, 10))] : null,
                        ),
                        child: Column(
                          children: [
                            AnimatedContainer(
                              duration: AppMotion.fast,
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(color: _cat == c.$1 ? AppColors.lime400 : AppColors.ink100, borderRadius: BorderRadius.circular(12)),
                              child: c.$2 == null
                                  ? const Center(
                                      child: CustomPaint(size: Size.square(20), painter: _ShuttleIconPainter()),
                                    )
                                  : Icon(c.$2, size: 22, color: AppColors.ink900),
                            ),
                            const SizedBox(height: 6),
                            Text(catLabel(c.$1), style: AppText.label.copyWith(fontSize: 12.5, color: _cat == c.$1 ? Colors.white : AppColors.ink900)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _label(String text, Widget hint) => FieldLabel(text, hint: hint);

  Widget _details() => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(context.l10n.expenseCreateFieldTitle, Text(context.l10n.expenseCreateFieldTitleHint)),
        FocusRing(
          child: TextField(controller: _title, maxLength: 60, buildCounter: _noCounter, style: WalletInput.text),
        ).animate(key: ValueKey('shake$_titleShake')).shakeX(hz: _titleShake == 0 ? 0 : 6, amount: _titleShake == 0 ? 0 : 6, duration: 500.ms),
        const SizedBox(height: 16),
        ValueListenableBuilder(
          valueListenable: _note,
          builder: (_, v, _) => _label(
            context.l10n.expenseCreateFieldNote,
            Text(
              '${v.text.length}/200',
              style: AppText.num(12.5, color: AppColors.muted, weight: FontWeight.w500),
            ),
          ),
        ),
        FocusRing(
          child: TextField(controller: _note, maxLength: 200, buildCounter: _noCounter, minLines: 3, maxLines: 6, style: WalletInput.text, decoration: WalletInput.area()),
        ),
        const SizedBox(height: 16),
        _label(context.l10n.expenseCreateFieldSession, Text(context.l10n.expenseCreateFieldSessionHint)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            RallyChoiceChip(label: context.l10n.expenseCreateNoSession, selected: !_linkSession, onTap: () => setState(() => _linkSession = false)),
            RallyChoiceChip(label: context.l10n.expenseCreateSessionChip('Thứ 5', '19/11'), icon: Symbols.event_rounded, selected: _linkSession, onTap: () => setState(() => _linkSession = true)),
          ],
        ),
      ],
    ),
  );

  static Widget? _noCounter(BuildContext _, {required int currentLength, required bool isFocused, required int? maxLength}) => null;

  Widget _payeeCard(Player me) => RallyCard(
    child: Column(
      children: [
        SectionHeader(title: context.l10n.expenseCreatePayee, icon: Symbols.payments_rounded),
        RallySegmented<String>(segments: {'shop': context.l10n.expenseCreatePayeeShop, 'me': context.l10n.expenseCreatePayeeMe}, value: _payee, onChanged: (v) => setState(() => _payee = v)),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: AppMotion.fast,
          child: RallyCard(
            key: ValueKey(_payee),
            tone: CardTone.soft,
            child: Row(
              children: [
                if (_payee == 'shop') const IconTile(icon: Symbols.storefront_rounded, bg: Colors.white, fg: Color(0xFF0E8C6B)) else RallyAvatar(initials: me.initials, me: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_payee == 'shop' ? 'VNB Sports Q7' : context.l10n.expenseCreatePayeeMeName(me.name), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                      Text.rich(
                        TextSpan(
                          style: AppText.small,
                          children: [
                            TextSpan(text: _payee == 'shop' ? 'Vietcombank ' : 'Techcombank '),
                            TextSpan(
                              text: _payee == 'shop' ? '•••• 3391' : '•••• 5520',
                              style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500),
                            ),
                            TextSpan(text: _payee == 'shop' ? context.l10n.expenseCreateShopVerified : context.l10n.expenseCreatePrepaid),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Symbols.verified_rounded, fill: 1, color: AppColors.court600),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _receipt() {
    final up = _upload;
    return RallyCard(
      child: Column(
        children: [
          SectionHeader(
            title: context.l10n.expenseCreateReceipt,
            icon: Symbols.receipt_long_rounded,
            trailing: RallyChip(label: context.l10n.expenseCreatePublicInClub, tone: ChipTone.court),
          ),
          if (up == null)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _attach,
              child: CustomPaint(
                painter: _DashedBorder(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Symbols.add_a_photo_rounded, color: AppColors.court600),
                      const SizedBox(width: 8),
                      Text(context.l10n.expenseCreatePickReceipt, style: AppText.label.copyWith(fontSize: 13.5, color: AppColors.court600)),
                    ],
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                const ReceiptThumb(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('hoadon_vnb_q7_1911.jpg', style: AppText.label.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (up > 1)
                        Text.rich(
                          TextSpan(
                            style: AppText.small,
                            children: [
                              TextSpan(
                                text: context.l10n.expenseCreateAttached,
                                style: AppText.smallStrong.copyWith(color: AppColors.limeText),
                              ),
                              const TextSpan(text: ' · 1,2 MB'),
                            ],
                          ),
                        )
                      else
                        Text(context.l10n.expenseCreateUploading, style: AppText.small),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 6,
                          color: AppColors.ink100,
                          alignment: Alignment.centerLeft,
                          child: AnimatedFractionallySizedBox(
                            duration: const Duration(milliseconds: 140),
                            widthFactor: up > 1 ? 1 : up,
                            child: Container(
                              decoration: BoxDecoration(color: up > 1 ? AppColors.lime500 : AppColors.court600, borderRadius: BorderRadius.circular(99)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.expenseCreateRemovePhoto,
                  onPressed: () {
                    _uploadTimer?.cancel();
                    setState(() => _upload = null);
                  },
                  icon: const Icon(Symbols.delete_rounded, size: 18, color: AppColors.muted),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _route(Player me, Player treasurer, Player chairman) {
    Widget person(Player p, {bool isMe = false, String? label}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RallyAvatar(initials: p.initials, tint: p.tint, me: isMe, size: AvatarSize.sm),
        const SizedBox(width: 6),
        Text(label ?? p.name, style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ],
    );
    const arrow = Icon(Symbols.arrow_forward_rounded, size: 18, color: AppColors.muted);
    return RallyCard(
      tone: CardTone.flat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.expenseCreateFlow, style: AppText.micro.copyWith(letterSpacing: .84)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              person(me, isMe: true, label: context.l10n.expenseCreateYouSend),
              arrow,
              person(treasurer),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 500),
                opacity: _dual ? 1 : 0,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 500),
                  curve: AppMotion.easeOut,
                  offset: _dual ? Offset.zero : const Offset(-.08, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.add_rounded, size: 18, color: AppColors.muted),
                      const SizedBox(width: 8),
                      person(chairman),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: AppText.small.copyWith(height: 17 / 12),
              children: [
                TextSpan(text: context.l10n.expenseCreateFlowNote('VietinBank')),
                TextSpan(
                  text: '•••• 8012',
                  style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500),
                ),
                TextSpan(text: context.l10n.expenseCreateFlowNoteSuffix),
              ],
            ),
          ),
        ],
      ),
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

/// Shuttlecock glyph used by the prototype for the "Cầu" category (24px viewBox, stroke 1.8).
class _ShuttleIconPainter extends CustomPainter {
  const _ShuttleIconPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * u
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.ink900;
    final skirt = Path()
      ..moveTo(9.4 * u, 15.6 * u)
      ..lineTo(5.5 * u, 4 * u)
      ..lineTo(8.7 * u, 5.1 * u)
      ..lineTo(12 * u, 3 * u)
      ..lineTo(15.3 * u, 5.1 * u)
      ..lineTo(18.5 * u, 4 * u)
      ..lineTo(14.6 * u, 15.6 * u);
    final ribs = Path()
      ..moveTo(12 * u, 3 * u)
      ..lineTo(12 * u, 15.6 * u)
      ..moveTo(8.7 * u, 5.1 * u)
      ..lineTo(10.3 * u, 15.5 * u)
      ..moveTo(15.3 * u, 5.1 * u)
      ..lineTo(13.7 * u, 15.5 * u);
    canvas.drawPath(skirt, stroke);
    canvas.drawPath(ribs, stroke);
    final cork = Offset(12 * u, 18.6 * u);
    canvas.drawCircle(cork, 2.8 * u, Paint()..color = AppColors.ink900);
    canvas.drawCircle(cork, 2.8 * u, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
