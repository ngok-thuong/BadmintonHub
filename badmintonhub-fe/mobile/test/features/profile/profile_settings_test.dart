// Sửa hồ sơ, Cài đặt and the Cá nhân tab's switches on the real API (F02 UC-02-02 / 02-05 / 02-06), plus the honest
// "sắp có" for avatar upload and block / report (no endpoints yet).
import 'package:badminton_hub/features/profile/presentation/player_screen.dart';
import 'package:badminton_hub/features/profile/presentation/profile_edit_screen.dart';
import 'package:badminton_hub/features/profile/presentation/profile_screen.dart';
import 'package:badminton_hub/features/profile/presentation/settings_screen.dart';
import 'package:badminton_hub/features/club/data/feed_api.dart' show blobDioProvider;
import 'package:badminton_hub/features/club/data/feed_picker.dart' show feedImagePickerProvider;
import 'package:badminton_hub/features/club/domain/feed_media_rules.dart' show RawPick;
import 'package:dio/dio.dart' show Dio, RequestOptions;
import 'package:material_ui/material_ui.dart' show ScaffoldMessenger;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sessions/harness.dart';
import 'profile_fixtures.dart';

/// In-memory GET / PATCH /me/settings (nested `notify` / `quiet_hours` merged like the server).
class FakeSettings {
  Map<String, dynamic> value = settingsJson();
  final patches = <Map<String, dynamic>>[];
  bool fail = false;

  Reply handle(RequestOptions o) {
    if (o.method == 'GET') return (200, value);
    patches.add(Map<String, dynamic>.from(o.data as Map));
    final body = Map<String, dynamic>.from(o.data as Map);
    if (fail) return err(500, 'INTERNAL_ERROR', 'Đã có lỗi xảy ra, vui lòng thử lại.');
    final notify = Map<String, dynamic>.from(value['notify'] as Map);
    final np = body.remove('notify');
    if (np is Map) {
      final quiet = Map<String, dynamic>.from(notify['quiet_hours'] as Map)..addAll(Map<String, dynamic>.from((np['quiet_hours'] as Map?) ?? const {}));
      notify
        ..addAll(Map<String, dynamic>.from(np)..remove('quiet_hours'))
        ..['quiet_hours'] = quiet;
    }
    value = {...value, ...body, 'notify': notify};
    return (200, value);
  }
}

const _samples = ['Tuấn Kiệt', 'Kiệt Smash', 'Yonex Astrox 88D Pro', '+84 912 ••• 386', 'kiet•••@gmail.com', '1.420', 'Smashers Q7'];

