// Shared test plumbing for the sessions / home / explore / invite tests: scripted Dio adapter, fake auth state,
// JSON fixtures shaped like badmintonhub-be/openapi.json, and a screen host (vi locale + stub routes).
import 'dart:async';
import 'dart:convert';

import 'package:badminton_hub/core/ui/theme.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/auth/data/auth_providers.dart';
import 'package:badminton_hub/l10n/l10n.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

typedef Reply = (int, Object?);

/// Scripted adapter: `handler(options) → (status, json)`; records every request.
class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.handler);
  FutureOr<Reply> Function(RequestOptions o) handler;
  final calls = <RequestOptions>[];

  /// Requests matching "METHOD /path".
  List<RequestOptions> hits(String method, String path) => calls.where((o) => o.method == method && o.path == path).toList();

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    final (status, body) = await handler(options);
    if (status == -1) throw DioException.connectionError(requestOptions: options, reason: 'offline');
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
    (status, {'code': code, 'message': message, 'details': details, 'trace': 't'});

Dio dioWith(ScriptedAdapter a) => Dio(BaseOptions(baseUrl: 'http://t/api/v1'))..httpClientAdapter = a;

const testUser = AuthUser(id: 'u-me', email: 'tk@smash.club', emailVerified: true, fullName: 'Tuấn Kiệt', avatarUrl: null, providers: []);

class FakeAuth extends AuthController {
  FakeAuth(this.signedIn);
  final bool signedIn;
  @override
  AuthState build() => signedIn ? const AuthState(AuthStatus.signedIn, testUser) : const AuthState(AuthStatus.signedOut);
}

List<Override> apiOverrides(ScriptedAdapter a, {bool signedIn = true}) => [
  authControllerProvider.overrideWith(() => FakeAuth(signedIn)),
  dioProvider.overrideWithValue(dioWith(a)),
];

ProviderContainer containerFor(ScriptedAdapter a, {bool signedIn = true}) {
  final c = ProviderContainer(overrides: apiOverrides(a, signedIn: signedIn));
  addTearDown(c.dispose);
  return c;
}

// ───────────── fixtures ─────────────

String iso(DateTime d) => d.toUtc().toIso8601String();

Map<String, dynamic> regJson({
  String id = 'r1',
  String sessionId = 's1',
  String? userId = 'u-me',
  String name = 'Tuấn Kiệt',
  String status = 'registered',
  int? slot = 3,
  int? waitPos,
  int? rating = 1420,
  bool waived = true,
}) => {
  'id': id,
  'session_id': sessionId,
  'user_id': userId,
  'display_name': name,
  'full_name': name,
  'avatar_key': null,
  'rating': rating,
  'guest_name': null,
  'is_guest': false,
  'status': status,
  'slot_no': slot,
  'waitlist_pos': waitPos,
  'source': 'manual',
  'checked_in_at': status == 'checked_in' ? iso(DateTime.now()) : null,
  'check_in_method': null,
  'cancelled_at': null,
  'cancel_fee_waived': waived,
  'promoted_at': null,
  'created_at': iso(DateTime.now().subtract(const Duration(hours: 2))),
};

Map<String, dynamic> sessionJson({
  String id = 's1',
  String title = 'Giao lưu tối Thứ 5',
  DateTime? start,
  int capacity = 8,
  int registered = 2,
  int waitlist = 0,
  Map<String, dynamic>? mine,
  String audience = 'club_members',
  String status = 'open',
  bool detail = false,
}) {
  final s = start ?? DateTime.now().add(const Duration(hours: 3));
  return {
    'id': id,
    'club_id': 'c1',
    'club_name': 'CLB Test Q1',
    'series_id': null,
    'occurrence_date': '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}',
    'created_by': 'u-chair',
    'title': title,
    'venue': {'id': 'v1', 'name': 'Sân Cầu Lông Hoà Bình', 'address': '1 Lê Lợi, Q1', 'district_code': 'hcm_q1'},
    'courts': [
      {'id': 'ct1', 'name': 'Sân 1'},
      {'id': 'ct2', 'name': 'Sân 2'},
    ],
    'start_at': iso(s),
    'end_at': iso(s.add(const Duration(hours: 2))),
    'capacity': capacity,
    'audience': audience,
    'elo_min': null,
    'elo_max': null,
    'allow_waitlist': true,
    'waitlist_max': 4,
    'guests_need_approval': false,
    'shuttle_type': 'Yonex AS40',
    'fund_subsidy': 0,
    'cost_split': 'equal_checked_in',
    'fixed_fee': null,
    'registration_closes_at': null,
    'cancel_free_hours': 4,
    'cancel_free_until': iso(s.subtract(const Duration(hours: 4))),
    'status': status,
    'cancel_reason': null,
    'ranked_default': true,
    'event_types': <String>[],
    'notes': null,
    'version': 3,
    'registered_count': registered,
    'checked_in_count': 0,
    'waitlist_count': waitlist,
    'pending_count': 0,
    'slots_left': capacity - registered,
    'expenses_total': 400000,
    'est_fee_per_head': 50000,
    'my_registration': mine,
    if (detail)
      'expenses': [
        {'id': 'e1', 'category': 'court', 'label': 'Tiền sân', 'amount': 360000},
        {'id': 'e2', 'category': 'water', 'label': 'Nước uống', 'amount': 40000},
      ],
  };
}

