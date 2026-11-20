// Gia hạn nợ 7 ngày — mirrors prototype/pages/wallet/debt-grace.html (route /clubs/:id/members/:mid/grace).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/fund_mock.dart';

class DebtGraceScreen extends ConsumerStatefulWidget {
  const DebtGraceScreen({super.key, required this.id, required this.mid});
  final String id;
  final String mid;

  @override
  ConsumerState<DebtGraceScreen> createState() => _DebtGraceScreenState();
}

class _DebtGraceScreenState extends ConsumerState<DebtGraceScreen> {
  bool _agree = false; // guarantee is NOT pre-ticked
  bool _sending = false;
  final _note = TextEditingController(text: 'Quốc Anh báo có việc gia đình, hẹn chuyển khoản trước 26/11.');
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _note.dispose();
    super.dispose();
  }

  String _remaining() {
    final ms = FundMock.graceDeadline.difference(DateTime.now());
    if (ms.isNegative || ms.inDays > 7) return 'còn 7 ngày';
    final h = (ms.inHours % 24).toString().padLeft(2, '0'), m = (ms.inMinutes % 60).toString().padLeft(2, '0');
    return 'còn ${ms.inDays} ngày $h:$m';
  }

  Future<void> _confirm(Player debtor) async {
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    showRallyToast(context, 'Đã gia hạn cho ${debtor.name} đến 23:59 · 26/11/2026', icon: Symbols.verified_user_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (mounted) context.go('/clubs/${widget.id}/members');
  }

  @override
  Widget build(BuildContext context) {
    final debtor = Canon.byId(widget.mid);
    final members = ref.watch(membersProvider);
    final chairman = members.firstWhere((p) => p.role == ClubRole.chairman);
    final items = ref.watch(debtItemsProvider);
    final total = debtor.debt > 0 ? debtor.debt : items.fold<int>(0, (s, e) => s + e.$2);
    final sections = <Widget>[
      _roleBar(chairman),
      _debtCard(debtor, items, total),
      _timeline(),
      _privileges(total),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [Expanded(child: Text('Lý do gia hạn', style: AppText.label)), Text('chỉ Ban chủ nhiệm thấy', style: AppText.small)]),
        ),
        TextField(controller: _note, minLines: 2, maxLines: 4, style: AppText.body),
      ]),
      _commit(chairman, debtor, total),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          const Icon(Symbols.history_edu_rounded, size: 15, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text('Thao tác được ghi vào nhật ký kiểm toán của CLB và gửi thông báo cho ${debtor.name}.', style: AppText.small)),
        ]),
      ),
    ];
    return RallyPage(
      appBar: const RallyAppBar(kicker: 'Công nợ thành viên', title: 'Gia hạn nợ 7 ngày', showBack: true),
      bottomBar: ActionBar(children: [
        RallyButton(label: 'Huỷ', variant: ButtonVariant.ghost, onPressed: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/members')),
        Expanded(
          child: RallyButton(
            label: 'Xác nhận gia hạn',
            icon: Symbols.shield_with_heart_rounded,
            size: ButtonSize.lg,
            loading: _sending,
            onPressed: _agree ? () => _confirm(debtor) : null,
          ).animate(key: ValueKey(_agree)).scaleXY(begin: _agree ? .94 : 1, end: 1, duration: 350.ms, curve: AppMotion.spring),
        ),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _roleBar(Player chairman) => RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          RallyAvatar(initials: chairman.initials, tint: chairman.tint, size: AvatarSize.sm),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Đang thao tác (bản demo)', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
              Text('${chairman.name} · ${chairman.role.label}', style: AppText.label.copyWith(fontSize: 13.5)),
            ]),
          ),
          const RallyChip(label: 'Người bảo lãnh', icon: Symbols.shield_person_rounded, tone: ChipTone.gold),
        ]),
      );

  Widget _debtCard(Player debtor, List<(String, int, bool)> items, int total) => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            RallyAvatar(initials: debtor.initials, tint: 2, size: AvatarSize.lg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(debtor.name, style: AppText.h3),
                Text('Thành viên từ 05/2024', style: AppText.small),
              ]),
            ),
            const RallyChip(label: 'Hạn chế quyền', icon: Symbols.lock_rounded, tone: ChipTone.coral),
          ]),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TỔNG NỢ HIỆN TẠI', style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
                CountUpText(value: total, money: true, style: AppText.money.copyWith(color: AppColors.coral600)),
              ]),
            ),
            RallyButton(
              label: 'Nhắc trả',
              icon: Symbols.notifications_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, 'Đã nhắc ${debtor.name} trả nợ qua thông báo trong app', icon: Symbols.send_rounded),
            ),
          ]),
          const SizedBox(height: 8),
          for (final (i, it) in items.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
              child: Row(children: [
                Icon(it.$3 ? Symbols.calendar_month_rounded : Symbols.sports_rounded, size: 18, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(child: Text(it.$1, style: AppText.label.copyWith(fontWeight: FontWeight.w600))),
                it.$3 ? const RallyChip(label: 'Quá hạn', tone: ChipTone.coral) : const RallyChip(label: 'Chưa trả'),
                SizedBox(width: 92, child: Text(fmtMoney(it.$2), textAlign: TextAlign.right, style: AppText.num(13))),
              ]),
            ),
        ]),
      );

  Widget _timeline() {
    final white60 = Colors.white.withValues(alpha: .6);
    return RallyHeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const RallyChip(label: 'ÂN HẠN 7 NGÀY', icon: Symbols.hourglass_top_rounded, tone: ChipTone.stripe),
          const Spacer(),
          RallyChip(label: _remaining(), icon: Symbols.schedule_rounded, tone: ChipTone.glass),
        ]),
        const SizedBox(height: 16),
        const _GraceDays(),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: GlassPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bắt đầu', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: .55))),
                Text('Hôm nay · 19/11', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: Colors.white)),
                Text('Thứ Năm, khi bạn xác nhận', style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gold400.withValues(alpha: .35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hạn chót', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.gold400)),
                Text('23:59 · 26/11/2026', style: AppText.num(14, color: Colors.white)),
                Text('Thứ Năm tuần sau', style: AppText.small.copyWith(fontSize: 11.5, color: white60)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _privileges(int total) {
    Widget row(IconData ic, bool open, String t, String s, {bool divider = true}) => RallyListRow(
          divider: divider,
          leading: IconTile(icon: ic, bg: open ? AppColors.lime100 : AppColors.coral100, fg: open ? AppColors.limeText : AppColors.coral600),
          title: t,
          subtitle: s,
          trailing: RallyChip(label: open ? 'Mở' : 'Khoá', tone: open ? ChipTone.limeSoft : ChipTone.coral),
        );
    return RallyCard(
      child: Column(children: [
        const SectionHeader(title: 'Quyền trong thời gian ân hạn', icon: Symbols.rule_rounded),
        row(Symbols.event_available_rounded, true, 'Đăng ký buổi giao lưu', 'Tối đa 2 buổi/tuần. Phí buổi mới tính riêng, không nằm trong bảo lãnh.', divider: false),
        row(Symbols.forum_rounded, true, 'Bảng tin CLB', 'Đăng bài, bình luận, tìm kèo.'),
        row(Symbols.emoji_events_rounded, false, 'Đăng ký giải nội bộ tháng 12', 'Mở lại khi đã trả đủ ${fmtMoney(total)}.'),
      ]),
    );
  }

  Widget _commit(Player chairman, Player debtor, int total) => AnimatedContainer(
        duration: AppMotion.fast,
        decoration: BoxDecoration(
          color: _agree ? AppColors.court50 : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: _agree ? AppColors.court600 : Colors.transparent, width: 1.5),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.card),
            onTap: () => setState(() => _agree = !_agree),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _agree,
                    onChanged: (v) => setState(() => _agree = v ?? false),
                    activeColor: AppColors.court600,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                    side: const BorderSide(color: AppColors.ink300, width: 1.5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tôi, ${chairman.name} (${chairman.role.label}), bảo lãnh khoản nợ ${fmtMoney(total)}', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text.rich(TextSpan(style: AppText.small.copyWith(height: 1.5), children: [
                      const TextSpan(text: 'Nếu đến '),
                      TextSpan(text: '23:59 ngày 26/11/2026', style: AppText.smallStrong),
                      TextSpan(text: ' ${debtor.name} chưa trả đủ, tôi sẽ tự chuyển ${fmtMoney(total)} vào tài khoản CLB (VietinBank '),
                      TextSpan(text: '•••• 8012', style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w500)),
                      const TextSpan(text: '). Khoản này sau đó ghi là Quốc Anh nợ tôi. App không tự trừ tiền của ai.'),
                    ])),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// 8 day nodes (19/11 → 26/11) on a rail; the lime fill and the dots light up one by one.
