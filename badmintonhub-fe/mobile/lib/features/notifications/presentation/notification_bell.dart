import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/notification_providers.dart';

/// The bell in the headers (Trang chủ, Lịch đấu, Khám phá, CLB, Quỹ…). Signed in: the red dot follows the live
/// unread count (REST + `user:{id}` WebSocket). Signed out (preview): the CANON dot stays on.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveUserIdProvider) != null;
    final unread = live ? ref.watch(unreadCountsProvider.select((c) => c.total)) : 1;
    return Semantics(
      label: live && unread > 0 ? context.l10n.notifUnreadBadge(unread) : null,
      child: RallyIconButton(
        key: const Key('notification_bell'),
        icon: Symbols.notifications_rounded,
        tooltip: context.l10n.commonNotifications,
        badge: unread > 0,
        onPressed: () => context.go('/notifications'),
      ),
    );
  }
}
