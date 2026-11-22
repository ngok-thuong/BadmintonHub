// Shared fakes for the club / admin tests: scripted Dio adapter, signed-in auth, app host, JSON fixtures.
import 'dart:async';
import 'dart:convert';

import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef Reply = (int, Object?);

/// Scripted Dio adapter: `handler(options)` → (status, json). Records every request.
class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.handler);
  FutureOr<Reply> Function(RequestOptions o) handler;
  final calls = <RequestOptions>[];

  Iterable<RequestOptions> to(String method, String path) => calls.where((o) => o.method == method && o.path == path);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    final (status, body) = await handler(options);
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Reply err(int status, String code, String message, [Map<String, dynamic> details = const {}]) =>
    (status, {'code': code, 'message': message, 'details': details, 'trace': 't-1'});

Dio scriptedDio(ScriptedAdapter a) => Dio(BaseOptions(baseUrl: 'http://t/api/v1'))..httpClientAdapter = a;

const testUser = AuthUser(id: 'u-me', email: 'me@x.vn', emailVerified: true, fullName: 'Tuấn Kiệt', avatarUrl: null, providers: []);

class FakeAuth extends AuthController {
  FakeAuth(this.initial);
  final AuthState initial;
  @override
  AuthState build() => initial;
}

/// Signed-in session + scripted HTTP.
List<Object> signedIn(ScriptedAdapter a) => [
  authControllerProvider.overrideWith(() => FakeAuth(const AuthState(AuthStatus.signedIn, testUser))),
  dioProvider.overrideWithValue(scriptedDio(a)),
];

/// Preview (signed out): screens must render the mock without any HTTP.
List<Object> signedOut(ScriptedAdapter a) => [
  authControllerProvider.overrideWith(() => FakeAuth(const AuthState(AuthStatus.signedOut))),
  dioProvider.overrideWithValue(scriptedDio(a)),
];

