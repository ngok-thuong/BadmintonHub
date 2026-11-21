// Port of prototype/pages/sessions/session-create.html (route /new/session).
// 6-step form with live cost estimate (SessionCost: ceil((total − subsidy) / slots) to 1.000 ₫), club / date / time sheets,
// court multi-select, slot stepper, subsidy slider. Create → /sessions/tonight/invite (new-session banner).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../domain/session_cost.dart';
import 'widgets/session_widgets.dart';

class _Host {
  const _Host(this.name, this.meta, this.fund, this.role, this.mono, this.tint);
  final String name, meta, role, mono;
  final int fund, tint;
}

const _hosts = [
  _Host('CLB Smashers Q7', '24 thành viên · T3 T5 T7 CN', 2780000, 'Ban chuyên môn', 'SQ', -1),
  _Host('Hội Cầu Lông IT SG', '18 thành viên · T7 08:00', 1200000, 'Thành viên', 'IT', 4),
];

const _levels = [('Mọi hạng', 'Không giới hạn'), ('Bạc – Vàng', '1.100 – 1.499'), ('Vàng – Bạch Kim', '1.300 – 1.699'), ('Bạch Kim trở lên', '≥ 1.500')];
const _times = [('06:00 – 08:00', 90000), ('17:30 – 19:30', 120000), ('19:30 – 21:30', 120000), ('20:00 – 22:00', 120000), ('19:30 – 22:30', 120000), ('21:00 – 23:00', 90000)];
const _noteTags = ['Có máy bắn cầu', 'Ăn tối sau buổi', 'Tự túc vợt', 'Khởi động kỹ'];
const _clubDays = [DateTime.tuesday, DateTime.thursday, DateTime.saturday, DateTime.sunday];

class SessionCreateScreen extends ConsumerStatefulWidget {
  const SessionCreateScreen({super.key});

  @override
  ConsumerState<SessionCreateScreen> createState() => _SessionCreateScreenState();
}

