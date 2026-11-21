// Port of prototype/pages/sessions/calendar.html (tab "Lịch đấu", route /sessions).
// Week strip with a sliding selection pill, month grid, 7-day list, filters with live counts, session cards, options sheet.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../data/sessions_mock.dart';
import 'widgets/session_widgets.dart';

enum _View { week, month, list }

enum _Filter { all, club, mine, slots }

const _dowShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const _dowFull = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ nhật'];
String _ddmm(DateTime d) => fmtDate(d);
String _dowF(DateTime d) => _dowFull[d.weekday - 1];
DateTime _mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

bool _match(_Filter f, CalSession s) => switch (f) {
      _Filter.all => true,
      _Filter.club => s.isClub,
      _Filter.mine => s.kind == CalKind.mine,
      _Filter.slots => s.hasSlot,
    };

Color _dot(CalSession s) => switch (s.kind) {
      CalKind.mine => AppColors.lime400,
      CalKind.past => AppColors.ink300,
      _ => s.isClub ? AppColors.court600 : AppColors.gold500,
    };

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _View _view = _View.week;
  _Filter _filter = _Filter.all;
  late DateTime _weekStart = _mondayOf(Canon.today);
  late DateTime _sel = Canon.today;
  int _renderKey = 0;

  List<CalSession> _on(DateTime d) => ref.read(sessionsOnProvider(DateTime(d.year, d.month, d.day)));

  void _shiftWeek(int n) => setState(() {
        _weekStart = DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7 * n);
        _sel = DateTime(_weekStart.year, _weekStart.month, _weekStart.day + (n > 0 ? 0 : 6));
        if (_mondayOf(Canon.today) == _weekStart) _sel = Canon.today;
        _renderKey++;
      });

  void _goToday() => setState(() {
        _weekStart = _mondayOf(Canon.today);
        _sel = Canon.today;
        _renderKey++;
      });

  void _select(DateTime d) => setState(() {
        _sel = d;
        _renderKey++;
      });

  @override
  Widget build(BuildContext context) {
    final weekAll = [for (var i = 0; i < 7; i++) ..._on(_weekStart.add(Duration(days: i)))];
    int count(_Filter f) => weekAll.where((s) => _match(f, s)).length;

    final body = switch (_view) {
      _View.week => _weekView(context),
      _View.month => _monthView(context),
      _View.list => _listView(context),
    };

    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Tuần 47 · Tháng 11/2026',
        title: 'Lịch đấu',
        actions: [
          RallyIconButton(icon: Symbols.search_rounded, tooltip: 'Tìm kiếm', onPressed: () => context.push('/search')),
          RallyIconButton(icon: Symbols.notifications_rounded, tooltip: 'Thông báo', badge: true, onPressed: () => context.go('/notifications')),
          GestureDetector(onTap: () => context.go('/me'), child: const Padding(padding: EdgeInsets.all(5), child: RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm))),
        ],
      ),
      // .fab: bottom = nav + 16 (Scaffold already adds 16), fab-in .6s .25s spring.
      floating: Padding(
        padding: EdgeInsets.only(bottom: isIOS(context) ? 74 : 0),
        child: _Fab(onTap: () => context.push('/new/session')),
      ),
      children: [
        Column(children: [
          RichSegmented<_View>(
            segments: const [
              (_View.week, Symbols.view_week_rounded, 'Theo tuần', null),
              (_View.month, Symbols.calendar_month_rounded, 'Theo tháng', null),
              (_View.list, Symbols.format_list_bulleted_rounded, 'Danh sách', null),
            ],
            value: _view,
            onChanged: (v) => setState(() {
              _view = v;
              _renderKey++;
            }),
          ),
          const SizedBox(height: 12),
          // -mx-4 px-4 pb-1: the chip strip bleeds to the screen edges.
          SizedBox(
            height: 36,
            child: OverflowBox(
              minWidth: MediaQuery.sizeOf(context).width.clamp(0, AppSpace.maxAppWidth).toDouble(),
              maxWidth: MediaQuery.sizeOf(context).width.clamp(0, AppSpace.maxAppWidth).toDouble(),
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), children: [
                for (final (f, label) in const [(_Filter.all, 'Tất cả'), (_Filter.club, 'CLB Smashers Q7'), (_Filter.mine, 'Đã giữ chỗ'), (_Filter.slots, 'Còn slot')]) ...[
                  SelectChip(
                    label: label,
                    count: '${count(f)}',
                    leading: switch (f) {
                      _Filter.all => null,
                      _Filter.club => Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle)),
                      _Filter.mine => const Icon(Symbols.check_circle_rounded, size: 14, fill: 1, color: AppColors.lime600),
                      _Filter.slots => Icon(Symbols.event_available_rounded, size: 14, color: _filter == f ? Colors.white : AppColors.ink700),
                    },
                    selected: _filter == f,
                    onTap: () => setState(() {
                      _filter = f;
                      _renderKey++;
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
          ),
        ]).animate().fadeIn(duration: 450.ms).slideY(begin: .05, end: 0),
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.easeOut,
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(a), child: c)),
          child: KeyedSubtree(key: ValueKey(_view), child: body),
        ),
        // Room for the FAB so the last card's buttons can scroll clear of it.
        const SizedBox(height: 52),
      ],
    );
  }

  // ── Week ──
  Widget _weekView(BuildContext context) {
    final end = _weekStart.add(const Duration(days: 6));
    final ss = _on(_sel).where((s) => _match(_filter, s)).toList()..sort((a, b) => (b.kind == CalKind.mine ? 1 : 0) - (a.kind == CalKind.mine ? 1 : 0));
    final diff = diffDays(_sel);
    final label = diff == 0 ? 'Hôm nay' : diff == 1 ? 'Ngày mai' : diff == -1 ? 'Hôm qua' : _dowF(_sel);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      RallyCard(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(child: Text('${_ddmm(_weekStart)} – ${_ddmm(end)}/${end.year}', style: AppText.micro.copyWith(color: AppColors.ink900, letterSpacing: .84))),
              SquareIconBtn(icon: Symbols.chevron_left_rounded, tooltip: 'Tuần trước', size: 32, glass: false, fg: AppColors.ink900, onTap: () => _shiftWeek(-1)),
              const SizedBox(width: 4),
              PressScale(onTap: _goToday, child: const RallyChip(label: 'Hôm nay', tone: ChipTone.court)),
              const SizedBox(width: 4),
              SquareIconBtn(icon: Symbols.chevron_right_rounded, tooltip: 'Tuần sau', size: 32, glass: false, fg: AppColors.ink900, onTap: () => _shiftWeek(1)),
            ]),
          ),
          const SizedBox(height: 8),
          _WeekStrip(weekStart: _weekStart, sel: _sel, sessionsOn: _on, onSelect: _select),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(spacing: 12, runSpacing: 4, children: [
              _legend(AppColors.lime400, 'Bạn đã giữ chỗ'),
              _legend(AppColors.court600, 'CLB của bạn'),
              _legend(AppColors.gold500, 'Kèo mở · CLB khác'),
              _legend(AppColors.ink300, 'Đã qua'),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const Icon(Symbols.sports_tennis_rounded, size: 22, color: AppColors.court600),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.section, children: [
              TextSpan(text: '$label '),
              TextSpan(text: '(${ss.length} buổi)', style: AppText.section.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.muted)),
            ])),
          ),
          Text('${_dowF(_sel)}, ${_ddmm(_sel)}', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
        ]),
      ),
      KeyedSubtree(
        key: ValueKey('day$_renderKey'),
        child: ss.isEmpty ? _Empty(day: _sel, filtered: _filter != _Filter.all) : Column(children: [for (var i = 0; i < ss.length; i++) _card(context, ss[i], _sel, i)]),
      ),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: c == AppColors.lime400 ? Border.all(color: AppColors.lime600, width: 1.5) : null),
        ),
        const SizedBox(width: 4),
        Text(t, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
      ]);

  // ── Month ──
  Widget _monthView(BuildContext context) {
    final first = DateTime(2026, 11, 1);
    final lead = first.weekday - 1;
    var total = 0;
    final cells = <Widget>[for (var i = 0; i < lead; i++) const SizedBox()];
    for (var day = 1; day <= 30; day++) {
      final d = DateTime(2026, 11, day);
      final ss = _on(d);
      total += ss.length;
      final diff = diffDays(d);
      cells.add(_MonthCell(
        day: day,
        today: diff == 0,
        past: diff < 0,
        sunday: d.weekday == DateTime.sunday,
        dots: [for (final s in ss.take(3)) _dot(s)],
        onTap: () => setState(() {
          _sel = d;
          _weekStart = _mondayOf(d);
          _view = _View.week;
          _renderKey++;
        }),
      ));
    }
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'Tháng 11/2026', icon: Symbols.calendar_month_rounded, trailing: Text('$total buổi', style: AppText.small.copyWith(fontWeight: FontWeight.w600))),
        Row(children: [
          for (final h in _dowShort) Expanded(child: Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(h, style: AppText.micro)))),
        ]),
        for (var r = 0; r < cells.length; r += 7)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              for (var c = r; c < r + 7; c++) ...[
                if (c > r) const SizedBox(width: 4),
                Expanded(child: c < cells.length ? cells[c] : const SizedBox()),
              ],
            ]),
          ),
        const SizedBox(height: 12),
        Text('Chạm vào một ngày để xem các buổi trong tuần đó.', style: AppText.small),
      ]),
    );
  }

  // ── List: next 7 days ──
  Widget _listView(BuildContext context) {
    final out = <Widget>[];
    var n = 0;
    for (var i = 0; i < 7; i++) {
      final d = Canon.today.add(Duration(days: i));
      final ss = _on(d).where((s) => _match(_filter, s)).toList();
      if (ss.isEmpty) continue;
      out.add(Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 10),
        child: Row(children: [
          Text('${i == 0 ? 'Hôm nay' : i == 1 ? 'Ngày mai' : _dowF(d)} · ${_ddmm(d)}', style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          const Expanded(child: Divider(color: AppColors.line, height: 1)),
          const SizedBox(width: 8),
          Text('${ss.length} buổi', style: AppText.small),
        ]),
      ));
      for (final s in ss) {
        out.add(_card(context, s, d, n++));
      }
    }
    return KeyedSubtree(key: ValueKey('list$_renderKey'), child: Column(children: out.isEmpty ? [_Empty(day: Canon.today, filtered: _filter != _Filter.all)] : out));
  }

  Widget _card(BuildContext context, CalSession s, DateTime d, int idx) {
    final diff = diffDays(d);
    final h = s.startHour;
    final when = diff == 0 ? (h < 12 ? 'Sáng nay' : h < 18 ? 'Chiều nay' : 'Tối nay') : '${fmtWeekdayShort(d)} ${_ddmm(d)}';
    final Widget card = switch (s.kind) {
      CalKind.mine => _MineCard(s: s, when: when, onMenu: () => _openMenu(context, s)),
      CalKind.past => _PastCard(s: s, when: when),
      _ => _OtherCard(s: s, when: when),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: card.animate(delay: (idx * 70).ms).fadeIn(duration: 550.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 550.ms, curve: AppMotion.easeOut).scaleXY(begin: .98, end: 1),
    );
  }

  void _openMenu(BuildContext context, CalSession s) {
    showRallySheet<void>(
      context,
      title: s.title,
      subtitle: 'Hôm nay · ${s.time} · Sân Tân Phong',
      child: Builder(builder: (ctx) {
        void close(String msg, IconData icon) {
          Navigator.of(ctx).pop();
          showRallyToast(context, msg, icon: icon);
        }

        return Column(children: [
          RallyListRow(
            divider: false,
            leading: const IconTile(icon: Symbols.info_rounded),
            title: 'Xem chi tiết buổi',
            trailing: const Icon(Symbols.chevron_right_rounded, color: AppColors.muted),
            onTap: () {
              Navigator.of(ctx).pop();
              context.push('/sessions/tonight');
            },
          ),
          RallyListRow(leading: const IconTile(icon: Symbols.event_rounded), title: 'Thêm vào lịch điện thoại', onTap: () => close('Đã thêm vào Lịch Google · nhắc trước 1 giờ', Symbols.event_rounded)),
          RallyListRow(leading: const IconTile(icon: Symbols.ios_share_rounded), title: 'Chia sẻ link mời', onTap: () => close('Đã sao chép link mời vào buổi', Symbols.link_rounded)),
          RallyListRow(
            leading: const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
            title: 'Hủy vé',
            onTap: () => close('Hủy trước 15:30 hôm nay để không mất phí — mở chi tiết buổi để hủy vé', Symbols.event_busy_rounded),
          ),
        ]);
      }),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.weekStart, required this.sel, required this.sessionsOn, required this.onSelect});
  final DateTime weekStart, sel;
  final List<CalSession> Function(DateTime) sessionsOn;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final i = DateTime(sel.year, sel.month, sel.day).difference(weekStart).inDays;
    final inWeek = i >= 0 && i < 7;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth / 7;
      return SizedBox(
        height: 82,
        child: Stack(clipBehavior: Clip.none, children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 550),
            curve: AppMotion.spring,
            left: i.clamp(0, 6) * w,
            top: 0,
            width: w,
            height: 76,
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: inWeek ? 1 : 0,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
                Positioned.fill(
                  left: 3,
                  right: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.ink900,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0xB30B1026), blurRadius: 22, spreadRadius: -10, offset: Offset(0, 10))],
                    ),
                  ),
                ),
                Positioned(bottom: -5, child: Container(width: 18, height: 4, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(4)))),
              ]),
            ),
          ),
          Row(children: [
            for (var k = 0; k < 7; k++) Expanded(child: _day(weekStart.add(Duration(days: k)), k == i)),
          ]),
        ]),
      );
    });
  }

  Widget _day(DateTime d, bool selected) {
    final diff = diffDays(d);
    final sun = d.weekday == DateTime.sunday;
    final ss = sessionsOn(d);
    final numColor = selected ? Colors.white : sun ? AppColors.coral500 : diff == 0 ? AppColors.court600 : diff < 0 ? AppColors.ink400 : AppColors.ink900;
    return Semantics(
      button: true,
      label: '${_dowF(d)} ${_ddmm(d)} · ${ss.length} buổi',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(d),
        child: SizedBox(
          height: 76,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 300),
              style: AppText.micro.copyWith(color: selected ? Colors.white60 : (sun ? AppColors.coral500 : AppColors.muted)),
              child: Text(fmtWeekdayShort(d)),
            ),
            const SizedBox(height: 3),
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: const Duration(milliseconds: 350),
              curve: AppMotion.spring,
              child: Text(d.day.toString().padLeft(2, '0'), style: AppText.num(19, color: numColor, height: 22 / 19)),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 6,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final s in ss.take(3))
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      color: s.kind == CalKind.past && selected ? Colors.white38 : _dot(s),
                      shape: BoxShape.circle,
                      border: s.kind == CalKind.mine && !selected ? Border.all(color: AppColors.lime600, width: 1.5) : null,
                      boxShadow: s.kind == CalKind.mine && selected ? [BoxShadow(color: AppColors.lime400.withValues(alpha: .8), blurRadius: 8)] : null,
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MonthCell extends StatefulWidget {
  const _MonthCell({required this.day, required this.today, required this.past, required this.sunday, required this.dots, required this.onTap});
  final int day;
  final bool today, past, sunday;
  final List<Color> dots;
  final VoidCallback onTap;
  @override
  State<_MonthCell> createState() => _MonthCellState();
}

