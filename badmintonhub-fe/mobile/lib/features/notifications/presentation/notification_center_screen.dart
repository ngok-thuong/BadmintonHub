// Notification centre on the API (signed in): GET /me/notifications (cursor, tabs), live inserts and unread
// counts from the `user:{id}` socket, tap → read + open `data.route` (allow-listed), mark all read for the open
// tab, swipe to delete, inline actions from `data.actions` (reject waits 5 s, undoable), quiet-hours sheet.
// Signed out, `/notifications` keeps showing the CANON preview (system/notifications_screen.dart).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/push/push_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../system/presentation/widgets/notifications_data.dart' show NotifAccent, NotifCat, NotifGroup, NotifItem;
import '../../system/presentation/widgets/notifications_widgets.dart';
import '../data/notification_models.dart';
import '../data/notification_providers.dart';
import '../domain/notification_routes.dart';
import 'quiet_hours_sheet.dart';

NotifFilter _filterOf(NotifCat c) => switch (c) {
  NotifCat.all => NotifFilter.all,
  NotifCat.match => NotifFilter.sessionMatch,
  NotifCat.fund => NotifFilter.fund,
  NotifCat.club => NotifFilter.club,
};

NotifCat _catOf(NotifFilter f) => switch (f) {
  NotifFilter.all => NotifCat.all,
  NotifFilter.sessionMatch => NotifCat.match,
  NotifFilter.fund => NotifCat.fund,
  NotifFilter.club => NotifCat.club,
};

/// (icon, background, foreground) per category / type.
(IconData, Color, Color) notifVisual(AppNotification n) {
  switch (n.type) {
    case 'join_request' || 'club_invitation' || 'join_request_approved':
      return (Symbols.person_add_rounded, AppColors.gold100, AppColors.goldText);
    case 'match_rating_updated':
      return (Symbols.trending_up_rounded, AppColors.ink900, AppColors.lime400);
  }
  return switch (n.category) {
    'session' => (Symbols.sports_rounded, AppColors.lime100, AppColors.limeText),
    'match' => (Symbols.emoji_events_rounded, AppColors.lime100, AppColors.limeText),
    'fund' => (Symbols.payments_rounded, AppColors.court100, AppColors.court600),
    'club' => (Symbols.groups_2_rounded, AppColors.ink100, AppColors.court600),
    'social' => (Symbols.alternate_email_rounded, AppColors.court100, AppColors.court600),
    _ => (Symbols.shield_rounded, AppColors.ink100, AppColors.ink700),
  };
}

NotifItem _toItem(AppNotification n, DateTime now) {
  final (icon, bg, fg) = notifVisual(n);
  final local = n.createdAt.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  return NotifItem(
    id: n.id,
    cat: _catOf(NotifFilter.tabOf(n.category) ?? NotifFilter.all),
    group: const NotifGroup(''),
    kicker: n.type.replaceAll('_', ' ').toUpperCase(),
    time: diff <= 1 ? fmtTime(local) : (diff < 7 ? fmtWeekday(local) : fmtDate(local)),
    title: n.title,
    body: n.body.isEmpty ? null : n.body,
    icon: icon,
    iconBg: bg,
    iconFg: fg,
    unread: n.unread,
    accent: n.priority == 'high' ? NotifAccent.urgent : NotifAccent.normal,
    route: n.route,
    titleWeight: n.unread ? FontWeight.w700 : FontWeight.w600,
  );
}

enum _Day { today, yesterday, week, older }

_Day _dayOf(DateTime t, DateTime now) {
  final l = t.toLocal();
  final d = DateTime(now.year, now.month, now.day).difference(DateTime(l.year, l.month, l.day)).inDays;
  if (d <= 0) return _Day.today;
  if (d == 1) return _Day.yesterday;
  // BR-11-18: "Tuần này" = since Monday.
  return d < now.weekday ? _Day.week : _Day.older;
}

class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _State();
}