class _SessionCreateScreenState extends ConsumerState<SessionCreateScreen> {
  int _host = 0;
  bool _guests = true, _rated = true, _repeat = true, _waitlist = true, _creating = false;
  int _level = 2, _time = 2, _slots = 8, _cancelH = 4, _subsidy = 150000;
  final _courts = <int>{3, 4};
  late DateTime _date = Canon.today;
  late final _title = TextEditingController(text: ref.read(tonightSessionProvider).title);
  final _notes = TextEditingController(text: 'Khởi động 19:20, bốc thăm cặp đấu đầu tiên. Bắt buộc giày đế kếp (non-marking).');
  final _usedTags = <String>{};
  int _bumpCourt = 0, _bumpSlots = 0, _bumpHost = 0;
  bool _initDate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initDate) return;
    _initDate = true;
    final extra = GoRouterState.of(context).extra;
    if (extra is Map && extra['date'] is DateTime) {
      final d = extra['date'] as DateTime;
      final diff = DateTime(d.year, d.month, d.day).difference(Canon.today).inDays;
      if (diff >= 0 && diff < 12) _date = d;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  SessionCost get _cost {
    final (t, rate) = _times[_time];
    final parts = t.split(' – ').map((x) => int.parse(x.split(':').first)).toList();
    return SessionCost(courts: _courts.length, hours: parts[1] - parts[0], rate: rate, slots: _slots, subsidy: _subsidy);
  }

  void _toggleCourt(int c) {
    if (c == 1) return;
    if (_courts.contains(c) && _courts.length == 1) return showRallyToast(context, 'Cần chọn ít nhất 1 sân', icon: Symbols.info_rounded);
    setState(() {
      _courts.contains(c) ? _courts.remove(c) : _courts.add(c);
      if (_slots < _courts.length * 4) _slots = _courts.length * 4;
      _bumpCourt++;
    });
  }

  void _slotDelta(int d) {
    if (d > 0 && _slots >= 24) return;
    if (d < 0 && _slots <= _courts.length * 2) {
      return showRallyToast(context, 'Tối thiểu ${_courts.length * 2} người cho ${_courts.length} sân', icon: Symbols.info_rounded);
    }
    setState(() {
      _slots += d;
      _bumpSlots++;
    });
  }

  void _pickHost() {
    showRallySheet<void>(
      context,
      title: 'Chọn đơn vị tổ chức',
      subtitle: 'Bạn có quyền tạo buổi ở các CLB sau',
      child: Builder(
        builder: (ctx) => Column(children: [
          for (var i = 0; i < _hosts.length; i++)
            RallyListRow(
              divider: i > 0,
              leading: RallyAvatar(initials: _hosts[i].mono, tint: _hosts[i].tint < 0 ? 0 : _hosts[i].tint, me: _hosts[i].tint < 0),
              title: _hosts[i].name,
              subtitle: '${_hosts[i].role} · quỹ ${fmtMoney(_hosts[i].fund)}${i == 0 ? ' khả dụng' : ''}',
              trailing: Icon(i == _host ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, color: i == _host ? AppColors.court600 : AppColors.muted, fill: i == _host ? 1 : 0),
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _host = i;
                  _bumpHost++;
                });
                showRallyToast(context, 'Tổ chức bởi ${_hosts[i].name}', icon: Symbols.groups_rounded);
              },
            ),
        ]),
      ),
    );
  }

  void _pickDate() {
    showRallySheet<void>(
      context,
      title: 'Chọn ngày',
      subtitle: 'Ngày CLB thường chơi được đánh dấu',
      child: Builder(
        builder: (ctx) => GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: .95,
          children: [
            for (var i = 0; i < 12; i++)
              Builder(builder: (_) {
                final d = DateTime(2026, 11, 19 + i);
                final sel = d.day == _date.day && d.month == _date.month;
                return GestureDetector(
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _date = d);
                  },
                  child: Container(
                    decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft), border: Border.all(color: sel ? AppColors.court600 : Colors.transparent, width: 2)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(fmtWeekdayShort(d), style: AppText.micro.copyWith(color: d.weekday == DateTime.sunday ? AppColors.coral500 : AppColors.muted)),
                      Text('${d.day.toString().padLeft(2, '0')}/${d.month}', style: AppText.num(18)),
                      const SizedBox(height: 4),
                      Container(width: 6, height: 6, decoration: BoxDecoration(color: _clubDays.contains(d.weekday) ? AppColors.court600 : Colors.transparent, shape: BoxShape.circle)),
                    ]),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  void _pickTime() {
    showRallySheet<void>(
      context,
      title: 'Khung giờ',
      subtitle: 'Giờ cao điểm 17:00 – 22:00 · 120.000 ₫/h, giờ thường 90.000 ₫/h',
      child: Builder(
        builder: (ctx) => GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.6,
          children: [
            for (var i = 0; i < _times.length; i++)
              GestureDetector(
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _time = i);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft), border: Border.all(color: i == _time ? AppColors.court600 : Colors.transparent, width: 2)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_times[i].$1, style: AppText.num(15)),
                    Text('${_times[i].$2 == 120000 ? 'Cao điểm' : 'Giờ thường'} · ${fmtMoney(_times[i].$2)}/h', style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    if (_title.text.trim().isEmpty) return showRallyToast(context, 'Đặt tên cho buổi giao lưu trước khi tạo', icon: Symbols.edit_note_rounded);
    setState(() => _creating = true);
    await Future<void>.delayed(1300.ms);
    if (!mounted) return;
    setState(() => _creating = false);
    showRallyToast(context, 'Đã tạo buổi · đã gửi thông báo tới 24 thành viên', icon: Symbols.celebration_rounded);
    context.push('/sessions/tonight/invite', extra: {'new': true});
  }

  @override
  Widget build(BuildContext context) {
    final host = _hosts[_host];
    final c = _cost;
    final sections = <Widget>[
      _step1(host),
      _step2(),
      _step3(c),
      _step4(),
      _step5(c, host),
      _step6(),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Symbols.notifications_active_rounded, size: 18, color: AppColors.court600),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(TextSpan(style: AppText.small, children: [
            const TextSpan(text: 'Thông báo sẽ gửi tới '),
            TextSpan(text: '${host.meta.split(' ').first} thành viên', style: AppText.smallStrong),
            const TextSpan(text: ' CLB'),
          ])),
        ),
      ]),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: host.name,
        title: 'Tạo buổi giao lưu',
        showBack: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: RallyButton(label: 'Lưu nháp', icon: Symbols.save_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: () => showRallyToast(context, 'Đã lưu nháp · tiếp tục bất cứ lúc nào từ Lịch đấu', icon: Symbols.save_rounded)),
          ),
        ],
      ),
      bottomBar: ActionBar(children: [
        SizedBox(
          width: 56,
          child: Tooltip(
            message: 'Xem trước',
            child: RallyButton(label: '', icon: Symbols.visibility_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: () => showRallyToast(context, 'Xem trước: thẻ buổi hiển thị như trong Lịch đấu', icon: Symbols.visibility_rounded)),
          ),
        ),
        Expanded(child: RallyButton(label: 'Tạo buổi giao lưu', icon: Symbols.bolt_rounded, size: ButtonSize.lg, expand: true, loading: _creating, onPressed: _create)),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _stepTitle(int n, String title, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(9)),
            child: Text('$n', style: AppText.num(13, color: AppColors.lime400)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppText.h3.copyWith(fontWeight: FontWeight.w800, height: 1.5))),
          ?trailing,
        ]),
      );

  Widget _bump(int tick, Widget child) => tick == 0 ? child : child.animate(key: ValueKey(tick)).scaleXY(begin: 1.15, end: 1, duration: 450.ms, curve: AppMotion.spring);

  Widget _step1(_Host host) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stepTitle(1, 'Đơn vị tổ chức', trailing: Text('Bắt buộc', style: AppText.small)),
        _bump(
          _bumpHost,
          RallyHeroCard(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                const IconTile(icon: Symbols.sports_tennis_rounded, bg: AppColors.lime400, fg: AppColors.ink900, size: 48, filled: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(host.name, style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 4),
                      const Icon(Symbols.verified_rounded, size: 18, color: AppColors.lime400, fill: 1),
                    ]),
                    Text(host.meta, style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
                  ]),
                ),
                RallyButton(label: 'Đổi', icon: Symbols.swap_horiz_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: _pickHost),
              ]),
              const SizedBox(height: 12),
              GlassPanel(
                child: Row(children: [
                  const Icon(Symbols.account_balance_wallet_rounded, size: 18, color: AppColors.lime400),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Quỹ khả dụng', style: AppText.small.copyWith(color: Colors.white70))),
                  Text(fmtMoney(host.fund), style: AppText.num(17, color: Colors.white)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        RallyCard(
          tone: CardTone.flat,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ToggleRow(
            icon: Symbols.public_rounded,
            iconBg: AppColors.gold100,
            iconFg: AppColors.goldText,
            title: 'Mở cho người ngoài CLB',
            subtitleWidget: Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, height: 1.5), children: [
              const TextSpan(text: 'Hiện ở Khám phá · giới hạn Elo '),
              TextSpan(text: '1.250 – 1.650', style: AppText.num(11.5, color: AppColors.ink900)),
            ])),
            value: _guests,
            onChanged: (v) => setState(() => _guests = v),
          ),
        ),
      ]);

  Widget _step2() => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle(2, 'Thông tin buổi'),
          Row(children: [
            Expanded(child: Text('Tên buổi giao lưu', style: AppText.label)),
            ValueListenableBuilder(valueListenable: _title, builder: (_, v, _) => Text('${v.text.length}/60', style: AppText.num(11.5, weight: FontWeight.w500, color: AppColors.muted))),
          ]),
          const SizedBox(height: 6),
          TextField(
            controller: _title,
            maxLength: 60,
            style: AppText.body,
            decoration: InputDecoration(
              counterText: '',
              prefixIcon: const Icon(Symbols.edit_note_rounded),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.court600, width: 2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: Text('Hạng khuyến nghị', style: AppText.label)), Text('theo Elo CLB', style: AppText.small)]),
          const SizedBox(height: 8),
          for (var r = 0; r < 4; r += 2) ...[
            if (r > 0) const SizedBox(height: 8),
            Row(children: [
              for (var i = r; i < r + 2; i++) ...[
                if (i > r) const SizedBox(width: 8),
                Expanded(child: _bump(i == _level ? _level + 1 : 0, _Level(title: _levels[i].$1, range: _levels[i].$2, active: i == _level, onTap: () => setState(() => _level = i)))),
              ],
            ]),
          ],
          const SizedBox(height: 12),
          ToggleRow(
            icon: Symbols.military_tech_rounded,
            iconBg: AppColors.lime100,
            iconFg: AppColors.limeText,
            title: 'Tính Elo cho các trận',
            subtitle: 'Trận xếp hạng · hệ số K = 32 · ghép cặp cân bằng',
            value: _rated,
            onChanged: (v) => setState(() => _rated = v),
          ),
        ]),
      );

  Widget _step3(SessionCost c) {
    final (time, rate) = _times[_time];
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stepTitle(3, 'Thời gian & địa điểm'),
        Row(children: [
          Expanded(child: _PickBox(icon: Symbols.event_rounded, label: 'Ngày', value: '${fmtWeekday(_date)}, ${fmtDate(_date)}', onTap: _pickDate)),
          const SizedBox(width: 8),
          Expanded(child: _PickBox(icon: Symbols.schedule_rounded, label: 'Khung giờ', value: time, num: true, onTap: _pickTime)),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Symbols.repeat_rounded, color: AppColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 13, fontWeight: FontWeight.w600, height: 1.5), children: [
              const TextSpan(text: 'Lặp lại hằng tuần vào '),
              TextSpan(text: fmtWeekday(_date), style: const TextStyle(fontWeight: FontWeight.w800)),
            ])),
          ),
          RallyToggle(value: _repeat, onChanged: (v) => setState(() => _repeat = v)),
        ]),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.court600, AppColors.ink900], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(16)),
                child: const Center(child: SizedBox(width: 56, height: 56, child: CustomPaint(painter: _VenueArtPainter()))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const FlatChip(label: 'Sân quen', icon: Symbols.favorite_rounded, filledIcon: true, bg: AppColors.lime100, fg: AppColors.limeText),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => context.go('/explore'),
                      child: Row(children: [
                        Text('Đổi sân', style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
                        const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text('Sân Cầu Lông Tân Phong', style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.5), overflow: TextOverflow.ellipsis),
                  Text('12 Nguyễn Thị Thập, Q7 · 1,2 km', style: AppText.small, overflow: TextOverflow.ellipsis),
                  Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, height: 1.5), children: [
                    const WidgetSpan(child: Icon(Symbols.star_rounded, size: 13, color: AppColors.gold500, fill: 1)),
                    const TextSpan(text: ' 4,7 (312) · '),
                    TextSpan(text: '${fmtMoney(rate)}/h', style: AppText.num(11.5, color: AppColors.ink900)),
                    TextSpan(text: rate == 120000 ? ' giờ cao điểm' : ' giờ thường'),
                  ])),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Text('Chọn sân ', style: AppText.label.copyWith(fontSize: 12.5)),
              Text('(${_courts.length} sân)', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('Sân 1 đã có người đặt', style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (var n = 1; n <= 6; n++) ...[
                if (n > 1) const SizedBox(width: 6),
                Expanded(child: _CourtChip(n: n, active: _courts.contains(n), busy: n == 1, bump: _bumpCourt, onTap: () => _toggleCourt(n))),
              ],
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _step4() {
    final perCourt = _slots / _courts.length;
    final pc = perCourt == perCourt.roundToDouble() ? perCourt.toInt().toString() : perCourt.toStringAsFixed(1).replaceAll('.', ',');
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stepTitle(4, 'Người chơi & đăng ký'),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Số slot', style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
              Text('$pc người/sân · nên 5–6 để luân phiên', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              _StepBtn(icon: Symbols.remove_rounded, tooltip: 'Giảm', onTap: () => _slotDelta(-1)),
              SizedBox(width: 38, child: Center(child: _bump(_bumpSlots, Text('$_slots', style: AppText.num(18))))),
              _StepBtn(icon: Symbols.add_rounded, tooltip: 'Tăng', onTap: () => _slotDelta(1)),
            ]),
          ),
        ]),
        const Divider(height: 24, color: AppColors.line),
        ToggleRow(title: 'Mở hàng chờ', subtitle: 'Tối đa 4 người · tự động lên theo thứ tự khi có người hủy', value: _waitlist, onChanged: (v) => setState(() => _waitlist = v)),
        const Divider(height: 24, color: AppColors.line),
        Text('Hủy miễn phí trước giờ chơi', style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
        const SizedBox(height: 8),
        Row(children: [
          for (final h in const [2, 4, 12, 24]) ...[
            if (h != 2) const SizedBox(width: 8),
            SelectChip(label: '$h tiếng', selected: _cancelH == h, onTap: () => setState(() => _cancelH = h)),
          ],
        ]),
      ]),
    );
  }

  Widget _step5(SessionCost c, _Host host) => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle(5, 'Dự toán chi phí', trailing: const RallyChip(label: 'Tự tính', icon: Symbols.bolt_rounded, tone: ChipTone.court)),
          _costRow(Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 13, height: 1.5), children: [
            const TextSpan(text: 'Tiền sân · '),
            TextSpan(text: '${c.courts} sân × ${c.hours} giờ × ${fmtInt(c.rate)}', style: AppText.num(13, weight: FontWeight.w500, color: AppColors.muted)),
          ])), fmtMoney(c.courtCost)),
          const SizedBox(height: 10),
          _costRow(Text('Cầu Yonex AS40', style: AppText.small.copyWith(fontSize: 13, height: 1.5)), fmtMoney(c.shuttle)),
          const SizedBox(height: 10),
          _costRow(Text('Nước uống', style: AppText.small.copyWith(fontSize: 13, height: 1.5)), fmtMoney(c.water)),
          const Divider(height: 20, color: AppColors.line),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text('Tổng chi phí', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700))),
            _animMoney(c.total, AppText.num(18)),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text('Quỹ CLB bù', style: AppText.bodyStrong.copyWith(fontSize: 13, fontWeight: FontWeight.w700, height: 1.5))),
            Text(fmtMoney(c.appliedSubsidy), style: AppText.num(13, color: AppColors.court600)),
          ]),
          const SizedBox(height: 8),
          RallyRange(value: _subsidy.toDouble(), min: 0, max: 300000, step: 10000, onChanged: (v) => setState(() => _subsidy = v.round())),
          const SizedBox(height: 4),
          Text('Quỹ khả dụng ${fmtMoney(host.fund)} · tạm giữ khi buổi được tạo', style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
          const SizedBox(height: 16),
          // .card-dark !p-4 !rounded-[18px] — court-line motif + glows, clipped to 18px.
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.hero),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: RallyHeroCard(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Kicker('Mỗi người trả', color: AppColors.lime400),
                  _bump(c.perHead, _animMoney(c.perHead, AppText.money.copyWith(color: AppColors.lime400))),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('(${fmtInt(c.total)} − ${fmtInt(c.appliedSubsidy)}) / ${c.slots}', style: AppText.num(11.5, weight: FontWeight.w500, color: Colors.white.withValues(alpha: .65))),
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .65), height: 1.5), children: [
                  const TextSpan(text: 'Không bù: '),
                  TextSpan(text: fmtMoney(c.perHeadNoSubsidy), style: AppText.num(11.5, color: Colors.white)),
                ])),
              ]),
            ]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.receipt_long_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(style: AppText.small, children: [
                TextSpan(text: 'Tất toán sau buổi', style: AppText.smallStrong),
                const TextSpan(text: ' theo số người đã check-in: trừ vào số dư cá nhân trong quỹ hoặc trả qua VietQR. App chỉ ghi sổ, tiền nằm ở tài khoản VietinBank của CLB.'),
              ])),
            ),
          ]),
        ]),
      );

  Widget _animMoney(int v, TextStyle style) => TweenAnimationBuilder<double>(
        tween: Tween(end: v.toDouble()),
        duration: 500.ms,
        curve: AppMotion.easeOut,
        builder: (_, x, _) => Text(fmtMoney(v % 1000 == 0 ? (x / 1000).round() * 1000 : x), style: style),
      );

  Widget _costRow(Widget label, String value) => Row(children: [Expanded(child: label), Text(value, style: AppText.num(13))]);

  Widget _step6() => RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle(6, 'Quy định & lưu ý', trailing: Text('Không bắt buộc', style: AppText.small)),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: 5,
            style: AppText.body,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.court600, width: 2)),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in _noteTags)
              GestureDetector(
                onTap: () => setState(() {
                  _notes.text = '${_notes.text.trim()} $t.'.trim();
                  _usedTags.add(t);
                }),
                child: _bump(_usedTags.contains(t) ? 1 : 0, RallyChip(label: '+ $t', tone: _usedTags.contains(t) ? ChipTone.limeSoft : ChipTone.outline)),
              ),
          ]),
        ]),
      );
}