class _MonthCellState extends State<_MonthCell> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? .9 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.spring,
          child: Container(
            height: 44,
            decoration: BoxDecoration(color: widget.today ? AppColors.ink900 : Colors.transparent, borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${widget.day}',
                  style: AppText.num(14,
                      color: widget.today ? Colors.white : widget.past ? AppColors.ink400 : widget.sunday ? AppColors.coral500 : AppColors.ink900)),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final c in widget.dots) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Card with a coloured accent bar on the left (`.s-card`).
class _AccentCard extends StatelessWidget {
  const _AccentCard({required this.accent, required this.child, this.dim = false});
  final Color accent;
  final Widget child;
  final bool dim;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? .8 : 1,
        child: RallyCard(
          padding: EdgeInsets.zero,
          child: Stack(children: [
            Positioned(left: 0, top: 14, bottom: 14, child: Container(width: 4, decoration: BoxDecoration(color: accent, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))))),
            Padding(padding: const EdgeInsets.fromLTRB(20, 16, 16, 16), child: child),
          ]),
        ),
      );
}

class _MineCard extends StatelessWidget {
  const _MineCard({required this.s, required this.when, required this.onMenu});
  final CalSession s;
  final String when;
  final VoidCallback onMenu;
  @override
  Widget build(BuildContext context) {
    final left = s.cap - s.filled;
    return RallyHeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Chips keep their natural width (white-space: nowrap); QR + menu sit at ml-auto and are clipped by the
        // card when the row is too long, exactly like the flex row in the prototype.
        LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            clipBehavior: Clip.none,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: c.maxWidth),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  const RallyChip(label: 'Đã giữ chỗ · slot #4', icon: Symbols.check_circle_rounded, tone: ChipTone.stripe),
                  const SizedBox(width: 8),
                  GlassNumChip(label: '$when · ${s.time}', icon: Symbols.schedule_rounded),
                  const SizedBox(width: 8),
                ]),
                Row(children: [
                  SquareIconBtn(icon: Symbols.qr_code_2_rounded, tooltip: 'Mời bằng QR', size: 32, bg: AppColors.lime400.withValues(alpha: .14), fg: AppColors.lime400, onTap: () => context.push('/sessions/tonight/invite')),
                  const SizedBox(width: 8),
                  SquareIconBtn(icon: Symbols.more_vert_rounded, tooltip: 'Tuỳ chọn', size: 32, glass: false, onTap: onMenu),
                ]),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => context.push('/sessions/tonight'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.title, style: AppText.h2.copyWith(color: Colors.white, height: 1.2)),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Symbols.location_on_rounded, size: 16, color: AppColors.lime400),
              const SizedBox(width: 6),
              Flexible(child: Text(s.venue, style: AppText.body.copyWith(fontSize: 13, color: Colors.white70, height: 1.5), overflow: TextOverflow.ellipsis)),
              Text(' · ${s.dist}', style: AppText.smallStrong.copyWith(color: AppColors.lime400, fontSize: 13)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        GlassPanel(
          child: Column(children: [
            Row(children: [
              const Icon(Symbols.group_rounded, size: 16, color: Colors.white70),
              const SizedBox(width: 4),
              Text('Đã đăng ký ', style: AppText.small.copyWith(color: Colors.white70, fontSize: 12.5, height: 1.5)),
              Text('${s.filled}/${s.cap}', style: AppText.num(12.5, color: Colors.white)),
              const Spacer(),
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.coral500.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
                child: Text('Còn $left chỗ!', style: AppText.smallStrong.copyWith(color: const Color(0xFFFFB4AD), fontSize: 11.5)),
              ),
            ]),
            const SizedBox(height: 8),
            FullProgress(value: s.filled / s.cap, color: AppColors.lime400, track: Colors.white.withValues(alpha: .12)),
            const SizedBox(height: 12),
            Row(children: [
              const AvatarStack(onDark: true, avatars: [
                RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
                RallyAvatar(initials: '+3', tint: 3, size: AvatarSize.sm),
              ]),
              const Spacer(),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('Dự kiến / người', style: AppText.small.copyWith(color: Colors.white60, fontSize: 11, height: 1.5)),
                Text(fmtMoney(s.fee), style: AppText.num(18, color: AppColors.lime400)),
              ]),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: RallyButton(label: 'Chi tiết & điểm danh', icon: Symbols.how_to_reg_rounded, variant: ButtonVariant.lime, onPressed: () => context.push('/sessions/tonight'))),
          const SizedBox(width: 8),
          SquareIconBtn(icon: Symbols.near_me_rounded, tooltip: 'Chỉ đường', onTap: () => showRallyToast(context, 'Mở Google Maps: ${s.venue} · khoảng 4 phút đi xe máy', icon: Symbols.near_me_rounded)),
          const SizedBox(width: 8),
          SquareIconBtn(icon: Symbols.ios_share_rounded, tooltip: 'Chia sẻ', onTap: () => showRallyToast(context, 'Đã sao chép link mời vào buổi', icon: Symbols.link_rounded)),
        ]),
      ]),
    );
  }
}