class _State extends ConsumerState<NotificationCenterScreen> {
  @override
  void initState() {
    super.initState();
    // UC-11-01 A4: the OS permission prompt belongs to a screen the user opened on purpose, not to launch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(pushServiceProvider).available) unawaited(ref.read(pushControllerProvider).enable());
    });
  }

  void _toast(String m, IconData i) => showRallyToast(context, m, icon: i);

  Future<void> _readAll() async {
    final l = context.l10n;
    try {
      final n = await ref.read(notificationsProvider.notifier).markAllRead();
      if (!mounted) return;
      _toast(n == 0 ? l.notificationsNoneUnread : l.notificationsMarkedRead(n), Symbols.done_all_rounded);
    } on ApiException catch (e) {
      if (mounted) _toast(e.message, Symbols.error_rounded);
    }
  }

  void _open(AppNotification n) {
    ref.read(notificationsProvider.notifier).markRead(n.id);
    final r = n.route;
    if (r != null) context.push(safeNotificationRoute(r));
  }

  Future<void> _act(AppNotification n, String action) async {
    final e = await ref.read(notificationsProvider.notifier).act(n.id, action);
    if (!mounted) return;
    if (e == null) {
      // Sent now (approve / accept / confirm): toast the outcome. A deferred "Từ chối" has no state yet.
      for (final x in ref.read(notificationsProvider).items) {
        if (x.id == n.id && x.actionState != null) _toast(_stateLabel(x.actionState!, null), Symbols.check_circle_rounded);
      }
      return;
    }
    const inline = {'ACTION_ALREADY_HANDLED', 'PERMISSION_DENIED', 'ACTION_EXPIRED', 'NOTIFICATION_NOT_FOUND'};
    if (!inline.contains(e.code)) _toast(e.message, Symbols.error_rounded); // module error, e.g. PLAN_MEMBER_LIMIT
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final st = ref.watch(notificationsProvider);
    final counts = ref.watch(unreadCountsProvider);
    final now = DateTime.now();
    final unreadHere = st.items.where((n) => n.unread).length;
    final children = <Widget>[
      _Summary(total: counts.total),
      NotificationsSegment(
        value: _catOf(st.filter),
        counts: {for (final c in NotifCat.values) c: counts.of(_filterOf(c))},
        onChanged: (c) => ref.read(notificationsProvider.notifier).setFilter(_filterOf(c)),
      ),
      if (!st.loaded)
        const Column(key: Key('notif_loading'), children: [Skeleton(height: 84, radius: AppRadius.card), SizedBox(height: 10), Skeleton(height: 84, radius: AppRadius.card)])
      else if (st.error != null && st.items.isEmpty)
        RallyStateView(
          key: const Key('notif_error'),
          icon: Symbols.cloud_off_rounded,
          tint: AppColors.ink100,
          iconColor: AppColors.ink700,
          title: l.notifLoadErrorTitle,
          message: st.error!.message,
          primaryLabel: l.commonRetry,
          onPrimary: () => ref.read(notificationsProvider.notifier).load(),
        )
      else if (st.items.isEmpty)
        RallyStateView(key: const Key('notif_empty'), icon: Symbols.notifications_off_rounded, title: l.notificationsEmptyTitle, message: l.notificationsEmptyMessage)
      else ...[
        for (final d in _Day.values)
          if (st.items.any((n) => _dayOf(n.createdAt, now) == d))
            _group(d, [for (final n in st.items) if (_dayOf(n.createdAt, now) == d) n], st, now),
        if (st.hasMore)
          Center(
            child: NfButton(label: st.loadingMore ? '…' : l.notifLoadMore, onTap: () => ref.read(notificationsProvider.notifier).loadMore()),
          )
        else
          Column(children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(color: AppColors.ink100, shape: BoxShape.circle),
              child: const Icon(Symbols.verified_rounded, size: 18, color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            Text(l.notificationsAllSeen, style: AppText.small.copyWith(fontWeight: FontWeight.w500)),
          ]),
      ],
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.notificationsKicker,
        title: l.commonNotifications,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        actions: [
          RallyIconButton(key: const Key('notif_quiet'), icon: Symbols.bedtime_rounded, tooltip: l.notifSettingsTooltip, onPressed: () => showQuietHoursSheet(context)),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: GestureDetector(
              key: const Key('notif_read_all'),
              onTap: _readAll,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Symbols.done_all_rounded, size: 18, color: AppColors.court700),
                  const SizedBox(width: 6),
                  Text(unreadHere == 0 && st.loaded ? l.notificationsAllRead : l.notificationsMarkAllRead, style: AppText.button.copyWith(fontSize: 13, color: AppColors.court700)),
                ]),
              ),
            ),
          ),
        ],
      ),
      children: children,
    );
  }

  Widget _group(_Day d, List<AppNotification> items, NotifListState st, DateTime now) {
    final l = context.l10n;
    final title = switch (d) {
      _Day.today => l.notificationsGroupToday,
      _Day.yesterday => l.notificationsGroupYesterday,
      _Day.week => l.notificationsGroupWeek,
      _Day.older => l.notifLiveGroupOlder,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(title.toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .84)),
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
            child: const Icon(Symbols.delete_rounded, color: Colors.white, size: 20),
          ),
          onDismissed: (_) {
            ref.read(notificationsProvider.notifier).delete(n.id);
            _toast(l.notificationsDeleted, Symbols.delete_rounded);
          },
          child: NotificationCard(key: Key('notif_${n.id}'), item: _toItem(n, now), unread: n.unread, onTap: () => _open(n), footer: _footer(n, st)),
        ),
      ],
    ]);
  }

  /// Buttons / outcome of `data.actions` (UC-11-03), or null when the card only navigates.
  Widget? _footer(AppNotification n, NotifListState st) {
    final l = context.l10n;
    final notifier = ref.read(notificationsProvider.notifier);
    final pending = st.pendingActions[n.id];
    if (pending != null) {
      return Row(children: [
        NfPill(label: _stateLabel(actionStateFor(pending), null), icon: Symbols.block_rounded, bg: AppColors.ink100, fg: AppColors.ink700, height: 32, fontSize: 13),
        const Spacer(),
        NfButton(key: Key('notif_undo_${n.id}'), label: l.notifUndo, onTap: () => notifier.undo(n.id)),
      ]);
    }
    final err = st.actionErrors[n.id];
    final state = n.actionState;
    if (state != null) {
      return Row(children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: NfPill(label: _stateLabel(state, n.handledByName), icon: Symbols.check_circle_rounded, bg: AppColors.lime100, fg: AppColors.limeText, height: 32, fontSize: 13),
            ),
          ),
        ),
        if (n.route != null) ...[const SizedBox(width: 8), NfButton(label: l.notifOpen, onTap: () => _open(n))],
      ]);
    }
    if (err != null && (err.code == 'PERMISSION_DENIED' || err.code == 'ACTION_EXPIRED')) {
      return NfPill(
        label: err.code == 'ACTION_EXPIRED' ? l.notifActionExpired : l.notifNoPermission,
        icon: Symbols.block_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        height: 32,
        fontSize: 13,
      );
    }
    final actions = n.actions;
    if (actions.isEmpty) return null;
    return Row(children: [
      for (final (i, a) in actions.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: NfButton(
            key: Key('notif_act_${n.id}_${a.id}'),
            label: a.label,
            tone: switch (a.style) {
              'primary' => NfBtnTone.primary,
              'danger' => NfBtnTone.danger,
              _ => NfBtnTone.ghost,
            },
            expand: true,
            onTap: () => _act(n, a.id),
          ),
        ),
      ],
    ]);
  }

  String _stateLabel(String state, String? by) {
    final l = context.l10n;
    final base = switch (state) {
      'approved' => l.notifStateApproved,
      'rejected' => l.notifStateRejected,
      'accepted' => l.notifStateAccepted,
      'declined' => l.notifStateDeclined,
      'confirmed' => l.notifStateConfirmed,
      _ => l.notifStateHandled,
    };
    return by == null ? base : '$base ${l.notifHandledBy(by)}';
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.total});
  final int total;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        const IconTile(icon: Symbols.notifications_active_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 44, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            key: const Key('notif_summary'),
            total > 0
                ? TextSpan(children: [TextSpan(text: l.notificationsSummaryPrefix), TextSpan(text: l.notificationsSummaryCount(total), style: const TextStyle(color: AppColors.court600, fontWeight: FontWeight.w800))])
                : TextSpan(text: l.notificationsSummaryAllRead),
            style: AppText.bodyStrong.copyWith(fontSize: 13.5),
          ),
        ),
        RallyChip(label: l.notificationsSwipeToDelete, icon: Symbols.swipe_left_rounded, tone: ChipTone.limeSoft),
      ]),
    );
  }
}
