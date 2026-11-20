// Mirrors prototype/pages/system/notifications.html: unread summary, filter segment with live counters,
// grouped cards (Hôm nay · Hôm qua · Tuần này), mark-all-read (staggered), tap-to-read, swipe-to-delete
// and inline actions (duyệt Lê Mai Trang, mở buổi, đóng quỹ, nhận lời mời CLB).
import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import 'widgets/notifications_data.dart';
import 'widgets/notifications_widgets.dart';

enum _Decision { pending, yes, no }

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _items = [...notificationsMock];
  late final Set<String> _unread = {for (final n in notificationsMock) if (n.unread) n.id};
  NotifCat _filter = NotifCat.all;
  _Decision _join = _Decision.pending;
  _Decision _invite = _Decision.pending;
  bool _readAllDone = false;
  final _timers = <Timer>[];

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  int _count(NotifCat c) => _items.where((n) => _unread.contains(n.id) && (c == NotifCat.all || n.cat == c)).length;

  void _markRead(String id) {
    if (_unread.contains(id)) setState(() => _unread.remove(id));
  }

  void _readAll() {
    final ids = _items.where((n) => _unread.contains(n.id)).map((n) => n.id).toList();
    if (ids.isEmpty) {
      showRallyToast(context, 'Không còn thông báo chưa đọc', icon: Symbols.done_all_rounded);
      return;
    }
    for (var i = 0; i < ids.length; i++) {
      _timers.add(Timer(Duration(milliseconds: 120 * i), () {
        if (mounted) setState(() => _unread.remove(ids[i]));
      }));
    }
    setState(() => _readAllDone = true);
    showRallyToast(context, 'Đã đánh dấu ${ids.length} thông báo là đã đọc', icon: Symbols.done_all_rounded);
  }

  void _open(NotifItem n) {
    _markRead(n.id);
    final r = n.route;
    if (r != null) context.push(r);
  }

  @override
  Widget build(BuildContext context) {
    final visible = _items.where((n) => _filter == NotifCat.all || n.cat == _filter).toList();
    final total = _count(NotifCat.all);
    final children = <Widget>[
      _summary(total),
      NotificationsSegment(value: _filter, counts: {for (final c in NotifCat.values) c: _count(c)}, onChanged: (c) => setState(() => _filter = c)),
      if (visible.isEmpty)
        const RallyStateView(icon: Symbols.notifications_off_rounded, title: 'Không có thông báo nào', message: 'Mục này đã trống. Thông báo mới sẽ hiện ở đây.')
            .animate()
            .fadeIn(duration: 300.ms),
      for (final g in notifGroups)
        if (visible.any((n) => n.group == g)) _group(g, visible.where((n) => n.group == g).toList()),
      Column(children: [
        const IconTile(icon: Symbols.verified_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 36, filled: true),
        const SizedBox(height: 6),
        Text('Bạn đã xem hết thông báo 7 ngày qua', style: AppText.small),
      ]),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Trung tâm',
        title: 'Thông báo',
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AnimatedOpacity(
              opacity: _readAllDone ? .6 : 1,
              duration: AppMotion.fast,
              child: GestureDetector(
                onTap: _readAll,
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Symbols.done_all_rounded, size: 18, color: AppColors.court700),
                    const SizedBox(width: 4),
                    Text(_readAllDone ? 'Đã đọc hết' : 'Đánh dấu đã đọc', style: AppText.smallStrong.copyWith(color: AppColors.court700)),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ),
      children: [
        for (var i = 0; i < children.length; i++)
          children[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 450.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 550.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _summary(int n) => RallyCard(
        child: Row(children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(clipBehavior: Clip.none, children: [
              const IconTile(icon: Symbols.notifications_active_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 48, filled: true),
              Positioned(
                top: -4,
                right: -4,
                child: AnimatedOpacity(
                  opacity: n > 0 ? 1 : 0,
                  duration: AppMotion.base,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(color: AppColors.coral500, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
                    child: Text('$n', style: AppText.num(10.5, color: Colors.white, height: 1)),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Hộp thư · CLB Smashers Q7', style: AppText.small),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text.rich(
                  key: ValueKey(n),
                  n > 0
                      ? TextSpan(children: [const TextSpan(text: 'Bạn có '), TextSpan(text: '$n thông báo mới', style: AppText.bodyStrong.copyWith(color: AppColors.court600, fontWeight: FontWeight.w800)), const TextSpan(text: ' hôm nay')])
                      : const TextSpan(text: 'Bạn đã đọc hết thông báo 🎉'),
                  style: AppText.bodyStrong,
                ),
              ),
            ]),
          ),
          RallyChip(label: 'Vuốt để xoá', icon: Symbols.swipe_left_rounded),
        ]),
      );

  Widget _group(NotifGroup g, List<NotifItem> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: g == notifToday ? AppColors.court600 : AppColors.ink300, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(child: Text(g.title, style: AppText.section.copyWith(fontSize: 15))),
            if (g.caption != null) Text(g.caption!, style: AppText.small),
          ]),
        ),
        const SizedBox(height: 10),
        for (final n in items) ...[
          Dismissible(
            key: ValueKey('nf-${n.id}'),
            direction: DismissDirection.endToStart,
            dismissThresholds: const {DismissDirection.endToStart: .35},
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 22),
              decoration: BoxDecoration(color: AppColors.coral500, borderRadius: BorderRadius.circular(AppRadius.card)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Symbols.delete_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 6),
                Text('Xoá', style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
            onDismissed: (_) {
              setState(() {
                _items.removeWhere((x) => x.id == n.id);
                _unread.remove(n.id);
              });
              showRallyToast(context, 'Đã xoá thông báo', icon: Symbols.delete_rounded);
            },
            child: _card(n),
          ),
          const SizedBox(height: 10),
        ],
      ]);

  Widget _card(NotifItem n) {
    final unread = _unread.contains(n.id);
    switch (n.id) {
      case 'tonight':
        return NotificationCard(
          item: n,
          unread: unread,
          onTap: () => _markRead(n.id),
          kicker: const RallyChip(label: 'TỐI NAY 19:30', tone: ChipTone.stripe, leading: LiveDot(color: AppColors.ink900, size: 5)),
          footer: Row(children: [
            AvatarStack(avatars: const [
              RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
              RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
              RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
              RallyAvatar(initials: 'VĐ', tint: 5, size: AvatarSize.sm),
            ]),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '7/8', style: AppText.smallStrong), const TextSpan(text: ' đã đăng ký')]), style: AppText.small)),
            RallyButton(
              label: 'Xem buổi',
              trailingIcon: Symbols.arrow_forward_rounded,
              size: ButtonSize.sm,
              onPressed: () {
                _markRead(n.id);
                context.push('/sessions/tonight');
              },
            ),
          ]),
        );
      case 'qr':
        return NotificationCard(
          item: n,
          unread: unread,
          onTap: () => _open(n),
          trailing: const Padding(padding: EdgeInsets.only(top: 10), child: Icon(Symbols.chevron_right_rounded, color: AppColors.ink400)),
        );
      case 'join':
        return _joinCard(n, unread);
      case 'elo':
        return NotificationCard(
          item: n,
          unread: unread,
          showTitle: false,
          onTap: () => _open(n),
          kicker: const Row(mainAxisSize: MainAxisSize.min, children: [
            RallyChip(label: '+18 Elo', tone: ChipTone.lime),
            SizedBox(width: 6),
            RallyChip(label: 'Thắng 2–1', tone: ChipTone.court),
          ]),
          extra: Row(children: [
            Text('Elo mới ', style: AppText.small),
            Text('1.420 · Vàng II', style: AppText.num(12.5, color: AppColors.court600)),
            const SizedBox(width: 4),
            const Icon(Symbols.leaderboard_rounded, size: 16, color: AppColors.court600),
          ]),
        );
      case 'mention':
        return NotificationCard(
          item: n,
          unread: unread,
          onTap: () => _open(n),
          extra: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.court600, AppColors.ink900])),
                child: const Icon(Symbols.play_arrow_rounded, fill: 1, color: AppColors.lime400, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: '“Pha smash set 3 trận 18/11 của '),
                    TextSpan(text: '@Tuấn Kiệt', style: AppText.smallStrong.copyWith(fontSize: 12.5, color: AppColors.court600)),
                    const TextSpan(text: ' 🔥” · video 9 giây'),
                  ]),
                  style: AppText.small.copyWith(fontSize: 12.5, color: AppColors.ink700, height: 1.4),
                ),
              ),
            ]),
          ),
        );
      case 'dues':
        return NotificationCard(
          item: n,
          unread: unread,
          footer: Row(children: [
            Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Còn '), TextSpan(text: '6 ngày', style: AppText.smallStrong.copyWith(color: AppColors.coral600))]), style: AppText.small)),
            RallyButton(label: 'Đóng ngay', icon: Symbols.qr_code_2_rounded, size: ButtonSize.sm, onPressed: () => context.push('/clubs/smashers-q7/fund/topup')),
          ]),
        );
      case 'invite':
        return _inviteCard(n, unread);
      default:
        return NotificationCard(item: n, unread: unread, onTap: () => _open(n));
    }
  }

  Widget _joinCard(NotifItem n, bool unread) {
    final Widget footer = switch (_join) {
      _Decision.pending => Row(key: const ValueKey('p'), children: [
          Expanded(
            child: RallyButton(
              label: 'Từ chối',
              variant: ButtonVariant.outline,
              size: ButtonSize.sm,
              expand: true,
              onPressed: () {
                setState(() {
                  _join = _Decision.no;
                  _unread.remove(n.id);
                });
                showRallyToast(context, 'Đã từ chối yêu cầu của Lê Mai Trang', icon: Symbols.person_remove_rounded);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: RallyButton(
              label: 'Duyệt vào CLB',
              icon: Symbols.check_rounded,
              variant: ButtonVariant.ink,
              size: ButtonSize.sm,
              expand: true,
              onPressed: () {
                setState(() {
                  _join = _Decision.yes;
                  _unread.remove(n.id);
                });
                showRallyToast(context, 'Đã duyệt Lê Mai Trang vào CLB Smashers Q7', icon: Symbols.how_to_reg_rounded);
              },
            ),
          ),
        ]),
      _Decision.yes => Row(key: const ValueKey('y'), children: [
          const Icon(Symbols.check_circle_rounded, fill: 1, size: 18, color: AppColors.limeText),
          const SizedBox(width: 6),
          Expanded(child: Text('Đã duyệt · CLB có 25 thành viên', style: AppText.smallStrong.copyWith(color: AppColors.limeText))),
          GestureDetector(
            onTap: () => context.push('/clubs/smashers-q7/members'),
            child: Text('Thành viên', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
          ),
        ]),
      _Decision.no => Row(key: const ValueKey('n'), children: [
          const Icon(Symbols.block_rounded, size: 18, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text('Đã từ chối yêu cầu', style: AppText.smallStrong.copyWith(color: AppColors.muted))),
          GestureDetector(
            onTap: () => setState(() => _join = _Decision.pending),
            child: Text('Hoàn tác', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
          ),
        ]),
    };
    Widget card = NotificationCard(
      item: n,
      unread: unread,
      background: _join == _Decision.yes ? const Color(0xFFFBFFEC) : AppColors.surface,
      onTap: () => _markRead(n.id),
      extra: const Wrap(spacing: 6, runSpacing: 4, children: [
        RallyChip(label: 'Chưa có Elo'),
        RallyChip(label: 'link mời của Bích Phương', icon: Symbols.link_rounded, tone: ChipTone.court),
      ]),
      footer: footer,
    );
    card = AnimatedOpacity(opacity: _join == _Decision.no ? .55 : 1, duration: AppMotion.base, child: card);
    if (_join == _Decision.no) return card.animate(key: const ValueKey('shake')).shakeX(hz: 6, amount: 5, duration: 400.ms);
    if (_join == _Decision.yes) return card.animate(key: const ValueKey('ok')).scaleXY(begin: .98, end: 1, duration: 400.ms, curve: AppMotion.spring);
    return card;
  }

  Widget _inviteCard(NotifItem n, bool unread) {
    final Widget footer = switch (_invite) {
      _Decision.pending => Row(key: const ValueKey('p'), children: [
          Expanded(child: RallyButton(label: 'Bỏ qua', variant: ButtonVariant.ghost, size: ButtonSize.sm, expand: true, onPressed: () => setState(() => _invite = _Decision.no))),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: RallyButton(
              label: 'Chấp nhận',
              icon: Symbols.group_add_rounded,
              size: ButtonSize.sm,
              expand: true,
              onPressed: () {
                setState(() => _invite = _Decision.yes);
                showRallyToast(context, 'Chào mừng bạn đến Smash Đêm Bình Thạnh!', icon: Symbols.celebration_rounded);
              },
            ),
          ),
        ]),
      _Decision.yes => Row(key: const ValueKey('y'), children: [
          const Icon(Symbols.celebration_rounded, fill: 1, size: 18, color: AppColors.court600)
              .animate()
              .scaleXY(begin: .4, end: 1, duration: 500.ms, curve: AppMotion.spring)
              .then()
              .shake(hz: 4, duration: 500.ms),
          const SizedBox(width: 6),
          Expanded(child: Text('Đã vào Smash Đêm Bình Thạnh', style: AppText.smallStrong.copyWith(color: AppColors.court700))),
          GestureDetector(onTap: () => context.go('/clubs'), child: Text('CLB của tôi', style: AppText.smallStrong.copyWith(color: AppColors.court600))),
        ]),
      _Decision.no => Text('Đã bỏ qua lời mời', key: const ValueKey('n'), style: AppText.smallStrong.copyWith(color: AppColors.muted)),
    };
    return AnimatedOpacity(
      opacity: _invite == _Decision.no ? .55 : 1,
      duration: AppMotion.base,
      child: NotificationCard(item: n, unread: unread, onTap: () => _markRead(n.id), footer: footer),
    );
  }
}