class _PastCard extends StatelessWidget {
  const _PastCard({required this.s, required this.when});
  final CalSession s;
  final String when;
  @override
  Widget build(BuildContext context) => _AccentCard(
        accent: AppColors.ink300,
        dim: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, children: [const FlatChip(label: 'Đã kết thúc'), FlatChip(label: '$when · ${s.time}', outline: true, num: true)]),
          const SizedBox(height: 8),
          Text(s.title, style: AppText.h3),
          Text('${s.club} · ${s.venue} · ${s.filled}/${s.cap} người', style: AppText.small),
          const SizedBox(height: 12),
          RallyButton(label: 'Kết quả & Elo', icon: Symbols.leaderboard_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, expand: true, onPressed: () => context.go('/clubs/smashers-q7/leaderboard')),
        ]),
      );
}

class _OtherCard extends StatelessWidget {
  const _OtherCard({required this.s, required this.when});
  final CalSession s;
  final String when;

  String get _venueId => s.venue.contains('Thần Sơn') ? 'than-son' : s.venue.contains('Kỳ Hòa') ? 'ky-hoa' : 'tan-phong';

  @override
  Widget build(BuildContext context) {
    final full = s.kind == CalKind.full;
    final left = s.cap - s.filled;
    final accent = full ? AppColors.coral500 : s.isClub ? AppColors.court600 : AppColors.gold400;
    return _AccentCard(
      accent: accent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (full)
                FlatChip(label: 'Hết chỗ ${s.filled}/${s.cap}', bg: AppColors.coral100, fg: AppColors.coral600)
              else
                FlatChip(
                  label: 'Còn $left/${s.cap} slot',
                  icon: Symbols.person_add_rounded,
                  bg: s.kind == CalKind.open ? AppColors.gold100 : AppColors.court100,
                  fg: s.kind == CalKind.open ? AppColors.goldText : AppColors.court700,
                ),
              FlatChip(label: '$when · ${s.time}', outline: true, num: true),
            ]),
          ),
          if (full) Text('Hàng chờ: ${s.wait} người', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Kicker(s.club, color: AppColors.muted)),
          if (s.elo != null) FlatChip(label: 'Elo ${s.elo}', outline: true, num: true),
        ]),
        Text(s.title, style: AppText.h3),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Symbols.location_on_rounded, size: 14, color: AppColors.muted)),
          const SizedBox(width: 4),
          Expanded(child: Text('${s.venue} · ${s.addr} · ${s.dist}', style: AppText.small)),
        ]),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FullProgress(value: s.filled / s.cap, color: full ? AppColors.coral500 : AppColors.court600),
                const SizedBox(height: 6),
                Text(s.note ?? (full ? 'Người đầu hàng chờ tự động lên khi có người hủy' : 'Tất toán sau buổi theo người check-in'), style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
              ]),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(s.note != null ? 'Phí cố định' : 'Dự kiến / người', style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
              Text(fmtMoney(s.fee), style: AppText.num(16, color: AppColors.court600)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: full
                ? RallyButton(
                    label: 'Vào hàng chờ',
                    icon: Symbols.queue_rounded,
                    variant: ButtonVariant.ink,
                    size: ButtonSize.sm,
                    onPressed: () => showRallyToast(context, 'Đã vào hàng chờ · bạn đứng thứ #${s.wait + 1}. Tự động lên khi có người hủy.', icon: Symbols.queue_rounded),
                  )
                : RallyButton(
                    label: 'Đăng ký · ${fmtMoney(s.fee)}',
                    icon: Symbols.add_task_rounded,
                    size: ButtonSize.sm,
                    onPressed: () {
                      showConfetti(context);
                      showRallyToast(context, 'Đã giữ chỗ · ${s.title} $when', icon: Symbols.celebration_rounded);
                    },
                  ),
          ),
          const SizedBox(width: 8),
          if (s.isClub && s.kind != CalKind.open)
            RallyButton(label: 'Chi tiết', variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: () => context.push('/sessions/tonight'))
          else
            RallyButton(label: 'Xem sân', icon: Symbols.stadium_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: () => context.push('/venues/$_venueId')),
        ]),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.day, required this.filtered});
  final DateTime day;
  final bool filtered;
  @override
  Widget build(BuildContext context) => RallyCard(
        tone: CardTone.flat,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(children: [
          const SizedBox(width: 120, height: 72, child: CustomPaint(painter: _EmptyCourtPainter())),
          const SizedBox(height: 8),
          Text('${_dowF(day)} ${_ddmm(day)} chưa có buổi nào', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(filtered ? 'Không có buổi phù hợp bộ lọc. Thử chọn "Tất cả".' : 'Rủ anh em CLB một kèo nhé — tạo buổi chỉ mất 1 phút.', style: AppText.small, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 12),
          RallyButton(label: 'Tạo buổi ngày này', icon: Symbols.add_rounded, size: ButtonSize.sm, onPressed: () => context.push('/new/session', extra: {'date': day})),
        ]),
      ).animate().fadeIn(duration: 450.ms).slideY(begin: .06, end: 0);
}

