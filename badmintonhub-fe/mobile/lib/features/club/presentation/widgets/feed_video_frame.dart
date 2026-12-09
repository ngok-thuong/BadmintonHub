// Video post frame: the worker's thumbnail (or the court-blue → ink court scene while there is none), duration chip,
// "Đang xử lý video" while the transcode runs (only the author sees the post then). Play opens the HLS / MP4 stream.
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';

class FeedVideoFrame extends StatelessWidget {
  const FeedVideoFrame({super.key, required this.media, this.processing = false, this.caption});
  final MediaDto media;
  final bool processing;
  final String? caption;

  String get _clock {
    final s = ((media.durationMs ?? 0) / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _play() async {
    final url = media.hlsUrl ?? media.url;
    if (url == null) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final busy = processing || !media.ready;
    final thumb = media.thumbnailUrl;
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-.35, -1),
              end: Alignment(.35, 1),
              colors: [AppColors.court600, AppColors.ink800, AppColors.ink950],
              stops: [0, .55, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _ScenePainter(shuttle: 0)),
              if (thumb != null) Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              if (caption != null)
                Positioned(
                  left: 12,
                  top: 12,
                  right: 12,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: RallyChip(label: caption!, icon: Symbols.sports_tennis_rounded, tone: ChipTone.glass),
                  ),
                ),
              if (media.durationMs != null)
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text(_clock, style: AppText.num(11.5, color: Colors.white)),
                  ),
                ),
              Center(
                child: busy
                    ? RallyChip(
                        key: const Key('feed_video_processing'),
                        label: context.l10n.feedProcessingVideo,
                        icon: Symbols.progress_activity_rounded,
                        tone: ChipTone.glass,
                      )
                    : _PlayButton(onTap: _play),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.l10n.clubWidgetsPlayVideo,
    child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 80,
        height: 80,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.lime400.withValues(alpha: .55), width: 2),
              ),
            ).animate(onPlay: (c) => c.repeat()).scaleXY(begin: .85, end: 1.35, duration: 2.seconds).fadeOut(duration: 2.seconds),
            ClipOval(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .16),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: .3)),
                  ),
                  child: const Icon(Symbols.play_arrow_rounded, fill: 1, size: 34, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Perspective court + net + dashed shuttle arc (viewBox 340×212, "slice").
class _ScenePainter extends CustomPainter {
  _ScenePainter({required this.shuttle});
  final double shuttle; // 0..1 along the arc

  static final _arc = Path()
    ..moveTo(40, 150)
    ..cubicTo(120, 30, 210, 20, 300, 120);

  @override
  void paint(Canvas canvas, Size size) {
    const vw = 340.0, vh = 212.0;
    final s = (size.width / vw) > (size.height / vh) ? size.width / vw : size.height / vh;
    canvas.save();
    canvas.translate((size.width - vw * s) / 2, (size.height - vh * s) / 2);
    canvas.scale(s);

    final floor = Path()
      ..moveTo(70, 212)
      ..lineTo(270, 212)
      ..lineTo(222, 96)
      ..lineTo(118, 96)
      ..close();
    canvas.drawPath(floor, Paint()..shader = ui.Gradient.linear(const Offset(0, 96), const Offset(0, 212), [const Color(0x000E8C6B), const Color(0x8C0E8C6B)]));
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawPath(floor, line);
    canvas.drawLine(const Offset(170, 96), const Offset(170, 212), line);
    canvas.drawLine(const Offset(96, 150), const Offset(244, 150), line);
    canvas.drawLine(const Offset(84, 180), const Offset(256, 180), line);
    const net = Rect.fromLTWH(108, 74, 124, 24);
    canvas.drawRect(net, Paint()..color = Colors.white.withValues(alpha: .08));
    canvas.drawRect(net, line..color = Colors.white.withValues(alpha: .7));

    final metric = _arc.computeMetrics().first;
    final dash = Paint()
      ..color = AppColors.lime400.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (double d = 0; d < metric.length; d += 9) {
      canvas.drawPath(metric.extractPath(d, (d + 3).clamp(0, metric.length)), dash);
    }

    final tan = metric.getTangentForOffset(metric.length * shuttle)!;
    canvas.save();
    canvas.translate(tan.position.dx, tan.position.dy);
    canvas.rotate(-tan.angle);
    final feathers = Path()
      ..moveTo(-4, -2)
      ..lineTo(-16, -8)
      ..lineTo(-16, 8)
      ..lineTo(-4, 2)
      ..close();
    canvas.drawPath(feathers, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, 5, Paint()..color = AppColors.lime400);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.shuttle != shuttle;
}
