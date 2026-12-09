// Real booking grid (F07 UC-07-03): courts × 30-minute cells from GET /venues/{id}/availability. Same look as the
// prototype timeline: peak cells gold, booked hatched, club fixed hold = court-blue span with the club name,
// my own live hold = lime outline, past = faded, selection = ink cell with a lime core.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/booking_models.dart';
import '../../domain/slot_selection.dart';

class BookingGrid extends StatefulWidget {
  const BookingGrid({super.key, required this.day, required this.sel, required this.onTap});
  final AvailabilityDay day;
  final SlotPick? sel;
  final void Function(int court, int slot) onTap;

  @override
  State<BookingGrid> createState() => _BookingGridState();
}

class _BookingGridState extends State<BookingGrid> {
  static const _cellW = 42.0, _gap = 4.0, _rowH = 40.0, _headH = 22.0, _labelW = 58.0;
  late ScrollController _scroll = ScrollController(initialScrollOffset: _initialOffset(widget.day));

  /// Start the strip at the first slot that is not past (or 16:00 for a future day), one cell before it.
  static double _initialOffset(AvailabilityDay d) {
    final slots = d.courts.isEmpty ? const <SlotDto>[] : d.courts.first.slots;
    var i = slots.indexWhere((s) => s.status != SlotStatus.past);
    if (i < 0) i = 0;
    final at16 = slots.indexWhere((s) => s.start.hour == 16 && s.start.minute == 0);
    if (i == 0 && at16 > 0) i = at16;
    return ((i - 1).clamp(0, 1 << 20)) * (_cellW + _gap);
  }

  @override
  void didUpdateWidget(BookingGrid old) {
    super.didUpdateWidget(old);
    if (old.day.date != widget.day.date) {
      _scroll.dispose();
      _scroll = ScrollController(initialScrollOffset: _initialOffset(widget.day));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    if (d.courts.isEmpty) return const SizedBox.shrink();
    final head = d.courts.first.slots;
    final n = head.length;
    final rows = <Widget>[
      SizedBox(
        height: _headH,
        child: Row(
          children: [
            for (var i = 0; i < n; i++)
              Container(
                width: _cellW,
                margin: EdgeInsets.only(right: i < n - 1 ? _gap : 0),
                alignment: Alignment.bottomLeft,
                padding: const EdgeInsets.only(left: 2),
                child: head[i].start.minute == 0
                    ? Text(
                        fmtTime(head[i].start),
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: AppText.num(10.5, weight: FontWeight.w600, color: head[i].isPeak ? AppColors.goldText : AppColors.muted),
                      )
                    : null,
              ),
          ],
        ),
      ),
    ];
    for (var c = 0; c < d.courts.length; c++) {
      final row = d.courts[c].slots;
      final cells = <Widget>[];
      for (var i = 0; i < row.length; i++) {
        final s = row[i];
        if (s.status == SlotStatus.clubHold) {
          var span = 0;
          while (i + span < row.length && row[i + span].status == SlotStatus.clubHold && row[i + span].label == s.label) {
            span++;
          }
          cells.add(
            Container(
              width: span * _cellW + (span - 1) * _gap,
              height: _rowH,
              margin: EdgeInsets.only(right: i + span < row.length ? _gap : 0),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  const Icon(Symbols.groups_rounded, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      s.label ?? context.l10n.venueLegendClubHeld,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: AppText.smallStrong.copyWith(fontSize: 10.5, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          );
          i += span - 1;
          continue;
        }
        final sel = widget.sel?.contains(c, i) ?? false;
        cells.add(
          Padding(
            padding: EdgeInsets.only(right: i == row.length - 1 ? 0 : _gap),
            child: _Cell(
              key: Key('slot_${c}_$i'),
              slot: s,
              selected: sel,
              label: context.l10n.bookingSlotSemantics(d.courts[c].name, fmtTime(s.start), _statusLabel(context, s)),
              onTap: s.status == SlotStatus.free || sel ? () => widget.onTap(c, i) : null,
            ),
          ),
        );
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: _gap),
          child: SizedBox(
            height: _rowH,
            child: Row(children: cells),
          ),
        ),
      );
    }

    final labels = Column(
      children: [
        const SizedBox(height: _headH),
        for (final ct in d.courts)
          Container(
            height: _rowH,
            margin: const EdgeInsets.only(top: _gap),
            alignment: Alignment.centerLeft,
            child: Text(ct.name, style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.2)),
          ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: _labelW, child: labels),
        Expanded(
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [Color(0x00FFFFFF), Colors.white], stops: [0, .04]).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows)
                  .animate(key: ValueKey(d.date))
                  .fadeIn(begin: .2, duration: 380.ms, curve: AppMotion.easeOut)
                  .moveX(begin: 12, end: 0, duration: 380.ms, curve: AppMotion.easeOut),
            ),
          ),
        ),
      ],
    );
  }

  static String _statusLabel(BuildContext context, SlotDto s) {
    final l = context.l10n;
    if (s.mine) return l.bookingLegendMine;
    return switch (s.status) {
      SlotStatus.free => s.isPeak ? '${l.venueLegendFree} · ${l.venueLegendPeak}' : l.venueLegendFree,
      SlotStatus.booked => l.venueLegendBooked,
      SlotStatus.clubHold => l.venueLegendClubHeld,
      SlotStatus.past => l.bookingLegendPast,
    };
  }
}

