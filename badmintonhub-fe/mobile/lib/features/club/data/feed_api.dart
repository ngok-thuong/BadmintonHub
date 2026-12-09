// F09 feed API (docs/spec/features/F09-feed.md §7): club feed, posts, reactions, comments, reports, and the media
// upload pipeline (POST /media/uploads → PUT bytes to the signed URL → POST /media/uploads/{id}/complete).
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart' show dioProvider;
import '../../sessions/data/api_error.dart';
import 'feed_models.dart';

Map<String, dynamic> _map(Object? d) => Map<String, dynamic>.from(d as Map);

/// Body of POST /clubs/{id}/posts (`PostCreate`).
class PostCreateInput {
  const PostCreateInput({
    required this.type,
    this.body,
    this.mediaIds = const [],
    this.matchId,
    this.venueId,
    this.sessionId,
    this.taggedUserIds = const [],
    this.isPublic = false,
    this.allowComments = true,
    this.notifyMembers = false,
  });
  final FeedType type;
  final String? body;
  final List<String> mediaIds, taggedUserIds;
  final String? matchId, venueId, sessionId;
  final bool isPublic, allowComments, notifyMembers;

  Map<String, dynamic> toJson() => {
    'type': type.api,
    'body': ?body,
    'media_ids': mediaIds,
    'match_id': ?matchId,
    'venue_id': ?venueId,
    'session_id': ?sessionId,
    'tagged_user_ids': taggedUserIds,
    'visibility': isPublic ? 'public' : 'club',
    'allow_comments': allowComments,
    'notify_members': notifyMembers,
  };
}

class FeedRepository {
  FeedRepository(this._dio, {Dio? blobDio}) : _blob = blobDio ?? Dio();
  final Dio _dio;

  /// Plain client (no auth interceptor, no base URL) for the presigned PUT: the signature is the credential.
  final Dio _blob;

  /// Public avatar URL (`media-public` stand-in, F02): API origin + `/api/v1/media/public/{key}`.
  String publicMediaUrl(String key) => '${_dio.options.baseUrl.replaceAll(RegExp(r'/+$'), '')}/media/public/$key';

  // ── feed ──
  Future<FeedPageDto> feed(String clubId, {FeedType? type, String? cursor, int limit = 20}) => guardApi(() async {
    final r = await _dio.get<Object>('/clubs/$clubId/feed', queryParameters: {'type': type?.api ?? 'all', 'cursor': ?cursor, 'limit': limit});
    return FeedPageDto.fromJson(_map(r.data));
  });

