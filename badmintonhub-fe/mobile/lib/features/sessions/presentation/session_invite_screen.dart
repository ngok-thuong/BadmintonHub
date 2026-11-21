// Port of prototype/pages/sessions/session-invite.html (route /sessions/:id/invite).
// Real QR (qr_flutter) for https://smashclub.app/s/<code> with centre logo + scan beam, per-date QR,
// fullscreen presenter, code tiles (tap to copy), link share, live activity (+1 simulation), settings, regenerate code.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../data/sessions_mock.dart';
import 'widgets/invite_qr.dart';
import 'widgets/session_widgets.dart';

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Mutable per-date state (code can be regenerated, registrations simulated).
class _DateState {
  _DateState(this.d, List<InviteActivity> acts)
      : code = d.code,
        filled = d.filled,
        scans = d.scans,
        regs = d.regs,
        dl = d.deadlineMode,
        acts = [for (final a in acts) (a, false)];
  final InviteDate d;
  String code;
  int filled, scans, regs, wait = 0;
  String dl;
  final List<(InviteActivity, bool)> acts; // (activity, isNew)
  String get link => 'https://smashclub.app/s/$code';
  int get left => d.cap - filled;
}

/// Simulated "now": CANON today with the real time of day.
DateTime _now() {
  final n = DateTime.now();
  return DateTime(Canon.today.year, Canon.today.month, Canon.today.day, n.hour, n.minute, n.second);
}

String _p2(int n) => n.toString().padLeft(2, '0');
String _hhmm(DateTime d) => '${_p2(d.hour)}:${_p2(d.minute)}';

class SessionInviteScreen extends ConsumerStatefulWidget {
  const SessionInviteScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SessionInviteScreen> createState() => _SessionInviteScreenState();
}

class _SessionInviteScreenState extends ConsumerState<SessionInviteScreen> {
  late final Map<String, _DateState> _dates = {
    for (final d in ref.read(inviteDatesProvider)) d.key: _DateState(d, d.key == 'tonight' ? ref.read(tonightActivityProvider) : const []),
  };
  String _key = 'tonight';
  int _qi = 0;
  bool _showBanner = false, _bannerInit = false, _copied = false, _saving = false;
  bool _guestsAudience = true, _waitlist = true, _approveGuests = true;
  RangeValues _elo = const RangeValues(1250, 1650);
  Timer? _tick, _saveT;
  int _statBump = 0;
  final _rnd = math.Random();