class _Cell extends StatefulWidget {
  const _Cell({super.key, required this.slot, required this.selected, required this.label, this.onTap});
  final SlotDto slot;
  final bool selected;
  final String label;
  final VoidCallback? onTap;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: 450.ms, value: 1);
  static final _popTween = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: .7, end: 1.14), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.14, end: 1), weight: 40),
  ]);
  late final Animation<double> _scale = _popTween.animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut));

  @override
  void didUpdateWidget(_Cell old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.slot;
    final sel = widget.selected;
    BoxDecoration deco;
    Widget? child;
    if (sel) {
      deco = BoxDecoration(
        color: AppColors.ink900,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0xB30B1026), blurRadius: 14, spreadRadius: -6, offset: Offset(0, 6))],
      );
      child = Center(
        child: Container(
          width: 16,
          height: 14,
          decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(9)),
        ),
      );
    } else if (s.mine) {
      deco = BoxDecoration(
        color: AppColors.lime100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.lime600, width: 2),
      );
      child = const Center(child: Icon(Symbols.lock_clock_rounded, size: 16, color: AppColors.limeText));
    } else if (s.status == SlotStatus.booked) {
      deco = BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFFEFF1F6));
      child = const CustomPaint(painter: HatchPainter());
    } else if (s.status == SlotStatus.past) {
      deco = BoxDecoration(borderRadius: BorderRadius.circular(10), color: AppColors.surfaceSoft);
    } else {
      deco = BoxDecoration(
        color: s.isPeak ? const Color(0xFFFFF8E1) : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: s.isPeak ? const Color(0xFFFFE08A) : AppColors.line, width: 1.5),
      );
    }
    return Semantics(
      button: widget.onTap != null,
      selected: sel,
      label: widget.label,
      child: GestureDetector(
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: _scale,
          child: AnimatedContainer(duration: AppMotion.fast, width: 42, height: 40, decoration: deco, clipBehavior: Clip.antiAlias, child: child),
        ),
      ),
    );
  }
}

/// Diagonal hatch for booked cells (and the legend swatch).
class HatchPainter extends CustomPainter {
  const HatchPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFE2E5EE)
      ..strokeWidth = 3.5;
    for (double x = -size.height; x < size.width + size.height; x += 10) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BookingLegend extends StatelessWidget {
  const BookingLegend({super.key});
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget item(Widget swatch, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 14, height: 14, child: swatch),
        const SizedBox(width: 5),
        Text(label, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
      ],
    );
    BoxDecoration box(Color c, [Color? border]) => BoxDecoration(
      color: c,
      borderRadius: BorderRadius.circular(5),
      border: border == null ? null : Border.all(color: border, width: 1.5),
    );
    return Wrap(
      spacing: 14,
      runSpacing: 10,
      children: [
        item(DecoratedBox(decoration: box(Colors.white, AppColors.line)), l.venueLegendFree),
        item(DecoratedBox(decoration: box(const Color(0xFFFFF8E1), const Color(0xFFFFE08A))), l.venueLegendPeak),
        item(
          Container(
            decoration: box(const Color(0xFFF3F4F8)),
            clipBehavior: Clip.antiAlias,
            child: const CustomPaint(painter: HatchPainter()),
          ),
          l.venueLegendBooked,
        ),
        item(DecoratedBox(decoration: box(AppColors.court600)), l.venueLegendClubHeld),
        item(DecoratedBox(decoration: box(AppColors.lime100, AppColors.lime600)), l.bookingLegendMine),
        item(
          Container(
            decoration: box(AppColors.ink900),
            alignment: Alignment.center,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          l.venueLegendSelected,
        ),
      ],
    );
  }
}
