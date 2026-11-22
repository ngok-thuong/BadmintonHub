// Booking timeline: date strip + courts × 30-min slots grid (sticky court column), peak slots tinted gold,
// booked = hatched, CLB hold = court-blue span, selection = ink cell with lime core (pops in).
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/explore_mock.dart';
import '../../../../l10n/l10n.dart';

/// Selected range on one court: slots a…b inclusive.
typedef SlotSel = ({int c, int a, int b});

class ExploreDateStrip extends StatelessWidget {
  const ExploreDateStrip({super.key, required this.days, required this.freeCounts, required this.selected, required this.onSelect});
  final List<DateTime> days;
  final List<int> freeCounts;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 84,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, k) {
            final on = k == selected;
            return GestureDetector(
              onTap: () => onSelect(k),
              child: AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.spring,
                width: 64,
                transform: Matrix4.translationValues(0, on ? -2 : 0, 0),
                decoration: BoxDecoration(
                  color: on ? AppColors.ink900 : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: on ? null : Border.all(color: AppColors.line, width: 1.5),
                  boxShadow: on ? const [BoxShadow(color: Color(0x990B1026), blurRadius: 22, spreadRadius: -10, offset: Offset(0, 10))] : null,
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(k == 0 ? context.l10n.commonToday : fmtWeekdayShort(days[k]), style: AppText.smallStrong.copyWith(fontSize: 10.5, color: on ? Colors.white60 : AppColors.muted)),
                  Text('${days[k].day}', style: AppText.num(20, color: on ? Colors.white : AppColors.ink900, height: 1.2)),
                  Text(context.l10n.venueFreeCells(freeCounts[k]), style: AppText.smallStrong.copyWith(fontSize: 10, color: on ? AppColors.lime400 : AppColors.limeText)),
                ]),
              ),
            );
          },
        ),
      );
}

class ExploreSlotTimeline extends StatefulWidget {
  const ExploreSlotTimeline({super.key, required this.slotGrid, required this.grid, required this.sel, required this.onTap, required this.day});
  final SlotGrid slotGrid;
  final List<List<SlotState>> grid;
  final SlotSel? sel;
  final void Function(int c, int i) onTap;
  final int day;

  @override
  State<ExploreSlotTimeline> createState() => _ExploreSlotTimelineState();
}

class _ExploreSlotTimelineState extends State<ExploreSlotTimeline> {
  final _scroll = ScrollController(initialScrollOffset: 2 * 46);
  static const _cellW = 42.0, _gap = 4.0, _rowH = 40.0, _headH = 22.0, _labelW = 58.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _isSel(int c, int i) {
    final s = widget.sel;
    return s != null && s.c == c && i >= s.a && i <= s.b;
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.slotGrid;
    final rows = <Widget>[
      SizedBox(
        height: _headH,
        child: Row(children: [
          for (var i = 0; i < SlotGrid.slots; i++)
            Container(
              width: _cellW,
              margin: EdgeInsets.only(right: i < SlotGrid.slots - 1 ? _gap : 0),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.only(left: 2),
              child: i.isEven
                  ? Text(SlotGrid.time(SlotGrid.minuteOf(i)), softWrap: false, overflow: TextOverflow.visible,
                      style: AppText.num(10.5, weight: FontWeight.w600, color: g.isPeak(i) ? AppColors.goldText : AppColors.muted))
                  : null,
            ),
        ]),
      ),
    ];
    for (var c = 0; c < SlotGrid.courts; c++) {
      final cells = <Widget>[];
      for (var i = 0; i < SlotGrid.slots; i++) {
        final st = widget.grid[c][i];
        final last = i == SlotGrid.slots - 1;
        if (st == SlotState.held) {
          var span = 0;
          while (i + span < SlotGrid.slots && widget.grid[c][i + span] == SlotState.held) {
            span++;
          }
          cells.add(Container(
            width: span * _cellW + (span - 1) * _gap,
            height: _rowH,
            margin: EdgeInsets.only(right: i + span < SlotGrid.slots ? _gap : 0),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              const Icon(Symbols.groups_rounded, size: 14, color: Colors.white),
              const SizedBox(width: 4),
              Expanded(child: Text(context.l10n.venueClubFixedHold('Smashers Q7'), maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: AppText.smallStrong.copyWith(fontSize: 10.5, color: Colors.white))),
            ]),
          ));
          i += span - 1;
          continue;
        }
        cells.add(Padding(
          padding: EdgeInsets.only(right: last ? 0 : _gap),
          child: _SlotCell(
            peak: g.isPeak(i),
            booked: st == SlotState.booked,
            selected: _isSel(c, i),
            label: context.l10n.venueCourtSlotLabel(c + 1, SlotGrid.time(SlotGrid.minuteOf(i))),
            onTap: st == SlotState.free ? () => widget.onTap(c, i) : null,
          ),
        ));
      }
      rows.add(Padding(padding: const EdgeInsets.only(top: _gap), child: SizedBox(height: _rowH, child: Row(children: cells))));
    }

    final labels = Column(children: [
      const SizedBox(height: _headH),
      for (var c = 0; c < SlotGrid.courts; c++)
        Container(
          height: _rowH,
          margin: const EdgeInsets.only(top: _gap),
          alignment: Alignment.centerLeft,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.venueCourtN(c + 1), style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.2)),
            Text(c < 4 ? 'PVC' : 'Gần quạt', style: AppText.small.copyWith(fontSize: 10, fontWeight: FontWeight.w600, height: 1.2)),
          ]),
        ),
    ]);

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                .animate(key: ValueKey(widget.day))
                .fadeIn(begin: .2, duration: 380.ms, curve: AppMotion.easeOut)
                .moveX(begin: 12, end: 0, duration: 380.ms, curve: AppMotion.easeOut),
          ),
        ),
      ),
    ]);
  }
}

