// F09 Bảng tin: DTO parsing, on-device photo rules, repository calls against a scripted API (feed, posts with
// Idempotency-Key, reactions, reports, the media upload pipeline), and the screens: feed (pinned first, filter, empty,
// FEED_FORBIDDEN, load more), optimistic reactions with rollback, the report sheet, composer validation + photo upload,
// post detail comments.
import 'dart:async';

import 'package:badminton_hub/features/club/data/feed_api.dart';
import 'package:badminton_hub/features/club/data/feed_models.dart';
import 'package:badminton_hub/features/club/data/feed_picker.dart';
import 'package:badminton_hub/features/club/data/feed_providers.dart';
import 'package:badminton_hub/features/club/domain/feed_media_rules.dart';
import 'package:badminton_hub/features/club/presentation/feed_reports_screen.dart';
import 'package:badminton_hub/features/club/presentation/feed_screen.dart';
import 'package:badminton_hub/features/club/presentation/post_create_screen.dart';
import 'package:badminton_hub/features/club/presentation/post_detail_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'club_test_utils.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String();

Map<String, dynamic> authorJson({String id = 'u-mh', String name = 'Minh Hoàng', String role = 'chairman', String? tier = 'Bạch Kim II'}) => {
  'id': id,
  'display_name': name,
  'avatar_key': null,
  'role': role,
  'role_label': role == 'chairman' ? 'Chủ nhiệm' : 'Thành viên',
  'rating': 1612,
  'tier': tier,
  'deleted': false,
};

Map<String, dynamic> canJson({bool mine = false, bool moderator = false}) => {
  'edit': mine,
  'delete': mine || moderator,
  'pin': moderator,
  'hide': moderator,
  'comment': true,
  'react': true,
  'report': !mine,
};

Map<String, dynamic> postJson({
  String id = 'p1',
  String type = 'moment',
  String? body = 'Pha smash khép lại game 3 tối qua',
  bool pinned = false,
  String status = 'published',
  Map<String, dynamic>? author,
  int reactions = 24,
  Map<String, int> counts = const {'like': 12, 'fire': 7, 'shuttle': 4, 'haha': 1},
  String? mine,
  int comments = 6,
  bool withMatch = false,
  List<Map<String, dynamic>> media = const [],
  Map<String, dynamic>? can,
  DateTime? edited,
}) => {
  'id': id,
  'club_id': clubId,
  'club_name': 'CLB Cầu Lông Hà Đông',
  'type': type,
  'body': body,
  'status': status,
  'visibility': 'club',
  'allow_comments': true,
  'pinned': pinned,
  'pinned_until': null,
  'created_at': _iso(DateTime.now().subtract(const Duration(minutes: 45))),
  'edited_at': edited == null ? null : _iso(edited),
  'author': author ?? authorJson(id: 'u-bp', name: 'Bích Phương', role: 'pro_committee', tier: 'Vàng I'),
  'media': media,
  'processing': false,
  'media_failed': false,
  'match': withMatch
      ? {
          'id': 'm1',
          'event_type': 'MD',
          'status': 'confirmed',
          'team_a': [
            {'id': 'u-me', 'display_name': 'Tuấn Kiệt'},
            {'id': 'u-mq', 'display_name': 'Minh Quân'},
          ],
          'team_b': [
            {'id': 'u-vd', 'display_name': 'Văn Đức'},
            {'id': 'u-hn', 'display_name': 'Hải Nam'},
          ],
          'winner_team': 'A',
          'score': '2–1',
          'games': ['21–18', '19–21', '21–15'],
          'author_delta': 18,
          'played_at': _iso(DateTime(2026, 11, 18, 21)),
          'venue_name': 'Thần Sơn',
        }
      : null,
  'venue': null,
  'session': null,
  'tagged': [
    {'id': 'u-me', 'display_name': 'Tuấn Kiệt', 'is_member': true},
  ],
  'reaction_count': reactions,
  'reactions': counts,
  'my_reaction': mine,
  'comment_count': comments,
  'hidden_reason': null,
  'can': can ?? canJson(),
};

