// Post-create media zone: drop zone → simulated upload (progress, MB, speed, huỷ) → ready preview.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

enum _Stage { empty, uploading, ready }

class FeedMediaZone extends StatefulWidget {
  const FeedMediaZone({super.key, this.autoStart = false});
  final bool autoStart;
  @override
  State<FeedMediaZone> createState() => _FeedMediaZoneState();
}

class _FeedMediaZoneState extends State<FeedMediaZone> with SingleTickerProviderStateMixin {
  static const _totalMb = 18.4;
  late final AnimationController _up = AnimationController(vsync: this, duration: 3200.ms)..addStatusListener(_onStatus);
  _Stage _stage = _Stage.empty;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) Future.delayed(600.ms, () => mounted ? _start() : null);
  }

  void _onStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    Future.delayed(450.ms, () {
      if (!mounted) return;
      setState(() => _stage = _Stage.ready);
      showRallyToast(context, 'Tải video xong · 0:09', icon: Symbols.movie_rounded);
    });
  }

  void _start() {
    setState(() => _stage = _Stage.uploading);
    _up.duration = MediaQuery.disableAnimationsOf(context) ? 300.ms : 3200.ms;
    _up.forward(from: 0);
  }

  void _cancel() {
    _up.stop();
    setState(() => _stage = _Stage.empty);
    showRallyToast(context, 'Đã huỷ tải lên', icon: Symbols.close_rounded);
  }

  @override
  void dispose() {
    _up.dispose();
    super.dispose();
  }

  String _vn(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: 300.ms,
        switchInCurve: AppMotion.easeOut,
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .97, end: 1.0).animate(a), child: c)),
        child: switch (_stage) {
          _Stage.empty => _drop(),
          _Stage.uploading => _uploading(),
          _Stage.ready => _ready(),
        },
      );

  Widget _drop() => Container(
        key: const ValueKey('drop'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.court50,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.court200, width: 1.5),
        ),
        child: Column(children: [
          const IconTile(icon: Symbols.video_library_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 48),
          const SizedBox(height: 8),
          Text('Thêm pha cầu của bạn', style: AppText.h3),
          Text('MP4, MOV · tối đa 200 MB · hoặc tối đa 10 ảnh', style: AppText.small, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            RallyButton(label: 'Chọn video', icon: Symbols.videocam_rounded, size: ButtonSize.sm, onPressed: _start),
            const SizedBox(width: 8),
            RallyButton(
              label: 'Ảnh',
              icon: Symbols.image_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.outline,
              onPressed: () => showRallyToast(context, 'Thư viện ảnh sẽ mở trên thiết bị thật', icon: Symbols.photo_library_rounded),
            ),
          ]),
        ]),
      );

  Widget _uploading() => RallyCard(
        key: const ValueKey('up'),
        tone: CardTone.flat,
        child: AnimatedBuilder(
          animation: _up,
          builder: (_, _) {
            final k = _up.value;
            final e = 1 - math.pow(1 - k, 1.6).toDouble();
            final speed = 3 + math.sin(k * 3200 / 300) * .6;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const IconTile(icon: Symbols.movie_rounded, bg: AppColors.court100, fg: AppColors.court600),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('smash_thanson_1811.mp4', style: AppText.label, overflow: TextOverflow.ellipsis),
                    Text('${_vn(_totalMb * e)} / 18,4 MB · ${k < 1 ? 'đang tải lên' : 'đang xử lý'}', style: AppText.small),
                  ]),
                ),
                Text('${(e * 100).round()}%', style: AppText.num(16, color: AppColors.court600)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 6,
                  color: AppColors.ink100,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(widthFactor: e, child: Container(color: AppColors.court600)),
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Text('${_vn(speed)} MB/s', style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted)),
                const Spacer(),
                TextButton(onPressed: k < 1 ? _cancel : null, child: Text('Huỷ', style: AppText.smallStrong.copyWith(color: AppColors.coral600))),
              ]),
            ]);
          },
        ),
      );

  Widget _ready() => Column(key: const ValueKey('ready'), children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [AppColors.court600, AppColors.ink800, AppColors.ink950], stops: [0, .55, 1]),
            ),
            child: Stack(children: [
              const Positioned.fill(child: CustomPaint(painter: CourtLinesPainter(color: Color(0x2EFFFFFF)))),
              const Positioned(left: 12, top: 12, child: RallyChip(label: 'Sẵn sàng', icon: Symbols.check_circle_rounded, tone: ChipTone.lime)),
              Positioned(
                right: 6,
                top: 6,
                child: RallyIconButton(icon: Symbols.close_rounded, color: Colors.white, tooltip: 'Gỡ video', onPressed: () => setState(() => _stage = _Stage.empty)),
              ),
              Positioned(left: 12, bottom: 12, child: RallyChip(label: '0:09 · 1080p', tone: ChipTone.glass)),
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .3))),
                  child: const Icon(Symbols.play_arrow_rounded, fill: 1, color: Colors.white, size: 30),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: RallyButton(
              label: 'Chọn ảnh bìa',
              icon: Symbols.image_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, 'Đã chọn khung hình 0:06 làm ảnh bìa', icon: Symbols.image_rounded),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: 'Cắt đoạn',
              icon: Symbols.content_cut_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, 'Cắt đoạn video sẽ có ở bản sau', icon: Symbols.content_cut_rounded),
            ),
          ),
        ]),
      ]);
}
