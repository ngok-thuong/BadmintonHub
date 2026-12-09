// Riverpod state for F09 Bảng tin. Screens never call the repository directly (CLAUDE.md): reads go through these
// providers, writes through [FeedActions], which refreshes every affected view. Reactions are optimistic: the new
// state lands in [reactionOverridesProvider] at once and rolls back when the server says no.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart' show VenueSummary;
import '../../auth/data/auth_providers.dart' show authControllerProvider;
import '../../explore/data/venue_api.dart' show venueOriginProvider, venueRepositoryProvider;
import '../../profile/data/player_api.dart' show playerRepositoryProvider;
import '../../profile/data/player_models.dart' show MatchHistory;
import 'club_providers.dart' show noRetry;
import 'feed_api.dart';
import 'feed_models.dart';

/// Signed-in user id (to tell "my" posts / comments apart).
final feedMeIdProvider = Provider<String?>((ref) => ref.watch(authControllerProvider.select((s) => s.user?.id)));

/// One page of a club feed, keyed (clubId, type filter or null = all, cursor or null = first page).
final clubFeedProvider = FutureProvider.autoDispose.family<FeedPageDto, (String, FeedType?, String?)>((ref, key) async {
  return ref.watch(feedRepositoryProvider).feed(key.$1, type: key.$2, cursor: key.$3);
}, retry: noRetry);

final postProvider = FutureProvider.autoDispose.family<PostDto, String>((ref, id) async {
  return ref.watch(feedRepositoryProvider).post(id);
}, retry: noRetry);

/// Root comments, keyed (postId, `top` | `new`, cursor).
final postCommentsProvider = FutureProvider.autoDispose.family<CommentPageDto, (String, String, String?)>((ref, key) async {
  return ref.watch(feedRepositoryProvider).comments(key.$1, sort: key.$2, cursor: key.$3);
}, retry: noRetry);

/// Remaining replies of a root comment, keyed (commentId, cursor).
final commentRepliesProvider = FutureProvider.autoDispose.family<CommentPageDto, (String, String?)>((ref, key) async {
  return ref.watch(feedRepositoryProvider).replies(key.$1, cursor: key.$2);
}, retry: noRetry);

/// Chairman report queue (`feed.moderate`), keyed (clubId, status).
final clubReportsProvider = FutureProvider.autoDispose.family<ReportPageDto, (String, String)>((ref, key) async {
  return ref.watch(feedRepositoryProvider).reportQueue(key.$1, status: key.$2);
}, retry: noRetry);

/// "Gắn trận": my confirmed matches, newest first (GET /me/matches).
final feedMyMatchesProvider = FutureProvider.autoDispose<List<MatchHistory>>((ref) async {
  return ref.watch(playerRepositoryProvider).matches(limit: 20);
}, retry: noRetry);

/// "Gắn sân": nearest venues (GET /venues?near=).
final feedNearVenuesProvider = FutureProvider.autoDispose<List<VenueSummary>>((ref) async {
  final origin = ref.watch(venueOriginProvider);
  final page = await ref.watch(venueRepositoryProvider).search(near: origin, limit: 20);
  return [for (final v in page.items) v.toSummary(from: origin)];
}, retry: noRetry);

/// Public avatar URL for an `avatar_key` (null → monogram).
final feedAvatarUrlProvider = Provider.family<String?, String?>((ref, key) => key == null ? null : ref.watch(feedRepositoryProvider).publicMediaUrl(key));

/// Latest local / server reaction state per target (`post:<id>` / `comment:<id>`).
class ReactionOverrides extends Notifier<Map<String, ReactionSnap>> {
  @override
  Map<String, ReactionSnap> build() => const {};

  void put(String key, ReactionSnap? snap) {
    final next = {...state};
    snap == null ? next.remove(key) : next[key] = snap;
    state = next;
  }
}

final reactionOverridesProvider = NotifierProvider<ReactionOverrides, Map<String, ReactionSnap>>(ReactionOverrides.new);