Map<String, dynamic> commentJson({
  String id = 'c1',
  String? body = 'Cảm ơn chị quay lại!',
  String? parentId,
  bool deleted = false,
  List<Map<String, dynamic>> replies = const [],
  int more = 0,
}) => {
  'id': id,
  'post_id': 'p1',
  'parent_id': parentId,
  'author': authorJson(id: 'u-me', name: 'Tuấn Kiệt', role: 'member', tier: 'Vàng II'),
  'is_post_author': false,
  'body': deleted ? null : body,
  'deleted': deleted,
  'hidden': false,
  'edited': false,
  'reaction_count': 5,
  'my_reaction': null,
  'reply_count': replies.length + more,
  'replies': replies,
  'more_replies': more,
  'created_at': _iso(DateTime.now().subtract(const Duration(minutes: 35))),
  'can': {'edit': true, 'delete': true, 'hide': false, 'report': false, 'reply': true},
};

Map<String, dynamic> mediaJson({String id = 'md1', String status = 'ready'}) => {
  'id': id,
  'kind': 'image',
  'purpose': 'post',
  'status': status,
  'mime': 'image/jpeg',
  'size_bytes': 2048,
  'width': 1080,
  'height': 1080,
  'url': null,
  'small_url': null,
  'created_at': _iso(DateTime.now()),
};

Map<String, dynamic> feedClubJson() =>
    clubJson(permissions: const ['feed.view', 'feed.post', 'feed.announce', 'feed.react', 'feed.comment', 'feed.pin', 'feed.moderate', 'report.create']);

/// Feed API: club + first page (+ [more] for the cursor `c2`), everything else 404.
ScriptedAdapter feedApi({
  List<Map<String, dynamic>>? items,
  String? next,
  List<Map<String, dynamic>> more = const [],
  FutureOr<Reply?> Function(RequestOptions o)? extra,
}) => ScriptedAdapter((o) async {
  final p = '${o.method} ${o.path}';
  final x = extra == null ? null : await extra(o);
  if (x != null) return x;
  if (p == 'GET /clubs/$clubId') return (200, feedClubJson());
  if (p == 'GET /clubs/$clubId/feed') {
    if (o.queryParameters['cursor'] == 'c2') return (200, {'items': more, 'next_cursor': null});
    return (
      200,
      {
        'items':
            items ??
            [
              postJson(
                id: 'p0',
                type: 'announcement',
                pinned: true,
                body: 'Giải nội bộ tháng 12',
                author: authorJson(),
                reactions: 18,
                counts: const {'like': 18},
              ),
              postJson(withMatch: true),
            ],
        'next_cursor': next,
      },
    );
  }
  return err(404, 'NOT_FOUND', 'x');
});

List<Override> _over(ScriptedAdapter a, {ScriptedAdapter? blob, ImagePick? picker}) => [
  ...signedIn(a).cast<Override>(),
  if (blob != null) blobDioProvider.overrideWithValue(Dio()..httpClientAdapter = blob),
  if (picker != null) feedImagePickerProvider.overrideWithValue(picker),
];

