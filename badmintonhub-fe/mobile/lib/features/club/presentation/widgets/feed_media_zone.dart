// Post-create media zone: dashed drop zone → simulated upload (gradient bar + shimmer, MB, speed, huỷ) → ready preview (spring in).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import 'feed_parts.dart';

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
  bool _hover = false;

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
      showRallyToast(context, context.l10n.clubWidgetsVideoUploaded('0:09'), icon: Symbols.movie_rounded);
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
    showRallyToast(context, context.l10n.clubWidgetsUploadCancelled, icon: Symbols.close_rounded);
  }

  @override
  void dispose() {
    _up.dispose();
    super.dispose();
  }

  String _vn(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: 250.ms,
    switchInCurve: AppMotion.easeOut,
    transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
    child: switch (_stage) {
      _Stage.empty => _drop(),
      _Stage.uploading => _uploading(),
      _Stage.ready => _ready(),
    },
  );

  /// `.drop` — 2px dashed ink-300, radius 20, faint court diagonal stripes; hover/drag = court border + court-50.
  Widget _drop() => MouseRegion(
    key: const ValueKey('drop'),
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: CustomPaint(
      painter: _DropPainter(hover: _hover),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        child: Column(
          children: [
            const IconTile(icon: Symbols.video_library_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 40, filled: true),
            const SizedBox(height: 8),
            Text(context.l10n.clubWidgetsAddRally, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            Text(context.l10n.clubWidgetsMediaLimits, style: AppText.small, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RallyButton(label: context.l10n.clubWidgetsPickVideo, icon: Symbols.videocam_rounded, size: ButtonSize.sm, onPressed: _start),
                const SizedBox(width: 8),
                RallyButton(
                  label: context.l10n.clubWidgetsPhoto,
                  icon: Symbols.image_rounded,
                  size: ButtonSize.sm,
                  variant: ButtonVariant.ghost,
                  onPressed: () => showRallyToast(context, context.l10n.clubWidgetsPhotoLibraryNote, icon: Symbols.photo_library_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  /// `.uploading` — white, inset 1.5px line, radius 20; gradient bar with sweeping shimmer.
  Widget _uploading() => Container(
    key: const ValueKey('up'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.line, width: 1.5),
    ),
    child: AnimatedBuilder(
      animation: _up,
      builder: (_, _) {
        final k = _up.value;
        final e = 1 - math.pow(1 - k, 1.6).toDouble();
        final speed = 3 + math.sin(k * 3200 / 300) * .6;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconTile(icon: Symbols.movie_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('smash_thanson_1811.mp4', style: AppText.label, overflow: TextOverflow.ellipsis),
                      Text(
                        '${_vn(_totalMb * e)} / 18,4 MB · ${k < 1 ? context.l10n.clubWidgetsUploading : context.l10n.clubWidgetsProcessing}',
                        style: AppText.num(11.5, weight: FontWeight.w500, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Text('${(e * 100).round()}%', style: AppText.num(18, color: AppColors.court600)),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 8,
                color: const Color(0xFFE9ECF3),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: e,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.court600, AppColors.court400])),
                    ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1100.ms, color: Colors.white.withValues(alpha: .6)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('${_vn(speed)} MB/s', style: AppText.small.copyWith(fontSize: 11.5)),
                const Spacer(),
                GestureDetector(
                  onTap: k < 1 ? _cancel : null,
                  child: Text(context.l10n.commonCancel, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.coral600)),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _ready() => Column(
    key: const ValueKey('ready'),
    children: [
      AspectRatio(
        aspectRatio: 16 / 10,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [AppColors.court600, AppColors.ink800, AppColors.ink950], stops: [0, .55, 1]),
            ),
            child: Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _PreviewScene())),
                Positioned(
                  left: 12,
                  top: 12,
                  child: RallyChip(label: context.l10n.clubWidgetsReady, icon: Symbols.check_circle_rounded, tone: ChipTone.lime),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: FeedIconBtn(
                    icon: Symbols.close_rounded,
                    iconSize: 20,
                    color: Colors.white,
                    bg: AppColors.ink900.withValues(alpha: .55),
                    tooltip: context.l10n.clubWidgetsDeleteVideo,
                    onTap: () => setState(() => _stage = _Stage.empty),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text('0:09 · 1080p', style: AppText.num(11.5, color: Colors.white)),
                  ),
                ),
                Center(
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: .3)),
                        ),
                        child: const Icon(Symbols.play_arrow_rounded, fill: 1, color: Colors.white, size: 32),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .92, end: 1, duration: 600.ms, curve: AppMotion.spring),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: RallyButton(
              label: context.l10n.clubWidgetsPickCover,
              icon: Symbols.image_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, context.l10n.clubWidgetsCoverPicked('0:06'), icon: Symbols.image_rounded),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: context.l10n.clubWidgetsTrim,
              icon: Symbols.content_cut_rounded,
              size: ButtonSize.sm,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, context.l10n.clubWidgetsTrimComingSoon, icon: Symbols.content_cut_rounded),
            ),
          ),
        ],
      ),
    ],
  );
}

class _DropPainter extends CustomPainter {
  const _DropPainter({required this.hover});
  final bool hover;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20));
    canvas.save();
    canvas.clipRRect(r);
    if (hover) {
      canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.court50);
    } else {
      // repeating-linear-gradient(-45deg, rgba(30,91,255,.03) 0 10px, transparent 10px 20px)
      final stripe = Paint()
        ..color = const Color(0x081E5BFF)
        ..strokeWidth = 10;
      for (double d = -size.height; d < size.width + size.height; d += 20 * math.sqrt2) {
        canvas.drawLine(Offset(d + size.height, 0), Offset(d, size.height), stripe);
      }
    }
    canvas.restore();
    final border = Paint()
      ..color = hover ? AppColors.court600 : AppColors.ink300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(r.deflate(1));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), border);
      }
    }
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.hover != hover;
}

/// Ready-preview court (viewBox 340×212, slice): green floor, lines, net, dashed arc, shuttle at the end.
class _PreviewScene extends CustomPainter {
  const _PreviewScene();
  @override
  void paint(Canvas canvas, Size size) {
    const vw = 340.0, vh = 212.0;
    final s = math.max(size.width / vw, size.height / vh);
    canvas.translate((size.width - vw * s) / 2, (size.height - vh * s) / 2);
    canvas.scale(s);
    final floor = Path()
      ..moveTo(70, 212)
      ..lineTo(270, 212)
      ..lineTo(222, 96)
      ..lineTo(118, 96)
      ..close();
    canvas.drawPath(floor, Paint()..color = const Color(0x660E8C6B));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .5);
    canvas.drawPath(floor, line);
    line.color = Colors.white.withValues(alpha: .45);
    canvas.drawLine(const Offset(170, 96), const Offset(170, 212), line);
    canvas.drawLine(const Offset(96, 150), const Offset(244, 150), line);
    const net = Rect.fromLTWH(108, 74, 124, 24);
    canvas.drawRect(net, Paint()..color = Colors.white.withValues(alpha: .08));
    canvas.drawRect(net, line..color = Colors.white.withValues(alpha: .7));
    final arc = Path()
      ..moveTo(40, 150)
      ..cubicTo(120, 30, 210, 20, 300, 120);
    final dash = Paint()
      ..color = AppColors.lime400.withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in arc.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), dash);
      }
    }
    canvas.drawCircle(const Offset(300, 120), 5, Paint()..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