  _DateState get _s => _dates[_key]!;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bannerInit) return;
    _bannerInit = true;
    final extra = GoRouterState.of(context).extra;
    _showBanner = extra is Map && extra['new'] == true;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _saveT?.cancel();
    super.dispose();
  }

  DateTime get _deadline => switch (_s.dl) {
        'fixed' => _s.d.fixedDeadline,
        '1h' => _s.d.start.subtract(const Duration(hours: 1)),
        _ => _s.d.start,
      };

  String get _closeText => switch (_s.dl) {
        'fixed' => 'Đóng đăng ký ${_s.d.fixedText}',
        '1h' => 'Đóng đăng ký 1 giờ trước giờ đấu (${_hhmm(_deadline)})',
        _ => 'Đóng đăng ký khi buổi bắt đầu (${_hhmm(_deadline)})',
      };

  String get _countdown {
    var x = _deadline.difference(_now()).inSeconds;
    if (x <= 0) return 'Đã đóng đăng ký';
    if (x >= 86400) {
      final dd = x ~/ 86400;
      x %= 86400;
      return 'Còn $dd ngày ${_p2(x ~/ 3600)}:${_p2(x % 3600 ~/ 60)}';
    }
    return 'Còn ${_p2(x ~/ 3600)}:${_p2(x % 3600 ~/ 60)}:${_p2(x % 60)}';
  }

  String get _slotText => _s.left > 0 ? 'Còn ${_s.left}/${_s.d.cap} slot' : (_s.wait > 0 ? 'Hết slot · hàng chờ ${_s.wait}/4' : 'Hết slot · mở hàng chờ');

  void _switchDate(String k) {
    if (k == _key) return;
    setState(() => _key = k);
    showRallyToast(context, 'Đã chuyển sang QR buổi ${k == 'tonight' ? 'tối nay 19/11' : 'Thứ 7 22/11'}', icon: Symbols.event_repeat_rounded);
  }

  void _copy(String text, String msg) {
    Clipboard.setData(ClipboardData(text: text));
    showRallyToast(context, msg, icon: Symbols.content_copy_rounded);
  }

  void _copyCode() {
    setState(() => _copied = true);
    Future.delayed(900.ms, () {
      if (mounted) setState(() => _copied = false);
    });
    _copy(_s.code, 'Đã sao chép mã ${_s.code}');
  }

  void _share() {
    final d = _s.d;
    _copy('${d.title} · ${d.time} · ${d.court}. $_slotText, quét hoặc mở link để giữ slot (mã ${_s.code})\n${_s.link}', 'Đã sao chép lời mời kèm link');
  }

  void _simulate() {
    final s = _s;
    final full = s.filled >= s.d.cap;
    if (full && (!_waitlist || s.wait >= 4)) {
      return showRallyToast(context, s.wait >= 4 ? 'Hàng chờ đã đầy (4/4) · mã không nhận thêm' : 'Đã hết slot và hàng chờ đang tắt', icon: Symbols.block_rounded);
    }
    final (ini, name, elo, tint) = inviteQueue[_qi++ % inviteQueue.length];
    final t = _hhmm(_now());
    final player = Player(id: ini, name: name, initials: ini, elo: elo, tint: tint);
    setState(() {
      s.scans++;
      s.regs++;
      for (var i = 0; i < s.acts.length; i++) {
        s.acts[i] = (s.acts[i].$1, false);
      }
      if (!full) {
        s.filled++;
        s.acts.insert(0, (InviteActivity(name: name, text: 'Giữ slot #${s.filled} qua mã · Elo ${fmtElo(elo)}', time: t, player: player), true));
      } else {
        s.wait++;
        s.acts.insert(0, (InviteActivity(name: name, text: 'Vào hàng chờ #${s.wait} · Elo ${fmtElo(elo)}', time: t, player: player, wait: true), true));
      }
      _statBump++;
    });
    if (!full) {
      showRallyToast(context, '$name vừa giữ slot #${s.filled}', icon: Symbols.how_to_reg_rounded);
      if (s.filled == s.d.cap) Future.delayed(900.ms, () => mounted ? showRallyToast(context, 'Đã đủ 8/8 slot · người quét tiếp sẽ vào hàng chờ', icon: Symbols.celebration_rounded) : null);
    } else {
      showRallyToast(context, '$name vào hàng chờ vị trí #${s.wait}', icon: Symbols.queue_rounded);
    }
  }

  void _regenerate() {
    showRallySheet<void>(
      context,
      title: 'Tạo mã mới?',
      child: Builder(
        builder: (ctx) => Column(children: [
          const IconTile(icon: Symbols.warning_rounded, bg: AppColors.gold100, fg: AppColors.goldText, size: 56),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 13, height: 1.45), children: [
              const TextSpan(text: 'Mã '),
              TextSpan(text: _s.code, style: AppText.num(13, color: AppColors.ink900)),
              const TextSpan(text: ' và mọi ảnh QR đã chia sẻ sẽ '),
              TextSpan(text: 'ngừng hoạt động ngay', style: AppText.smallStrong.copyWith(fontSize: 13)),
              const TextSpan(text: '. Người đã đăng ký qua mã cũ vẫn giữ slot.'),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          RallyCard(
            tone: CardTone.soft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const InfoLine(icon: Symbols.history_rounded, child: Text('Hành động được ghi vào nhật ký kiểm toán')),
              const InfoLine(icon: Symbols.tune_rounded, child: Text('Giữ nguyên cài đặt đối tượng, Elo và hạn đăng ký')),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: RallyButton(label: 'Giữ mã cũ', variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: 'Huỷ mã cũ & tạo mới',
                icon: Symbols.autorenew_rounded,
                variant: ButtonVariant.danger,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  final s = _s, old = s.code;
                  String c;
                  do {
                    c = List.generate(6, (_) => _alphabet[_rnd.nextInt(_alphabet.length)]).join();
                  } while (c == old);
                  final t = _hhmm(_now());
                  setState(() {
                    s.code = c;
                    s.scans = 0;
                    for (var i = 0; i < s.acts.length; i++) {
                      s.acts[i] = (s.acts[i].$1, false);
                    }
                    s.acts.insert(0, (InviteActivity(name: 'Đã huỷ mã $old', text: 'Bạn · ghi vào nhật ký kiểm toán', time: t, sys: 'revoked'), false));
                    s.acts.insert(0, (InviteActivity(name: 'Mã mới $c', text: 'Bạn tạo · sẵn sàng chia sẻ', time: t, sys: 'new'), true));
                    _statBump++;
                  });
                  showRallyToast(context, 'Đã huỷ $old · mã mới $c', icon: Symbols.autorenew_rounded);
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  void _saved([String? msg]) {
    setState(() => _saving = true);
    _saveT?.cancel();
    _saveT = Timer(600.ms, () {
      if (!mounted) return;
      setState(() => _saving = false);
      if (msg != null) showRallyToast(context, msg, icon: Symbols.tune_rounded);
    });
  }

  void _setDeadline(String dl) {
    setState(() => _s.dl = dl);
    _saved(_closeText);
  }

  void _openFullscreen() {
    final s = _s;
    showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Đóng',
      barrierColor: Colors.transparent,
      transitionDuration: 420.ms,
      pageBuilder: (ctx, _, _) => _Presenter(s: s, slotText: _slotText, countdown: () => _countdown),
      transitionBuilder: (ctx, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: AppMotion.easeOut), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final sections = <Widget>[
      if (_showBanner) _Banner(onClose: () => setState(() => _showBanner = false)),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionHeader(title: 'Chọn ngày', icon: Symbols.event_repeat_rounded, trailing: RallyChip(label: 'Lặp lại hằng tuần', tone: ChipTone.court)),
        Row(children: [
          for (final d in _dates.values) ...[
            if (d.d.key != 'tonight') const SizedBox(width: 10),
            Expanded(
              child: DateOption(
                kicker: d.d.kicker,
                title: d.d.dayShort,
                sub: '${_hhmm(d.d.start)} · ${d.left > 0 ? 'còn ${d.left}/${d.d.cap} slot' : 'hết slot'}',
                active: d.d.key == _key,
                tick: true,
                onTap: () => _switchDate(d.d.key),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Symbols.info_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 4),
          Expanded(child: Text('Mỗi ngày có QR và mã riêng, người quét đăng ký đúng buổi đó.', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5))),
        ]),
      ]),
      _hero(s),
      _codeCard(s),
      _activity(s),
      _settings(),
      RallyCard(
        tone: CardTone.flat,
        child: Row(children: [
          const IconTile(icon: Symbols.key_off_rounded, bg: AppColors.coral100, fg: AppColors.coral600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Lỡ chia sẻ ra ngoài?', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              Text('Tạo mã mới để huỷ ngay mã và QR cũ', style: AppText.small),
            ]),
          ),
          RallyButton(label: 'Tạo mã mới', variant: ButtonVariant.dangerSoft, size: ButtonSize.sm, onPressed: _regenerate),
        ]),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'CLB Smashers Q7',
        title: 'Mời vào buổi bằng QR',
        showBack: true,
        actions: [RallyIconButton(icon: Symbols.autorenew_rounded, tooltip: 'Tạo mã mới', onPressed: _regenerate)],
      ),
      bottomBar: ActionBar(children: [
        SizedBox(
          width: 56,
          child: Tooltip(message: 'Toàn màn hình', child: RallyButton(label: '', icon: Symbols.qr_code_scanner_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, onPressed: _openFullscreen)),
        ),
        Expanded(child: RallyButton(label: 'Chia sẻ lời mời', icon: Symbols.ios_share_rounded, size: ButtonSize.lg, expand: true, onPressed: _share)),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _hero(_DateState s) => RallyHeroCard(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
            const RallyChip(label: 'ĐANG MỞ ĐĂNG KÝ', tone: ChipTone.stripe, leading: LiveDot(color: AppColors.ink900, size: 6)),
            RallyChip(label: '${s.scans} lượt quét', icon: Symbols.visibility_rounded, tone: ChipTone.glass),
          ]),
          const SizedBox(height: 18),
          Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: OverflowBox(
                  maxWidth: 290,
                  maxHeight: 290,
                  child: Container(
                    width: 290,
                    height: 290,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [AppColors.lime400.withValues(alpha: .22), Colors.transparent], stops: const [0, .62])),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scaleXY(begin: 1, end: 1.08, duration: 1600.ms, curve: Curves.easeInOut)
                      .fade(begin: 1, end: .6, duration: 1600.ms, curve: Curves.easeInOut),
                ),
              ),
              Semantics(
                button: true,
                label: 'Hiển thị toàn màn hình',
                child: GestureDetector(
                  onTap: _openFullscreen,
                  child: Stack(clipBehavior: Clip.none, children: [
                    InviteQr(data: s.link, size: 216),
                    Positioned(
                      right: -10,
                      bottom: -10,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(13), boxShadow: AppShadows.lime),
                        child: const Icon(Symbols.open_in_full_rounded, color: AppColors.ink900, size: 20),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: 350.ms,
            transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .05), end: Offset.zero).animate(a), child: c)),
            child: Column(key: ValueKey(_key), children: [
              Text(s.d.title, style: AppText.h2.copyWith(color: Colors.white), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Symbols.schedule_rounded, size: 16, color: AppColors.lime400),
                const SizedBox(width: 4),
                Text(s.d.time, style: AppText.num(13, weight: FontWeight.w500, color: Colors.white70)),
              ]),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Symbols.location_on_rounded, size: 16, color: AppColors.lime400),
                const SizedBox(width: 4),
                Text(s.d.court, style: AppText.small.copyWith(fontSize: 13, color: Colors.white70, height: 1.5)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
            RallyChip(label: _slotText, icon: s.left > 0 ? Symbols.confirmation_number_rounded : Symbols.queue_rounded, tone: s.left > 0 ? ChipTone.lime : ChipTone.coral, large: true)
                .animate(key: ValueKey('hs$_statBump'))
                .scaleXY(begin: _statBump == 0 ? 1 : 1.12, end: 1, duration: 450.ms, curve: AppMotion.spring),
            RallyChip(label: _countdown, icon: Symbols.timer_rounded, tone: ChipTone.glass, large: true),
          ]),
          const SizedBox(height: 8),
          Text(_closeText, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white54, height: 1.5)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: 'Hiển thị toàn màn hình', icon: Symbols.fullscreen_rounded, variant: ButtonVariant.lime, onPressed: _openFullscreen)),
            const SizedBox(width: 8),
            SquareIconBtn(icon: Symbols.download_rounded, tooltip: 'Lưu ảnh', onTap: () => showRallyToast(context, 'Đã lưu ảnh QR vào thư viện', icon: Symbols.download_rounded)),
          ]),
        ]),
      );

  Widget _codeCard(_DateState s) => RallyCard(
        child: Column(children: [
          SectionHeader(title: 'Mã đăng ký', icon: Symbols.password_rounded, trailing: Text('Chạm để sao chép', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.5))),
          Semantics(
            button: true,
            label: 'Sao chép mã',
            child: GestureDetector(onTap: _copyCode, child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: CodeTiles(code: s.code, copied: _copied))),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(style: AppText.small, children: [
              const TextSpan(text: 'Người chơi mở '),
              TextSpan(text: 'SmashClub → Quét QR → Nhập mã', style: AppText.smallStrong),
            ]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Container(
            height: 48,
            padding: const EdgeInsets.only(left: 14, right: 6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line, width: 1.5)),
            child: Row(children: [
              const Icon(Symbols.link_rounded, size: 18, color: AppColors.court600),
              const SizedBox(width: 8),
              Expanded(child: Text(s.link.replaceFirst('https://', ''), style: AppText.num(13.5, weight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              SquareIconBtn(icon: Symbols.content_copy_rounded, tooltip: 'Sao chép link', size: 36, glass: false, fg: AppColors.ink900, iconSize: 18, onTap: () => _copy(s.link, 'Đã sao chép link mời')),
              const SizedBox(width: 8),
              RallyButton(label: 'Chia sẻ', icon: Symbols.ios_share_rounded, size: ButtonSize.sm, onPressed: _share),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: RallyButton(label: 'Zalo', icon: Symbols.chat_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => showRallyToast(context, 'Đã mở Zalo · chọn nhóm CLB Smashers Q7 để gửi', icon: Symbols.chat_rounded))),
            const SizedBox(width: 8),
            Expanded(child: RallyButton(label: 'Poster', icon: Symbols.print_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: () => showRallyToast(context, 'Đang tạo poster A5 có QR · bản sau sẽ có', icon: Symbols.print_rounded))),
            const SizedBox(width: 8),
            Expanded(child: RallyButton(label: 'Mã mới', icon: Symbols.autorenew_rounded, variant: ButtonVariant.outline, size: ButtonSize.sm, onPressed: _regenerate)),
          ]),
        ]),
      );

  Widget _activity(_DateState s) {
    final full = s.left <= 0;
    Widget stat(String v, String sub, String label, {Color color = AppColors.text}) => Expanded(
          child: RallyCard(
            tone: CardTone.soft,
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(v, style: AppText.num(26, color: color)).animate(key: ValueKey('$label$v$_statBump')).scaleXY(begin: _statBump == 0 ? 1 : 1.25, end: 1, duration: 500.ms, curve: AppMotion.spring),
                if (sub.isNotEmpty) Text(sub, style: AppText.num(16, color: AppColors.muted)),
              ]),
              Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
            ]),
          ),
        );
    return RallyCard(
      child: Column(children: [
        SectionHeader(
          title: 'Hoạt động của mã',
          icon: Symbols.monitoring_rounded,
          trailing: RallyButton(label: '+1 đăng ký', icon: Symbols.add_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: _simulate),
        ),
        Row(children: [
          stat('${s.scans}', '', 'Lượt quét'),
          const SizedBox(width: 8),
          stat('${s.regs}', '', 'Đăng ký', color: AppColors.court600),
          const SizedBox(width: 8),
          stat(full ? '${s.wait}' : '${s.left}', full ? '/4' : '/${s.d.cap}', full ? 'Hàng chờ' : 'Slot còn'),
        ]),
        const SizedBox(height: 12),
        FullProgress(key: ValueKey('bar${s.filled}$_key'), value: s.filled / s.d.cap),
        const SizedBox(height: 8),
        if (s.acts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [
              const Icon(Symbols.qr_code_2_rounded, size: 32, color: AppColors.muted),
              const SizedBox(height: 4),
              Text('Chưa có lượt quét nào cho mã ${s.code}', style: AppText.small),
            ]),
          )
        else
          for (var i = 0; i < s.acts.length; i++) _actRow(s.acts[i].$1, s.acts[i].$2, i > 0, i),
      ]),
    );
  }

  Widget _actRow(InviteActivity a, bool isNew, bool divider, int i) {
    final Widget icon = a.anonIcon != null
        ? Container(width: 40, height: 40, decoration: const BoxDecoration(color: AppColors.ink100, shape: BoxShape.circle), child: Icon(a.anonIcon == 'android' ? Symbols.android_rounded : Symbols.phone_iphone_rounded, size: 18, color: AppColors.muted))
        : a.sys != null
            ? IconTile(icon: a.sys == 'new' ? Symbols.autorenew_rounded : Symbols.key_off_rounded, bg: a.sys == 'new' ? AppColors.lime100 : AppColors.coral100, fg: a.sys == 'new' ? AppColors.limeText : AppColors.coral600)
            : RallyAvatar(initials: a.player!.initials, tint: a.player!.tint);
    final Widget? tag = a.wait
        ? const RallyChip(label: 'Hàng chờ', tone: ChipTone.gold)
        : a.anonIcon != null
            ? const RallyChip(label: 'Quét', icon: Symbols.qr_code_scanner_rounded)
            : a.sys != null
                ? null
                : const RallyChip(label: 'Đã giữ slot', icon: Symbols.check_rounded, tone: ChipTone.limeSoft);
    final row = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: isNew ? LinearGradient(colors: [AppColors.lime400.withValues(alpha: .28), Colors.transparent]) : null,
      ),
      child: RallyListRow(divider: divider && !isNew, leading: icon, title: a.name, subtitle: '${a.text} · ${a.time}', trailing: tag),
    );
    return row.animate(key: ValueKey('${a.name}${a.time}${a.text}')).fadeIn(duration: 500.ms).slideX(begin: -.06, end: 0, duration: 600.ms, curve: AppMotion.easeOut);
  }

  Widget _settings() {
    final members = !_guestsAudience;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          title: 'Cài đặt mã mời',
          icon: Symbols.tune_rounded,
          trailing: AnimatedSwitcher(
            duration: AppMotion.fast,
            child: _saving
                ? const RallyChip(key: ValueKey('s'), label: 'Đang lưu', icon: Symbols.progress_activity_rounded)
                : const RallyChip(key: ValueKey('d'), label: 'Đã lưu', icon: Symbols.cloud_done_rounded, tone: ChipTone.limeSoft),
          ),
        ),
        Text('Đối tượng', style: AppText.label),
        const SizedBox(height: 6),
        RallySegmented<bool>(
          segments: const {false: 'Thành viên CLB', true: 'Thành viên + khách'},
          value: _guestsAudience,
          onChanged: (v) {
            setState(() => _guestsAudience = v);
            _saved(v ? 'Mở cho thành viên và khách trong khoảng Elo' : 'Chỉ thành viên CLB quét được mã này');
          },
        ),
        const SizedBox(height: 16),
        AnimatedOpacity(
          duration: AppMotion.base,
          opacity: members ? .4 : 1,
          child: IgnorePointer(
            ignoring: members,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Khoảng Elo cho khách', style: AppText.label)),
                Text('${fmtElo(_elo.start)} – ${fmtElo(_elo.end)}', style: AppText.num(13, color: AppColors.court600)),
              ]),
              const SizedBox(height: 4),
              _EloBand(range: _elo, me: Canon.me.elo!.toDouble()),
              const SizedBox(height: 4),
              Row(children: [
                for (final isMin in const [true, false]) ...[
                  if (!isMin) const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(isMin ? 'Tối thiểu' : 'Tối đa', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
                      const SizedBox(height: 6),
                      RallyRange(
                        value: isMin ? _elo.start : _elo.end,
                        min: 900,
                        max: 2000,
                        step: 10,
                        onChanged: (v) {
                          var a = isMin ? v : _elo.start, b = isMin ? _elo.end : v;
                          if (a > b - 50) {
                            if (isMin) {
                              a = b - 50;
                            } else {
                              b = a + 50;
                            }
                          }
                          setState(() => _elo = RangeValues(a.clamp(900, 1950), b.clamp(950, 2000)));
                        },
                        onChangeEnd: (_) => _saved('Khách cần Elo ${fmtElo(_elo.start)} – ${fmtElo(_elo.end)}'),
                      ),
                    ]),
                  ),
                ],
              ]),
              const SizedBox(height: 6),
              Text('Thành viên CLB không bị giới hạn Elo. Quản trị vẫn có thể thêm tay.', style: AppText.small.copyWith(fontSize: 11.5, height: 1.5)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text('Hạn đăng ký', style: AppText.label),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          SelectChip(label: _s.d.fixedLabel, icon: Symbols.alarm_rounded, selected: _s.dl == 'fixed', onTap: () => _setDeadline('fixed')),
          SelectChip(label: '1 giờ trước', selected: _s.dl == '1h', onTap: () => _setDeadline('1h')),
          SelectChip(label: 'Khi bắt đầu', selected: _s.dl == 'start', onTap: () => _setDeadline('start')),
        ]),
        const SizedBox(height: 12),
        ToggleRow(
          icon: Symbols.queue_rounded,
          iconBg: AppColors.court100,
          iconFg: AppColors.court600,
          title: 'Cho vào hàng chờ khi hết slot',
          subtitle: 'Tối đa 4 người, tự đôn lên khi có người huỷ',
          value: _waitlist,
          onChanged: (v) {
            setState(() => _waitlist = v);
            _saved(v ? 'Bật hàng chờ khi hết slot (tối đa 4)' : 'Tắt hàng chờ · hết slot thì mã báo đầy');
          },
        ),
        const Divider(height: 16, color: AppColors.ink100),
        AnimatedOpacity(
          duration: AppMotion.base,
          opacity: members ? .4 : 1,
          child: IgnorePointer(
            ignoring: members,
            child: ToggleRow(
              icon: Symbols.how_to_reg_rounded,
              iconBg: AppColors.gold100,
              iconFg: AppColors.goldText,
              title: 'Duyệt khách vãng lai',
              subtitle: 'Khách ngoài CLB cần bạn duyệt trước khi giữ slot',
              value: _approveGuests,
              onChanged: (v) {
                setState(() => _approveGuests = v);
                _saved(v ? 'Khách vãng lai cần bạn duyệt' : 'Khách đủ điều kiện được giữ slot ngay');
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.onClose});
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDF59A))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconTile(icon: Symbols.task_alt_rounded, bg: AppColors.ink900, fg: AppColors.lime400, size: 36, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Buổi đã được tạo', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              Text('Chia sẻ QR để mọi người đăng ký. Đã gửi thông báo tới 24 thành viên.', style: AppText.small.copyWith(fontSize: 12.5, color: AppColors.ink700, height: 1.5)),
            ]),
          ),
          IconButton(tooltip: 'Đóng', onPressed: onClose, icon: const Icon(Symbols.close_rounded, size: 18)),
        ]),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: -.3, end: 0, duration: 700.ms, curve: AppMotion.spring);
}