Future<void> _pump(WidgetTester t, Widget screen, List<Override> overrides, {double height = 6000}) async {
  phone(t, height: height);
  await t.pumpWidget(host(screen, overrides));
  await settle(t);
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('models', () {
    test('PostOut parses author, match, tags, reactions, can', () {
      final p = PostDto.fromJson(postJson(withMatch: true, mine: 'fire', edited: DateTime(2026, 11, 19)));
      expect(p.type, FeedType.moment);
      expect(p.author.displayName, 'Bích Phương');
      expect(p.author.tier, 'Vàng I');
      expect(p.match!.scoreParts, ('2', '1'));
      expect(p.match!.games, hasLength(3));
      expect(p.match!.authorDelta, 18);
      expect(p.tagged.single.isMember, isTrue);
      expect(p.reactions.count, 24);
      expect(p.reactions.counts[ReactionKind.fire], 7);
      expect(p.reactions.mine, ReactionKind.fire);
      expect(p.reactions.mix.first, ReactionKind.like);
      expect(p.can.report, isTrue);
      expect(p.can.edit, isFalse);
      expect(p.editedAt, isNotNull);
      expect(FeedType.parse('find_partner'), FeedType.findPartner);
    });

    test('reaction toggle: add 🔥 = 25 (fire 8), switch to 😂 keeps 25, remove = 24 (F09 KB1/KB2)', () {
      final s0 = PostDto.fromJson(postJson()).reactions;
      final s1 = s0.toggled(ReactionKind.fire);
      expect((s1.count, s1.counts[ReactionKind.fire], s1.mine), (25, 8, ReactionKind.fire));
      final s2 = s1.toggled(ReactionKind.haha);
      expect((s2.count, s2.counts[ReactionKind.fire], s2.counts[ReactionKind.haha]), (25, 7, 2));
      final s3 = s2.toggled(null);
      expect((s3.count, s3.mine), (24, null));
      expect(effectiveReaction(s1, s0).count, 25, reason: 'newer override wins');
      expect(effectiveReaction(s0, PostDto.fromJson(postJson(reactions: 30)).reactions).count, 30, reason: 'a later fetch wins');
    });

    test('comments: deleted root keeps its replies, more_replies; media; report row', () {
      final c = CommentDto.fromJson(
        commentJson(
          deleted: true,
          replies: [commentJson(id: 'r1', parentId: 'c1')],
          more: 3,
        ),
      );
      expect(c.body, isNull);
      expect(c.deleted, isTrue);
      expect(c.replies.single.parentId, 'c1');
      expect(c.moreReplies, 3);
      expect(c.can.reply, isTrue);
      final m = MediaDto.fromJson({...mediaJson(status: 'processing'), 'small_url': 'http://x/s.webp'});
      expect((m.ready, m.displayUrl, m.isVideo), (false, 'http://x/s.webp', false));
      final r = ReportDto.fromJson({
        'id': 'r1',
        'club_id': clubId,
        'target': {'type': 'post', 'id': 'p1', 'excerpt': 'Bán vợt giá rẻ', 'report_count': 3, 'auto_hidden': true},
        'reason': 'spam',
        'note': null,
        'status': 'open',
        'resolution': null,
        'created_at': _iso(DateTime.now()),
        'handled_at': null,
      });
      expect((r.targetId, r.reportCount, r.autoHidden, r.reason), ('p1', 3, true, 'spam'));
    });

    test('photo rules: ≤ 10 photos, ≤ 10 MB, JPEG / PNG / HEIC / WebP (MIME from the extension when missing)', () {
      final small = List<int>.filled(10, 1);
      final r = checkPicks([
        RawPick(name: 'a.JPG', bytes: small),
        RawPick(name: 'b.heic', bytes: small),
        RawPick(name: 'c.gif', bytes: small, mime: 'image/gif'),
        RawPick(name: 'd.png', bytes: List<int>.filled(feedMaxImageBytes + 1, 0)),
        RawPick(name: 'e.webp', bytes: small),
      ], alreadyPicked: 8);
      expect([for (final p in r.ok) p.mime], ['image/jpeg', 'image/heic']);
      expect(r.rejected, [('c.gif', PickRejection.badType), ('d.png', PickRejection.tooBig), ('e.webp', PickRejection.tooMany)]);
    });
  });

  group('repository', () {
    test('feed query, create with Idempotency-Key, reactions put / delete, report', () async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /clubs/$clubId/feed') {
          return (
            200,
            {
              'items': [postJson()],
              'next_cursor': 'c2',
            },
          );
        }
        if (p == 'POST /clubs/$clubId/posts') return (201, postJson(id: 'p9'));
        if (o.path == '/reactions') {
          return (
            200,
            {
              'target_type': 'post',
              'target_id': 'p1',
              'my_reaction': o.method == 'PUT' ? 'fire' : null,
              'reaction_count': o.method == 'PUT' ? 25 : 24,
              'reactions': {'fire': 8},
            },
          );
        }
        if (p == 'POST /reports') return (201, <String, dynamic>{'id': 'r1'});
        return err(404, 'NOT_FOUND', 'x');
      });
      final c = ProviderContainer(overrides: _over(a));
      addTearDown(c.dispose);
      final repo = c.read(feedRepositoryProvider);
      final page = await repo.feed(clubId, type: FeedType.qa, cursor: 'abc');
      expect(page.nextCursor, 'c2');
      final q = a.to('GET', '/clubs/$clubId/feed').single.queryParameters;
      expect((q['type'], q['cursor'], q['limit']), ('qa', 'abc', 20));

      await repo.createPost(
        clubId,
        const PostCreateInput(type: FeedType.findPartner, body: 'Thiếu 1 người', mediaIds: ['md1'], taggedUserIds: ['u-mq'], isPublic: true),
        idempotencyKey: 'k-1',
      );
      final post = a.to('POST', '/clubs/$clubId/posts').single;
      expect(post.headers['Idempotency-Key'], 'k-1');
      final body = post.data as Map;
      expect(body['type'], 'find_partner');
      expect(body['visibility'], 'public');
      expect(body['media_ids'], ['md1']);
      expect(body['tagged_user_ids'], ['u-mq']);
      expect(body.containsKey('match_id'), isFalse);

      final on = await repo.react('post', 'p1', ReactionKind.fire);
      expect((on.mine, on.count), (ReactionKind.fire, 25));
      expect((a.to('PUT', '/reactions').single.data as Map)['kind'], 'fire');
      final off = await repo.react('post', 'p1', null);
      expect(off.mine, isNull);
      expect(a.to('DELETE', '/reactions').single.queryParameters, {'target_type': 'post', 'target_id': 'p1'});

      await repo.report('comment', 'c1', ReportReason.harassment, note: 'xúc phạm');
      expect(a.to('POST', '/reports').single.data, {'target_type': 'comment', 'target_id': 'c1', 'reason': 'harassment', 'note': 'xúc phạm'});
    });

    test('photo upload: POST /media/uploads → PUT bytes to the signed URL (plain client) → complete', () async {
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'POST /media/uploads') {
          return (
            201,
            {
              'media': mediaJson(status: 'uploading'),
              'upload': {
                'method': 'PUT',
                'url': 'http://t/api/v1/media/blob/uploads/md1.jpg?e=1&s=abc',
                'headers': {'Content-Type': 'image/jpeg'},
                'expires_at': _iso(DateTime.now().add(const Duration(minutes: 15))),
                'parts': <Object>[],
              },
            },
          );
        }
        if (p == 'POST /media/uploads/md1/complete') return (200, mediaJson(status: 'processing'));
        return err(404, 'NOT_FOUND', 'x');
      });
      final blob = ScriptedAdapter((o) => (200, null));
      final c = ProviderContainer(overrides: _over(a, blob: blob));
      addTearDown(c.dispose);
      final m = await c
          .read(feedActionsProvider)
          .uploadImage(
            const PickedImage(name: 'a.jpg', mime: 'image/jpeg', bytes: [1, 2, 3]),
            clubId: clubId,
          );
      expect(m.status, MediaStatus.processing);
      final create = a.to('POST', '/media/uploads').single.data as Map;
      expect(create, {'kind': 'image', 'mime': 'image/jpeg', 'size_bytes': 3, 'purpose': 'post', 'club_id': clubId});
      final put = blob.calls.single;
      expect(put.method, 'PUT');
      expect(put.uri.toString(), 'http://t/api/v1/media/blob/uploads/md1.jpg?e=1&s=abc');
      expect(put.headers['Content-Type'] ?? put.contentType, 'image/jpeg');
      expect(put.headers.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')));
      expect(a.to('POST', '/media/uploads/md1/complete'), hasLength(1));
    });

    test('public avatar URL = API origin + /media/public/{key}', () {
      final c = ProviderContainer(overrides: _over(ScriptedAdapter((o) => (200, null))));
      addTearDown(c.dispose);
      expect(c.read(feedAvatarUrlProvider('avatars/u1/m.webp')), 'http://t/api/v1/media/public/avatars/u1/m.webp');
      expect(c.read(feedAvatarUrlProvider(null)), isNull);
    });
  });

  group('Bảng tin', () {
    testWidgets('pinned first, author chips, match card; filter → type=qa → empty state with "Viết bài đầu tiên"', (t) async {
      final a = feedApi(
        extra: (o) => o.path == '/clubs/$clubId/feed' && o.queryParameters['type'] == 'qa' ? (200, {'items': <Object>[], 'next_cursor': null}) : null,
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      expect(find.text('Bài ghim · Thông báo'), findsOneWidget);
      expect(find.text('Giải nội bộ tháng 12'), findsOneWidget);
      expect(find.text('Bích Phương'), findsOneWidget);
      expect(find.text('Chủ nhiệm'), findsOneWidget);
      expect(find.byKey(const Key('feed_match_m1')), findsOneWidget);
      expect(find.text('+18 Elo'), findsOneWidget);
      expect(find.text('@Tuấn Kiệt'), findsWidgets);
      final pinnedY = t.getTopLeft(find.byKey(const Key('feed_post_p0'))).dy;
      expect(pinnedY, lessThan(t.getTopLeft(find.byKey(const Key('feed_post_p1'))).dy));
      expect(find.text('Bạn đã xem hết bài trong tuần'), findsOneWidget);
      // No prototype content.
      expect(find.text('Story 24h'), findsOneWidget);
      expect(find.text('Hồng Đào'), findsNothing);

      await t.drag(find.byKey(const Key('feed_filters')), const Offset(-600, 0));
      await settle(t, 400);
      await t.tap(find.byKey(const Key('feed_filter_qa')));
      await settle(t);
      expect(a.to('GET', '/clubs/$clubId/feed').map((o) => o.queryParameters['type']), containsAll(['all', 'qa']));
      expect(find.text('Chưa có bài ở mục này'), findsOneWidget);
      await t.tap(find.byKey(const Key('feed_write_first')));
      await settle(t);
      expect(find.text('ROUTE /clubs/$clubId/posts/new'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('next_cursor → "Xem bài cũ hơn" loads the next page', (t) async {
      final a = feedApi(
        items: [postJson(id: 'p1')],
        next: 'c2',
        more: [postJson(id: 'p2', body: 'Bài cũ hơn nè')],
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      expect(find.text('Bài cũ hơn nè'), findsNothing);
      await t.tap(find.byKey(const Key('feed_load_more')));
      await settle(t);
      expect(find.text('Bài cũ hơn nè'), findsOneWidget);
      expect(find.byKey(const Key('feed_load_more')), findsNothing);
      await unmount(t);
    });

    testWidgets('403 FEED_FORBIDDEN → members-only state, no composer / FAB', (t) async {
      final a = feedApi(extra: (o) => o.path == '/clubs/$clubId/feed' ? err(403, 'FEED_FORBIDDEN', 'x') : null);
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      expect(find.byKey(const Key('feed_forbidden')), findsOneWidget);
      expect(find.text('Viết bài'), findsNothing);
      await unmount(t);
    });

    testWidgets('reaction tap = 👍 at once (optimistic), server 429 → rolled back with the message', (t) async {
      final gate = Completer<Reply>();
      final a = feedApi(
        items: [postJson(id: 'p1')],
        extra: (o) => o.path == '/reactions' ? gate.future : null,
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      Finder total() => find.descendant(of: find.byKey(const Key('feed_react_sum_p1')), matching: find.text('24'));
      Finder bumped() => find.descendant(of: find.byKey(const Key('feed_react_sum_p1')), matching: find.text('25'));
      expect(total(), findsOneWidget);
      await t.tap(find.byKey(const Key('feed_react_p1')));
      await t.pump(const Duration(milliseconds: 400));
      expect(bumped(), findsOneWidget);
      expect((a.to('PUT', '/reactions').single.data as Map)['kind'], 'like');
      gate.complete(err(429, 'RATE_LIMITED', 'Quá nhanh'));
      await settle(t);
      expect(total(), findsOneWidget);
      expect(find.text('Bạn thao tác hơi nhanh. Thử lại sau ít phút.'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('reaction: tapping the current kind again → DELETE /reactions', (t) async {
      final a = feedApi(
        items: [
          postJson(id: 'p1', mine: 'like', reactions: 25, counts: const {'like': 13}),
        ],
        extra: (o) => o.path == '/reactions'
            ? (
                200,
                {
                  'target_type': 'post',
                  'target_id': 'p1',
                  'my_reaction': null,
                  'reaction_count': 24,
                  'reactions': {'like': 12},
                },
              )
            : null,
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      await t.tap(find.byKey(const Key('feed_react_p1')));
      await settle(t);
      expect(a.to('DELETE', '/reactions'), hasLength(1));
      expect(find.descendant(of: find.byKey(const Key('feed_react_sum_p1')), matching: find.text('24')), findsOneWidget);
      await unmount(t);
    });

    testWidgets('report sheet: reason + note → POST /reports; 409 REPORT_DUPLICATE explained in the sheet', (t) async {
      var dup = false;
      final a = feedApi(
        items: [postJson(id: 'p1')],
        extra: (o) {
          if (o.path != '/reports') return null;
          if (dup) return err(409, 'REPORT_DUPLICATE', 'dup');
          dup = true;
          return (201, <String, dynamic>{'id': 'r1'});
        },
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      Future<void> report() async {
        await t.tap(find.descendant(of: find.byKey(const Key('feed_post_p1')), matching: find.byKey(const Key('feed_more'))));
        await settle(t, 600);
        await t.tap(find.byKey(const Key('feed_menu_report')));
        await settle(t, 600);
        await t.tap(find.byKey(const Key('feed_reason_spam')));
        await t.enterText(find.byKey(const Key('feed_report_note')), 'Quảng cáo vợt');
        await t.pump();
        await t.tap(find.byKey(const Key('feed_report_submit')));
        await settle(t, 800);
      }

      await report();
      expect(a.to('POST', '/reports').single.data, {'target_type': 'post', 'target_id': 'p1', 'reason': 'spam', 'note': 'Quảng cáo vợt'});
      expect(find.text('Đã gửi báo cáo. Cảm ơn bạn!'), findsOneWidget);
      await settle(t, 3000);
      await report();
      expect(find.byKey(const Key('feed_report_error')), findsOneWidget);
      expect(find.text('Bạn đã báo cáo nội dung này rồi'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('moderator menu: pin → POST /posts/{id}/pin; PIN_LIMIT_REACHED → message', (t) async {
      final a = feedApi(
        items: [postJson(id: 'p1', can: canJson(moderator: true))],
        extra: (o) => o.path == '/posts/p1/pin' ? err(409, 'PIN_LIMIT_REACHED', 'x') : null,
      );
      await _pump(t, const FeedScreen(id: clubId), _over(a));
      await t.tap(find.descendant(of: find.byKey(const Key('feed_post_p1')), matching: find.byKey(const Key('feed_more'))));
      await settle(t, 600);
      expect(find.byKey(const Key('feed_menu_hide')), findsOneWidget);
      expect(find.byKey(const Key('feed_menu_edit')), findsNothing);
      await t.tap(find.byKey(const Key('feed_menu_pin')));
      await settle(t, 800);
      expect(a.to('POST', '/posts/p1/pin'), hasLength(1));
      expect(find.text('Đã có 3 bài ghim. Bỏ ghim bài cũ nhất trước nhé.'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('fits 390 × 844 without overflow', (t) async {
      t.view.physicalSize = const Size(1170, 2532);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final long = 'Tối nay còn đúng 1 slot! Ai trong khoảng Elo 1.250 – 1.650 vào gánh cùng anh em nhé. ' * 4;
      final a = feedApi(
        items: [
          postJson(
            id: 'p1',
            body: long,
            withMatch: true,
            author: authorJson(name: 'Nguyễn Thị Phương Thảo Nguyên', role: 'pro_committee'),
          ),
        ],
      );
      await t.pumpWidget(host(const FeedScreen(id: clubId), _over(a)));
      await settle(t);
      expect(t.takeException(), isNull);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await settle(t, 400);
      expect(t.takeException(), isNull);
      await unmount(t);
    });
  });

  group('Tạo bài viết', () {
    testWidgets('empty body and no photo → no POST, explained; body → POST with Idempotency-Key → back to the feed', (t) async {
      final a = feedApi(extra: (o) => o.path == '/clubs/$clubId/posts' ? (201, postJson(id: 'p9')) : null);
      await _pump(t, const PostCreateScreen(id: clubId), _over(a));
      expect(find.byKey(const Key('composer_type_announcement')), findsOneWidget);
      await t.tap(find.byKey(const Key('composer_publish')));
      await settle(t, 600);
      expect(a.to('POST', '/clubs/$clubId/posts'), isEmpty);
      expect(find.text('Viết vài dòng hoặc thêm ảnh trước khi đăng nhé'), findsOneWidget);

      await t.enterText(find.byKey(const Key('composer_body')), 'Thiếu 1 người tối nay');
      await t.tap(find.byKey(const Key('composer_type_find_partner')));
      await t.pump();
      await t.tap(find.byKey(const Key('composer_publish')));
      await settle(t);
      final post = a.to('POST', '/clubs/$clubId/posts').single;
      expect(post.headers['Idempotency-Key'], isNotEmpty);
      final body = post.data as Map;
      expect((body['type'], body['body'], body['visibility'], body['notify_members']), ('find_partner', 'Thiếu 1 người tối nay', 'club', false));
      expect(find.text('ROUTE /clubs/$clubId/feed'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('photos: too big rejected on device; upload with progress; "Đăng" waits, then sends media_ids', (t) async {
      final gate = Completer<Reply>();
      final a = feedApi(
        extra: (o) {
          final p = '${o.method} ${o.path}';
          if (p == 'POST /media/uploads') {
            return (
              201,
              {
                'media': mediaJson(status: 'uploading'),
                'upload': {
                  'method': 'PUT',
                  'url': 'http://t/api/v1/media/blob/uploads/md1.jpg?e=1&s=abc',
                  'headers': {'Content-Type': 'image/jpeg'},
                  'expires_at': _iso(DateTime.now()),
                },
              },
            );
          }
          if (p == 'POST /media/uploads/md1/complete') return gate.future;
          if (p == 'POST /clubs/$clubId/posts') return (201, postJson(id: 'p9'));
          return null;
        },
      );
      final blob = ScriptedAdapter((o) => (200, null));
      Future<List<RawPick>> picker({required int limit}) async => [
        const RawPick(name: 'smash.jpg', mime: 'image/jpeg', bytes: [1, 2, 3]),
        RawPick(name: 'huge.png', mime: 'image/png', bytes: List<int>.filled(feedMaxImageBytes + 1, 0)),
      ];
      await _pump(t, const PostCreateScreen(id: clubId), _over(a, blob: blob, picker: picker));
      await t.tap(find.byKey(const Key('composer_pick_photos')));
      await settle(t, 600);
      expect(find.text('huge.png lớn hơn 10 MB nên không thêm được'), findsOneWidget);
      expect(find.byKey(const Key('composer_photo_0')), findsOneWidget);
      expect(find.byKey(const Key('composer_photo_1')), findsNothing);
      expect(find.text('1/10 ảnh'), findsOneWidget);
      // Still uploading (complete not answered): the button waits.
      expect(find.text('Đang tải 0/1 ảnh…'), findsOneWidget);
      await t.tap(find.byKey(const Key('composer_publish')));
      await settle(t, 300);
      expect(a.to('POST', '/clubs/$clubId/posts'), isEmpty);
      expect(blob.calls.single.method, 'PUT');
      gate.complete((200, mediaJson(status: 'processing')));
      await settle(t, 600);
      await t.tap(find.byKey(const Key('composer_publish')));
      await settle(t);
      final body = a.to('POST', '/clubs/$clubId/posts').single.data as Map;
      expect(body['media_ids'], ['md1']);
      expect(body.containsKey('body'), isFalse);
      await unmount(t);
    });

    testWidgets('server rejection (CONTENT_BLOCKED) keeps the form and shows the Vietnamese message', (t) async {
      final a = feedApi(extra: (o) => o.path == '/clubs/$clubId/posts' ? err(422, 'CONTENT_BLOCKED', 'blocked') : null);
      await _pump(t, const PostCreateScreen(id: clubId), _over(a));
      await t.enterText(find.byKey(const Key('composer_body')), 'abc');
      await t.tap(find.byKey(const Key('composer_publish')));
      await settle(t);
      expect(find.text('Nội dung vi phạm quy tắc cộng đồng. Hãy sửa lại rồi đăng.'), findsOneWidget);
      expect(find.text('abc'), findsOneWidget);
      await unmount(t);
    });
  });

  group('Bài viết', () {
    ScriptedAdapter detailApi({void Function(RequestOptions o)? onPost}) => ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /posts/p1') return (200, postJson(withMatch: true, can: canJson(mine: true)));
      if (p == 'GET /posts/p1/comments') {
        return (
          200,
          {
            'items': [
              commentJson(
                deleted: true,
                replies: [commentJson(id: 'r1', parentId: 'c1', body: 'Quay chậm mới thấy')],
                more: 2,
              ),
              commentJson(id: 'c2', body: 'Đứng ngay đường cầu mà không kịp giơ vợt'),
            ],
            'next_cursor': null,
            'total': 6,
          },
        );
      }
      if (p == 'GET /comments/c1/replies') {
        return (
          200,
          {
            'items': [
              commentJson(id: 'r1', parentId: 'c1', body: 'Quay chậm mới thấy'),
              commentJson(id: 'r2', parentId: 'c1', body: 'Giữ phong độ nha'),
              commentJson(id: 'r3', parentId: 'c1', body: 'Chuẩn'),
            ],
            'next_cursor': null,
            'total': 6,
          },
        );
      }
      if (p == 'POST /posts/p1/comments') {
        onPost?.call(o);
        return (201, commentJson(id: 'c9', body: (o.data as Map)['body'] as String));
      }
      return err(404, 'NOT_FOUND', 'x');
    });

    testWidgets('comments: deleted root keeps replies, "Xem thêm 2 trả lời", reply → POST with parent_id', (t) async {
      final a = detailApi();
      await _pump(t, const PostDetailScreen(id: 'p1'), _over(a));
      expect(find.text('Bình luận đã bị xoá'), findsOneWidget);
      expect(find.text('Quay chậm mới thấy'), findsOneWidget);
      expect(find.byKey(const Key('feed_match_hero_m1')), findsOneWidget);
      expect(find.text('CLB CẦU LÔNG HÀ ĐÔNG'.toUpperCase()), findsNothing);
      await t.tap(find.byKey(const Key('feed_more_replies_c1')));
      await settle(t, 600);
      expect(find.text('Giữ phong độ nha'), findsOneWidget);

      await t.tap(find.byKey(const Key('feed_comment_reply_c2')));
      await t.pump();
      expect(find.textContaining('Đang trả lời', findRichText: true), findsOneWidget);
      await t.enterText(find.byKey(const Key('post_comment_input')), 'Lần sau gỡ lại');
      await t.pump();
      await t.tap(find.byKey(const Key('post_comment_send')));
      await settle(t);
      expect(a.to('POST', '/posts/p1/comments').single.data, {'body': 'Lần sau gỡ lại', 'parent_id': 'c2'});
      await unmount(t);
    });

    testWidgets('reaction tiles: 🔥 → PUT kind=fire and the total bumps at once', (t) async {
      final gate = Completer<Reply>();
      final a = detailApi();
      final base = a.handler;
      a.handler = (o) => o.path == '/reactions' ? gate.future : base(o);
      await _pump(t, const PostDetailScreen(id: 'p1'), _over(a));
      expect(find.descendant(of: find.byKey(const Key('post_react_fire')), matching: find.text('7')), findsOneWidget);
      await t.tap(find.byKey(const Key('post_react_fire')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.descendant(of: find.byKey(const Key('post_react_fire')), matching: find.text('8')), findsOneWidget);
      gate.complete((
        200,
        {
          'target_type': 'post',
          'target_id': 'p1',
          'my_reaction': 'fire',
          'reaction_count': 25,
          'reactions': {'like': 12, 'fire': 8, 'shuttle': 4, 'haha': 1},
        },
      ));
      await settle(t);
      expect(find.descendant(of: find.byKey(const Key('post_react_fire')), matching: find.text('8')), findsOneWidget);
      expect((a.to('PUT', '/reactions').single.data as Map)['kind'], 'fire');
      await unmount(t);
    });

    testWidgets('author menu: delete → confirm → DELETE /posts/{id} → back', (t) async {
      final a = detailApi();
      a.handler = (o) => o.method == 'DELETE' && o.path == '/posts/p1' ? (204, null) : detailApi().handler(o);
      await _pump(t, const PostDetailScreen(id: 'p1'), _over(a));
      await t.tap(find.byKey(const Key('feed_more')));
      await settle(t, 600);
      await t.tap(find.byKey(const Key('feed_menu_delete')));
      await settle(t, 600);
      await t.tap(find.byKey(const Key('feed_delete_confirm')));
      await settle(t);
      expect(a.to('DELETE', '/posts/p1'), hasLength(1));
      expect(find.text('ROUTE /clubs/$clubId/feed'), findsOneWidget);
      await unmount(t);
    });

    testWidgets('POST_NOT_FOUND → "Bài viết không còn nữa"', (t) async {
      final a = ScriptedAdapter((o) => err(404, 'POST_NOT_FOUND', 'x'));
      await _pump(t, const PostDetailScreen(id: 'p1'), _over(a));
      expect(find.byKey(const Key('post_not_found')), findsOneWidget);
      await unmount(t);
    });
  });

  testWidgets('report queue: "Ẩn" → POST /reports/{id}/resolve {action: hide}', (t) async {
    final a = ScriptedAdapter((o) {
      final p = '${o.method} ${o.path}';
      if (p == 'GET /clubs/$clubId') return (200, feedClubJson());
      if (p == 'GET /clubs/$clubId/reports') {
        return (
          200,
          {
            'items': [
              {
                'id': 'r1',
                'club_id': clubId,
                'target': {
                  'type': 'post',
                  'id': 'p1',
                  'author': authorJson(id: 'u-x', name: 'Người Lạ', role: 'member'),
                  'excerpt': 'Bán vợt giá rẻ',
                  'report_count': 3,
                  'auto_hidden': true,
                },
                'reason': 'spam',
                'note': null,
                'status': 'open',
                'resolution': null,
                'created_at': _iso(DateTime.now()),
                'handled_at': null,
              },
            ],
            'next_cursor': null,
          },
        );
      }
      if (p == 'POST /reports/r1/resolve') return (200, <String, dynamic>{});
      return err(404, 'NOT_FOUND', 'x');
    });
    await _pump(t, const FeedReportsScreen(id: clubId), _over(a));
    expect(find.text('Bán vợt giá rẻ'), findsOneWidget);
    expect(find.text('3 người báo cáo'), findsOneWidget);
    await t.tap(find.byKey(const Key('report_hide_r1')));
    await settle(t);
    expect(a.to('POST', '/reports/r1/resolve').single.data, {'action': 'hide'});
    await unmount(t);
  });
}