void _noSamples() {
  for (final s in _samples) {
    expect(find.textContaining(s, findRichText: true), findsNothing, reason: s);
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await Scrollable.ensureVisible(tester.element(f), alignment: .5);
  await settle(tester);
}

/// Scrolls [f] to the middle of the page, then taps it (any toast is dismissed first: it covers the bottom).
Future<void> _tap(WidgetTester tester, Finder f) async {
  await _scrollTo(tester, f);
  ScaffoldMessenger.of(tester.element(f)).removeCurrentSnackBar();
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

void main() {
  group('Sửa hồ sơ (signed in)', () {
    Map<String, dynamic> me({int gamesPlayed = 9}) => meJson(
      gamesPlayed: gamesPlayed,
      profile: {
        'display_name': 'Hà',
        'bio': 'Thích đánh đôi nam nữ',
        'birth_date': '1998-03-07',
        'gender': 'female',
        'handedness': 'right',
        'racket': 'Lining 900',
        'events': ['XD'],
        'areas': ['hcm_q10'],
        'self_assessed_rating': 1200,
      },
    );

    testWidgets('loads GET /me, sends only the changed fields (no If-Match), refreshes GET /me', (tester) async {
      final settings = FakeSettings();
      var gets = 0;
      Map<String, dynamic>? patched;
      final a = ScriptedAdapter((o) {
        if (o.path == '/me' && o.method == 'GET') {
          gets++;
          return (200, me());
        }
        if (o.path == '/me/profile') {
          patched = Map<String, dynamic>.from(o.data as Map);
          return (200, me());
        }
        if (o.path == '/me/settings') return settings.handle(o);
        if (o.path == '/me/rating-events') return (200, page(const []));
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const ProfileEditScreen(), apiOverrides(a)));
      await settle(tester);

      expect(find.text('Trần Thu Hà'), findsOneWidget);
      expect(find.text('Hà'), findsOneWidget);
      expect(find.text('07/03/1998'), findsOneWidget);
      expect(find.text('Lining 900'), findsOneWidget);
      expect(find.text('1.250'), findsOneWidget);
      expect(find.text('Bạc I'), findsOneWidget);
      _noSamples();

      await tester.enterText(find.byKey(const Key('profile_edit_full_name')), 'Trần Thu Hằng');
      await tester.enterText(find.byKey(const Key('profile_edit_racket')), 'Yonex 100ZZ');
      await _tap(tester, find.text('Quận 7'));
      await tester.tap(find.byKey(const Key('profile_edit_save')));
      await settle(tester);

      expect(patched, {
        'full_name': 'Trần Thu Hằng',
        'racket': 'Yonex 100ZZ',
        'areas': ['hcm_q10', 'hcm_q7'],
      });
      expect(a.hits('PATCH', '/me/profile').single.headers.containsKey('If-Match'), isFalse);
      expect(gets, greaterThanOrEqualTo(2), reason: 'myProfileProvider refreshed after the save');
      expect(find.text('ROUTE /me'), findsOneWidget);
      await teardownScreen(tester);
    });

    testWidgets('VALIDATION_ERROR / DISPLAY_NAME_NOT_ALLOWED / SELF_RATING_LOCKED land under their fields', (tester) async {
      var reply = err(422, 'VALIDATION_ERROR', 'Dữ liệu không hợp lệ.', {
        'field': 'birth_date',
        'fields': [
          {'field': 'birth_date', 'msg': 'Tuổi tối thiểu là 13.'},
        ],
      });
      final a = ScriptedAdapter((o) {
        if (o.path == '/me') return (200, me(gamesPlayed: 0));
        if (o.path == '/me/profile') return reply;
        if (o.path == '/me/settings') return (200, settingsJson());
        if (o.path == '/me/rating-events') return (200, page(const []));
        return (404, null);
      });
      await pumpHost(tester, hostScreen(const ProfileEditScreen(), apiOverrides(a)));
      await settle(tester);

      // Client-side first: a 1-character name never reaches the server.
      await tester.enterText(find.byKey(const Key('profile_edit_full_name')), 'H');
      await tester.tap(find.byKey(const Key('profile_edit_save')));
      await settle(tester);
      expect(find.byKey(const Key('profile_edit_error_full_name')), findsOneWidget);
      expect(a.hits('PATCH', '/me/profile'), isEmpty);
      await tester.enterText(find.byKey(const Key('profile_edit_full_name')), 'Trần Thu Hà');

      await tester.enterText(find.byKey(const Key('profile_edit_birth_date')), '01/01/2020');
      await tester.tap(find.byKey(const Key('profile_edit_save')));
      await settle(tester);
      expect(find.text('Tuổi tối thiểu là 13.'), findsOneWidget);
      expect(a.hits('PATCH', '/me/profile').single.data, {'birth_date': '2020-01-01'});

      await tester.enterText(find.byKey(const Key('profile_edit_birth_date')), '07/03/1998');
      await tester.enterText(find.byKey(const Key('profile_edit_display_name')), 'Admin');
      reply = err(422, 'DISPLAY_NAME_NOT_ALLOWED', 'Tên này không được phép sử dụng.', {'field': 'display_name'});
      await tester.tap(find.byKey(const Key('profile_edit_save')));
      await settle(tester);
      expect(find.byKey(const Key('profile_edit_error_display_name')), findsOneWidget);
      expect(find.text('Tuổi tối thiểu là 13.'), findsNothing);

      // A2: games_played = 0 → the self-assessed level is offered; the server may still lock it.
      await tester.enterText(find.byKey(const Key('profile_edit_display_name')), 'Hà');
      await _tap(tester, find.byKey(const Key('profile_edit_level_1500')));
      reply = err(409, 'SELF_RATING_LOCKED', 'Không thể đổi trình độ sau khi đã chơi trận xếp hạng trong mùa.');
      await tester.tap(find.byKey(const Key('profile_edit_save')));
      await settle(tester);
      expect(a.hits('PATCH', '/me/profile').last.data, {'self_assessed_rating': 1500});
      expect(find.byKey(const Key('profile_edit_error_self_assessed_rating')), findsOneWidget);
      expect(find.text('ROUTE /me'), findsNothing);
      await teardownScreen(tester);
    });

    testWidgets('signed-out preview: avatar says "sắp có" and sends nothing', (tester) async {
      final a = ScriptedAdapter((o) => (404, null));
      await pumpHost(tester, hostScreen(const ProfileEditScreen(), apiOverrides(a, signedIn: false)));
      await settle(tester);
      expect(find.text('Sắp có'), findsWidgets);
      final before = a.calls.length;
      await tester.tap(find.byKey(const Key('profile_edit_avatar')));
      await settle(tester);
      expect(find.text('Đổi ảnh đại diện sắp có ở bản cập nhật tới'), findsOneWidget);
      expect(a.calls.length, before);
      await teardownScreen(tester);
    });

    testWidgets('avatar: pick → upload-url → PUT bytes → complete → PUT /me/avatar → GET /me; phone visibility is PATCH /me/settings', (tester) async {
      final settings = FakeSettings();
      String? avatarKey;
      Map<String, dynamic> media(String status) => {'id': 'av1', 'kind': 'image', 'purpose': 'avatar', 'status': status, 'mime': 'image/png', 'size_bytes': 3};
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (o.path == '/me') return (200, {...me(), 'profile': {...me()['profile'] as Map, 'avatar_key': avatarKey}});
        if (o.path == '/me/settings') return settings.handle(o);
        if (o.path == '/me/rating-events') return (200, page(const []));
        if (p == 'POST /me/avatar:upload-url') {
          return (201, {
            'media': media('uploading'),
            'upload': {'method': 'PUT', 'url': 'http://t/api/v1/media/blob/uploads/av1.png?e=1&s=x', 'headers': {'Content-Type': 'image/png'}, 'expires_at': '2030-01-01T00:00:00Z', 'parts': <Object>[]},
          });
        }
        if (p == 'POST /media/uploads/av1/complete') return (200, media('ready'));
        if (p == 'PUT /me/avatar') {
          avatarKey = 'avatars/u-me/av1.webp';
          return (200, {'avatar_key': avatarKey, 'avatar_url': 'http://t/api/v1/media/public/$avatarKey'});
        }
        return (404, null);
      });
      final blob = ScriptedAdapter((o) => (200, null));
      Future<List<RawPick>> pick({required int limit}) async => [const RawPick(name: 'me.png', bytes: [0x89, 0x50, 0x4E])];
      await pumpHost(
        tester,
        hostScreen(const ProfileEditScreen(), [
          ...apiOverrides(a),
          blobDioProvider.overrideWithValue(Dio()..httpClientAdapter = blob),
          feedImagePickerProvider.overrideWithValue(pick),
        ]),
      );
      await settle(tester);
      expect(find.text('Sắp có'), findsNothing);
      expect(find.byKey(const Key('profile_edit_avatar_image')), findsNothing);
      await tester.tap(find.byKey(const Key('profile_edit_avatar')));
      await settle(tester);
      expect((a.hits('POST', '/me/avatar:upload-url').single.data as Map), {'mime': 'image/png', 'size_bytes': 3});
      expect(blob.calls.single.method, 'PUT');
      expect(a.hits('PUT', '/me/avatar').single.data, {'media_id': 'av1'});
      expect(a.hits('GET', '/me'), hasLength(greaterThanOrEqualTo(2)));
      expect(find.text('Đã cập nhật ảnh đại diện'), findsOneWidget);
      expect(find.byKey(const Key('profile_edit_avatar_image')), findsOneWidget);

      // No phone on the account: "Chưa thêm số điện thoại", never the sample number.
      await _scrollTo(tester, find.byKey(const Key('profile_edit_phone_visible')));
      expect(find.text('Chưa thêm số điện thoại'), findsOneWidget);
      expect(find.text('ha@smash.club'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_edit_phone_visible')));
      await settle(tester);
      expect(settings.patches.single, {'phone_visible_to_club': true});
      expect(find.text('Đang bật: thành viên các CLB của bạn thấy số của bạn.'), findsOneWidget);
      await teardownScreen(tester);
    });
  });

  group('Cài đặt (signed in)', () {
    Reply routes(RequestOptions o, FakeSettings s) => switch (o.path) {
      '/me' => (200, meJson()),
      '/me/settings' => s.handle(o),
      _ => (404, null),
    };

    testWidgets('reads GET /me/settings; toggles / choices are optimistic PATCHes', (tester) async {
      final s = FakeSettings()..value = settingsJson(remind: 60, social: false);
      final a = ScriptedAdapter((o) => routes(o, s));
      await pumpHost(tester, hostScreen(const SettingsScreen(), apiOverrides(a)));
      await settle(tester);

      // Account card from GET /me.
      expect(find.text('Trần Thu Hà'), findsOneWidget);
      expect(find.textContaining('ha@smash.club', findRichText: true), findsOneWidget);
      _noSamples();
      expect(find.text('Đã bật 2/3'), findsOneWidget);
      expect(find.text('1 giờ'), findsOneWidget);

      // Bảng tin → notify.social.
      await tester.tap(find.descendant(of: find.byKey(const Key('settings_noti_social')), matching: find.byType(GestureDetector)).last);
      await settle(tester);
      expect(s.patches.last, {
        'notify': {'social': true},
      });
      expect(find.text('Đã bật 3/3'), findsOneWidget);

      // Buổi & trận = session + match together (BR-02-17).
      await tester.tap(find.byKey(const Key('settings_noti_session')));
      await settle(tester);
      expect(s.patches.last, {
        'notify': {'session': false, 'match': false},
      });

      // Reminder: 4 giờ.
      await tester.tap(find.byKey(const Key('settings_remind')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('settings_opt_240')));
      await settle(tester);
      expect(s.patches.last, {
        'notify': {'remind_before_min': 240},
      });

      // Privacy: Elo only me, invitations nobody, hide from search.
      await _tap(tester, find.byKey(const Key('settings_elo_visibility')));
      await tester.tap(find.byKey(const Key('settings_opt_private')));
      await settle(tester);
      expect(s.patches.last, {'elo_visibility': 'private'});
      await _tap(tester, find.byKey(const Key('settings_invite_policy')));
      await tester.tap(find.byKey(const Key('settings_opt_nobody')));
      await settle(tester);
      expect(s.patches.last, {'invite_policy': 'nobody'});
      expect(find.text('Không ai'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('settings_searchable')));
      expect(s.patches.last, {'searchable': false});

      // No block API yet: "Sắp có", not "0 người".
      expect(find.text('0 người'), findsNothing);
      await _tap(tester, find.byKey(const Key('settings_block_list')));
      expect(find.text('Danh sách chặn sắp có ở bản cập nhật tới'), findsOneWidget);

      // Theme as stored.
      await _scrollTo(tester, find.byKey(const Key('settings_theme')));
      await tester.tap(find.text('Theo hệ thống'));
      await settle(tester);
      expect(s.patches.last, {'theme': 'system'});
      await teardownScreen(tester);
    });

    testWidgets('a refused PATCH rolls the switch back and says so', (tester) async {
      final s = FakeSettings()..fail = true;
      final a = ScriptedAdapter((o) => routes(o, s));
      await pumpHost(tester, hostScreen(const SettingsScreen(), apiOverrides(a)));
      await settle(tester);
      expect(find.text('Đã bật 2/3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings_noti_fund')));
      await tester.pump();
      expect(find.text('Đã bật 1/3'), findsOneWidget, reason: 'optimistic');
      await settle(tester);
      expect(find.text('Đã bật 2/3'), findsOneWidget, reason: 'rolled back');
      expect(find.textContaining('Chưa lưu được'), findsOneWidget);

      // Quiet hours switch → notify.quiet_hours.enabled.
      await tester.tap(find.descendant(of: find.byKey(const Key('settings_quiet')), matching: find.byType(GestureDetector)).last);
      await settle(tester);
      expect(s.patches.last, {
        'notify': {
          'quiet_hours': {'enabled': false},
        },
      });
      await teardownScreen(tester);
    });

    testWidgets('signed out: the CANON preview, nothing is sent', (tester) async {
      final a = ScriptedAdapter((o) => (500, null));
      await pumpHost(tester, hostScreen(const SettingsScreen(), apiOverrides(a, signedIn: false)));
      await settle(tester);
      expect(find.text('Tuấn Kiệt'), findsOneWidget);
      expect(find.textContaining('+84 912 ••• 386', findRichText: true), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings_noti_social')));
      await settle(tester);
      expect(find.text('Đã bật 3/3'), findsOneWidget);
      expect(a.calls, isEmpty);
      await teardownScreen(tester);
    });
  });

  testWidgets('Cá nhân tab: notification switch and language row use the settings provider', (tester) async {
    final s = FakeSettings();
    final a = ScriptedAdapter(
      (o) => switch (o.path) {
        '/me' => (200, meJson()),
        '/me/stats' => (200, statsJson()),
        '/me/rating-events' => (200, page(const [])),
        '/me/clubs' => (200, {'primary_club_id': null, 'total': 0, 'managed': 0, 'joined': 0, 'items': <Object>[]}),
        '/me/club-requests' => (200, {'join_requests': <Object>[], 'invitations': <Object>[]}),
        '/me/settings' => s.handle(o),
        _ => (404, null),
      },
    );
    await pumpHost(tester, hostScreen(const ProfileScreen(), apiOverrides(a)));
    await settle(tester);
    await _scrollTo(tester, find.byKey(const Key('profile_language')));
    expect(find.text('Buổi mới, nhắc phí, kết quả trận'), findsOneWidget);
    expect(find.text('Tiếng Việt'), findsOneWidget);

    // UC-02-05 A1: off at /me turns the three groups off.
    await tester.tap(find.byKey(const Key('profile_noti')));
    await settle(tester);
    expect(s.patches.single, {
      'notify': {'session': false, 'match': false, 'fund': false, 'social': false},
    });
    expect(find.text('Đã tắt · vẫn nhận thông báo bảo mật'), findsOneWidget);
    // No share button: there is no public profile link to copy yet.
    expect(find.byTooltip('Chia sẻ hồ sơ'), findsNothing);
    expect(find.byTooltip('Cài đặt'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('Sửa hồ sơ and Cài đặt fit a 360 px phone', (tester) async {
    final s = FakeSettings();
    final a = ScriptedAdapter(
      (o) => switch (o.path) {
        '/me' => (200, meJson(name: 'Nguyễn Hoàng Phương Thảo', phone: '+84 912 ••• 001')),
        '/me/settings' => s.handle(o),
        '/me/rating-events' => (200, page(const [])),
        _ => (404, null),
      },
    );
    for (final screen in const [ProfileEditScreen(), SettingsScreen()]) {
      await pumpHost(tester, hostScreen(screen, apiOverrides(a)));
      tester.view.physicalSize = const Size(1080, 2340);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await teardownScreen(tester);
    }
  });

  testWidgets('player screen, signed in: block / report say "sắp có" instead of a fake confirmation', (tester) async {
    final a = ScriptedAdapter(
      (o) => switch (o.path) {
        '/me' => (200, meJson()),
        '/me/sessions' => (200, <Object>[]),
        '/players/u-long' => (200, playerJson()),
        '/players/u-long/head-to-head' => (200, h2hJson()),
        '/players/u-long/matches' => (200, page(const [])),
        '/players/u-long/rating-events' => (200, page(const [])),
        _ => (404, null),
      },
    );
    await pumpHost(tester, hostScreen(const PlayerScreen(id: 'u-long'), apiOverrides(a)));
    await settle(tester);
    await _scrollTo(tester, find.text('Báo cáo hoặc chặn người chơi này'));
    await tester.tap(find.text('Báo cáo hoặc chặn người chơi này'));
    await settle(tester);
    expect(find.text('Sắp có'), findsNWidgets(2));
    expect(find.text('Sao chép liên kết hồ sơ'), findsNothing);
    final before = a.calls.length;
    await tester.tap(find.text('Chặn'));
    await settle(tester);
    expect(find.text('Chặn Hoàng Long?'), findsNothing);
    expect(find.text('Chặn và báo cáo sắp có ở bản cập nhật tới. Cần gấp, hãy báo ban quản trị CLB.'), findsOneWidget);
    expect(a.calls.length, before);
    await teardownScreen(tester);
  });
}
