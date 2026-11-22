// Nạp quỹ QR — mirrors prototype/pages/wallet/topup.html (route /clubs/:id/fund/topup).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/fund_mock.dart';
import 'widgets/topup_widgets.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class TopupScreen extends ConsumerStatefulWidget {
  const TopupScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TopupScreen> createState() => _TopupScreenState();
}

class _TopupScreenState extends ConsumerState<TopupScreen> {
  static const _total = 900; // 15:00
  int _left = _total;
  Timer? _timer;
  int _choice = 0; // 0 quỹ tháng · 1 buổi tối nay · 2 tuỳ chọn
  int _popTick = 0;
  final _payKey = GlobalKey();
  final _copied = <String, int>{};
  int _amount = FundMock.topupAmount;
  final _custom = TextEditingController();
  final _customFocus = FocusNode();
  bool _sending = false;
  bool _done = false;
  String _doneTime = '';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_left > 0) {
        setState(() => _left--);
        if (_left == 0) {
          _timer?.cancel();
          showRallyToast(context, context.l10n.topupCodeExpiredToast, icon: Symbols.refresh_rounded);
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _custom.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  void _pick(int i) {
    setState(() {
      _choice = i;
      _popTick++;
      switch (i) {
        case 0:
          _amount = Canon.monthlyDues;
        case 1:
          _amount = ref.read(tonightSessionProvider).feePerPerson(8);
        default:
          final v = int.tryParse(_custom.text.replaceAll(RegExp(r'\D'), ''));
          if (v != null && v >= 10000) _amount = v;
      }
    });
    if (i == 2) Future.delayed(const Duration(milliseconds: 250), () => _customFocus.requestFocus());
  }

  void _onCustom(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > 9 ? digits.substring(0, 9) : digits;
    final text = clipped.isEmpty ? '' : fmtInt(int.parse(clipped));
    _custom.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    final v = int.tryParse(clipped) ?? 0;
    if (v >= 10000) setState(() => _amount = v);
  }

  void _copy(String value, String msg) {
    Clipboard.setData(ClipboardData(text: value));
    showRallyToast(context, msg, icon: Symbols.content_copy_rounded);
  }

  Future<void> _simulate() async {
    if (_sending || _done) return;
    setState(() => _sending = true);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _sending = false;
      _done = true;
      _doneTime = '${fmtTime(DateTime.now())} · 19/11/2026';
    });
    HapticFeedback.mediumImpact();
    // `scrollIntoView({block: 'center'})` once the success state has laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _payKey.currentContext;
      if (mounted && ctx != null) Scrollable.ensureVisible(ctx, alignment: .5, duration: AppMotion.slow, curve: AppMotion.easeOut);
    });
    showConfetti(context);
    showRallyToast(context, context.l10n.topupReceivedToast(fmtMoney(_amount)), icon: Symbols.savings_rounded);
  }

  String _purposeLabel(AppLocalizations l) => switch (_choice) {
        0 => l.topupPurposeMonthly(11),
        1 => l.topupPurposeTonightDate('19/11'),
        _ => l.topupPurposeCustom,
      };

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final mm = (_left ~/ 60).toString().padLeft(2, '0'), ss = (_left % 60).toString().padLeft(2, '0');
    final sections = <Widget>[
      _amountSection(me),
      RallyCard(
        key: _payKey,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          // `.state-ok` pops in: okin .6s spring (opacity 0, scale .92 → 1); the waiting state is simply hidden.
          child: _done ? _success(me).animate().fadeIn(duration: 600.ms, curve: AppMotion.spring).scaleXY(begin: .92, end: 1, duration: 600.ms, curve: AppMotion.spring) : _waiting(mm, ss),
        ),
      ),
      _transferDetails(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Symbols.shield_rounded, size: 18, color: AppColors.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.small.copyWith(height: 1.5),
                  children: [
                    TextSpan(text: context.l10n.topupSafetyNote('VietinBank')),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: () => showRallyToast(context, context.l10n.topupReportTreasurerToast('Lan Ngọc'), icon: Symbols.support_agent_rounded),
                        child: Text(context.l10n.topupReportTreasurer, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                      ),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: context.l10n.topupTitle,
        showBack: true,
        actions: [RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: context.l10n.commonMore, onPressed: () => comingSoon(context, context.l10n.topupHistory))],
      ),
      bottomBar: ActionBar(
        children: [
          if (_done)
            Expanded(
              child: RallyButton(
                label: context.l10n.approvalsBackToFund,
                icon: Symbols.account_balance_wallet_rounded,
                variant: ButtonVariant.lime,
                size: ButtonSize.lg,
                onPressed: () => context.go('/clubs/${widget.id}/fund'),
              ),
            )
          else ...[
            Tooltip(
              message: context.l10n.topupSaveQr,
              child: Material(
                color: AppColors.ink100,
                borderRadius: BorderRadius.circular(AppRadius.buttonLg),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.buttonLg),
                  onTap: () => showRallyToast(context, context.l10n.topupSaveQrToast, icon: Symbols.download_rounded),
                  child: const SizedBox(width: 56, height: 56, child: Icon(Symbols.download_rounded, color: AppColors.ink900)),
                ),
              ),
            ),
            Expanded(
              child: RallyButton(
                label: _sending ? context.l10n.topupWaitingBank('VietinBank') : context.l10n.topupSimulate,
                icon: Symbols.notifications_active_rounded,
                size: ButtonSize.lg,
                loading: _sending,
                onPressed: _simulate,
              ),
            ),
          ],
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _amountSection(Player me) {
    final items = [
      (fmtInt(Canon.monthlyDues), context.l10n.topupPurposeMonthly(11), null),
      (fmtInt(ref.read(tonightSessionProvider).feePerPerson(8)), context.l10n.topupPurposeTonight, null),
      (context.l10n.commonOptions, context.l10n.topupEnterAmount, Symbols.edit_rounded),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.l10n.topupWhichPurpose,
          trailing: Text(me.name, style: AppText.small),
        ),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pick(i),
                  child: PopOnChange(
                    trigger: _choice == i ? _popTick : -1,
                    peak: 1.08,
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                      decoration: BoxDecoration(
                        color: _choice == i ? AppColors.ink900 : AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: _choice == i ? null : Border.all(color: AppColors.line, width: 1.5),
                        boxShadow: _choice == i ? const [BoxShadow(color: Color(0x990B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 10))] : null,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 20,
                            child: items[i].$3 != null
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(items[i].$3, size: 18, color: _choice == i ? Colors.white : AppColors.ink900),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          items[i].$1,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, height: 20 / 14, color: _choice == i ? Colors.white : AppColors.ink900),
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    items[i].$1,
                                    style: AppText.num(16, height: 20 / 16, color: _choice == i ? Colors.white : AppColors.text),
                                  ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            items[i].$2,
                            style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: _choice == i ? AppColors.lime400 : AppColors.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.easeOut,
          child: _choice != 2
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusRing(
                        child: TextField(
                          controller: _custom,
                          focusNode: _customFocus,
                          keyboardType: TextInputType.number,
                          onChanged: _onCustom,
                          style: AppText.num(18),
                          decoration: InputDecoration(prefixIcon: const Icon(Symbols.payments_rounded), hintText: context.l10n.topupCustomHint),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(context.l10n.topupCustomHelper, style: AppText.small),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _waiting(String mm, String ss) => Column(
    key: const ValueKey('wait'),
    children: [
      Row(
        children: [
          const RallyChip(label: 'VietQR', tone: ChipTone.ink),
          const SizedBox(width: 6),
          const RallyChip(label: 'napas 247', tone: ChipTone.court),
          const Spacer(),
          RallyChip(
            label: context.l10n.topupWaitingTransfer,
            tone: ChipTone.gold,
            leading: const TightLiveDot(color: AppColors.gold600),
          ),
        ],
      ),
      const SizedBox(height: 16),
      VietQrBox(data: FundMock.vietQrPayload(_amount), expired: _left == 0),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CountdownRing(fraction: _left / _total, warn: _left <= 60),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.l10n.topupExpiresIn, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
              Text('$mm:$ss', style: AppText.num(26, height: 28 / 26)),
            ],
          ),
          const SizedBox(width: 20),
          Container(
            padding: const EdgeInsets.only(left: 16),
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: AppColors.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.topupAmount, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  fmtMoney(_amount),
                  style: AppText.num(20, height: 28 / 20, color: AppColors.court600),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text.rich(
        TextSpan(
          style: AppText.small,
          children: [
            TextSpan(text: context.l10n.topupScanPrefix),
            TextSpan(text: context.l10n.topupScanQr, style: AppText.smallStrong),
            TextSpan(text: context.l10n.topupScanSuffix),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    ],
  );

  Widget _success(Player me) => Padding(
    key: const ValueKey('ok'),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        const DrawnCheck(),
        const SizedBox(height: 12),
        Text(context.l10n.topupBankConfirmed('VIETINBANK'), style: AppText.micro.copyWith(color: AppColors.limeText, letterSpacing: .8)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            style: AppText.h1,
            children: [
              TextSpan(text: context.l10n.topupReceivedPrefix),
              TextSpan(text: fmtMoney(_amount), style: AppText.num(26)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(context.l10n.topupSuccessLine(_purposeLabel(context.l10n), me.name, FundMock.topupCode), style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        RallyCard(
          tone: CardTone.soft,
          child: Column(
            children: [
              _kv(context.l10n.topupTime, Text(_doneTime, style: AppText.num(12.5))),
              const SizedBox(height: 6),
              _kv(
                context.l10n.topupToAccount,
                Text.rich(
                  TextSpan(
                    style: AppText.smallStrong.copyWith(fontSize: 12.5),
                    children: [
                      const TextSpan(text: 'VietinBank '),
                      TextSpan(text: '•••• 8012', style: AppText.num(12.5)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _kv(context.l10n.topupLedger, Text(context.l10n.topupAutoReconciled, style: AppText.smallStrong.copyWith(fontSize: 12.5, color: AppColors.court600))),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _kv(String k, Widget v) => Row(
    children: [
      Expanded(child: Text(k, style: AppText.small.copyWith(fontSize: 12.5))),
      v,
    ],
  );

  Widget _transferDetails() {
    Widget row({Widget? leading, required String label, required Widget value, Widget? trailing, bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.small),
                value,
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    Widget copyBtn(String value, String msg, {bool ink = false}) => PopOnChange(
      trigger: _copied[msg] ?? 0,
      child: ink
          // `.btn-ink` with a lime icon (`ms text-lime-400`), which RallyButton cannot tint separately.
          ? Semantics(
              button: true,
              label: context.l10n.topupCopy,
              child: PressScale(
                scale: .97,
                onTap: () {
                  setState(() => _copied[msg] = (_copied[msg] ?? 0) + 1);
                  _copy(value, msg);
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.buttonSm)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.content_copy_rounded, size: 18, color: AppColors.lime400),
                      const SizedBox(width: 6),
                      Text(context.l10n.topupCopy, style: AppText.button.copyWith(fontSize: 13, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            )
          : RallyButton(
              label: context.l10n.topupCopy,
              icon: Symbols.content_copy_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () {
                setState(() => _copied[msg] = (_copied[msg] ?? 0) + 1);
                _copy(value, msg);
              },
            ),
    );
    final code = FundMock.topupCode.split(' ');
    return RallyCard(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          row(
            divider: false,
            leading: const IconTile(icon: Symbols.account_balance_rounded, bg: AppColors.court100, fg: AppColors.court600),
            label: context.l10n.topupBank,
            value: Text('VietinBank', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            trailing: RallyChip(label: context.l10n.topupRealAccount),
          ),
          row(
            label: context.l10n.topupAccountNo,
            value: Text(FundMock.bankAccountDisplay, style: AppText.num(18).copyWith(letterSpacing: .5)),
            trailing: copyBtn(FundMock.bankAccountNo, context.l10n.topupAccountNoCopied('•••• 8012')),
          ),
          row(
            label: context.l10n.topupAccountHolder,
            value: Text(Canon.bankHolder, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            trailing: const Icon(Symbols.verified_rounded, fill: 1, color: AppColors.court600),
          ),
          row(
            label: context.l10n.topupAmount,
            value: Text(fmtMoney(_amount), style: AppText.num(17)),
            trailing: copyBtn('$_amount', context.l10n.topupAmountCopied),
          ),
          row(
            label: '',
            value: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: AppText.small,
                    children: [
                      TextSpan(text: context.l10n.topupTransferNote),
                      TextSpan(
                        text: context.l10n.topupRequired,
                        style: AppText.smallStrong.copyWith(color: AppColors.coral600),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: AppText.num(22, height: 28 / 22).copyWith(letterSpacing: 1.3),
                    children: [
                      TextSpan(text: '${code[0]} '),
                      TextSpan(
                        text: code[1],
                        style: const TextStyle(color: AppColors.court600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            trailing: copyBtn(FundMock.topupCode, context.l10n.topupNoteCopied(FundMock.topupCode), ink: true),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(14)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.info_rounded, size: 18, color: AppColors.gold600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppText.body.copyWith(fontSize: 12.5, height: 18 / 12.5),
                      children: [
                        TextSpan(text: context.l10n.topupCodePrefix),
                        TextSpan(
                          text: code[1],
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: context.l10n.topupCodeOnlyFor),
                        TextSpan(
                          text: context.l10n.topupThisTopup,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: context.l10n.topupCodeExpiry),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