class _EmptyCourtPainter extends CustomPainter {
  const _EmptyCourtPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.ink300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, 4, 112, 64), const Radius.circular(4)), p);
    for (var y = 4.0; y < 68; y += 8) {
      canvas.drawLine(Offset(60, y), Offset(60, y + 4), p);
    }
    canvas.drawLine(const Offset(40, 4), const Offset(40, 68), p);
    canvas.drawLine(const Offset(80, 4), const Offset(80, 68), p);
    canvas.drawLine(const Offset(4, 36), const Offset(40, 36), p);
    canvas.drawLine(const Offset(80, 36), const Offset(116, 36), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// `.fab` — court pill 56px, pops in (scale .4 + 30px rise, .6s spring after .25s), presses to .92.
class _Fab extends StatelessWidget {
  const _Fab({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Tạo buổi giao lưu',
        child: PressScale(
          scale: .92,
          onTap: onTap,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.court600,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0xBF1E5BFF), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 14))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Symbols.add_rounded, size: 22, color: Colors.white),
              const SizedBox(width: 8),
              Text('Tạo buổi', style: AppText.body.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
            ]),
          ),
        ),
      )
          .animate(delay: 250.ms)
          .fadeIn(duration: 300.ms)
          .scaleXY(begin: .4, end: 1, duration: 600.ms, curve: AppMotion.spring)
          .moveY(begin: 30, end: 0, duration: 600.ms, curve: AppMotion.spring);
}