Map<String, dynamic> previewJson() => {
  'total': 400000,
  'subsidy': 0,
  'net': 400000,
  'cost_split': 'equal_checked_in',
  'basis': 'capacity_estimate',
  'estimated': true,
  'chargeable_count': 8,
  'per_head': 50000,
  'collected': 0,
  'remainder_to_fund': 0,
  'fund_covers': 0,
  'items': [
    {'id': 'e1', 'category': 'court', 'label': 'Tiền sân', 'amount': 360000},
    {'id': 'e2', 'category': 'water', 'label': 'Nước uống', 'amount': 40000},
  ],
};

Map<String, dynamic> venueJson({String id = 'v1', String name = 'Sân Cầu Lông Hoà Bình', int? distance = 1200, bool detail = false}) => {
  'id': id,
  'name': name,
  'address': '1 Lê Lợi, Q1',
  'district_code': 'hcm_q1',
  'lat': 10.776,
  'lng': 106.70,
  'open_hours': {
    'peak': ['17:00', '22:00'],
  },
  'amenities': ['Bãi đỗ xe', 'Wifi'],
  'phone': '0909000000',
  'rating_avg': 4.4,
  'review_count': 21,
  'is_partner': true,
  'price_regular': 80000,
  'price_peak': 120000,
  'court_count': 4,
  'distance_m': distance,
  if (detail)
    'courts': [
      for (var i = 1; i <= 4; i++) {'id': 'ct$i', 'name': 'Sân $i', 'surface': 'pvc', 'active': true},
    ],
};

Map<String, dynamic> inviteJson({String code = 'ABCDEF'}) => {
  'id': 'inv1',
  'code': code,
  'target_type': 'session',
  'target_id': 's1',
  'occurrence_date': null,
  'status': 'active',
  'link': 'https://smashclub.app/s/$code',
  'qr_content': 'https://smashclub.app/s/$code',
  'audience': 'club_members',
  'requires_approval': false,
  'elo_min': null,
  'elo_max': null,
  'max_uses': null,
  'uses': 2,
  'scans': 5,
  'expires_at': iso(DateTime.now().add(const Duration(hours: 3))),
  'revoked_at': null,
  'created_by': 'u-chair',
  'created_at': iso(DateTime.now()),
};

Map<String, dynamic> invitePreviewJson({
  String code = 'ABCDEF',
  int slotsLeft = 3,
  bool member = true,
  Map<String, dynamic>? registration,
  bool withMe = true,
}) {
  final s = DateTime.now().add(const Duration(hours: 5));
  return {
    'code': code,
    'target_type': 'session',
    'status': 'active',
    'inviter': {'name': 'Minh Chủ', 'role': 'chairman'},
    'me': withMe ? {'is_member': member, 'pending_request': false, 'rating': 1420, 'registration': registration} : null,
    'session': {
      'id': 's1',
      'title': 'Giao lưu tối Thứ 5',
      'club': 'CLB Test Q1',
      'club_monogram': 'TQ1',
      'start_at': iso(s),
      'end_at': iso(s.add(const Duration(hours: 2))),
      'occurrence_date': null,
      'venue': 'Sân Hoà Bình · sân 1 & 2',
      'district_code': 'hcm_q1',
      'audience': 'club_members',
      'status': 'open',
      'slots_left': slotsLeft,
      'capacity': 8,
      'waitlist_available': true,
      'est_fee': 50000,
      'registration_closes_at': null,
      'cancel_free_until': iso(s.subtract(const Duration(hours: 4))),
      'guest_elo': null,
    },
    'club': null,
  };
}

// ───────────── screen host ─────────────

/// Hosts [screen] at `/` with stub destinations; unknown routes render `ROUTE <path>`.
Widget hostScreen(Widget screen, List<Override> overrides, {String initial = '/', bool joinRoute = true}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => screen),
      if (joinRoute) GoRoute(path: '/s/:code', builder: (_, _) => screen),
    ],
    errorBuilder: (_, s) => Scaffold(body: Text('ROUTE ${s.uri}')),
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      routerConfig: router,
      theme: buildRallyTheme(),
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

Future<void> pumpHost(WidgetTester tester, Widget host) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(host);
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Lets scripted HTTP calls resolve and entrance animations progress.
Future<void> settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Weights first used by this screen load lazily; let them land (and relayout) inside the test.
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
}

/// Disposes the tree and flushes one-shot animation timers so the test ends clean.
Future<void> teardownScreen(WidgetTester tester) async {
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts();
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  await tester.pump();
  await tester.pump();
}
