// Video moment frame: court-blue → ink gradient, perspective court scene, shuttle arc.
// Tap play → progress bar runs for [seconds], big countdown top-right, shuttle flies; tap the frame to stop.
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

class FeedVideoFrame extends StatefulWidget {
  const FeedVideoFrame({super.key, required this.seconds, required this.caption, this.onFinished});
  final int seconds;
  final String caption;
  final VoidCallback? onFinished;
  @override
  State<FeedVideoFrame> createState() => _FeedVideoFrameState();
}

class _FeedVideoFrameState extends State<FeedVideoFrame> with TickerProviderStateMixin {
  late final AnimationController _play = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds))..addStatusListener(_onStatus);
  late final AnimationController _shuttle = AnimationController(vsync: this, duration: 1500.ms);
  bool _playing = false;

  void _onStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    widget.onFinished?.call();
    Future.delayed(400.ms, () {
      if (mounted) _stop();
    });
  }

  void _start() {
    setState(() => _playing = true);
    _play.forward(from: 0);
    _shuttle.repeat();
  }

  void _stop() {
    setState(() => _playing = false);
    _play.reset();
    _shuttle.reset();
  }

  @override
  void dispose() {
    _play.dispose();
    _shuttle.dispose();
    super.dispose();
  }

  String _clock(double k) => '0:${(widget.seconds * k).floor().toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _playing ? _stop : null,
      child: AspectRatio(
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
            child: AnimatedBuilder(
              animation: Listenable.merge([_play, _shuttle]),
              builder: (context, _) {
                final k = _play.value;
                final remain = (widget.seconds * (1 - k)).ceil();
                return Stack(fit: StackFit.expand, children: [
                  CustomPaint(painter: _ScenePainter(shuttle: _playing ? const Cubic(.3, .1, .3, 1).transform(_shuttle.value) : 0)),
                  Positioned(left: 12, top: 12, child: RallyChip(label: widget.caption, icon: Symbols.sports_tennis_rounded, tone: ChipTone.glass)),
                  Positioned(
                    left: 12,
                    bottom: 24,
                    child: Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: Text(_playing ? _clock(k) : _clock(1), style: AppText.num(11.5, color: Colors.white)),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: AnimatedOpacity(
                      opacity: _playing ? 1 : 0,
                      duration: 300.ms,
                      child: AnimatedScale(
                        scale: _playing ? 1 : .6,
                        duration: AppMotion.base,
                        curve: AppMotion.spring,
                        child: Text('${remain}s', style: AppText.num(30, color: Colors.white, height: 1).copyWith(shadows: const [Shadow(color: Color(0x80000000), blurRadius: 18, offset: Offset(0, 4))])),
                      ),
                    ),
                  ),
                  Center(
                    child: IgnorePointer(
                      ignoring: _playing,
                      child: AnimatedOpacity(
                        opacity: _playing ? 0 : 1,
                        duration: 300.ms,
                        child: AnimatedScale(scale: _playing ? .6 : 1, duration: 300.ms, curve: AppMotion.spring, child: _PlayButton(onTap: _start)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        height: 4,
                        color: Colors.white.withValues(alpha: .22),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(widthFactor: k, child: Container(color: AppColors.lime400)),
                      ),
                    ),
                  ),
                ]);
              },
            ),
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
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.lime400.withValues(alpha: .55), width: 2)),
              ).animate(onPlay: (c) => c.repeat()).scaleXY(begin: .85, end: 1.35, duration: 2.seconds).fadeOut(duration: 2.seconds),
              ClipOval(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .3))),
                    child: const Icon(Symbols.play_arrow_rounded, fill: 1, size: 34, color: Colors.white),
                  ),
                ),
              ),
            ]),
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
    canvas.drawPath(
      floor,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 96), const Offset(0, 212), [const Color(0x000E8C6B), const Color(0x8C0E8C6B)]),
    );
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