  // ── posts ──
  /// `Idempotency-Key` makes a retried "Đăng" on a flaky network land on the same post.
  Future<PostDto> createPost(String clubId, PostCreateInput input, {required String idempotencyKey}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/clubs/$clubId/posts',
      data: input.toJson(),
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    return PostDto.fromJson(_map(r.data));
  });

  Future<PostDto> post(String id) => guardApi(() async => PostDto.fromJson(_map((await _dio.get<Object>('/posts/$id')).data)));

  Future<PostDto> updatePost(String id, {String? body}) => guardApi(() async {
    final r = await _dio.patch<Object>('/posts/$id', data: {'body': body});
    return PostDto.fromJson(_map(r.data));
  });

  Future<void> deletePost(String id) => guardApi(() async => _dio.delete<Object>('/posts/$id'));

  Future<PostDto> hidePost(String id, {required String reasonCode, String? note}) => guardApi(() async {
    final r = await _dio.post<Object>('/posts/$id/hide', data: {'reason_code': reasonCode, 'note': ?note});
    return PostDto.fromJson(_map(r.data));
  });

  Future<PostDto> unhidePost(String id) => guardApi(() async => PostDto.fromJson(_map((await _dio.post<Object>('/posts/$id/unhide')).data)));

  Future<PostDto> pin(String id, {required bool on}) => guardApi(() async {
    final r = on ? await _dio.post<Object>('/posts/$id/pin', data: const <String, dynamic>{}) : await _dio.delete<Object>('/posts/$id/pin');
    return PostDto.fromJson(_map(r.data));
  });

  // ── reactions ──
  /// [kind] null → DELETE /reactions (remove mine).
  Future<ReactionSnap> react(String targetType, String targetId, ReactionKind? kind) => guardApi(() async {
    final r = kind == null
        ? await _dio.delete<Object>('/reactions', queryParameters: {'target_type': targetType, 'target_id': targetId})
        : await _dio.put<Object>('/reactions', data: {'target_type': targetType, 'target_id': targetId, 'kind': kind.api});
    return ReactionSnap.fromJson(_map(r.data));
  });

  // ── comments ──
  Future<CommentPageDto> comments(String postId, {String sort = 'top', String? cursor, int limit = 20}) => guardApi(() async {
    final r = await _dio.get<Object>('/posts/$postId/comments', queryParameters: {'sort': sort, 'cursor': ?cursor, 'limit': limit});
    return CommentPageDto.fromJson(_map(r.data));
  });

  Future<CommentPageDto> replies(String commentId, {String? cursor, int limit = 20}) => guardApi(() async {
    final r = await _dio.get<Object>('/comments/$commentId/replies', queryParameters: {'cursor': ?cursor, 'limit': limit});
    return CommentPageDto.fromJson(_map(r.data));
  });

  Future<CommentDto> addComment(String postId, String body, {String? parentId}) => guardApi(() async {
    final r = await _dio.post<Object>('/posts/$postId/comments', data: {'body': body, 'parent_id': ?parentId});
    return CommentDto.fromJson(_map(r.data));
  });

  Future<CommentDto> editComment(String id, String body) => guardApi(() async {
    final r = await _dio.patch<Object>('/comments/$id', data: {'body': body});
    return CommentDto.fromJson(_map(r.data));
  });

  Future<void> deleteComment(String id) => guardApi(() async => _dio.delete<Object>('/comments/$id'));

  Future<CommentDto> hideComment(String id, {required String reasonCode}) => guardApi(() async {
    final r = await _dio.post<Object>('/comments/$id/hide', data: {'reason_code': reasonCode});
    return CommentDto.fromJson(_map(r.data));
  });

  // ── reports ──
  Future<void> report(String targetType, String targetId, ReportReason reason, {String? note}) =>
      guardApi(() async => _dio.post<Object>('/reports', data: {'target_type': targetType, 'target_id': targetId, 'reason': reason.name, 'note': ?note}));

  Future<ReportPageDto> reportQueue(String clubId, {String status = 'open', String? cursor}) => guardApi(() async {
    final r = await _dio.get<Object>('/clubs/$clubId/reports', queryParameters: {'status': status, 'cursor': ?cursor});
    return ReportPageDto.fromJson(_map(r.data));
  });

  /// [action]: `dismiss` (Giữ nguyên) | `hide` (Ẩn).
  Future<void> resolveReport(String id, String action, {String? note}) =>
      guardApi(() async => _dio.post<Object>('/reports/$id/resolve', data: {'action': action, 'note': ?note}));

  // ── media ──
  Future<MediaUploadDto> createUpload(PickedImage img, {required String clubId}) => guardApi(() async {
    final r = await _dio.post<Object>(
      '/media/uploads',
      data: {'kind': 'image', 'mime': img.mime, 'size_bytes': img.size, 'purpose': 'post', 'club_id': clubId},
    );
    return MediaUploadDto.fromJson(_map(r.data));
  });

  /// Sends the bytes straight to object storage, reporting progress 0..1.
  Future<void> putBytes(UploadTarget t, List<int> bytes, {void Function(double)? onProgress}) => guardApi(() async {
    final url = t.url ?? (t.parts.isNotEmpty ? t.parts.first : null);
    if (url == null) throw const ApiException('MEDIA_UPLOAD_INVALID', '');
    // Browsers refuse a script-set Content-Length and XHR wants the whole body: plain bytes on web.
    await _blob.request<Object>(
      url,
      data: kIsWeb ? Uint8List.fromList(bytes) : Stream.fromIterable([bytes]),
      options: Options(method: t.method, headers: {...t.headers, if (!kIsWeb) Headers.contentLengthHeader: bytes.length}, responseType: ResponseType.plain),
      onSendProgress: onProgress == null ? null : (sent, total) => onProgress(total <= 0 ? 0 : sent / total),
    );
  });

  Future<MediaDto> completeUpload(String mediaId) =>
      guardApi(() async => MediaDto.fromJson(_map((await _dio.post<Object>('/media/uploads/$mediaId/complete')).data)));

  /// Whole pipeline for one photo: target → PUT → complete.
  Future<MediaDto> uploadImage(PickedImage img, {required String clubId, void Function(double)? onProgress}) async {
    final up = await createUpload(img, clubId: clubId);
    await putBytes(up.upload, img.bytes, onProgress: onProgress);
    return completeUpload(up.media.id);
  }

  // ── avatar (F02 UC-02-02) ──
  /// Returns `(avatar_key, avatar_url)`.
  Future<(String?, String?)> uploadAvatar(PickedImage img, {void Function(double)? onProgress}) => guardApi(() async {
    final r = await _dio.post<Object>('/me/avatar:upload-url', data: {'mime': img.mime, 'size_bytes': img.size});
    final up = MediaUploadDto.fromJson(_map(r.data));
    await putBytes(up.upload, img.bytes, onProgress: onProgress);
    var m = await completeUpload(up.media.id);
    // The worker turns the upload into a 512×512 WebP; poll briefly (≤ 10 s) until it is ready.
    for (var i = 0; i < 20 && m.status == MediaStatus.processing; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      m = MediaDto.fromJson(_map((await _dio.get<Object>('/media/${m.id}')).data));
    }
    if (m.status == MediaStatus.failed) throw ApiException('MEDIA_FAILED', m.failureReason ?? '');
    final s = _map((await _dio.put<Object>('/me/avatar', data: {'media_id': m.id})).data);
    return (s['avatar_key'] as String?, s['avatar_url'] as String?);
  });

  Future<void> deleteAvatar() => guardApi(() async => _dio.delete<Object>('/me/avatar'));
}

/// Plain Dio for presigned uploads (tests override it with a scripted adapter).
final blobDioProvider = Provider<Dio>((ref) => Dio());

final feedRepositoryProvider = Provider<FeedRepository>((ref) => FeedRepository(ref.watch(dioProvider), blobDio: ref.watch(blobDioProvider)));
