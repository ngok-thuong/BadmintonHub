// Nâng cấp CLB Pro — mirrors prototype/pages/billing/paywall.html (route /clubs/:id/upgrade).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/plans_mock.dart';

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  BillingCycle _cycle = BillingCycle.year;
  bool _pro = true;

  ClubSummary get _club => ref.read(myClubsProvider).firstWhere((c) => c.id == widget.id, orElse: () => Canon.smashers);

  String _legal(ProPlan p) => _pro
      ? 'Sau đó ${fmtMoney(p.price(_cycle))}/${_cycle == BillingCycle.year ? 'năm' : 'tháng'}, thanh toán qua Google Play. Huỷ bất cứ lúc nào.'
      : 'Gói Miễn phí giới hạn ${p.freeMemberLimit} thành viên.';

  Future<void> _cta(ProPlan p) async {
    if (!_pro) {
      showRallyToast(context, 'CLB vẫn ở gói Miễn phí (tối đa ${p.freeMemberLimit} thành viên)', icon: Symbols.info_rounded);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) context.go('/clubs/${widget.id}');
      return;
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _GooglePlaySheet(plan: p, cycle: _cycle, clubName: _club.name),
    );
    if (ok != true || !mounted) return;
    showConfetti(context);
    showRallyToast(context, 'Đã kích hoạt CLB Pro · dùng thử ${p.trialDays} ngày', icon: Symbols.workspace_premium_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) context.go('/clubs/smashers-q7');
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(proPlanProvider);
    final club = _club;
    final sections = <Widget>[
      _hero(p, club),
      RallySegmented<BillingCycle>(
        segments: const {BillingCycle.month: 'Theo tháng', BillingCycle.year: 'Theo năm · −2 tháng'},
        value: _cycle,
        onChanged: (v) => setState(() => _cycle = v),
      ),
      _plans(p),
      _comparison(),
      _testimonial(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'SmashClub Pro',
        title: 'Nâng cấp CLB',
        actions: [RallyIconButton(icon: Symbols.close_rounded, tooltip: 'Đóng', onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}'))],
      ),
      bottomBar: Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 8 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)], stops: const [0, .8, 1]),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RallyButton(
            label: _pro ? 'Dùng thử miễn phí ${p.trialDays} ngày' : 'Tiếp tục với gói Miễn phí',
            icon: Symbols.workspace_premium_rounded,
            size: ButtonSize.lg,
            expand: true,
            onPressed: () => _cta(p),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            child: Text(_legal(p), key: ValueKey('$_pro$_cycle'), textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 11)),
          ),
          TextButton(
            onPressed: () => showRallyToast(context, 'Không tìm thấy giao dịch trước đây trên tài khoản Google Play này', icon: Symbols.restore_rounded),
            child: Text('Khôi phục giao dịch', style: AppText.small.copyWith(fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
          ),
        ]),
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _hero(ProPlan p, ClubSummary club) {
    final over = club.members - p.freeMemberLimit;
    return RallyHeroCard(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: .1))),
            child: const Icon(Symbols.crown_rounded, fill: 1, size: 34, color: AppColors.gold400),
          ),
          Positioned(
            right: -6,
            bottom: -6,
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
              child: const Icon(Symbols.bolt_rounded, fill: 1, size: 15, color: AppColors.ink900),
            ),
          ),
        ]).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: -3, end: 3, duration: 2400.ms, curve: Curves.easeInOut),
        const SizedBox(height: 16),
        RallyChip(label: club.name.toUpperCase(), tone: ChipTone.glass, leading: const LiveDot(size: 5)),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(style: AppText.h2.copyWith(fontSize: 23, height: 28 / 23, color: Colors.white), children: const [
            TextSpan(text: 'Quản lý CLB chuyên nghiệp hơn với '),
            TextSpan(text: 'SmashClub Pro', style: TextStyle(color: AppColors.lime400)),
          ]),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withValues(alpha: .1))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Symbols.savings_rounded, size: 18, color: AppColors.lime400),
            const SizedBox(width: 6),
            Flexible(
              child: Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .85)), children: [
                TextSpan(text: '${club.members} thành viên · chỉ '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: p.perHead(_cycle, club.members).toDouble()),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutQuart,
                    builder: (_, v, _) => Text('~${fmtMoney(v)}', style: AppText.num(14, color: AppColors.lime400)),
                  ),
                ),
                const TextSpan(text: '/người/tháng'),
              ])),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        GlassPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Gói Miễn phí đang dùng', style: AppText.small.copyWith(color: Colors.white70))),
              Text.rich(TextSpan(style: AppText.num(12, color: Colors.white), children: [
                TextSpan(text: '${club.members}', style: const TextStyle(color: AppColors.coral500)),
                TextSpan(text: '/${p.freeMemberLimit} thành viên'),
              ])),
            ]),
            const SizedBox(height: 8),
            RallyProgressBar(value: 1, color: AppColors.coral500, track: Colors.white.withValues(alpha: .12)),
            const SizedBox(height: 6),
            Text('Đã vượt mức $over người: thành viên mới không thể vào CLB cho tới khi nâng cấp.', style: AppText.small.copyWith(fontSize: 11, color: Colors.white60)),
          ]),
        ),
      ]),
    );
  }

  Widget _plans(ProPlan p) {
    Widget shell({required bool active, required VoidCallback onTap, required Widget child}) => GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: active ? AppColors.court50 : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: active ? AppColors.court600 : AppColors.line, width: active ? 2 : 1.5),
              boxShadow: active ? AppShadows.card : null,
            ),
            child: child,
          ),
        );
    final year = _cycle == BillingCycle.year;
    return Column(children: [
      shell(
        active: _pro,
        onTap: () => setState(() => _pro = true),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const RallyChip(label: 'Khuyên dùng', icon: Symbols.local_fire_department_rounded, tone: ChipTone.stripe),
            const Spacer(),
            _radio(_pro),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Gói CLB Pro', style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                Text('Dùng thử ${p.trialDays} ngày miễn phí', style: AppText.small),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: p.price(_cycle).toDouble()),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutQuart,
                builder: (_, v, _) => Text(fmtMoney(v), style: AppText.num(24, height: 28 / 24, color: AppColors.court600)),
              ).animate(key: ValueKey(_cycle)).scaleXY(begin: 1.06, end: 1, duration: 350.ms, curve: AppMotion.spring),
              Text(year ? '/năm · ~${fmtMoney(p.yearlyPerMonth)}/tháng' : '/tháng · trả theo tháng', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
            ]),
          ]),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          for (final f in const [
            (Symbols.group_add_rounded, 'Không giới hạn thành viên', true),
            (Symbols.qr_code_2_rounded, 'Quỹ & VietQR tự đối soát, duyệt chi nhiều cấp', false),
            (Symbols.emoji_events_rounded, 'Giải nội bộ, nhật ký kiểm toán, xuất Excel/PDF', false),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(f.$1, size: 18, color: AppColors.court600),
                const SizedBox(width: 8),
                Expanded(child: Text(f.$2, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: f.$3 ? FontWeight.w700 : FontWeight.w400))),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      shell(
        active: !_pro,
        onTap: () => setState(() => _pro = false),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Text('Miễn phí', style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)), const SizedBox(width: 6), const RallyChip(label: 'Đang dùng')]),
              const SizedBox(height: 2),
              Text('Tối đa ${p.freeMemberLimit} thành viên · lịch, điểm danh, ghi điểm, BXH cơ bản', style: AppText.small),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtMoney(0), style: AppText.num(19)),
            Text('mãi mãi', style: AppText.small.copyWith(fontSize: 10.5)),
          ]),
        ]),
      ),
    ]);
  }

  Widget _radio(bool on) => AnimatedContainer(
        duration: AppMotion.fast,
        width: 24,
        height: 24,
        decoration: BoxDecoration(shape: BoxShape.circle, color: on ? AppColors.court600 : Colors.white, border: Border.all(color: on ? AppColors.court600 : AppColors.line, width: 2)),
        child: on ? const Icon(Symbols.check_rounded, size: 16, color: Colors.white) : null,
      );

  Widget _comparison() {
    Widget cell(String v, {required bool pro}) => switch (v) {
          '✓' => Icon(pro ? Symbols.check_circle_rounded : Symbols.check_rounded, fill: pro ? 1 : 0, size: 18, color: pro ? AppColors.court600 : AppColors.ink400),
          '✗' => const Icon(Symbols.close_rounded, size: 18, color: AppColors.ink300),
          _ => Text(v, textAlign: TextAlign.center, style: pro ? AppText.smallStrong.copyWith(color: AppColors.court600) : (int.tryParse(v) != null ? AppText.num(12, color: AppColors.muted) : AppText.small)),
        };
    Widget row(Widget a, Widget b, Widget c, {Color? bg, bool divider = true}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: bg, border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
          child: Row(children: [Expanded(flex: 5, child: a), Expanded(flex: 3, child: Center(child: b)), Expanded(flex: 3, child: Center(child: c))]),
        );
    final head = AppText.micro.copyWith(fontSize: 10, letterSpacing: .7);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title: 'So sánh chi tiết', icon: Symbols.table_chart_rounded),
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: RallyCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            row(Text('TÍNH NĂNG', style: head), Text('MIỄN PHÍ', style: head), Text('PRO', style: head.copyWith(color: AppColors.court600)), bg: AppColors.ink50, divider: false),
            for (final f in proComparison) row(Text(f.$1, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)), cell(f.$2, pro: false), cell(f.$3, pro: true)),
          ]),
        ),
      ),
    ]);
  }

  Widget _testimonial() => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Stack(clipBehavior: Clip.none, children: [
              const RallyAvatar(initials: 'MH', tint: 0),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: AppColors.court600, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: const Icon(Symbols.verified_rounded, size: 9, color: Colors.white),
                ),
              ),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Minh Hoàng', style: AppText.label.copyWith(fontSize: 13.5)),
                Text('Chủ nhiệm CLB Smashers Q7', style: AppText.small),
              ]),
            ),
            Row(children: [for (var i = 0; i < 5; i++) const Icon(Symbols.star_rounded, fill: 1, size: 15, color: AppColors.gold500)]),
          ]),
          const SizedBox(height: 12),
          Text(
            '“CLB vừa lên 24 người, vượt mốc 20. Với Pro, mình tự đối soát quỹ VietQR và mở giải nội bộ tháng 12 mà không còn ghi sổ tay cuối tháng.”',
            style: AppText.body.copyWith(fontSize: 13, fontStyle: FontStyle.italic, color: AppColors.ink700),
          ),
        ]),
      );
}

