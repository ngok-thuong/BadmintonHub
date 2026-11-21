// Chuỗi hash nhật ký, phối cảnh 3D nhẹ (rotateX + rotateZ). Mỗi khối có trạng thái kiểm tra / đã khớp.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/admin_mock.dart';

enum BlockCheck { idle, checking, ok }

class AdminHashChain extends StatelessWidget {
  const AdminHashChain({super.key, required this.blocks, required this.states});
  final List<HashBlock> blocks;

  /// One state per non-pending block (same order).
  final List<BlockCheck> states;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var k = 0;
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (i > 0) children.add(_Link(index: i, dashed: b.pendingNext));
      final st = b.pendingNext ? BlockCheck.idle : states[k++];
      children.add(
        Expanded(
          child: _Block(
            block: b,
            state: st,
          ).animate(delay: (150 * i).ms).fadeIn(duration: 700.ms, curve: AppMotion.easeOut).slideY(begin: -.18, end: 0, curve: AppMotion.easeOut).scaleXY(begin: 1.08, end: 1),
        ),
      );
    }
    // `.chain-stage { perspective: 900px; perspective-origin: 50% 0 }` + `.chain { rotateX(28deg) rotateZ(-6deg) }` about its own centre
    // (chain height = 22 + 92 + 30 = 144 → centre 72px below the perspective origin). Stage bleeds 6px each side.
    const half = 72.0;
    return LayoutBuilder(
      builder: (_, c) => SizedBox(
        height: 144,
        child: OverflowBox(
          minWidth: c.maxWidth + 12,
          maxWidth: c.maxWidth + 12,
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 1 / 900)
              ..translateByDouble(0, half, 0, 1)
              ..rotateX(28 * math.pi / 180)
              ..rotateZ(-6 * math.pi / 180)
              ..translateByDouble(0, -half, 0, 1),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 22, 6, 30),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.index, required this.dashed});
  final int index;
  final bool dashed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 18,
    height: 3,
    child:
        (dashed
                ? const CustomPaint(painter: _DashPainter())
                : Container(
                    decoration: BoxDecoration(
                      color: AppColors.lime400,
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: const [BoxShadow(color: Color(0xB3D4FF3A), blurRadius: 10)],
                    ),
                  ))
            .animate(delay: (450 + index * 350).ms)
            .scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 600.ms, curve: AppMotion.easeOut),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .4);
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 3, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Block extends StatelessWidget {
  const _Block({required this.block, required this.state});
  final HashBlock block;
  final BlockCheck state;

  @override
  Widget build(BuildContext context) {
    final cur = block.current;
    final next = block.pendingNext;
    final lift = state == BlockCheck.checking ? -10.0 : (cur ? -6.0 : 0.0);
    final fg = cur ? AppColors.ink900 : (next ? Colors.white.withValues(alpha: .4) : Colors.white);
    final sub = cur ? AppColors.ink900.withValues(alpha: .6) : Colors.white.withValues(alpha: next ? .35 : .55);
    final body = AnimatedContainer(
      duration: 500.ms,
      curve: AppMotion.spring,
      height: 92,
      transform: Matrix4.translationValues(0, lift, 0),
      padding: const EdgeInsets.fromLTRB(8, 9, 6, 8),
      decoration: BoxDecoration(
        gradient: next
            ? null
            : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cur ? const [Color(0xFFE6FF7A), AppColors.lime400] : const [AppColors.ink700, AppColors.ink800]),
        color: next ? Colors.white.withValues(alpha: .03) : null,
        borderRadius: BorderRadius.circular(14),
        border: next ? Border.all(color: Colors.white.withValues(alpha: .22), width: 1.5) : null,
        boxShadow: next
            ? null
            : [
                BoxShadow(color: cur ? const Color(0xFF8DB300) : AppColors.ink950, offset: const Offset(0, 7)),
                BoxShadow(
                  color: cur ? AppColors.lime400.withValues(alpha: .55) : Colors.black.withValues(alpha: .7),
                  blurRadius: cur ? 40 : 26,
                  spreadRadius: cur ? -8 : -10,
                  offset: Offset(0, cur ? 18 : 20),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(block.id, style: AppText.num(11.5, color: fg), maxLines: 1),
          const SizedBox(height: 4),
          Text(
            block.hash,
            style: AppText.num(9.5, weight: FontWeight.w500, color: sub, height: 12 / 9.5),
          ),
          const Spacer(),
          Text(
            block.label.toUpperCase(),
            style: AppText.micro.copyWith(fontSize: 9, color: cur ? AppColors.ink900.withValues(alpha: .6) : Colors.white.withValues(alpha: .45)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        body,
        if (state == BlockCheck.checking)
          Positioned(
            left: -3,
            right: -3,
            top: -13,
            height: 98,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.lime400, width: 2),
                ),
              ).animate(onPlay: (c) => c.repeat()).scaleXY(begin: 1, end: 1.12, duration: 700.ms, curve: Curves.easeOut).fadeOut(duration: 700.ms),
            ),
          ),
        Positioned(
          top: -9 + lift,
          right: -7,
          child: AnimatedScale(
            scale: state == BlockCheck.ok ? 1 : 0,
            duration: 450.ms,
            curve: AppMotion.spring,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink900, width: 3),
              ),
              child: const Icon(Symbols.check_rounded, size: 13, weight: 700, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