class _EloBand extends StatelessWidget {
  const _EloBand({required this.range, required this.me});
  final RangeValues range;
  final double me;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        double x(double v) => (v - 900) / 1100 * c.maxWidth;
        return SizedBox(
          height: 34,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: 14, child: Container(height: 6, decoration: BoxDecoration(color: AppColors.ink200, borderRadius: BorderRadius.circular(9)))),
            AnimatedPositioned(
              duration: 150.ms,
              left: x(range.start),
              width: x(range.end) - x(range.start),
              top: 14,
              child: Container(height: 6, decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(9))),
            ),
            Positioned(left: x(me), top: 4, child: Container(width: 2, height: 26, decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(2)))),
            Positioned(left: x(me) + 5, top: 0, child: Text('Bạn', style: AppText.smallStrong.copyWith(fontSize: 9.5))),
          ]),
        );
      });
}

/// Fullscreen QR presenter (dark, bright QR, code + countdown).
class _Presenter extends StatefulWidget {
  const _Presenter({required this.s, required this.slotText, required this.countdown});
  final _DateState s;
  final String slotText;
  final String Function() countdown;
  @override
  State<_Presenter> createState() => _PresenterState();
}

class _PresenterState extends State<_Presenter> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final mq = MediaQuery.of(context);
    final double size = math.max(180.0, math.min(math.min(mq.size.width, 430.0) - 96, math.min(330.0, mq.size.height - 430)));
    Widget rise(Widget w, int i) => w.animate(delay: (250 + i * 40).ms).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .2, end: 0, duration: 600.ms, curve: AppMotion.easeOut);
    return Material(
      color: const Color(0xFF05081A),
      child: Stack(children: [
        Positioned.fill(
          child: const DecoratedBox(
            decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.1), radius: .9, colors: [Color(0x731E5BFF), Colors.transparent])),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.06, duration: 2500.ms, curve: Curves.easeInOut),
        ),
        Positioned.fill(child: IgnorePointer(child: Container(color: Colors.white).animate().fadeIn(duration: 200.ms).then().fadeOut(duration: 600.ms))),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              Row(children: [
                const Flexible(child: RallyChip(label: 'Độ sáng tối đa · giữ màn hình sáng', icon: Symbols.light_mode_rounded, tone: ChipTone.glass)),
                const Spacer(),
                IconButton(
                  tooltip: 'Đóng',
                  style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .12), minimumSize: const Size(44, 44)),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Symbols.close_rounded, color: Colors.white),
                ),
              ]),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(children: [
                      rise(Text('QUÉT ĐỂ GIỮ SLOT · CLB SMASHERS Q7', textAlign: TextAlign.center, style: AppText.micro.copyWith(color: AppColors.lime400, letterSpacing: .8)), 0),
                      const SizedBox(height: 4),
                      rise(Text(s.d.title, textAlign: TextAlign.center, style: AppText.h2.copyWith(color: Colors.white)), 1),
                      rise(Text(s.d.short, style: AppText.num(13, weight: FontWeight.w500, color: Colors.white70)), 2),
                      const SizedBox(height: 20),
                      Container(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: [
                          BoxShadow(color: Colors.white.withValues(alpha: .06), spreadRadius: 10),
                          BoxShadow(color: Colors.white.withValues(alpha: .28), blurRadius: 90, spreadRadius: 10),
                        ]),
                        child: InviteQr(data: s.link, size: size),
                      ).animate().scaleXY(begin: .55, end: 1, duration: 620.ms, curve: const Cubic(.34, 1.3, .64, 1)),
                      const SizedBox(height: 24),
                      rise(CodeTiles(code: s.code, dark: true), 3),
                      const SizedBox(height: 16),
                      rise(
                        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
                          RallyChip(label: widget.slotText, tone: ChipTone.lime, large: true),
                          RallyChip(label: widget.countdown(), tone: ChipTone.glass, large: true),
                        ]),
                        4,
                      ),
                      const SizedBox(height: 12),
                      rise(Text('Mở camera điện thoại hoặc app SmashClub để quét', textAlign: TextAlign.center, style: AppText.small.copyWith(color: Colors.white54)), 5),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