/// Simulated Google Play Billing sheet (light, Play-like). Pops `true` after "Đăng ký".
class _GooglePlaySheet extends StatefulWidget {
  const _GooglePlaySheet({required this.plan, required this.cycle, required this.clubName});
  final ProPlan plan;
  final BillingCycle cycle;
  final String clubName;
  @override
  State<_GooglePlaySheet> createState() => _GooglePlaySheetState();
}

class _GooglePlaySheetState extends State<_GooglePlaySheet> {
  bool _busy = false;

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.cycle == BillingCycle.year;
    final unit = year ? 'năm' : 'tháng';
    Widget row(String k, Widget v, {bool divider = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.line)) : null),
          child: Row(children: [Expanded(child: Text(k, style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted))), v]),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Symbols.play_arrow_rounded, fill: 1, size: 24, color: Color(0xFF00A0FF)),
          const SizedBox(width: 6),
          Text('Google Play', style: AppText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.ink700)),
          const Spacer(),
          const RallyChip(label: 'Mô phỏng'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Symbols.crown_rounded, fill: 1, color: AppColors.gold400),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SmashClub Pro · ${year ? 'Năm' : 'Tháng'}', style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
              Text('${widget.clubName} · SmashClub', style: AppText.small),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            row('Dùng thử miễn phí', Text('${widget.plan.trialDays} ngày · từ hôm nay', style: AppText.label), divider: false),
            row('Sau đó', Text('${fmtMoney(widget.plan.price(widget.cycle))}/$unit từ ${widget.plan.renewDate}', style: AppText.num(13))),
            row(
              'Thanh toán',
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Symbols.account_balance_wallet_rounded, size: 18, color: AppColors.court600),
                const SizedBox(width: 4),
                Text('Số dư Google Play', style: AppText.label),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text(
          'Bạn sẽ không bị tính phí nếu huỷ trước ${widget.plan.renewDate}. Quản lý trong Google Play › Thanh toán và gói thuê bao. Đây là màn mô phỏng trong prototype.',
          style: AppText.small.copyWith(fontSize: 11),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF01875F), shape: const StadiumBorder()),
            onPressed: _busy ? null : _subscribe,
            child: _busy
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                    const SizedBox(width: 8),
                    Text('Đang xử lý…', style: AppText.button.copyWith(color: Colors.white)),
                  ])
                : Text('Đăng ký', style: AppText.button.copyWith(color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}