class _SlotCell extends StatefulWidget {
  const _SlotCell({required this.peak, required this.booked, required this.selected, required this.label, this.onTap});
  final bool peak, booked, selected;
  final String label;
  final VoidCallback? onTap;
  @override
  State<_SlotCell> createState() => _SlotCellState();
}

class _SlotCellState extends State<_SlotCell> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: 450.ms, value: 1);
  static final _popTween = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: .7, end: 1.14), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.14, end: 1), weight: 40),
  ]);
  late final Animation<double> _scale = _popTween.animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut));

  @override
  void didUpdateWidget(_SlotCell old) {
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
    final sel = widget.selected;
    final BoxDecoration deco;
    if (widget.booked) {
      deco = BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFFEFF1F6));
    } else if (sel) {
      deco = BoxDecoration(
        color: AppColors.ink900,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0xB30B1026), blurRadius: 14, spreadRadius: -6, offset: Offset(0, 6))],
      );
    } else {
      deco = BoxDecoration(
        color: widget.peak ? const Color(0xFFFFF8E1) : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: widget.peak ? const Color(0xFFFFE08A) : AppColors.line, width: 1.5),
      );
    }
    return Semantics(
      button: widget.onTap != null,
      label: widget.label,
      child: GestureDetector(
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: _scale,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            width: 42,
            height: 40,
            decoration: deco,
            clipBehavior: Clip.antiAlias,
            child: widget.booked
                ? const CustomPaint(painter: _HatchPainter())
                : sel
                    ? Center(child: Container(width: 16, height: 14, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(9))))
                    : null,
          ),
        ),
      ),
    );
  }
}

/// Diagonal hatch for booked cells (and the legend swatch).
class _HatchPainter extends CustomPainter {
  const _HatchPainter();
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

/// Legend under the grid.
class ExploreSlotLegend extends StatelessWidget {
  const ExploreSlotLegend({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(Widget swatch, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 14, height: 14, child: swatch),
          const SizedBox(width: 5),
          Text(label, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
        ]);
    BoxDecoration box(Color c, [Color? border]) => BoxDecoration(color: c, borderRadius: BorderRadius.circular(5), border: border == null ? null : Border.all(color: border, width: 1.5));
    return Wrap(spacing: 14, runSpacing: 10, children: [
      item(DecoratedBox(decoration: box(Colors.white, AppColors.line)), context.l10n.venueLegendFree),
      item(DecoratedBox(decoration: box(const Color(0xFFFFF8E1), const Color(0xFFFFE08A))), context.l10n.venueLegendPeak),
      item(Container(decoration: box(const Color(0xFFF3F4F8)), clipBehavior: Clip.antiAlias, child: const CustomPaint(painter: _HatchPainter())), context.l10n.venueLegendBooked),
      item(DecoratedBox(decoration: box(AppColors.court600)), context.l10n.venueLegendClubHeld),
      item(
        Container(
          decoration: box(AppColors.ink900),
          alignment: Alignment.center,
          child: Container(width: 6, height: 6, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(2))),
        ),
        context.l10n.venueLegendSelected,
      ),
    ]);
  }
}
