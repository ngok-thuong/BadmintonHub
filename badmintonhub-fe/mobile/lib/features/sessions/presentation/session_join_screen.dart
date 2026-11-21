// Port of prototype/pages/sessions/session-join.html (route /s/:code, optional ?state=…&date=sat).
// States: default (Gia Bảo, còn slot), full, nonmember (Phúc An), elo, debt (Lê Quốc Anh), registered (Tuấn Kiệt slot #4), expired.
// Unknown codes always land on "expired". A demo switcher at the bottom swaps state in place.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/sessions_mock.dart';
import 'widgets/session_widgets.dart';

enum _Cond { ok, warn, bad }

class SessionJoinScreen extends ConsumerStatefulWidget {
  const SessionJoinScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<SessionJoinScreen> createState() => _SessionJoinScreenState();
}

class _SessionJoinScreenState extends ConsumerState<SessionJoinScreen> {
  late final String _code = widget.code.toUpperCase().substring(0, widget.code.length.clamp(0, 6));
  JoinState _state = JoinState.normal;
  String _date = 'tonight';
  bool _init = false;
  bool _claiming = false, _claimed = false, _waiting = false, _waited = false, _guestSent = false;
  bool _demoOpen = true;
  int? _claimedNo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final q = GoRouterState.of(context).uri.queryParameters;
    _state = JoinState.values.firstWhere((s) => s.name == q['state'] || (q['state'] == 'default' && s == JoinState.normal), orElse: () => JoinState.normal);
    if (!knownSessionCodes.containsKey(_code)) _state = JoinState.expired;
    _date = q['date'] == 'sat' || knownSessionCodes[_code] == 'sat' ? 'sat' : 'tonight';
  }

  JoinPersona get _p => joinPersonas[_state]!;
  InviteDate get _d => ref.read(inviteDatesProvider).firstWhere((d) => d.key == _date);
  bool get _tonight => _date == 'tonight';
  bool get _registeredHere => _state == JoinState.registered && _tonight;

  List<Player> _people() {
    final list = _tonight ? [for (final id in Canon.tonight.registered) Canon.byId(id)] : [...ref.read(satRosterProvider)];
    if (_state == JoinState.full && _tonight) list.add(Canon.byId('HoN'));
    return list;
  }

  void _setState(JoinState s) => setState(() {
        _state = s;
        _date = 'tonight';
        _claiming = _claimed = _waiting = _waited = _guestSent = false;
        _claimedNo = null;
      });

  void _switchDate(String k) {
    if (_claimed || _waited) return showRallyToast(context, 'Bạn đã giữ slot · mở chi tiết buổi để đổi ngày', icon: Symbols.info_rounded);
    if (k == _date) return;
    setState(() => _date = k);
    showRallyToast(context, 'Đang xem buổi ${k == 'tonight' ? 'tối nay 19/11' : 'Thứ 7 22/11 · 07:00'}', icon: Symbols.event_repeat_rounded);
  }

  void _claim() {
    if (_claiming || _claimed) return;
    setState(() => _claiming = true);
    Future.delayed(750.ms, () {
      if (!mounted) return;
      final no = _people().length + 1;
      HapticFeedback.mediumImpact();
      setState(() {
        _claiming = false;
        _claimed = true;
        _claimedNo = no;
      });
      showRallyToast(context, 'Đã giữ slot #$no · ${_d.title}', icon: Symbols.confirmation_number_rounded);
    });
  }

  void _wait() {
    if (_waiting || _waited) return;
    setState(() => _waiting = true);
    Future.delayed(650.ms, () {
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _waiting = false;
        _waited = true;
      });
      showRallyToast(context, 'Đã vào hàng chờ vị trí #1 · sẽ báo khi có slot', icon: Symbols.queue_rounded);
    });
  }

  void _openCancel() {
    showRallySheet<void>(
      context,
      title: 'Huỷ slot #4?',
      child: Builder(
        builder: (ctx) => Column(children: [
          const IconTile(icon: Symbols.event_busy_rounded, bg: AppColors.coral100, fg: AppColors.coral600, size: 56),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 13, height: 1.45), children: [
              const TextSpan(text: 'Còn hơn 4 giờ trước giờ đấu nên '),
              TextSpan(text: 'huỷ miễn phí', style: AppText.smallStrong.copyWith(fontSize: 13)),
              const TextSpan(text: '. Slot #4 sẽ mở lại; nếu có người trong hàng chờ, họ được tự đôn lên.'),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: RallyButton(label: 'Giữ slot', variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: 'Xác nhận huỷ',
                variant: ButtonVariant.danger,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showRallyToast(context, 'Đã huỷ slot #4 · không mất phí', icon: Symbols.event_busy_rounded);
                  context.go('/sessions');
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  void _openGuest() {
    final msg = TextEditingController(text: 'Chào anh Hoàng, mình xin đánh giao lưu tối nay nhé!');
    showRallySheet<void>(
      context,
      title: 'Đăng ký vãng lai',
      subtitle: 'Chủ nhiệm duyệt khách trước khi giữ slot. Bạn sẽ nhận thông báo khi được duyệt.',
      child: Builder(
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RallyCard(
            tone: CardTone.soft,
            child: Row(children: [
              const RallyAvatar(initials: 'PA', tint: 4),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bạn · khách', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  Text.rich(TextSpan(style: AppText.small, children: [
                    TextSpan(text: '${_p.tier} · '),
                    TextSpan(text: 'Elo ${fmtElo(_p.elo)}', style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted)),
                    const TextSpan(text: ' · trong khoảng 1.250 – 1.650'),
                  ])),
                ]),
              ),
              const Icon(Symbols.check_circle_rounded, color: AppColors.lime600, fill: 1),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: Text('Lời nhắn cho chủ nhiệm', style: AppText.label)), Text('tuỳ chọn', style: AppText.small)]),
          const SizedBox(height: 6),
          TextField(
            controller: msg,
            minLines: 2,
            maxLines: 4,
            style: AppText.body,
            decoration: InputDecoration(
              hintText: 'Ví dụ: Mình chơi đôi nam, hay đánh ở sân Tân Phong…',
              filled: true,
              fillColor: AppColors.surface,
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.court600, width: 2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: 'Để sau', variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: 'Gửi yêu cầu',
                icon: Symbols.send_rounded,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  setState(() => _guestSent = true);
                  showRallyToast(context, 'Đã gửi yêu cầu vãng lai · chờ Minh Hoàng duyệt', icon: Symbols.send_rounded);
                },
              ),
            ),
          ]),
        ]),
      ),
    ).whenComplete(msg.dispose);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteDatesProvider);
    final expired = _state == JoinState.expired;
    final sections = <Widget>[
      _inviter(),
      if (expired) _expired() else ...[
        _hero(),
        _dates(),
        ?_notice(),
        _slots(),
        _conditions(),
        _cost(),
        RallyCard(
          onTap: () => context.push('/venues/tan-phong'),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const IconTile(icon: Symbols.location_on_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Sân Cầu Lông Tân Phong', style: AppText.h3),
                  Text(ref.read(tonightSessionProvider).address, style: AppText.small),
                ]),
              ),
              const FlatChip(label: '1,2 km', num: true, bg: AppColors.court100, fg: AppColors.court700),
            ]),
            const SizedBox(height: 12),
            const MiniMap(height: 120),
          ]),
        ),
      ],
      _demo(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Lời mời qua QR',
        title: expired ? 'Mã mời không còn hiệu lực' : 'Đăng ký buổi giao lưu',
        showBack: true,
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: 'Chia sẻ',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'https://smashclub.app/s/$_code'));
              showRallyToast(context, 'Đã sao chép link mời', icon: Symbols.link_rounded);
            },
          ),
        ],
      ),
      bottomBar: _actionBar(),
      children: [
        for (var i = 0; i < sections.length; i++)
          KeyedSubtree(
            key: ValueKey('$_state$i'),
            child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
          ),
      ],
    );
  }

  Widget _inviter() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
        child: Row(children: [
          const RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
              TextSpan(text: 'Minh Hoàng', style: AppText.smallStrong.copyWith(fontSize: 12.5)),
              const TextSpan(text: ' · Chủ nhiệm mời bạn đăng ký'),
            ])),
          ),
          RallyChip(label: _code, icon: Symbols.qr_code_2_rounded, tone: ChipTone.court),
        ]),
      );

  Widget _expired() => RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(children: [
          SizedBox(
            width: 132,
            height: 132,
            child: Stack(clipBehavior: Clip.none, children: [
              const CustomPaint(size: Size(132, 132), painter: _DeadQrPainter()),
              Positioned(
                right: -6,
                bottom: -6,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 5)),
                  child: const Icon(Symbols.timer_off_rounded, color: Colors.white, size: 26),
                ).animate(delay: 400.ms).scaleXY(begin: 0, end: 1, duration: 600.ms, curve: AppMotion.spring),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(style: AppText.h2, children: [const TextSpan(text: 'Mã '), TextSpan(text: _code, style: AppText.num(20)), const TextSpan(text: ' đã hết hạn')]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: Text.rich(
              TextSpan(style: AppText.small, children: [
                const TextSpan(text: 'Buổi '),
                TextSpan(text: Canon.tonight.title, style: AppText.smallStrong),
                const TextSpan(text: ' đã đóng đăng ký lúc 18:30, hoặc chủ nhiệm đã tạo mã mới nên mã cũ không còn dùng được.'),
              ]),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            child: Row(children: [
              const IconTile(icon: Symbols.lightbulb_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 12.5, height: 1.5), children: [
                  const TextSpan(text: 'Nhắn chủ nhiệm '),
                  TextSpan(text: 'Minh Hoàng', style: AppText.bodyStrong.copyWith(fontSize: 12.5, height: 1.5)),
                  const TextSpan(text: ' để xin mã mới, hoặc nhờ Ban chuyên môn thêm bạn vào buổi.'),
                ])),
              ),
            ]),
          ),
        ]),
      );

  Widget _hero() {
    final n = _people().length + (_claimed ? 1 : 0);
    final left = 8 - n;
    final Widget status;
    if (_registeredHere || _claimed) {
      status = RallyChip(label: 'Bạn đã có slot #${_registeredHere ? 4 : _claimedNo}', icon: Symbols.check_circle_rounded, tone: ChipTone.stripe);
    } else if (left <= 0) {
      status = Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: AppColors.coral500.withValues(alpha: .2), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Symbols.block_rounded, size: 14, color: Color(0xFFFFB4AD)),
          const SizedBox(width: 4),
          Text('Hết slot · mở hàng chờ', style: AppText.smallStrong.copyWith(fontSize: 11.5, color: const Color(0xFFFFB4AD))),
        ]),
      );
    } else {
      status = RallyChip(label: 'CÒN $left/8 SLOT', tone: ChipTone.stripe, leading: const LiveDot(color: AppColors.ink900, size: 6));
    }
    final d = _d;
    return RallyHeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [const RallyChip(label: 'CLB Smashers Q7', icon: Symbols.groups_rounded, tone: ChipTone.glass), status]),
        const SizedBox(height: 12),
        AnimatedSwitcher(duration: AppMotion.base, child: Text(d.title, key: ValueKey(d.key), style: AppText.h1.copyWith(color: Colors.white))),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GlassInfo(label: 'Thời gian', value: d.dayLong, sub: d.time.split(' · ').last, subLime: true)),
          const SizedBox(width: 8),
          Expanded(child: GlassInfo(label: 'Sân', value: d.courtShort, sub: 'Tân Phong · Q7')),
        ]),
      ]),
    );
  }

  Widget _dates() {
    final n = _people().length + (_claimed && _tonight ? 1 : 0);
    final left = 8 - n;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader(title: 'Chọn ngày đăng ký', icon: Symbols.event_repeat_rounded, trailing: RallyChip(label: 'Hằng tuần', tone: ChipTone.court)),
      Row(children: [
        Expanded(
          child: DateOption(
            compact: true,
            kicker: 'Tối nay',
            title: 'Thứ 5 · 19/11',
            sub: _tonight ? '19:30 · ${left <= 0 ? 'đủ 8/8' : 'còn $left/8'}' : '19:30 · còn ${8 - Canon.tonight.registered.length - (_state == JoinState.full ? 1 : 0)}/8',
            active: _tonight,
            onTap: () => _switchDate('tonight'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: DateOption(compact: true, kicker: 'Buổi sau', title: 'Thứ 7 · 22/11', sub: '07:00 · còn 5/8', active: !_tonight, onTap: () => _switchDate('sat'))),
      ]),
    ]);
  }

  Widget? _notice() {
    if (_claimed) return _Ticket(no: _claimedNo!, sub: 'Huỷ miễn phí trước ${_d.freeUntil}', d: _d);
    if (!_tonight) return null;
    return switch (_state) {
      JoinState.full => RallyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _noticeHead(Symbols.hourglass_top_rounded, AppColors.gold100, AppColors.goldText, 'Buổi đã đủ 8/8 slot',
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  const TextSpan(text: 'Hàng chờ đang trống, bạn sẽ đứng '),
                  TextSpan(text: 'vị trí #1', style: AppText.smallStrong.copyWith(fontSize: 12.5)),
                  const TextSpan(text: '.'),
                ]))),
            const SizedBox(height: 12),
            _step(1, 'Có người huỷ slot → bạn tự được đôn lên, không cần thao tác.'),
            _step(2, 'App gửi thông báo ngay khi bạn có slot.'),
            _step(3, 'Không được vào thì không mất phí. Rời hàng chờ bất cứ lúc nào.'),
          ]),
        ),
      JoinState.nonmember => RallyCard(
          child: Column(children: [
            _noticeHead(Symbols.lock_person_rounded, AppColors.court100, AppColors.court600, 'Buổi dành cho thành viên CLB',
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  const TextSpan(text: 'Tham gia CLB Smashers Q7 để đăng ký mọi buổi T3 · T5 · T7 · CN. Buổi này cũng nhận '),
                  TextSpan(text: 'khách vãng lai', style: AppText.smallStrong.copyWith(fontSize: 12.5)),
                  const TextSpan(text: ' có Elo 1.250 – 1.650, cần chủ nhiệm duyệt.'),
                ]))),
            const SizedBox(height: 12),
            RallyCard(
              tone: CardTone.soft,
              onTap: () => context.push('/c/Q7SMSH'),
              child: Row(children: [
                const IconTile(icon: Symbols.groups_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('CLB Smashers Q7', style: AppText.label),
                    Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, height: 1.5), children: [
                      const TextSpan(text: '24 thành viên · chế độ Duyệt · mã '),
                      TextSpan(text: 'Q7SMSH', style: AppText.num(11.5, color: AppColors.muted)),
                    ])),
                  ]),
                ),
                const Icon(Symbols.chevron_right_rounded, color: AppColors.court600),
              ]),
            ),
          ]),
        ),
      JoinState.elo => RallyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _noticeHead(Symbols.trending_down_rounded, AppColors.coral100, AppColors.coral600, 'Ngoài khoảng Elo của buổi',
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
                  const TextSpan(text: 'Buổi mở cho khách có Elo '),
                  TextSpan(text: '1.250 – 1.650', style: AppText.num(12.5, color: AppColors.ink900)),
                  const TextSpan(text: ' để các trận cân sức. Elo của bạn là '),
                  TextSpan(text: fmtElo(_p.elo), style: AppText.num(12.5, color: AppColors.ink900)),
                  const TextSpan(text: ', thấp hơn mức tối thiểu '),
                  TextSpan(text: '${1250 - _p.elo}', style: AppText.num(12.5, color: AppColors.coral600)),
                  const TextSpan(text: ' điểm.'),
                ]))),
            const SizedBox(height: 16),
            _Band(me: _p.elo),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (final t in const ['900', '1.250', '1.650', '2.000']) Text(t, style: AppText.num(10.5, weight: FontWeight.w600, color: AppColors.muted)),
            ]),
            const SizedBox(height: 12),
            InfoLine(icon: Symbols.info_rounded, child: Text('Quản trị vẫn có thể thêm tay nếu thấy phù hợp. Bạn có thể thử các buổi Bạc – Vàng gần đây.', style: AppText.small)),
          ]),
        ),
      JoinState.debt => Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.coral200, width: 1.5)),
          child: RallyCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _noticeHead(Symbols.account_balance_wallet_rounded, AppColors.coral100, AppColors.coral600, 'Bạn đang nợ quỹ quá hạn', Text('Quyền đăng ký buổi tạm khoá cho đến khi thanh toán xong.', style: AppText.small.copyWith(fontSize: 12.5, height: 1.5))),
              const SizedBox(height: 12),
              RallyCard(
                tone: CardTone.soft,
                child: Column(children: [
                  _moneyRow('Quỹ tháng 10', 150000),
                  _moneyRow('Quỹ tháng 11', 150000),
                  _moneyRow('Buổi 12/11', 50000),
                  const Divider(height: 14, color: AppColors.line),
                  Row(children: [
                    Expanded(child: Text('Tổng cần trả', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700))),
                    Text(fmtMoney(350000), style: AppText.num(22, color: AppColors.coral600)),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
              Text('Thanh toán qua VietQR vào tài khoản CLB (${Canon.bankMasked}). Slot #8 vẫn còn trống tới khi có người khác giữ.', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
            ]),
          ),
        ),
      JoinState.registered => _Ticket(no: 4, sub: 'Đăng ký lúc 08:12 ngày 17/11 · huỷ miễn phí trước 15:30', d: _d),
      _ => null,
    };
  }

  Widget _noticeHead(IconData icon, Color bg, Color fg, String title, Widget body) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(icon: icon, bg: bg, fg: fg),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)), body])),
      ]);

  Widget _step(int n, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RallyChip(label: '$n', tone: ChipTone.court),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: AppText.body.copyWith(fontSize: 12.5, height: 1.5))),
        ]),
      );

  Widget _moneyRow(String l, int v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [Expanded(child: Text(l, style: AppText.small.copyWith(fontSize: 12.5, height: 1.5))), Text(fmtMoney(v), style: AppText.num(12.5))]),
      );

  Widget _slots() {
    final list = _people();
    final myIdx = _registeredHere ? 3 : -1;
    final full = list.length >= 8;
    final shown = list.length + (_claimed ? 1 : 0);
    final tiles = <Widget>[
      for (var k = 0; k < list.length; k++)
        SlotTile(no: k + 1, initials: list[k].initials, name: k == myIdx ? 'Bạn' : list[k].name.split(' ').last, elo: list[k].elo!, tint: list[k].tint, me: list[k].isMe && k == myIdx, inkAvatar: list[k].isMe),
      for (var k = list.length; k < 8; k++)
        if (_claimed && k == list.length)
          SlotTile(no: k + 1, initials: 'GB', name: 'Bạn', elo: _p.elo, tint: 5, highlight: true).animate().scaleXY(begin: .7, end: 1, duration: 800.ms, curve: AppMotion.spring)
        else
          EmptySlotTile(no: k + 1, label: k == list.length && _state == JoinState.normal ? 'Slot của bạn' : 'Trống', blink: k == list.length, dim: k != list.length),
    ];
    return RallyHeroCard( // .card-dark !p-4 (court-line motif + glows)
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          const Icon(Symbols.grid_view_rounded, color: AppColors.lime400, size: 20),
          const SizedBox(width: 6),
          Expanded(child: Text('Slot', style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
          RallyChip(label: '$shown/8${full ? ' · hàng chờ ${_waited ? 1 : 0}' : ''}', tone: ChipTone.glass),
        ]),
        const SizedBox(height: 12),
        SlotGrid(
          footer: full
              ? CustomPaint(
                  painter: DashedRRectPainter(color: AppColors.gold400.withValues(alpha: .6)),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _waited ? AppColors.gold400.withValues(alpha: .12) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Symbols.hourglass_top_rounded, size: 18, color: AppColors.gold400, fill: _waited ? 1 : 0),
                      const SizedBox(width: 6),
                      Text(_waited ? 'Hàng chờ 1/4 · Bạn ở vị trí #1' : 'Hàng chờ 0/4 · bạn sẽ ở vị trí #1', style: AppText.smallStrong.copyWith(color: AppColors.gold400, fontSize: 11.5)),
                    ]),
                  ),
                )
              : null,
          children: tiles,
        ),
        const SizedBox(height: 12),
        FullProgress(key: ValueKey('sb$shown$_date'), value: (shown / 8).clamp(0, 1), color: AppColors.lime400, track: Colors.white.withValues(alpha: .12), height: 6),
      ]),
    );
  }

  Widget _conditions() {
    final n = _people().length;
    final full = n >= 8;
    final p = _p;
    final c = <(_Cond, String, String)>[
      p.member ? (_Cond.ok, 'Thành viên CLB Smashers Q7', 'Được đăng ký trực tiếp') : (_Cond.warn, 'Bạn chưa thuộc CLB Smashers Q7', 'Buổi ưu tiên thành viên · khách cần chủ nhiệm duyệt'),
      _state == JoinState.elo
          ? (_Cond.bad, 'Elo của bạn ${fmtElo(p.elo)} · ${p.tier}', 'Thấp hơn mức tối thiểu 1.250 là ${1250 - p.elo} điểm')
          : (_Cond.ok, 'Elo của bạn ${fmtElo(p.elo)} · ${p.tier}', p.member ? 'Thành viên không giới hạn Elo' : 'Trong khoảng mở cho khách 1.250 – 1.650'),
      p.debt ? (_Cond.bad, 'Đang nợ quỹ 350.000 ₫ quá hạn', 'Thanh toán để mở lại quyền đăng ký') : (_Cond.ok, 'Không nợ quỹ', 'Đã thanh toán đủ đến hôm nay'),
      if (_claimed)
        (_Cond.ok, 'Bạn đã có slot #$_claimedNo', 'Vừa đăng ký qua mã $_code')
      else if (_registeredHere)
        (_Cond.ok, 'Bạn đã có slot #4', 'Đăng ký lúc 08:12 ngày 17/11')
      else if (full)
        (_Cond.warn, 'Hết slot (8/8)', 'Có thể vào hàng chờ, tối đa 4 người')
      else
        (_Cond.ok, 'Còn ${8 - n}/8 slot', 'Đăng ký xong là giữ slot ngay'),
    ];
    final bad = c.any((x) => x.$1 == _Cond.bad), warn = c.any((x) => x.$1 == _Cond.warn);
    return RallyCard(
      child: Column(children: [
        SectionHeader(
          title: 'Điều kiện đăng ký',
          icon: Symbols.verified_user_rounded,
          trailing: bad
              ? const RallyChip(label: 'Chưa đủ điều kiện', icon: Symbols.block_rounded, tone: ChipTone.coral)
              : warn
                  ? const RallyChip(label: 'Cần lưu ý', icon: Symbols.info_rounded, tone: ChipTone.gold)
                  : const RallyChip(label: 'Đủ điều kiện', icon: Symbols.check_rounded, tone: ChipTone.limeSoft),
        ),
        for (var i = 0; i < c.length; i++) _condRow(c[i], i > 0),
      ]),
    );
  }

  Widget _condRow((_Cond, String, String) c, bool divider) {
    final (bg, fg, icon) = switch (c.$1) {
      _Cond.ok => (AppColors.lime100, AppColors.limeText, Symbols.check_rounded),
      _Cond.bad => (AppColors.coral100, AppColors.coral600, Symbols.close_rounded),
      _Cond.warn => (AppColors.gold100, AppColors.goldText, Symbols.priority_high_rounded),
    };
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
      child: Row(children: [
        Container(width: 28, height: 28, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: 17, color: fg, fill: 1, weight: 700)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.$2, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
            Text(c.$3, style: AppText.small),
          ]),
        ),
      ]),
    );
    return c.$1 == _Cond.bad ? row.animate(delay: 600.ms).shake(hz: 6, offset: const Offset(5, 0), duration: 500.ms) : row;
  }

  Widget _cost() {
    final s = ref.read(tonightSessionProvider);
    final fee = s.feePerPerson(s.capacity);
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionHeader(title: 'Chi phí dự kiến', icon: Symbols.receipt_long_rounded, trailing: RallyChip(label: 'Tất toán sau buổi', tone: ChipTone.limeSoft)),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CountUpText(value: fee, money: true, style: AppText.money.copyWith(color: AppColors.court600)),
              Text('mỗi người · ${_d.costNote}', style: AppText.small),
            ]),
          ),
          const IconTile(icon: Symbols.savings_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 48),
        ]),
        const SizedBox(height: 12),
        RallyCard(
          tone: CardTone.soft,
          child: Column(children: [
            _kv(Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 12.5, height: 1.5), children: [
              const TextSpan(text: 'Sân '),
              TextSpan(text: '2 sân × 2 giờ × 120.000', style: AppText.num(12.5, weight: FontWeight.w500, color: AppColors.muted)),
            ])), fmtMoney(s.costCourt)),
            _kv(Text('Cầu ${s.shuttle} · nước', style: AppText.small.copyWith(fontSize: 12.5, height: 1.5)), fmtMoney(s.costShuttle + s.costWater)),
            _kv(Text('Quỹ CLB bù', style: AppText.small.copyWith(fontSize: 12.5, height: 1.5)), '− ${fmtMoney(s.subsidy)}', color: AppColors.limeText),
            const Divider(height: 12, color: AppColors.line),
            _kv(Text('Chia ${s.capacity} slot', style: AppText.bodyStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5)), '${fmtInt(s.totalCost - s.subsidy)} / ${s.capacity}'),
          ]),
        ),
        const SizedBox(height: 12),
        InfoLine(icon: Symbols.how_to_reg_rounded, child: Text.rich(TextSpan(children: [const TextSpan(text: 'Chưa trừ tiền khi giữ slot.', style: TextStyle(fontWeight: FontWeight.w700)), const TextSpan(text: ' Sau buổi, chi phí chia theo người đã check-in.')]))),
        const InfoLine(icon: Symbols.account_balance_wallet_rounded, child: Text('Trừ vào số dư của bạn trong quỹ, hoặc trả qua VietQR.')),
        InfoLine(
          icon: Symbols.event_busy_rounded,
          child: Text.rich(TextSpan(children: [
            const TextSpan(text: 'Huỷ trước '),
            const TextSpan(text: '4 tiếng', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' (trước ${_d.freeUntil}) thì không mất phí.'),
          ])),
        ),
      ]),
    );
  }

  Widget _kv(Widget l, String v, {Color color = AppColors.text}) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [Expanded(child: l), Text(v, style: AppText.num(12.5, color: color))]),
      );

  Widget _demo() => CustomPaint(
        foregroundPainter: const DashedRRectPainter(color: AppColors.ink300),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _demoOpen = !_demoOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  const Icon(Symbols.science_rounded, size: 18, color: AppColors.court600),
                  const SizedBox(width: 8),
                  Text('Xem trạng thái khác', style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  const RallyChip(label: 'demo'),
                  const Spacer(),
                  AnimatedRotation(turns: _demoOpen ? 0 : .5, duration: AppMotion.base, curve: AppMotion.spring, child: const Icon(Symbols.expand_less_rounded)),
                ]),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.base,
              curve: AppMotion.easeOut,
              child: _demoOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final s in JoinState.values)
                            SelectChip(
                              label: joinStateLabels[s]!,
                              selected: s == _state,
                              onTap: () {
                                if (s == JoinState.expired) {
                                  _setState(s);
                                } else if (!knownSessionCodes.containsKey(_code)) {
                                  context.go(s == JoinState.normal ? '/s/8QXK2M' : '/s/8QXK2M?state=${s.name}');
                                } else {
                                  _setState(s);
                                }
                              },
                            ),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          const Icon(Symbols.person_rounded, size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(child: Text('Đang giả lập: ${_p.label}', style: AppText.small.copyWith(fontSize: 11, height: 1.5))),
                        ]),
                      ]),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
        ),
      );

  Widget _actionBar() {
    final n = _people().length;
    List<Widget> row;
    bool col = false;
    if (_claimed) {
      row = [Expanded(child: RallyButton(label: 'Xem chi tiết buổi', icon: Symbols.confirmation_number_rounded, trailingIcon: Symbols.arrow_forward_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push('/sessions/tonight')))];
    } else if (_waited) {
      row = [
        RallyButton(
          label: 'Rời hàng chờ',
          variant: ButtonVariant.ghost,
          size: ButtonSize.lg,
          onPressed: () {
            showRallyToast(context, 'Đã rời hàng chờ', icon: Symbols.logout_rounded);
            context.go('/sessions');
          },
        ),
        Expanded(child: RallyButton(label: 'Đang chờ · vị trí #1', icon: Symbols.notifications_active_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, onPressed: () => context.go('/sessions'))),
      ];
    } else if (_registeredHere) {
      row = [
        RallyButton(label: 'Huỷ', icon: Symbols.event_busy_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: _openCancel),
        Expanded(child: RallyButton(label: 'Xem chi tiết buổi', icon: Symbols.confirmation_number_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push('/sessions/tonight'))),
      ];
    } else if (_state == JoinState.expired) {
      row = [
        RallyButton(label: 'Quét mã khác', icon: Symbols.qr_code_scanner_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: () => context.push('/scan')),
        Expanded(
          child: RallyButton(
            label: 'Nhắn chủ nhiệm',
            icon: Symbols.chat_rounded,
            size: ButtonSize.lg,
            expand: true,
            onPressed: () => showRallyToast(context, 'Đã mở chat với Minh Hoàng · gợi ý: “Anh gửi em mã mới buổi tối nay nhé”', icon: Symbols.chat_rounded),
          ),
        ),
      ];
    } else if (_state == JoinState.debt) {
      row = [
        RallyButton(label: 'Xin gia hạn', variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => context.push('/clubs/smashers-q7/members/QA/grace')),
        Expanded(child: RallyButton(label: 'Thanh toán ${fmtMoney(350000)}', icon: Symbols.qr_code_2_rounded, variant: ButtonVariant.danger, size: ButtonSize.lg, expand: true, onPressed: () => context.push('/clubs/smashers-q7/fund/topup'))),
      ];
    } else if (_state == JoinState.elo) {
      row = [
        RallyButton(label: 'Nhắn', icon: Symbols.chat_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: () => showRallyToast(context, 'Đã mở chat với Minh Hoàng để xin thêm tay vào buổi', icon: Symbols.chat_rounded)),
        Expanded(child: RallyButton(label: 'Tìm buổi phù hợp', icon: Symbols.search_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.go('/sessions'))),
      ];
    } else if (_state == JoinState.nonmember) {
      col = true;
      row = _guestSent
          ? [
              RallyButton(label: 'Tham gia CLB để đăng ký', variant: ButtonVariant.outline, expand: true, onPressed: () => context.push('/c/Q7SMSH')),
              RallyButton(label: 'Đã gửi · chờ duyệt', icon: Symbols.hourglass_top_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, expand: true, onPressed: () => showRallyToast(context, 'Yêu cầu đang chờ duyệt · bạn sẽ nhận thông báo', icon: Symbols.hourglass_top_rounded)),
            ]
          : [
              RallyButton(label: 'Tham gia CLB để đăng ký', icon: Symbols.group_add_rounded, size: ButtonSize.lg, expand: true, onPressed: () => context.push('/c/Q7SMSH')),
              RallyButton(label: 'Đăng ký vãng lai · chờ duyệt', icon: Symbols.person_add_rounded, variant: ButtonVariant.outline, expand: true, onPressed: _openGuest),
            ];
    } else if (n >= 8) {
      row = [Expanded(child: RallyButton(label: _waiting ? 'Đang xếp hàng…' : 'Vào hàng chờ (vị trí #1)', icon: Symbols.queue_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, loading: _waiting, onPressed: _wait))];
    } else {
      row = [
        Expanded(
          child: RallyButton(
            label: _claiming ? 'Đang giữ slot…' : 'Giữ slot #${n + 1} · ${fmtMoney(ref.read(tonightSessionProvider).feePerPerson(8))} dự kiến',
            icon: Symbols.add_task_rounded,
            size: ButtonSize.lg,
            expand: true,
            loading: _claiming,
            onPressed: _claim,
          ),
        ),
      ];
    }
    final key = ValueKey('$_state$_claimed$_waited$_guestSent$_date');
    if (col) {
      return Container(
        key: key,
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        color: AppColors.paper,
        child: Column(mainAxisSize: MainAxisSize.min, children: [row[0], const SizedBox(height: 8), row[1]]),
      ).animate().fadeIn(duration: 300.ms).slideY(begin: .2, end: 0, duration: 450.ms, curve: AppMotion.spring);
    }
    return KeyedSubtree(key: key, child: ActionBar(children: row).animate().fadeIn(duration: 300.ms).slideY(begin: .2, end: 0, duration: 450.ms, curve: AppMotion.spring));
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.no, required this.sub, required this.d});
  final int no;
  final String sub;
  final InviteDate d;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.ink900,
            gradient: RadialGradient(center: Alignment(1, -1), radius: 1.1, colors: [Color(0x47D4FF3A), AppColors.ink900]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Kicker('Đã giữ chỗ', color: AppColors.lime400),
                  Text('Bạn đã có slot #$no', style: AppText.h2.copyWith(color: Colors.white)),
                  Text(sub, style: AppText.small.copyWith(color: Colors.white70, fontSize: 12.5, height: 1.5)),
                ]),
              ),
              Column(children: [
                Text('#$no', style: AppText.num(44, color: AppColors.lime400, height: 1)),
                Text('SLOT', style: AppText.micro.copyWith(color: Colors.white54)),
              ]),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: SizedBox(height: 2, width: double.infinity, child: CustomPaint(painter: _DashLine())),
            ),
            Row(children: [
              Expanded(child: _kv('Ngày', d.dayLong.split(', ').last, false)),
              Expanded(child: _kv('Giờ', d.time.split(' · ').last.split(' ').first, false)),
              Expanded(child: _kv('Dự kiến', fmtMoney(Canon.tonight.feePerPerson(8)), true)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: RallyButton(
                  label: 'Thêm vào lịch',
                  icon: Symbols.calendar_add_on_rounded,
                  variant: ButtonVariant.lime,
                  size: ButtonSize.sm,
                  onPressed: () => showRallyToast(context, 'Đã thêm ‘${d.title}’ vào Lịch Google · nhắc trước 1 giờ', icon: Symbols.event_available_rounded),
                ),
              ),
              const SizedBox(width: 8),
              RallyButton(label: 'Chỉ đường', icon: Symbols.near_me_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, onPressed: () => showRallyToast(context, 'Mở Google Maps: Sân Tân Phong · khoảng 4 phút', icon: Symbols.near_me_rounded)),
            ]),
          ]),
        ),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: .2, end: 0, duration: 700.ms, curve: AppMotion.spring).rotate(begin: -.004, end: 0).scaleXY(begin: .94, end: 1);

  Widget _kv(String k, String v, bool lime) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white54, height: 1.5)),
        Text(v, style: AppText.num(12.5, color: lime ? AppColors.lime400 : Colors.white)),
      ]);
}

