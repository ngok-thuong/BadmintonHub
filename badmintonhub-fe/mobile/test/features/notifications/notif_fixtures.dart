// JSON fixtures for the notification tests, shaped like F11 §6.2 / §7.
import '../sessions/harness.dart' show iso;

Map<String, dynamic> notifJson({
  String id = 'n1',
  String category = 'club',
  String type = 'join_request',
  String title = 'Lê Mai Trang xin vào CLB Smashers Q7',
  String body = 'Qua link mời của Bích Phương',
  DateTime? at,
  bool read = false,
  String? route = '/clubs/c1/members',
  List<Map<String, dynamic>>? actions,
  String? actionState,
  Map<String, dynamic>? extra,
}) => {
  'id': id,
  'category': category,
  'type': type,
  'title': title,
  'body': body,
  'created_at': iso(at ?? DateTime.now().subtract(const Duration(minutes: 5))),
  'read_at': read ? iso(DateTime.now()) : null,
  'data': {
    'route': route,
    'club_id': 'c1',
    'actions': actions ?? const [],
    'action_state': actionState,
    ...?extra,
  },
};

List<Map<String, dynamic>> joinActions() => [
  {'id': 'reject', 'label': 'Từ chối', 'style': 'ghost'},
  {'id': 'approve', 'label': 'Duyệt vào CLB', 'style': 'primary'},
];

Map<String, dynamic> pageOf(List<Map<String, dynamic>> items, {String? next}) => {'items': items, 'next_cursor': next};

Map<String, dynamic> countsJson({int total = 2, int sessionMatch = 1, int fund = 0, int club = 1}) => {'total': total, 'session_match': sessionMatch, 'fund': fund, 'club': club};
