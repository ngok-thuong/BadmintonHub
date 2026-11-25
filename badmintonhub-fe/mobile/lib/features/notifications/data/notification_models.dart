// Notification center models (F11 §6.2 / §7). Hand-written JSON like fund_models.dart; tolerant of missing fields.

/// Tabs of the centre (BR-11-19) = the `filter` query value of `GET /me/notifications`.
enum NotifFilter {
  all('all'),
  sessionMatch('session_match'),
  fund('fund'),
  club('club');

  const NotifFilter(this.wire);
  final String wire;

  /// BR-11-19: Buổi & trận = session + match · Quỹ = fund · CLB = club + social · `system` only under "Tất cả".
  static NotifFilter? tabOf(String category) => switch (category) {
    'session' || 'match' => sessionMatch,
    'fund' => fund,
    'club' || 'social' => club,
    _ => null,
  };

  bool accepts(AppNotification n) => this == all || tabOf(n.category) == this;
}

class NotifAction {
  const NotifAction({required this.id, required this.label, this.style = 'ghost'});
  final String id, label;

  /// `primary` | `ghost` | `danger`.
  final String style;

  factory NotifAction.fromJson(Map<String, dynamic> j) => NotifAction(id: '${j['id'] ?? ''}', label: '${j['label'] ?? j['id'] ?? ''}', style: '${j['style'] ?? 'ghost'}');
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.category,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.data = const {},
    this.readAt,
    this.actionState,
    this.priority = 'normal',
  });
  final String id, category, type, title, body;

  /// `high` | `normal` | `low`.
  final String priority;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, dynamic> data;

  /// `null` until somebody acts; then `approved` / `rejected` / `accepted` / … (BR-11-28).
  final String? actionState;

  bool get unread => readAt == null;

  String? get route {
    final r = data['route'];
    if (r is! String || r.isEmpty) return null;
    final q = data['query'];
    if (q is Map && q.isNotEmpty) {
      final qs = [for (final e in q.entries) if (e.value != null) '${Uri.encodeQueryComponent('${e.key}')}=${Uri.encodeQueryComponent('${e.value}')}'].join('&');
      if (qs.isNotEmpty) return r.contains('?') ? '$r&$qs' : '$r?$qs';
    }
    return r;
  }

  List<NotifAction> get actions => [
    for (final a in (data['actions'] is List ? data['actions'] as List : const []))
      if (a is Map) NotifAction.fromJson(Map<String, dynamic>.from(a)),
  ];

  String? get clubId => (data['club_id'] ?? data['club']?['id']) as String?;
  /// Who handled it: `data.handled_by_name` (server), or the older `data.handled_by.name`.
  String? get handledByName {
    final n = data['handled_by_name'];
    if (n is String) return n;
    final h = data['handled_by'];
    return h is Map && h['name'] is String ? h['name'] as String : null;
  }

  AppNotification copyWith({DateTime? readAt, bool clearRead = false, String? actionState, Map<String, dynamic>? data}) => AppNotification(
    id: id,
    category: category,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt,
    priority: priority,
    data: data ?? this.data,
    readAt: clearRead ? null : (readAt ?? this.readAt),
    actionState: actionState ?? this.actionState,
  );

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final data = j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : <String, dynamic>{};
    return AppNotification(
      id: '${j['id'] ?? ''}',
      category: '${j['category'] ?? 'system'}',
      type: '${j['type'] ?? ''}',
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      createdAt: DateTime.tryParse('${j['created_at'] ?? ''}') ?? DateTime.now(),
      readAt: DateTime.tryParse('${j['read_at'] ?? ''}'),
      data: data,
      actionState: (j['action_state'] ?? data['action_state']) as String?,
      priority: '${j['priority'] ?? 'normal'}',
    );
  }
}

class NotifPage {
  const NotifPage(this.items, this.nextCursor);
  final List<AppNotification> items;
  final String? nextCursor;

  factory NotifPage.fromJson(Map<String, dynamic> j) => NotifPage([
    for (final e in (j['items'] is List ? j['items'] as List : const []))
      if (e is Map) AppNotification.fromJson(Map<String, dynamic>.from(e)),
  ], j['next_cursor'] as String?);
}

/// `GET /me/notifications/unread-count` → `{total, session_match, fund, club}`.
class UnreadCounts {
  const UnreadCounts({this.total = 0, this.sessionMatch = 0, this.fund = 0, this.club = 0});
  final int total, sessionMatch, fund, club;

  static const zero = UnreadCounts();

  int of(NotifFilter f) => switch (f) {
    NotifFilter.all => total,
    NotifFilter.sessionMatch => sessionMatch,
    NotifFilter.fund => fund,
    NotifFilter.club => club,
  };

  UnreadCounts copyWith({int? total, int? sessionMatch, int? fund, int? club}) =>
      UnreadCounts(total: total ?? this.total, sessionMatch: sessionMatch ?? this.sessionMatch, fund: fund ?? this.fund, club: club ?? this.club);

  UnreadCounts adjusted(String category, int delta) {
    final tab = NotifFilter.tabOf(category);
    int c(int v) => v + delta < 0 ? 0 : v + delta;
    return UnreadCounts(
      total: c(total),
      sessionMatch: tab == NotifFilter.sessionMatch ? c(sessionMatch) : sessionMatch,
      fund: tab == NotifFilter.fund ? c(fund) : fund,
      club: tab == NotifFilter.club ? c(club) : club,
    );
  }

  factory UnreadCounts.fromJson(Map<String, dynamic> j) {
    int i(Object? v) => v is num ? v.toInt() : 0;
    return UnreadCounts(total: i(j['total'] ?? j['count']), sessionMatch: i(j['session_match']), fund: i(j['fund']), club: i(j['club']));
  }

  @override
  bool operator ==(Object other) => other is UnreadCounts && other.total == total && other.sessionMatch == sessionMatch && other.fund == fund && other.club == club;

  @override
  int get hashCode => Object.hash(total, sessionMatch, fund, club);
}

/// `user_settings.notify.quiet_hours` (F02 §6.4, BR-11-06). Times are `HH:mm` in the device timezone.
class QuietHours {
  const QuietHours({this.enabled = true, this.start = '22:00', this.end = '06:00'});
  final bool enabled;
  final String start, end;

  QuietHours copyWith({bool? enabled, String? start, String? end}) => QuietHours(enabled: enabled ?? this.enabled, start: start ?? this.start, end: end ?? this.end);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'start': start, 'end': end};

  factory QuietHours.fromJson(Map<String, dynamic> j) => QuietHours(enabled: j['enabled'] as bool? ?? true, start: '${j['start'] ?? '22:00'}', end: '${j['end'] ?? '06:00'}');

  @override
  bool operator ==(Object other) => other is QuietHours && other.enabled == enabled && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(enabled, start, end);
}
