// Offline — mirrors prototype/pages/system/offline.html.
// Sticky offline banner, pulsing shuttle illustration, pending-sync sheet, "Thử lại" → simulated reconnect
// (banner/illustration turn green, toast, then back). Other errors (404 / 500) with copyable code.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../data/offline_mock.dart';
import 'widgets/offline_widgets.dart';

const _okBg = Color(0xFFE9FBEF);
const _okFg = Color(0xFF15803D);
const _okMid = Color(0xFF22C55E);

enum _Net { offline, checking, online }

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});

  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  _Net _net = _Net.offline;

  Future<void> _retry() async {
    if (_net != _Net.offline) return;
    setState(() => _net = _Net.checking);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    setState(() => _net = _Net.online);
    showRallyToast(context, 'Đã kết nối lại', icon: Symbols.wifi_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go('/home');
  }

  void _openPending(List<PendingChange> items) => showRallySheet<void>(
        context,
        title: '${items.length} thay đổi chờ đồng bộ',
        subtitle: 'Đã lưu an toàn trên máy, sẽ tự gửi lên khi có mạng.',
        child: Column(children: [
          for (var i = 0; i < items.length; i++)
            RallyListRow(
              divider: i > 0,
              leading: IconTile(icon: items[i].icon, bg: items[i].bg, fg: items[i].fg),
              title: items[i].mono == null ? items[i].title : '${items[i].title}${items[i].mono}',
              subtitle: items[i].sub,
              trailing: const RallyChip(label: 'Chờ', tone: ChipTone.gold),
            ),
          const SizedBox(height: 12),
          Builder(builder: (ctx) => RallyButton(label: 'Đóng', variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(ctx).pop())),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingChangesProvider);
    final ok = _net == _Net.online;
    final sections = <Widget>[
      _hero(ok, pending),
      Column(children: [
        RallyButton(
          label: switch (_net) { _Net.offline => 'Thử lại kết nối', _Net.checking => 'Đang kiểm tra mạng…', _Net.online => 'Đã kết nối' },
          icon: ok ? Symbols.check_circle_rounded : Symbols.refresh_rounded,
          size: ButtonSize.lg,
          expand: true,
          onPressed: _net == _Net.offline ? _retry : (ok ? () {} : null),
          loading: _net == _Net.checking,
        ),
        const SizedBox(height: 10),
        WhiteCardButton(
          label: 'Tiếp tục ghi điểm offline',
          icon: Symbols.scoreboard_rounded,
          iconColor: AppColors.lime600,
          expand: true,
          trailing: const RallyChip(label: 'TỰ LƯU', tone: ChipTone.limeSoft),
          onPressed: () => context.push('/matches/tonight-1/live'),
        ),
      ]),
      _otherErrors(context),
    ];
    return RallyPage(
      appBar: const RallyAppBar(kicker: 'Hệ thống', title: 'Mất kết nối', showBack: true),
      top: _Banner(ok: ok, pending: pending.length),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _hero(bool ok, List<PendingChange> pending) {
    final fg = ok ? _okFg : AppColors.coral600;
    final accent = ok ? _okMid : AppColors.coral500;
    final wave = ok ? _okMid : AppColors.coral500;
    Widget waveRing(int delay) => Container(
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: wave.withValues(alpha: .35), width: 2)),
        )
            .animate(delay: delay.ms, onPlay: (c) => c.repeat())
            .scaleXY(begin: .7, end: 1.25, duration: 2400.ms, curve: AppMotion.easeOut)
            .fadeOut(duration: 2400.ms, curve: AppMotion.easeOut);
    return Padding(
      padding: const EdgeInsets.only(top: 24), // banner sits in .app-main: 20px gap + pt-3 (RallyPage adds only 8 after `top`)
      child: Column(children: [
        SizedBox(
          width: 132,
          height: 132,
          child: Stack(children: [
            Positioned.fill(child: waveRing(0)),
            Positioned.fill(child: waveRing(800)),
            Positioned.fill(
              left: 14,
              top: 14,
              right: 14,
              bottom: 14,
              child: AnimatedContainer(
                duration: 400.ms,
                decoration: BoxDecoration(
                  color: ok ? _okBg : AppColors.coral100,
                  shape: BoxShape.circle,
                  border: Border.all(color: ok ? const Color(0xFFBBF0CD) : AppColors.coral200),
                  boxShadow: [BoxShadow(color: (ok ? _okMid : AppColors.coral600).withValues(alpha: .45), blurRadius: 30, spreadRadius: -14, offset: const Offset(0, 14))],
                ),
                child: Center(child: SizedBox(width: 62, height: 62, child: CustomPaint(painter: ShuttleGlyphPainter(color: fg, accent: accent)))),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: AnimatedContainer(
                duration: 400.ms,
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: ok ? _okMid : AppColors.coral500,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.paper, width: 3),
                ),
                child: Icon(ok ? Symbols.wifi_rounded : Symbols.wifi_off_rounded, size: 16, color: Colors.white),
              )
                  // @keyframes float 3s ease-in-out: translateY(-8px) rotate(2deg) at 50%.
                  .animate(onPlay: (c) => c.repeat())
                  .custom(
                    duration: 3.seconds,
                    builder: (_, v, child) {
                      final k = Curves.easeInOut.transform(v < .5 ? v * 2 : 2 - v * 2);
                      return Transform.translate(offset: Offset(0, -8 * k), child: Transform.rotate(angle: k * 2 * 3.14159265 / 180, child: child));
                    },
                  ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: AppMotion.base,
          transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.spring), child: c),
          child: ok
              ? const RallyChip(key: ValueKey('ok'), label: 'ĐÃ KẾT NỐI', icon: Symbols.wifi_rounded, tone: ChipTone.limeSoft)
              : const RallyChip(key: ValueKey('off'), label: 'MẤT KẾT NỐI MẠNG', icon: Symbols.signal_cellular_nodata_rounded, tone: ChipTone.coral),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: AppMotion.base,
          child: Text(ok ? 'Đã có mạng trở lại' : 'Không có kết nối Internet', key: ValueKey(ok), style: AppText.h1, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            'Kiểm tra Wi-Fi hoặc 4G. Điểm số trận đang ghi vẫn được lưu trên máy và sẽ đồng bộ khi có mạng.',
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: ok ? null : () => _openPending(pending),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(mainAxisSize: MainAxisSize.min, children: ok
                ? [
                    const Icon(Symbols.cloud_done_rounded, size: 16, color: AppColors.goldText),
                    const SizedBox(width: 4),
                    Text('Đã đồng bộ ${pending.length} thay đổi', style: AppText.smallStrong.copyWith(fontSize: 13, color: AppColors.goldText)),
                  ]
                : [
                    const LiveDot(color: AppColors.gold600, size: 6),
                    Text('${pending.length}', style: AppText.num(13, color: AppColors.goldText)),
                    Text(' thay đổi chờ đồng bộ', style: AppText.smallStrong.copyWith(fontSize: 13, color: AppColors.goldText)),
                    const Icon(Symbols.expand_more_rounded, size: 16, color: AppColors.goldText),
                  ]),
          ),
        ),
      ]),
    );
  }

  Widget _otherErrors(BuildContext context) => RallyCard(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              const Icon(Symbols.report_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(child: Text('Lỗi khác', style: AppText.section.copyWith(fontSize: 15))),
              const RallyChip(label: 'Hỗ trợ sự cố'),
            ]),
          ),
          _ErrRow(
            icon: Symbols.travel_explore_rounded,
            bg: AppColors.court100,
            fg: AppColors.court600,
            code: '404',
            tone: ChipTone.court,
            title: 'Không tìm thấy',
            body: Text('Buổi hoặc CLB đã bị xoá, hoặc mã mời đã hết hạn.', style: AppText.small),
            actions: [WhiteCardButton(label: 'Về Trang chủ', icon: Symbols.home_rounded, small: true, onPressed: () => context.go('/home'))],
          ),
          const SizedBox(height: 10),
          _ErrRow(
            icon: Symbols.warning_rounded,
            bg: AppColors.coral100,
            fg: AppColors.coral600,
            code: '500',
            tone: ChipTone.coral,
            title: 'Có lỗi xảy ra',
            body: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
              Text('Mã lỗi', style: AppText.small),
              const CopyCodeButton(code: OfflineMock.errorCode),
            ]),
            actions: [
              WhiteCardButton(
                label: 'Báo lỗi',
                icon: Symbols.flag_rounded,
                iconColor: AppColors.coral500,
                small: true,
                onPressed: () => showRallyToast(context, 'Đã gửi báo lỗi ${OfflineMock.errorCode} cho đội SmashClub', icon: Symbols.flag_rounded),
              ),
              WhiteCardButton(
                label: 'Thử lại',
                icon: Symbols.refresh_rounded,
                small: true,
                onPressed: () => showRallyToast(context, 'Máy chủ vẫn đang bận, thử lại sau ít phút', icon: Symbols.hourglass_top_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => context.push('/states'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Xem toàn bộ mẫu trạng thái', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                const Icon(Symbols.chevron_right_rounded, size: 16, color: AppColors.court600),
              ]),
            ),
          ),
        ]),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.ok, required this.pending});
  final bool ok;
  final int pending;
  @override
  Widget build(BuildContext context) {
    final fg = ok ? _okFg : AppColors.coral600;
    return AnimatedContainer(
      duration: 400.ms,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      color: ok ? _okBg : AppColors.coral100,
      child: Row(children: [
        LiveDot(color: fg, size: 7),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 20 / 12.5, color: fg), children: [
              TextSpan(text: ok ? 'Đã kết nối lại' : 'Đang ngoại tuyến', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ok ? ' · đang đồng bộ $pending thay đổi' : ' · dữ liệu sẽ đồng bộ khi có mạng'),
            ]),
          ),
        ),
        Icon(ok ? Symbols.wifi_rounded : Symbols.wifi_off_rounded, size: 18, color: fg),
      ]),
    );
  }
}

class _ErrRow extends StatelessWidget {
  const _ErrRow({required this.icon, required this.bg, required this.fg, required this.code, required this.tone, required this.title, required this.body, required this.actions});
  final IconData icon;
  final Color bg, fg;
  final String code;
  final ChipTone tone;
  final String title;
  final Widget body;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon: icon, bg: bg, fg: fg, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  RallyChip(label: code, tone: tone),
                  const SizedBox(width: 6),
                  Flexible(child: Text(title, style: AppText.label)),
                ]),
                const SizedBox(height: 4),
                body,
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), actions[i]],
          ]),
        ]),
      );
}
