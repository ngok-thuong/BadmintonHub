// Mirrors prototype/pages/system/notifications.html: unread summary, filter segment with live counters,
// grouped cards (Hôm nay · Hôm qua · Tuần này), mark-all-read (staggered), tap-to-read, swipe-to-delete
// and inline actions (duyệt Lê Mai Trang, mở buổi, đóng quỹ, nhận lời mời CLB).
import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import 'widgets/notifications_data.dart';
import 'widgets/notifications_widgets.dart';
import 'package:badminton_hub/l10n/l10n.dart';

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
  int _joinFlash = 0;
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
      showRallyToast(context, context.l10n.notificationsNoneUnread, icon: Symbols.done_all_rounded);
      return;
    }
    for (var i = 0; i < ids.length; i++) {
      _timers.add(Timer(Duration(milliseconds: 120 * i), () {
        if (mounted) setState(() => _unread.remove(ids[i]));
      }));
    }
    setState(() => _readAllDone = true);
    showRallyToast(context, context.l10n.notificationsMarkedRead(ids.length), icon: Symbols.done_all_rounded);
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
        RallyStateView(icon: Symbols.notifications_off_rounded, title: context.l10n.notificationsEmptyTitle, message: context.l10n.notificationsEmptyMessage)
            .animate()
            .fadeIn(duration: 300.ms),
      if (visible.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final g in notifGroups.where((g) => visible.any((n) => n.group == g))) ...[
            if (g != notifGroups.firstWhere((x) => visible.any((n) => n.group == x))) const SizedBox(height: 24),
            _group(g, visible.where((n) => n.group == g).toList()),
          ],
        ]),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(color: AppColors.ink100, shape: BoxShape.circle),
            child: const Icon(Symbols.verified_rounded, size: 18, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          Text(context.l10n.notificationsAllSeen, style: AppText.small.copyWith(fontWeight: FontWeight.w500)),
        ]),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.notificationsKicker,
        title: context.l10n.commonNotifications,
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
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Symbols.done_all_rounded, size: 18, color: AppColors.court700),
                    const SizedBox(width: 6),
                    Text(_readAllDone ? context.l10n.notificationsAllRead : context.l10n.notificationsMarkAllRead, style: AppText.button.copyWith(fontSize: 13, color: AppColors.court700)),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(clipBehavior: Clip.none, children: [
              const IconTile(icon: Symbols.notifications_active_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 44, filled: true),
              Positioned(
                top: -3,
                right: -3,
                child: AnimatedOpacity(
                  opacity: n > 0 ? 1 : 0,
                  duration: AppMotion.base,
                  child: Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.white, spreadRadius: 2.5)]),
                    child: Text('$n', style: AppText.num(10, color: Colors.white, height: 1)),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.notificationsInboxHeader('SMASHERS Q7'), style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .84)),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text.rich(
                  key: ValueKey(n),
                  n > 0
                      ? TextSpan(children: [
                          TextSpan(text: context.l10n.notificationsSummaryPrefix),
                          TextSpan(text: context.l10n.notificationsSummaryCount(n), style: TextStyle(color: AppColors.court600, fontWeight: FontWeight.w800)),
                          TextSpan(text: context.l10n.notificationsSummarySuffix),
                        ])
                      : TextSpan(text: context.l10n.notificationsSummaryAllRead),
                  style: AppText.bodyStrong.copyWith(fontSize: 13.5),
                ),
              ),
            ]),
          ),
          RallyChip(label: context.l10n.notificationsSwipeToDelete, icon: Symbols.swipe_left_rounded, tone: ChipTone.limeSoft),
        ]),
      );

  Widget _group(NotifGroup g, List<NotifItem> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            if (g == notifToday)
              const SizedBox(width: 8, height: 8, child: OverflowBox(maxWidth: 24, maxHeight: 24, child: LiveDot(color: AppColors.lime400, size: 8)))
            else
              Container(width: 8, height: 8, decoration: BoxDecoration(color: g == notifWeek ? AppColors.coral500 : AppColors.ink300, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(child: Text(notifGroupTitle(context.l10n, g).toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .84))),
            if (g.caption != null)
              Text(g.caption!, style: AppText.num(11, weight: g == notifToday ? FontWeight.w700 : FontWeight.w600, color: g == notifToday ? AppColors.court600 : AppColors.muted)),
          ]),
        ),
        const SizedBox(height: 10),
        for (final (i, n) in items.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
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
                Text(context.l10n.commonDelete, style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
            onDismissed: (_) {
              setState(() {
                _items.removeWhere((x) => x.id == n.id);
                _unread.remove(n.id);
              });
              showRallyToast(context, context.l10n.notificationsDeleted, icon: Symbols.delete_rounded);
            },
            child: _card(n),
          ),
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
          kicker: NfPill(label: context.l10n.notificationsTonightAt('19:30'), bg: AppColors.ink900, fg: Colors.white, leading: const SizedBox(width: 6, height: 6, child: OverflowBox(maxWidth: 16, maxHeight: 16, child: LiveDot(color: AppColors.lime400, size: 6)))),
          footer: Row(children: [
            const NfAvatarStack(avatars: [
              RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
              RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
              RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
              RallyAvatar(initials: 'VĐ', tint: 5, size: AvatarSize.sm),
            ]),
            const SizedBox(width: 8),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '7/8', style: AppText.num(12, color: AppColors.ink900)), TextSpan(text: context.l10n.notificationsRegisteredSuffix)]), style: AppText.small.copyWith(fontWeight: FontWeight.w600))),
            NfButton(
              label: context.l10n.notificationsViewSession,
              tone: NfBtnTone.ink,
              trailingIcon: Symbols.arrow_forward_rounded,
              iconColor: AppColors.lime400,
              onTap: () {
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
          trailing: GestureDetector(
            onTap: () => _open(n),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
              child: const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
            ),
          ),
        );
      case 'join':
        return _joinCard(n, unread);
      case 'elo':
        return NotificationCard(
          item: n,
          unread: unread,
          showTitle: false,
          showBody: false,
          onTap: () => _open(n),
          kicker: Row(mainAxisSize: MainAxisSize.min, children: [
            const NfPill(label: '+18 Elo', bg: AppColors.lime100, fg: AppColors.limeText, height: 24, fontSize: 11.5, numeric: true),
            const SizedBox(width: 6),
            Text(context.l10n.notificationsWonScore('2–1'), style: AppText.smallStrong.copyWith(fontSize: 11, fontWeight: FontWeight.w800)),
          ]),
          extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: richSpans(n.body!, const TextStyle(fontWeight: FontWeight.w700))), style: AppText.body.copyWith(fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Row(children: [
              Text(context.l10n.notificationsNewElo, style: AppText.small),
              const SizedBox(width: 6),
              const NfPill(label: '1.420 · Vàng II', bg: AppColors.court100, fg: AppColors.court700, height: 24, fontSize: 11.5, numeric: true),
              const Spacer(),
              const Icon(Symbols.leaderboard_rounded, size: 18, color: AppColors.court600),
            ]),
          ]),
        );
      case 'mention':
        return NotificationCard(
          item: n,
          unread: unread,
          onTap: () => _open(n),
          extra: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.court600, AppColors.ink900])),
                child: const Icon(Symbols.play_arrow_rounded, fill: 1, color: AppColors.lime400, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: '“Pha smash set 3 trận 18/11 của '),
                    TextSpan(text: '@Tuấn Kiệt', style: AppText.smallStrong.copyWith(fontSize: 12.5, color: AppColors.court600)),
                    const TextSpan(text: ' 🔥” · video 9 giây'),
                  ]),
                  style: AppText.small.copyWith(fontSize: 12.5, color: AppColors.ink700, height: 18 / 12.5),
                ),
              ),
            ]),
          ),
        );
      case 'dues':
        return NotificationCard(
          item: n,
          unread: unread,
          kicker: NfPill(label: context.l10n.notificationsDuesReminder, bg: AppColors.coral100, fg: AppColors.coral600),
          footer: Row(children: [
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: context.l10n.notificationsDaysLeftPrefix), TextSpan(text: context.l10n.notificationsDays(6), style: AppText.num(12, color: AppColors.ink900))]), style: AppText.small)),
            NfButton(label: context.l10n.notificationsPayNow, icon: Symbols.qr_code_2_rounded, tone: NfBtnTone.danger, onTap: () => context.push('/clubs/smashers-q7/fund/topup')),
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
            child: NfButton(
              label: context.l10n.commonReject,
              expand: true,
              onTap: () {
                setState(() {
                  _join = _Decision.no;
                  _unread.remove(n.id);
                });
                showRallyToast(context, context.l10n.notificationsJoinRejectedToast('Lê Mai Trang'), icon: Symbols.person_remove_rounded);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: NfButton(
              label: context.l10n.notificationsApproveIntoClub,
              icon: Symbols.check_rounded,
              tone: NfBtnTone.primary,
              expand: true,
              onTap: () {
                setState(() {
                  _joinFlash++;
                  _join = _Decision.yes;
                  _unread.remove(n.id);
                });
                showRallyToast(context, context.l10n.notificationsJoinApprovedToast('Lê Mai Trang', 'Smashers Q7'), icon: Symbols.how_to_reg_rounded);
              },
            ),
          ),
        ]),
      _Decision.yes => Row(key: const ValueKey('y'), children: [
          Flexible(child: NfPill(label: context.l10n.notificationsJoinApproved(25), icon: Symbols.check_circle_rounded, bg: AppColors.lime100, fg: AppColors.limeText, height: 32, fontSize: 13)),
          const Spacer(),
          NfButton(label: context.l10n.commonMembers, onTap: () => context.push('/clubs/smashers-q7/members')),
        ]),
      _Decision.no => Row(key: const ValueKey('n'), children: [
          NfPill(label: context.l10n.notificationsJoinRejected, icon: Symbols.block_rounded, bg: AppColors.ink100, fg: AppColors.ink700, height: 32, fontSize: 13),
          const Spacer(),
          NfButton(label: context.l10n.notificationsUndo, onTap: () => setState(() => _join = _Decision.pending)),
        ]),
    };
    Widget card = NotificationCard(
      item: n,
      unread: unread,
      background: _join == _Decision.yes ? const Color(0xFFFBFFEC) : AppColors.surface,
      onTap: () => _markRead(n.id),
      flash: _joinFlash,
      kicker: NfPill(label: context.l10n.notificationsJoinRequest, bg: AppColors.gold100, fg: AppColors.goldText),
      extra: Wrap(spacing: 6, runSpacing: 4, children: [
        RallyChip(label: context.l10n.notificationsNoElo),
        RallyChip(label: context.l10n.notificationsInviteLinkOf('Bích Phương'), icon: Symbols.link_rounded, tone: ChipTone.court),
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
      _Decision.pending => Row(key: const ValueKey('p'), mainAxisAlignment: MainAxisAlignment.end, children: [
          NfButton(label: context.l10n.commonSkip, onTap: () => setState(() => _invite = _Decision.no)),
          const SizedBox(width: 8),
          NfButton(
            label: context.l10n.notificationsAccept,
            icon: Symbols.group_add_rounded,
            tone: NfBtnTone.primary,
            onTap: () {
              setState(() => _invite = _Decision.yes);
              showConfetti(context);
              showRallyToast(context, context.l10n.notificationsWelcomeToast('Smash Đêm Bình Thạnh'), icon: Symbols.celebration_rounded);
            },
          ),
        ]),
      _Decision.yes => Row(key: const ValueKey('y'), children: [
          Flexible(child: NfPill(label: context.l10n.notificationsJoinedClub('Smash Đêm Bình Thạnh'), icon: Symbols.celebration_rounded, bg: AppColors.lime100, fg: AppColors.limeText, height: 32, fontSize: 13)),
          const Spacer(),
          NfButton(label: context.l10n.notificationsMyClubs, onTap: () => context.go('/clubs')),
        ]),
      _Decision.no => Align(
          key: const ValueKey('n'),
          alignment: Alignment.centerLeft,
          child: NfPill(label: context.l10n.notificationsInviteSkipped, bg: AppColors.ink100, fg: AppColors.ink700, height: 32, fontSize: 13),
        ),
    };
    return AnimatedOpacity(
      opacity: _invite == _Decision.no ? .55 : 1,
      duration: AppMotion.base,
      child: NotificationCard(item: n, unread: unread, onTap: () => _markRead(n.id), footer: footer),
    );
  }
}