/// Hosts [screen] at `/` in a GoRouter; any other location renders `ROUTE <path>` so navigation can be asserted.
Widget host(Widget screen, List<Object> overrides, {Object? extra}) {
  final router = GoRouter(
    initialLocation: '/',
    initialExtra: extra,
    routes: [
      GoRoute(path: '/', builder: (_, _) => screen),
      GoRoute(
        path: '/:a',
        builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
        routes: [
          GoRoute(
            path: ':b',
            builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
            routes: [
              GoRoute(
                path: ':c',
                builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
                routes: [
                  GoRoute(
                    path: ':d',
                    builder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri.path}')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('vi'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ),
  );
}

/// Pumps frames for [ms] (pumpAndSettle never settles: Rally widgets have looping animations).
Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Lets GoogleFonts finish loading a newly used weight (real async) before frames are painted; otherwise the
/// test binding can paint a paragraph whose font just changed (`debugSize == size` assertion, test-only).
Future<void> fonts(WidgetTester t) => t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));

/// Tall phone viewport so the long screens lay out without overflow.
void phone(WidgetTester t, {double height = 4000}) {
  t.view.physicalSize = Size(1200, height);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Unmounts the app so looping animations / delayed timers are disposed before the test ends.
Future<void> unmount(WidgetTester t) async {
  // Let real async work (font loading → system-font change message) finish while the tree is still mounted.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await t.pump();
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
  // Flush frame callbacks queued by late platform messages (e.g. system-font change after a toast).
  await t.pump();
  await t.pump();
}

// ───────────────────────────────────────────────────────────── fixtures

const clubId = '11111111-1111-1111-1111-111111111111';
const memberId = '22222222-2222-2222-2222-222222222222';

Map<String, dynamic> scheduleJson(int weekday, String start) => {
  'id': 's$weekday',
  'weekday': weekday,
  'start_time': '$start:00',
  'end_time': '21:30:00',
  'venue_id': null,
};

Map<String, dynamic> myClubJson({String id = clubId, String name = 'CLB Cầu Lông Hà Đông', String role = 'chairman', bool primary = true, int pending = 2}) => {
  'club_id': id,
  'name': name,
  'slug': 'ha-dong',
  'monogram': 'HĐ',
  'color': '#1F4FFF',
  'join_mode': 'approval',
  'plan': 'free',
  'member_count': 12,
  'home_venue': {'id': 'v1', 'name': 'Sân Hà Đông', 'address': '1 Quang Trung'},
  'schedules': [scheduleJson(2, '19:30'), scheduleJson(4, '19:30')],
  'role': role,
  'role_label': role == 'chairman' ? 'Chủ nhiệm' : 'Thành viên',
  'group': role == 'member' ? 'joined' : 'managed',
  'standing': 'good',
  'is_primary': primary,
  'joined_at': '2026-10-01T10:00:00Z',
  'can_invite': role != 'member',
  'pending_join_requests': pending,
};

Map<String, dynamic> clubJson({
  List<String> permissions = const ['members.approve', 'members.invite', 'roles.assign', 'audit.view'],
  int version = 3,
  String role = 'chairman',
}) => {
  'id': clubId,
  'name': 'CLB Cầu Lông Hà Đông',
  'slug': 'ha-dong',
  'monogram': 'HĐ',
  'color': '#1F4FFF',
  'description': 'Đánh đôi buổi tối',
  'area_code': 'ha-dong',
  'home_venue': {'id': 'v1', 'name': 'Sân Hà Đông', 'address': '1 Quang Trung'},
  'join_mode': 'approval',
  'join_questions': <String>[],
  'listed': true,
  'monthly_dues': 100000,
  'elo_min': null,
  'elo_max': null,
  'avg_elo': 1350,
  'plan': 'free',
  'member_count': 12,
  'member_limit': {'plan': 'free', 'limit': 20, 'count': 12, 'exceeded': false},
  'sessions_per_week': 2,
  'schedules': [scheduleJson(2, '19:30'), scheduleJson(4, '19:30')],
  'created_at': '2025-06-01T10:00:00Z',
  'version': version,
  'pending_join_requests': 1,
  'me': {
    'member_id': 'm-me',
    'role': role,
    'role_label': 'Chủ nhiệm',
    'standing': 'good',
    'is_primary': true,
    'joined_at': '2025-06-01T10:00:00Z',
    'scope': <String, dynamic>{},
    'permissions': permissions,
  },
};

Map<String, dynamic> inviteJson({String code = 'HD7K2Q', String id = 'inv-1', int uses = 4}) => {
  'id': id,
  'code': code,
  'link': 'https://smashclub.app/c/$code',
  'qr_content': 'https://smashclub.app/c/$code',
  'target_type': 'club',
  'target_id': clubId,
  'status': 'active',
  'uses': uses,
  'scans': 9,
  'max_uses': null,
  'expires_at': DateTime.now().add(const Duration(days: 6)).toUtc().toIso8601String(),
  'requires_approval': true,
  'revoked_at': null,
  'created_at': '2026-11-01T10:00:00Z',
  'created_by': 'u-me',
  'audience': null,
  'elo_min': null,
  'elo_max': null,
  'occurrence_date': null,
  'pending_requests': 1,
};

Map<String, dynamic> memberJson(String id, String name, {String role = 'member', int? rating = 1300, bool me = false, bool restricted = false}) => {
  'member_id': id,
  'user_id': 'u-$id',
  'display_name': name,
  'full_name': name,
  'avatar_key': null,
  'rating': rating,
  'tier_name': null,
  'role': role,
  'role_label': role,
  'scope': <String, dynamic>{},
  'restricted': restricted,
  'joined_at': '2026-01-01T00:00:00Z',
  'is_me': me,
};

Map<String, dynamic> joinRequestJson({String id = 'jr-1', String name = 'Lê Mai Trang'}) => {
  'id': id,
  'club_id': clubId,
  'status': 'pending',
  'message': 'Cho em vào với ạ',
  'answers': <String>[],
  'invite_id': 'inv-1',
  'created_at': DateTime.now().toUtc().toIso8601String(),
  'expires_at': DateTime.now().add(const Duration(days: 14)).toUtc().toIso8601String(),
  'phone_verified': true,
  'applicant': {'user_id': 'u-mt', 'display_name': name, 'full_name': name, 'avatar_key': null, 'rating': null, 'tier_name': null},
};

Map<String, dynamic> accessJson({String role = 'member', int version = 5, Map<String, dynamic> scope = const {}}) => {
  'member_id': memberId,
  'user_id': 'u-ln',
  'display_name': 'Lan Ngọc',
  'role': role,
  'role_label': 'Thành viên',
  'scope': scope,
  'standing': 'good',
  'granted_at': null,
  'granted_by': null,
  'permissions': ['session.register'],
  'version': version,
  'roles': [
    {
      'role': 'chairman',
      'label': 'Chủ nhiệm',
      'selectable': false,
      'lock_reason': 'Vai trò Chủ nhiệm chỉ đổi qua chuyển giao.',
      'default_scope': <String, dynamic>{},
    },
    {
      'role': 'treasurer',
      'label': 'Thủ quỹ',
      'selectable': true,
      'lock_reason': null,
      'default_scope': {'approval_limit': 1000000},
    },
    {
      'role': 'pro_committee',
      'label': 'Ban chuyên môn',
      'selectable': true,
      'lock_reason': null,
      'default_scope': {'max_bracket_pairs': 8},
    },
    {'role': 'member', 'label': 'Thành viên', 'selectable': true, 'lock_reason': null, 'default_scope': <String, dynamic>{}},
  ],
};

Map<String, dynamic> auditJson(int seq, {String action = 'limit.change', String? actor = 'Minh Hoàng', DateTime? at}) => {
  'id': 'aud-$seq',
  'seq': seq,
  'code': '#AUD-$seq',
  'action': action,
  'category': action.startsWith('member') ? 'members' : 'roles',
  'target_type': 'club_member',
  'target_id': memberId,
  'actor_id': 'u-mh',
  'actor_name': actor,
  'before': {'approval_limit': 1000000},
  'after': {'approval_limit': 2000000, 'reason': 'Tăng hạn mức mùa giải'},
  'auth_method': 'otp',
  'step_up_id': 'su-1',
  'device': 'iPhone 15',
  'ip_masked': '113.161.xx.xx',
  'hash_short': 'ab12…cd34',
  'created_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
};