class _Level extends StatelessWidget {
  const _Level({required this.title, required this.range, required this.active, required this.onTap});
  final String title, range;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: active ? AppColors.ink900 : AppColors.ink100, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.label.copyWith(fontWeight: FontWeight.w800, height: 1.5, color: active ? Colors.white : AppColors.ink900)),
            const SizedBox(height: 2),
            Text(range, style: AppText.num(11.5, weight: FontWeight.w500, height: 1.5, color: active ? AppColors.lime400 : AppColors.muted)),
          ]),
        ),
      );
}

class _PickBox extends StatelessWidget {
  const _PickBox({required this.icon, required this.label, required this.value, required this.onTap, this.num = false});
  final IconData icon;
  final String label, value;
  final VoidCallback onTap;
  final bool num;
  @override
  Widget build(BuildContext context) => RallyCard(
        tone: CardTone.soft,
        onTap: onTap,
        child: Row(children: [
          Icon(icon, color: AppColors.court600),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: num ? AppText.num(13.5, color: AppColors.ink900) : AppText.label.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      );
}

class _CourtChip extends StatelessWidget {
  const _CourtChip({required this.n, required this.active, required this.busy, required this.bump, required this.onTap});
  final int n;
  final bool active, busy;
  final int bump;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Sân $n${busy ? ' đã có người đặt' : ''}',
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: busy ? .45 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppColors.court600 : AppColors.ink100,
                borderRadius: BorderRadius.circular(12),
                boxShadow: active ? const [BoxShadow(color: Color(0xCC1E5BFF), blurRadius: 18, spreadRadius: -10, offset: Offset(0, 8))] : null,
              ),
              child: Text('$n', style: AppText.label.copyWith(fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.ink900, decoration: busy ? TextDecoration.lineThrough : null)),
            ),
          ),
        ),
      );
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(borderRadius: BorderRadius.circular(10), onTap: onTap, child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 20))),
        ),
      );
}

/// `.venue-art` SVG: court outline + service lines, lime net.
class _VenueArtPainter extends CustomPainter {
  const _VenueArtPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 60;
    canvas.scale(k);
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8, 14, 44, 32), const Radius.circular(1)), p);
    canvas.drawLine(const Offset(22, 14), const Offset(22, 46), p);
    canvas.drawLine(const Offset(38, 14), const Offset(38, 46), p);
    canvas.drawLine(const Offset(8, 30), const Offset(22, 30), p);
    canvas.drawLine(const Offset(38, 30), const Offset(52, 30), p);
    canvas.drawLine(
      const Offset(30, 14),
      const Offset(30, 46),
      Paint()
        ..color = AppColors.lime400
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