class _GraceDays extends StatelessWidget {
  const _GraceDays();
  static const _wd = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    const total = 300 + 7 * 170 + 400;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: total),
      builder: (_, t, _) {
        final ms = t * total;
        return LayoutBuilder(builder: (_, c) {
          final step = (c.maxWidth - 28) / 7;
          final fill = ((ms - 300) / (7 * 170)).clamp(0.0, 1.0);
          return SizedBox(
            height: 58,
            child: Stack(children: [
              Positioned(left: 14, right: 14, top: 9, child: Container(height: 3, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)))),
              Positioned(left: 14, top: 9, child: Container(width: (c.maxWidth - 28) * fill, height: 3, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(99)))),
              for (var i = 0; i < 8; i++)
                Positioned(
                  left: 14 + i * step - 14,
                  top: 0,
                  width: 28,
                  child: Builder(builder: (_) {
                    final d = DateTime(2026, 11, 19 + i);
                    final on = ms >= 300 + i * 170;
                    final last = i == 7;
                    final color = last ? AppColors.gold400 : AppColors.lime400;
                    return Column(children: [
                      AnimatedScale(
                        duration: const Duration(milliseconds: 400),
                        curve: AppMotion.spring,
                        scale: on ? 1 : .6,
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          width: i == 0 || last ? 21 : 15,
                          height: i == 0 || last ? 21 : 15,
                          margin: EdgeInsets.only(top: i == 0 || last ? 0 : 3, bottom: i == 0 || last ? 0 : 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: on ? color : AppColors.ink700,
                            border: Border.all(color: AppColors.ink900, width: 3),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(i == 0 ? 'Nay' : _wd[d.weekday - 1], style: AppText.small.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: on ? Colors.white70 : Colors.white38)),
                      Text('${d.day}', style: AppText.num(12, color: on ? (last ? AppColors.gold400 : Colors.white) : Colors.white38)),
                    ]);
                  }),
                ),
            ]),
          );
        });
      },
    );
  }
}
