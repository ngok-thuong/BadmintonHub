// Post-create photos: dashed drop zone (Chọn ảnh · Video sắp có) → 3-up grid of picked photos, each with its own upload
// progress (POST /media/uploads → PUT → complete), ready tick, failed state (tap = retry) and remove.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';

/// One picked photo and where its upload is.
class ComposerPhoto {
  ComposerPhoto(this.image) : bytes = Uint8List.fromList(image.bytes);
  final PickedImage image;
  final Uint8List bytes;
  double progress = 0;
  MediaDto? media;
  Object? error;

  bool get done => media != null;
  bool get failed => error != null;
  bool get uploading => !done && !failed;
}

class FeedPhotoZone extends StatefulWidget {
  const FeedPhotoZone({super.key, required this.photos, required this.onPick, required this.onRemove, required this.onRetry, required this.onVideo});
  final List<ComposerPhoto> photos;
  final VoidCallback onPick, onVideo;
  final ValueChanged<ComposerPhoto> onRemove, onRetry;
  @override
  State<FeedPhotoZone> createState() => _FeedPhotoZoneState();
}

class _FeedPhotoZoneState extends State<FeedPhotoZone> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: 250.ms,
    switchInCurve: AppMotion.easeOut,
    transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
    child: widget.photos.isEmpty ? _drop() : _grid(),
  );

  /// `.drop` — 2px dashed ink-300, radius 20, faint court diagonal stripes; hover = court border + court-50.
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
            const IconTile(icon: Symbols.photo_library_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 40, filled: true),
            const SizedBox(height: 8),
            Text(
              context.l10n.feedAddPhotosTitle,
              style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            Text(context.l10n.feedPhotoLimits, style: AppText.small, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                RallyButton(
                  key: const Key('composer_pick_photos'),
                  label: context.l10n.feedPickPhotos,
                  icon: Symbols.image_rounded,
                  size: ButtonSize.sm,
                  onPressed: widget.onPick,
                ),
                Opacity(
                  opacity: .55,
                  child: RallyButton(
                    key: const Key('composer_video_soon'),
                    label: context.l10n.feedVideoSoon,
                    icon: Symbols.videocam_rounded,
                    size: ButtonSize.sm,
                    variant: ButtonVariant.ghost,
                    onPressed: widget.onVideo,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _grid() => LayoutBuilder(
    key: const ValueKey('grid'),
    builder: (context, c) {
      const gap = 8.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (i, p) in widget.photos.indexed)
            SizedBox(
              key: ValueKey(p),
              width: w,
              height: w,
              child: _tile(context, i, p),
            ).animate().fadeIn(duration: 250.ms).scaleXY(begin: .92, end: 1, duration: 450.ms, curve: AppMotion.spring),
          if (widget.photos.length < feedMaxImages)
            SizedBox(
              width: w,
              height: w,
              child: Semantics(
                button: true,
                label: context.l10n.feedPhotoAdd,
                child: GestureDetector(
                  key: const Key('composer_add_photo'),
                  onTap: widget.onPick,
                  child: CustomPaint(
                    painter: const _DropPainter(hover: false),
                    child: const Center(child: Icon(Symbols.add_photo_alternate_rounded, color: AppColors.court600, size: 28)),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _tile(BuildContext context, int i, ComposerPhoto p) => ClipRRect(
    key: Key('composer_photo_$i'),
    borderRadius: BorderRadius.circular(14),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          p.bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const ColoredBox(
            color: AppColors.ink100,
            child: Icon(Symbols.image_rounded, color: AppColors.muted),
          ),
        ),
        if (p.uploading)
          Container(
            color: AppColors.ink900.withValues(alpha: .35),
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.all(8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 6,
                color: Colors.white.withValues(alpha: .3),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: p.progress.clamp(.04, 1),
                  child: Container(color: AppColors.lime400),
                ),
              ),
            ),
          ),
        if (p.failed)
          GestureDetector(
            key: Key('composer_photo_retry_$i'),
            onTap: () => widget.onRetry(p),
            child: Container(
              color: AppColors.coral600.withValues(alpha: .7),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(6),
              child: Text(
                context.l10n.feedPhotoFailed,
                textAlign: TextAlign.center,
                style: AppText.smallStrong.copyWith(color: Colors.white, fontSize: 11),
              ),
            ),
          ),
        if (p.done) const Positioned(left: 6, bottom: 6, child: Icon(Symbols.check_circle_rounded, fill: 1, color: AppColors.lime400, size: 22)),
        Positioned(
          right: 0,
          top: 0,
          child: Semantics(
            button: true,
            label: context.l10n.feedPhotoRemove,
            child: GestureDetector(
              key: Key('composer_photo_remove_$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onRemove(p),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: AppColors.ink900.withValues(alpha: .6), shape: BoxShape.circle),
                    child: const Icon(Symbols.close_rounded, size: 16, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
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