class _DashLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .18)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Band extends StatelessWidget {
  const _Band({required this.me});
  final int me;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        double x(num v) => (v - 900) / 1100 * c.maxWidth;
        return SizedBox(
          height: 40,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: 18, child: Container(height: 8, decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(9)))),
            Positioned(left: x(1250), width: x(1650) - x(1250), top: 18, child: Container(height: 8, decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(9)))),
            Positioned(
              left: x(me) - 1.5,
              top: 6,
              child: Column(children: [
                Container(width: 3, height: 32, decoration: BoxDecoration(color: AppColors.coral500, borderRadius: BorderRadius.circular(3))),
              ]),
            ).animate(delay: 300.ms).fadeIn(duration: 300.ms).moveY(begin: -14, end: 0, duration: 900.ms, curve: AppMotion.spring),
            Positioned(left: x(me) - 30, top: -12, width: 60, child: Center(child: Text('Bạn ${fmtElo(me)}', style: AppText.num(10.5, color: AppColors.coral600)))),
          ]),
        );
      });
}

class _DeadQrPainter extends CustomPainter {
  const _DeadQrPainter();
  @override
  void paint(Canvas canvas, Size size) {
    RRect r(double x, double y, double w, double rad) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, w), Radius.circular(rad));
    canvas.drawRRect(r(4, 4, 124, 28), Paint()..color = AppColors.ink100);
    final g = Paint()..color = AppColors.ink300;
    for (final (x, y) in const [(22.0, 22.0), (80.0, 22.0), (22.0, 80.0)]) {
      canvas.drawRRect(r(x, y, 30, 7), g);
      canvas.drawRRect(r(x + 8, y + 8, 14, 3), Paint()..color = Colors.white);
    }
    for (final (x, y) in const [(62.0, 24.0), (62.0, 44.0), (62.0, 64.0), (82.0, 64.0), (62.0, 84.0), (82.0, 100.0), (24.0, 62.0), (42.0, 62.0)]) {
      canvas.drawRRect(r(x, y, 10, 3), g);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
