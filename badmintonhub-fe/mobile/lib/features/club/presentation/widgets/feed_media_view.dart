// Photos of a post: 1 (natural ratio, clamped 4:5…16:9), 2 side by side, 3+ as a 2×2 grid with "+N". Tap → full-screen
// viewer (swipe, pinch to zoom). URLs are signed and absolute (`small_url` in the grid, `url` in the viewer).
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';

class FeedImageGrid extends StatelessWidget {
  const FeedImageGrid({super.key, required this.images, this.processing = false});
  final List<MediaDto> images;
  final bool processing;

  void _open(BuildContext context, int i) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) => _Viewer(images: images, initial: i),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );

  Widget _tile(BuildContext context, int i, {String? more}) {
    final m = images[i];
    return Semantics(
      button: true,
      image: true,
      label: context.l10n.clubWidgetsPhoto,
      child: GestureDetector(
        key: Key('feed_image_$i'),
        onTap: () => _open(context, i),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.ink100),
            if (m.displayUrl != null)
              Image.network(
                m.displayUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Symbols.broken_image_rounded, color: AppColors.muted),
              ),
            if (!m.ready)
              Container(
                color: AppColors.ink900.withValues(alpha: .35),
                alignment: Alignment.center,
                child: const Icon(Symbols.hourglass_top_rounded, color: Colors.white),
              ),
            if (more != null)
              Container(
                color: AppColors.ink900.withValues(alpha: .55),
                alignment: Alignment.center,
                child: Text(more, style: AppText.num(22, color: Colors.white)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    const gap = 4.0;
    Widget body;
    if (images.length == 1) {
      final m = images.first;
      final r = (m.width != null && m.height != null && m.height! > 0) ? (m.width! / m.height!).clamp(.8, 16 / 9) : 4 / 3;
      body = AspectRatio(aspectRatio: r.toDouble(), child: _tile(context, 0));
    } else if (images.length == 2) {
      body = AspectRatio(
        aspectRatio: 2,
        child: Row(
          children: [
            Expanded(child: _tile(context, 0)),
            const SizedBox(width: gap),
            Expanded(child: _tile(context, 1)),
          ],
        ),
      );
    } else {
      final extra = images.length - 4;
      Widget cell(int i) => i < images.length ? _tile(context, i, more: i == 3 && extra > 0 ? '+$extra' : null) : const ColoredBox(color: AppColors.ink100);
      body = AspectRatio(
        aspectRatio: 1,
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: cell(0)),
                  const SizedBox(width: gap),
                  Expanded(child: cell(1)),
                ],
              ),
            ),
            const SizedBox(height: gap),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: cell(2)),
                  const SizedBox(width: gap),
                  Expanded(child: cell(3)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(18), child: body);
  }
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.images, required this.initial});
  final List<MediaDto> images;
  final int initial;
  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        PageView.builder(
          controller: _pages,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) {
            final url = widget.images[i].url ?? widget.images[i].displayUrl;
            return InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: url == null
                    ? const SizedBox.shrink()
                    : Image.network(
                        url,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(Symbols.broken_image_rounded, color: Colors.white54),
                      ),
              ),
            );
          },
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                RallyIconButton(
                  icon: Symbols.close_rounded,
                  tooltip: context.l10n.commonClose,
                  color: Colors.white,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                if (widget.images.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('${_i + 1}/${widget.images.length}', style: AppText.num(14, color: Colors.white)),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
