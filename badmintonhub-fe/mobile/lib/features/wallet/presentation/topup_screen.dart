// Nạp quỹ QR — mirrors prototype/pages/wallet/topup.html (route /clubs/:id/fund/topup).
// Signed in: GET /funds/{fid}/topup-suggestions → POST /funds/{fid}/payment-intents (Idempotency-Key) → render the
// VietQR string → wait for `topup_received` on the `club:{id}:fund` socket channel (one REST read of the intent
// on the event, on reconnect and at expiry; no timer polling). The code is valid
// 15 minutes (expires_at); "Tạo mã mới" after that. Signed out: the CANON preview with the simulated bank push.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/realtime/realtime_protocol.dart';
import '../../../core/realtime/realtime_providers.dart';
import '../../../core/ui/ui.dart';
import '../../auth/data/auth_providers.dart' show authControllerProvider;
import '../../club/data/club_providers.dart' show clubDetailProvider, clubLiveModeProvider;
import '../data/fund_api.dart' show newFundKey;
import '../data/fund_mock.dart';
import '../data/fund_models.dart';
import '../data/fund_providers.dart';
import 'widgets/amount_keypad.dart';
import 'widgets/fund_common.dart';
import 'widgets/topup_widgets.dart';
import 'widgets/wallet_bits.dart';
import '../../../l10n/l10n.dart';

class TopupScreen extends ConsumerStatefulWidget {
  const TopupScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TopupScreen> createState() => _TopupScreenState();
}

/// One amount tile (live): what it pays and how the money is allocated to open charges.
class _Opt {
  const _Opt(this.label, this.sub, this.amount, this.allocations, {this.custom = false});
  final String label, sub;
  final int amount;
  final Map<String, int> allocations;
  final bool custom;
}

/// Everything the QR / transfer cards show, filled from the mock or the payment intent.
class _Pay {
  const _Pay({
    required this.qr,
    required this.amount,
    required this.code,
    required this.bank,
    required this.accountNo,
    required this.accountMasked,
    required this.holder,
  });
  final String qr, code, bank, accountNo, accountMasked, holder;
  final int amount;

  String get accountDisplay =>
      [for (var i = 0; i < accountNo.length; i += 4) accountNo.substring(i, i + 4 > accountNo.length ? accountNo.length : i + 4)].join(' ');
}

class _TopupScreenState extends ConsumerState<TopupScreen> {
  static const _total = 900; // 15:00
  int _left = _total;
  int _span = _total;
  Timer? _timer;
  int _choice = 0; // preview: 0 quỹ tháng · 1 buổi tối nay · 2 tuỳ chọn
  int _popTick = 0;
  final _payKey = GlobalKey();
  final _copied = <String, int>{};
  int _amount = FundMock.topupAmount;
  final _custom = TextEditingController();
  final _customFocus = FocusNode();
  bool _sending = false;
  bool _done = false;
  String _doneTime = '';

  // live
  int? _customAmount;
  PaymentIntent? _intent;
  bool _creating = false;
  String _idemKey = newFundKey();
  VoidCallback? _unsubFund;
  VoidCallback? _unsubUser;
  StreamSubscription<void>? _reconnectSub;
  bool _reading = false;

  bool get _live => ref.read(clubLiveModeProvider) == true;

