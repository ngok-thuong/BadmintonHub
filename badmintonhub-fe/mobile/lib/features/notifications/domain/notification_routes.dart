// BR-11-26: `data.route` must be one of the allowed go_router routes (F11 §6.3) with UUID / invite-code
// parameters; anything else opens /notifications instead. Used by card taps and push taps.
const notificationsRoute = '/notifications';

final _id = r'[0-9A-Za-z][0-9A-Za-z\-]{0,63}'; // UUID, or a short slug / invite code
final _allowed = <RegExp>[
  for (final p in [
    '/home',
    '/sessions/$_id',
    '/s/$_id',
    '/sessions/$_id/invite',
    '/matches/$_id/live',
    '/clubs',
    '/clubs/$_id',
    '/clubs/$_id/members',
    '/clubs/$_id/feed',
    '/posts/$_id',
    '/clubs/$_id/leaderboard',
    '/clubs/$_id/fund',
    '/clubs/$_id/fund/topup',
    '/clubs/$_id/fund/approvals',
    '/clubs/$_id/members/$_id/grace',
    '/clubs/$_id/audit/$_id',
    '/clubs/$_id/upgrade',
    '/c/$_id',
    '/venues/$_id',
    '/players/$_id',
    '/me',
    '/me/settings',
    '/notifications',
  ])
    RegExp('^$p\$'),
];

/// The route to open for [raw] (path with optional `?query`), or [notificationsRoute] when it is not allowed.
String safeNotificationRoute(String? raw) {
  if (raw == null || raw.isEmpty) return notificationsRoute;
  final u = Uri.tryParse(raw);
  if (raw.contains('..') || raw.contains('\\')) return notificationsRoute; // Uri normalises dot segments: refuse them outright
  if (u == null || u.hasScheme || u.hasAuthority || !u.path.startsWith('/')) return notificationsRoute;
  return _allowed.any((r) => r.hasMatch(u.path)) ? raw : notificationsRoute;
}