/// What to show: the override when it is newer than the fetched [fromServer].
ReactionSnap effectiveReaction(ReactionSnap? override, ReactionSnap fromServer) =>
    override != null && override.at.isAfter(fromServer.at) ? override : fromServer;

String reactionKey(String targetType, String id) => '$targetType:$id';

class FeedActions {
  FeedActions(this._ref);
  final Ref _ref;
  FeedRepository get _repo => _ref.read(feedRepositoryProvider);

  void _refreshFeed() => _ref.invalidate(clubFeedProvider);

  void _refreshPost(String postId) {
    _refreshFeed();
    _ref.invalidate(postProvider(postId));
  }

  void _refreshComments(String postId) {
    _ref.invalidate(postCommentsProvider);
    _ref.invalidate(commentRepliesProvider);
    _refreshPost(postId);
  }

  /// Optimistic toggle on a post or comment. [current] is what the user sees; [next] null removes the reaction.
  Future<ReactionSnap> react(String targetType, String targetId, ReactionSnap current, ReactionKind? next) async {
    final key = reactionKey(targetType, targetId);
    final overrides = _ref.read(reactionOverridesProvider.notifier);
    final before = _ref.read(reactionOverridesProvider)[key];
    overrides.put(key, current.toggled(next));
    try {
      final s = await _repo.react(targetType, targetId, next);
      // Comment reactions come back without per-kind counts: keep the local split.
      final out = targetType == 'comment' ? ReactionSnap(mine: s.mine, count: s.count, counts: const {}, at: DateTime.now()) : s;
      overrides.put(key, out);
      return out;
    } catch (_) {
      overrides.put(key, before);
      rethrow;
    }
  }

  Future<PostDto> createPost(String clubId, PostCreateInput input, {required String idempotencyKey}) async {
    final p = await _repo.createPost(clubId, input, idempotencyKey: idempotencyKey);
    _refreshFeed();
    return p;
  }

  Future<MediaDto> uploadImage(PickedImage img, {required String clubId, void Function(double)? onProgress}) =>
      _repo.uploadImage(img, clubId: clubId, onProgress: onProgress);

  Future<PostDto> editPost(String id, String body) async {
    final p = await _repo.updatePost(id, body: body);
    _refreshPost(id);
    return p;
  }

  Future<void> deletePost(String id) async {
    await _repo.deletePost(id);
    _refreshFeed();
  }

  Future<void> pin(String id, {required bool on}) async {
    await _repo.pin(id, on: on);
    _refreshPost(id);
  }

  Future<void> hidePost(String id, String reasonCode) async {
    await _repo.hidePost(id, reasonCode: reasonCode);
    _refreshPost(id);
  }

  Future<void> unhidePost(String id) async {
    await _repo.unhidePost(id);
    _refreshPost(id);
  }

  Future<CommentDto> comment(String postId, String body, {String? parentId}) async {
    final c = await _repo.addComment(postId, body, parentId: parentId);
    _refreshComments(postId);
    return c;
  }

  Future<void> editComment(String postId, String id, String body) async {
    await _repo.editComment(id, body);
    _refreshComments(postId);
  }

  Future<void> deleteComment(String postId, String id) async {
    await _repo.deleteComment(id);
    _refreshComments(postId);
  }

  Future<void> hideComment(String postId, String id, String reasonCode) async {
    await _repo.hideComment(id, reasonCode: reasonCode);
    _refreshComments(postId);
  }

  Future<void> report(String targetType, String targetId, ReportReason reason, {String? note}) => _repo.report(targetType, targetId, reason, note: note);

  Future<void> resolveReport(String clubId, ReportDto r, String action) async {
    await _repo.resolveReport(r.id, action);
    _ref.invalidate(clubReportsProvider);
    if (r.postId != null) {
      _refreshPost(r.postId!);
    } else if (r.targetType == 'post') {
      _refreshPost(r.targetId);
    }
  }
}

final feedActionsProvider = Provider<FeedActions>(FeedActions.new);