  @override
  void initState() {
    super.initState();
    final rt = ref.read(realtimeClientProvider);
    _unsubFund = rt.subscribe(Rt.clubFund(widget.id), (e) {
      if (e.event == Rt.evTopupReceived && _isMine(e.data)) unawaited(_readIntent());
    });
    // Mismatch / expiry / late payment never reach the fund channel: the server sends them to the payer.
    final uid = ref.read(authControllerProvider).user?.id;
    if (uid != null) {
      _unsubUser = rt.subscribe(Rt.user(uid), (e) {
        if (e.event == Rt.evPaymentIntentUpdated && _isMine(e.data)) unawaited(_readIntent());
      });
    }
    // The socket never replays: a payment that landed while we were offline shows up in this read.
    _reconnectSub = rt.reconnected.listen((_) => unawaited(_readIntent()));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tickClock());
  }

  void _tickClock() {
    if (!mounted) return;
    if (_live) {
      final i = _intent;
      if (i == null || !i.pending) return;
      final left = i.expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 86400);
      if (left == _left) return;
      setState(() => _left = left);
      if (left == 0) {
        // The server flips it to `expired` on its own; one last read confirms (a late transfer may still match).
        unawaited(_readIntent()); // last look: a late transfer may still match
      }
      return;
    }
    if (_left > 0) {
      setState(() => _left--);
      if (_left == 0) {
        _timer?.cancel();
        showRallyToast(context, context.l10n.topupCodeExpiredToast, icon: Symbols.refresh_rounded);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _unsubFund?.call();
    _unsubUser?.call();
    unawaited(_reconnectSub?.cancel());
    _custom.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────── preview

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
    _celebrate(_amount);
  }

  void _celebrate(int amount) {
    HapticFeedback.mediumImpact();
    // `scrollIntoView({block: 'center'})` once the success state has laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _payKey.currentContext;
      if (mounted && ctx != null) Scrollable.ensureVisible(ctx, alignment: .5, duration: AppMotion.slow, curve: AppMotion.easeOut);
    });
    showConfetti(context);
    showRallyToast(context, context.l10n.topupReceivedToast(fmtMoney(amount)), icon: Symbols.savings_rounded);
  }

  String _purposeLabel(AppLocalizations l) => switch (_choice) {
    0 => l.topupPurposeMonthly(11),
    1 => l.topupPurposeTonightDate('19/11'),
    _ => l.topupPurposeCustom,
  };

  // ─────────────────────────────────────────────────────────── live

  List<_Opt> _options(AppLocalizations l, TopupSuggestions s, FundOverview f) {
    final out = <_Opt>[];
    if (s.charges.length > 1 && (s.suggestedAmount ?? 0) > 0) {
      out.add(_Opt(fmtInt(s.suggestedAmount!), l.fundTopupAllDebts(s.charges.length), s.suggestedAmount!, s.suggestedAllocations));
    }
    for (final c in s.charges) {
      if (out.length >= 2) break;
      out.add(_Opt(fmtInt(c.outstanding), c.title, c.outstanding, {c.id: c.outstanding}));
    }
    if (out.isEmpty && f.monthlyDues > 0) out.add(_Opt(fmtInt(f.monthlyDues), l.fundTopupPrepayDues, f.monthlyDues, const {}));
    out.add(
      _Opt(
        _customAmount == null ? l.commonOptions : fmtInt(_customAmount!),
        _customAmount == null ? l.topupEnterAmount : l.topupPurposeCustom,
        _customAmount ?? 0,
        const {},
        custom: true,
      ),
    );
    return out;
  }

  Future<void> _pickLive(int i, _Opt o, TopupSuggestions s) async {
    if (o.custom) {
      var v = _customAmount ?? 0;
      final ok = await showRallySheet<bool>(
        context,
        title: context.l10n.topupEnterAmount,
        subtitle: context.l10n.fundTopupRange(fmtMoney(s.minAmount), fmtMoney(s.maxAmount)),
        child: StatefulBuilder(
          builder: (ctx, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Text(fmtMoney(v), style: AppText.num(32))),
              AmountKeypad(initial: v, showDone: false, onChanged: (n) => set(() => v = n)),
              const SizedBox(height: 12),
              RallyButton(label: ctx.l10n.commonDone, expand: true, onPressed: v >= s.minAmount && v <= s.maxAmount ? () => Navigator.pop(ctx, true) : null),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      _customAmount = v;
    }
    _resetIntent();
    setState(() {
      _choice = i;
      _popTick++;
    });
  }

  /// Leaving a pending code behind when the amount changes: cancel it so it cannot match a later transfer.
  void _resetIntent() {
    final i = _intent;
    if (i != null && i.pending) unawaited(ref.read(fundActionsProvider).cancelIntent(i.id).then<void>((_) {}, onError: (Object _) {}));
    _intent = null;
    _idemKey = newFundKey();
  }

  Future<void> _create(_Opt o) async {
    if (_creating || o.amount <= 0) return;
    setState(() => _creating = true);
    try {
      final pi = await ref.read(fundActionsProvider).createIntent(widget.id, amount: o.amount, allocations: o.allocations, idempotencyKey: _idemKey);
      if (!mounted) return;
      setState(() {
        _intent = pi;
        _span = pi.expiresAt.difference(pi.createdAt).inSeconds.clamp(1, 86400);
        _left = pi.expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 86400);
      });
    } catch (e) {
      if (mounted) showFundError(context, e);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  /// `topup_received` goes to the whole club: only this screen's intent is worth a read (no id = be safe, read).
  bool _isMine(Map<String, dynamic> d) {
    final id = d['intent_id'];
    return id == null || id == _intent?.id;
  }

  /// One REST read of the pending intent (the authority); the socket event only says "look now".
  Future<void> _readIntent() async {
    final i = _intent;
    if (!mounted || i == null || _reading || i.terminal) return;
    _reading = true;
    try {
      _onIntent(await ref.read(fundActionsProvider).intent(i.id));
    } catch (_) {
      // Offline: the next event, reconnect or the expiry read tries again.
    } finally {
      _reading = false;
    }
  }

  void _onIntent(PaymentIntent pi) {
    if (!mounted || _intent?.id != pi.id) return;
    final was = _intent!.status;
    setState(() => _intent = pi);
    if (was == pi.status) return;
    if (pi.status == 'paid') {
      ref.read(fundActionsProvider).refresh(widget.id);
      ref.invalidate(topupSuggestionsProvider(widget.id));
      _celebrate(pi.paidAmount ?? pi.amount);
    } else if (pi.status == 'mismatch') {
      ref.read(fundActionsProvider).refresh(widget.id);
      HapticFeedback.heavyImpact();
    } else if (pi.status == 'expired') {
      showRallyToast(context, context.l10n.fundTopupExpired, icon: Symbols.timer_off_rounded);
    }
  }

  Future<void> _cancelLive() async {
    final i = _intent;
    if (i == null) return;
    try {
      final pi = await ref.read(fundActionsProvider).cancelIntent(i.id);
      if (!mounted) return;
      setState(() {
        _intent = pi;
        _idemKey = newFundKey();
      });
      showRallyToast(context, context.l10n.fundTopupCancelled, icon: Symbols.cancel_rounded);
    } catch (e) {
      if (mounted) showFundError(context, e);
    }
  }

  // ─────────────────────────────────────────────────────────── build

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(clubLiveModeProvider) == true;
    return live ? _buildLive(context) : _buildPreview(context);
  }

  _Pay get _mockPay => _Pay(
    qr: FundMock.vietQrPayload(_amount),
    amount: _amount,
    code: FundMock.topupCode,
    bank: 'VietinBank',
    accountNo: FundMock.bankAccountNo,
    accountMasked: '•••• 8012',
    holder: Canon.bankHolder,
  );

  Widget _buildPreview(BuildContext context) {
    final me = ref.watch(meProvider);
    final pay = _mockPay;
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
          child: _done
              ? _success(
                  pay,
                  line: context.l10n.topupSuccessLine(_purposeLabel(context.l10n), me.name, FundMock.topupCode),
                  time: _doneTime,
                ).animate().fadeIn(duration: 600.ms, curve: AppMotion.spring).scaleXY(begin: .92, end: 1, duration: 600.ms, curve: AppMotion.spring)
              : _waiting(pay),
        ),
      ),
      _transferDetails(pay),
      _safety('VietinBank', 'Lan Ngọc'),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: context.l10n.topupTitle,
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: context.l10n.commonMore, onPressed: () => comingSoon(context, context.l10n.topupHistory)),
        ],
      ),
      bottomBar: ActionBar(
        children: [
          if (_done)
            Expanded(child: _backToFund())
          else ...[
            _saveQrButton(),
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

  Widget _buildLive(BuildContext context) {
    final l = context.l10n;
    final fAsync = ref.watch(fundOverviewProvider(widget.id));
    final sAsync = ref.watch(topupSuggestionsProvider(widget.id));
    final f = fAsync.value;
    final s = sAsync.value;
    final clubName = ref.watch(clubDetailProvider(widget.id)).value?.name ?? '';
    final myName = ref.watch(authControllerProvider.select((a) => a.user?.fullName)) ?? '';
    final err = fAsync.error ?? sAsync.error;
    final appBar = RallyAppBar(
      kicker: clubName,
      title: l.topupTitle,
      showBack: true,
      actions: [
        if (_intent?.pending ?? false)
          RallyIconButton(icon: Symbols.cancel_rounded, tooltip: l.fundTopupCancel, onPressed: _cancelLive)
        else
          RallyIconButton(icon: Symbols.more_vert_rounded, tooltip: l.commonMore, onPressed: () => comingSoon(context, l.topupHistory)),
      ],
    );
    if (f == null || s == null) {
      return RallyPage(
        appBar: appBar,
        children: [
          err != null
              ? FundErrorCard(
                  error: err,
                  onRetry: () {
                    ref.invalidate(fundOverviewProvider(widget.id));
                    ref.invalidate(topupSuggestionsProvider(widget.id));
                  },
                )
              : const FundLoading(cards: 2, hero: false),
        ],
      );
    }
    if (!f.bankLinked) {
      return RallyPage(
        appBar: appBar,
        children: [
          RallyCard(
            child: RallyStateView(icon: Symbols.account_balance_rounded, title: l.fundBankNotLinkedTitle, message: l.fundBankNotLinkedMember),
          ),
        ],
      );
    }
    final opts = _options(l, s, f);
    final choice = _choice.clamp(0, opts.length - 1);
    final opt = opts[choice];
    final pi = _intent;
    final expired = pi != null && (pi.status == 'expired' || pi.status == 'cancelled' || (pi.pending && _left == 0));
    final t = pi?.transfer;
    final pay = pi == null
        ? null
        : _Pay(
            qr: pi.qr ?? '',
            amount: pi.amount,
            code: pi.transferContent,
            bank: t?.bankLabel ?? f.bank?.label ?? '',
            accountNo: t?.accountNo ?? f.bank?.accountNo ?? '',
            accountMasked: t?.accountMasked ?? f.bank?.accountMasked ?? '',
            holder: t?.accountHolder ?? f.bank?.accountHolder ?? '',
          );
    final Widget state;
    if (pay == null) {
      state = _pickFirst(l);
    } else if (pi!.status == 'paid') {
      state = _success(
        pay,
        bank: pay.bank,
        amount: pi.paidAmount ?? pi.amount,
        line: l.topupSuccessLine(opt.sub, myName, pi.transferContent),
        time: pi.paidAt == null ? '' : '${fmtTime(pi.paidAt!)} · ${fmtDateFull(pi.paidAt!)}',
      ).animate().fadeIn(duration: 600.ms, curve: AppMotion.spring).scaleXY(begin: .92, end: 1, duration: 600.ms, curve: AppMotion.spring);
    } else if (pi.status == 'mismatch') {
      state = _mismatch(l, pi);
    } else {
      state = _waiting(pay, expired: expired, total: _span);
    }
    final sections = <Widget>[
      _amountTiles(l, opts, choice, s, myName),
      RallyCard(
        key: _payKey,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: AnimatedSize(duration: AppMotion.base, curve: AppMotion.easeOut, alignment: Alignment.topCenter, child: state),
      ),
      if (pay != null && pi!.status != 'paid') _transferDetails(pay),
      _safety(f.bank?.label ?? '', null),
    ];
    final done = pi != null && (pi.status == 'paid' || pi.status == 'mismatch');
    return RallyPage(
      appBar: appBar,
      bottomBar: ActionBar(
        children: [
          if (done)
            Expanded(child: _backToFund())
          else if (pi == null || expired)
            Expanded(
              child: RallyButton(
                key: const Key('topup_create'),
                label: pi == null ? l.fundTopupCreate(fmtMoney(opt.amount)) : l.fundTopupNewCode,
                icon: pi == null ? Symbols.qr_code_2_rounded : Symbols.refresh_rounded,
                size: ButtonSize.lg,
                loading: _creating,
                onPressed: opt.amount > 0 && !_creating
                    ? () {
                        if (pi != null) _resetIntent();
                        _create(opt);
                      }
                    : null,
              ),
            )
          else ...[
            _saveQrButton(),
            Expanded(
              child: RallyButton(label: l.topupWaitingBank(pay!.bank), icon: Symbols.notifications_active_rounded, size: ButtonSize.lg, loading: true),
            ),
          ],
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _backToFund() => RallyButton(
    label: context.l10n.approvalsBackToFund,
    icon: Symbols.account_balance_wallet_rounded,
    variant: ButtonVariant.lime,
    size: ButtonSize.lg,
    onPressed: () => context.go('/clubs/${widget.id}/fund'),
  );

  Widget _saveQrButton() => Tooltip(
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
  );

  Widget _safety(String bank, String? treasurer) => Padding(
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
                TextSpan(text: context.l10n.topupSafetyNote(bank)),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () => treasurer == null
                        ? comingSoon(context, context.l10n.topupReportTreasurer)
                        : showRallyToast(context, context.l10n.topupReportTreasurerToast(treasurer), icon: Symbols.support_agent_rounded),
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
  );

  Widget _tile({required bool selected, required String top, required String sub, IconData? icon, required VoidCallback onTap, Key? key}) => GestureDetector(
    key: key,
    onTap: onTap,
    child: PopOnChange(
      trigger: selected ? _popTick : -1,
      peak: 1.08,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink900 : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: selected ? null : Border.all(color: AppColors.line, width: 1.5),
          boxShadow: selected ? const [BoxShadow(color: Color(0x990B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 10))] : null,
        ),
        child: Column(
          children: [
            SizedBox(
              height: 20,
              child: icon != null
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 18, color: selected ? Colors.white : AppColors.ink900),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            top,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, height: 20 / 14, color: selected ? Colors.white : AppColors.ink900),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      top,
                      style: AppText.num(16, height: 20 / 16, color: selected ? Colors.white : AppColors.text),
                    ),
            ),
            const SizedBox(height: 1),
            Text(
              sub,
              style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: selected ? AppColors.lime400 : AppColors.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _amountTiles(AppLocalizations l, List<_Opt> opts, int choice, TopupSuggestions s, String myName) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: l.topupWhichPurpose,
        trailing: Text(s.totalDebt > 0 ? l.fundTopupDebtTotal(fmtMoney(s.totalDebt)) : myName, style: AppText.small),
      ),
      Row(
        children: [
          for (var i = 0; i < opts.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _tile(
                key: ValueKey('topup_opt_$i'),
                selected: choice == i,
                top: opts[i].label,
                sub: opts[i].sub,
                icon: opts[i].custom && _customAmount == null ? Symbols.edit_rounded : null,
                onTap: () => _pickLive(i, opts[i], s),
              ),
            ),
          ],
        ],
      ),
      if (s.credit > 0) ...[const SizedBox(height: 8), Text(l.fundCreditLine(fmtMoney(s.credit)), style: AppText.small)],
    ],
  );

  Widget _pickFirst(AppLocalizations l) => Padding(
    key: const ValueKey('pick'),
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        const IconTile(icon: Symbols.qr_code_2_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 64, filled: true),
        const SizedBox(height: 12),
        Text(l.fundTopupPickTitle, style: AppText.h3, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(l.fundTopupPickBody, style: AppText.small, textAlign: TextAlign.center),
      ],
    ),
  );

  Widget _mismatch(AppLocalizations l, PaymentIntent pi) => Padding(
    key: const ValueKey('mismatch'),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        const IconTile(icon: Symbols.warning_rounded, bg: AppColors.gold100, fg: AppColors.goldText, size: 64, filled: true),
        const SizedBox(height: 12),
        Text(l.fundTopupMismatchTitle, style: AppText.h3, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(l.fundTopupMismatchBody(fmtMoney(pi.paidAmount ?? 0), fmtMoney(pi.amount)), style: AppText.small, textAlign: TextAlign.center),
      ],
    ),
  );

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
                child: _tile(selected: _choice == i, top: items[i].$1, sub: items[i].$2, icon: items[i].$3, onTap: () => _pick(i)),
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

  Widget _waiting(_Pay pay, {bool? expired, int total = _total}) {
    final isExpired = expired ?? _left == 0;
    final mm = (_left ~/ 60).toString().padLeft(2, '0'), ss = (_left % 60).toString().padLeft(2, '0');
    return Column(
      key: const ValueKey('wait'),
      children: [
        Row(
          children: [
            const RallyChip(label: 'VietQR', tone: ChipTone.ink),
            const SizedBox(width: 6),
            const RallyChip(label: 'napas 247', tone: ChipTone.court),
            const Spacer(),
            isExpired
                ? RallyChip(label: context.l10n.fundTopupExpiredChip, tone: ChipTone.coral, icon: Symbols.timer_off_rounded)
                : RallyChip(
                    label: context.l10n.topupWaitingTransfer,
                    tone: ChipTone.gold,
                    leading: const TightLiveDot(color: AppColors.gold600),
                  ),
          ],
        ),
        const SizedBox(height: 16),
        if (pay.qr.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(context.l10n.fundTopupNoQr, style: AppText.small, textAlign: TextAlign.center),
          )
        else
          VietQrBox(data: pay.qr, expired: isExpired),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CountdownRing(fraction: total <= 0 ? 0 : _left / total, warn: _left <= 60),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.topupExpiresIn, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  '$mm:$ss',
                  key: const Key('topup_countdown'),
                  style: AppText.num(26, height: 28 / 26),
                ),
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
                    fmtMoney(pay.amount),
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
  }

  Widget _success(_Pay pay, {required String line, required String time, String bank = 'VietinBank', int? amount}) => Padding(
    key: const ValueKey('ok'),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        const DrawnCheck(),
        const SizedBox(height: 12),
        Text(context.l10n.topupBankConfirmed(bank.toUpperCase()), style: AppText.micro.copyWith(color: AppColors.limeText, letterSpacing: .8)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            style: AppText.h1,
            children: [
              TextSpan(text: context.l10n.topupReceivedPrefix),
              TextSpan(text: fmtMoney(amount ?? pay.amount), style: AppText.num(26)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(line, style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        RallyCard(
          tone: CardTone.soft,
          child: Column(
            children: [
              _kv(context.l10n.topupTime, Text(time, style: AppText.num(12.5))),
              const SizedBox(height: 6),
              _kv(
                context.l10n.topupToAccount,
                Text.rich(
                  TextSpan(
                    style: AppText.smallStrong.copyWith(fontSize: 12.5),
                    children: [
                      TextSpan(text: '${pay.bank} '),
                      TextSpan(text: pay.accountMasked, style: AppText.num(12.5)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _kv(
                context.l10n.topupLedger,
                Text(context.l10n.topupAutoReconciled, style: AppText.smallStrong.copyWith(fontSize: 12.5, color: AppColors.court600)),
              ),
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

  Widget _transferDetails(_Pay pay) {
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
    final sp = pay.code.indexOf(' ');
    final codeHead = sp < 0 ? '' : pay.code.substring(0, sp);
    final codeTail = sp < 0 ? pay.code : pay.code.substring(sp + 1);
    return RallyCard(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          row(
            divider: false,
            leading: const IconTile(icon: Symbols.account_balance_rounded, bg: AppColors.court100, fg: AppColors.court600),
            label: context.l10n.topupBank,
            value: Text(pay.bank, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            trailing: RallyChip(label: context.l10n.topupRealAccount),
          ),
          row(
            label: context.l10n.topupAccountNo,
            value: Text(pay.accountDisplay, style: AppText.num(18).copyWith(letterSpacing: .5)),
            trailing: copyBtn(pay.accountNo, context.l10n.topupAccountNoCopied(pay.accountMasked)),
          ),
          row(
            label: context.l10n.topupAccountHolder,
            value: Text(pay.holder, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            trailing: const Icon(Symbols.verified_rounded, fill: 1, color: AppColors.court600),
          ),
          row(
            label: context.l10n.topupAmount,
            value: Text(fmtMoney(pay.amount), style: AppText.num(17)),
            trailing: copyBtn('${pay.amount}', context.l10n.topupAmountCopied),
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
                      if (codeHead.isNotEmpty) TextSpan(text: '$codeHead '),
                      TextSpan(
                        text: codeTail,
                        style: const TextStyle(color: AppColors.court600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            trailing: copyBtn(pay.code, context.l10n.topupNoteCopied(pay.code), ink: true),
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
                          text: codeTail,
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
