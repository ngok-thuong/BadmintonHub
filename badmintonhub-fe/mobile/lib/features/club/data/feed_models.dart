// F09 feed DTOs (badmintonhub-be/app/schemas/feed.py, media.py): posts, media, comments, reactions, reports.
import '../../../core/mock/canon.dart' show ClubRole;
import 'club_models.dart' show clubRoleOf, initialsOf, tintOf;

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
int? _iN(Object? v) => v is num ? v.toInt() : null;
bool _b(Object? v) => v is bool && v;
DateTime _dt(Object? v) => v is String ? (DateTime.tryParse(v)?.toLocal() ?? DateTime.now()) : DateTime.now();
DateTime? _dtN(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(Object? v) => [for (final e in (v is List ? v : const [])) _m(e)];

/// `post_type`: moment · announcement · find_partner · qa.
enum FeedType {
  moment('moment'),
  announcement('announcement'),
  findPartner('find_partner'),
  qa('qa');

  const FeedType(this.api);
  final String api;

  static FeedType? parse(Object? s) => FeedType.values.where((t) => t.api == s || t.name == s).firstOrNull;
}

/// `reaction_kind`: 👍 like · 🔥 fire · 🏸 shuttle · 😂 haha (BR-09-15).
enum ReactionKind {
  like('like', '👍'),
  fire('fire', '🔥'),
  shuttle('shuttle', '🏸'),
  haha('haha', '😂');

  const ReactionKind(this.api, this.emoji);
  final String api, emoji;

  static ReactionKind? parse(Object? s) => ReactionKind.values.where((k) => k.api == s).firstOrNull;
}

Map<ReactionKind, int> _counts(Object? v) {
  final m = _m(v);
  return {for (final k in ReactionKind.values) k: _i(m[k.api])};
}

/// `reports.reason` a member can pick (UC-09-07 step 1).
enum ReportReason { spam, harassment, sensitive, violence, misinformation, other }

class FeedAuthorDto {
  const FeedAuthorDto({required this.id, required this.displayName, this.avatarKey, this.role, this.roleLabel, this.rating, this.tier, this.deleted = false});
  final String? id;
  final String displayName;
  final String? avatarKey, roleLabel, tier;

  /// null: the author left the club.
  final ClubRole? role;
  final int? rating;
  final bool deleted;

  String get initials => initialsOf(displayName);
  int get tint => id == null ? 0 : tintOf(id!);

  factory FeedAuthorDto.fromJson(Map<String, dynamic> j) => FeedAuthorDto(
    id: _s(j['id']),
    displayName: _s(j['display_name']) ?? '—',
    avatarKey: _s(j['avatar_key']),
    role: j['role'] == null ? null : clubRoleOf(j['role']),
    roleLabel: _s(j['role_label']),
    rating: _iN(j['rating']),
    tier: _s(j['tier']),
    deleted: _b(j['deleted']),
  );
}

/// `uploading | processing | ready | failed`.
enum MediaStatus { uploading, processing, ready, failed }

class MediaDto {
  const MediaDto({
    required this.id,
    required this.isVideo,
    required this.status,
    required this.mime,
    required this.sizeBytes,
    this.width,
    this.height,
    this.durationMs,
    this.url,
    this.smallUrl,
    this.thumbnailUrl,
    this.hlsUrl,
    this.failureReason,
  });
  final String id, mime;
  final bool isVideo;
  final MediaStatus status;
  final int sizeBytes;
  final int? width, height, durationMs;
  final String? url, smallUrl, thumbnailUrl, hlsUrl, failureReason;

  bool get ready => status == MediaStatus.ready;

  /// Best URL for a feed tile (1080 px), falling back to the 2048 px one.
  String? get displayUrl => smallUrl ?? url;

  factory MediaDto.fromJson(Map<String, dynamic> j) => MediaDto(
    id: j['id'] as String,
    isVideo: j['kind'] == 'video',
    status: MediaStatus.values.where((s) => s.name == j['status']).firstOrNull ?? MediaStatus.processing,
    mime: _s(j['mime']) ?? '',
    sizeBytes: _i(j['size_bytes']),
    width: _iN(j['width']),
    height: _iN(j['height']),
    durationMs: _iN(j['duration_ms']),
    url: _s(j['url']),
    smallUrl: _s(j['small_url']),
    thumbnailUrl: _s(j['thumbnail_url']),
    hlsUrl: _s(j['hls_url']),
    failureReason: _s(j['failure_reason']),
  );
}

/// Presigned upload target: one PUT [url] (images) or multipart [parts] (videos).
class UploadTarget {
  const UploadTarget({required this.method, required this.url, required this.headers, required this.expiresAt, this.parts = const []});
  final String method;
  final String? url;
  final Map<String, String> headers;
  final DateTime expiresAt;
  final List<String> parts;

  factory UploadTarget.fromJson(Map<String, dynamic> j) => UploadTarget(
    method: _s(j['method']) ?? 'PUT',
    url: _s(j['url']),
    headers: {for (final e in _m(j['headers']).entries) e.key: '${e.value}'},
    expiresAt: _dt(j['expires_at']),
    parts: [for (final p in _list(j['parts'])) p['url'] as String],
  );
}

class MediaUploadDto {
  const MediaUploadDto({required this.media, required this.upload});
  final MediaDto media;
  final UploadTarget upload;
  factory MediaUploadDto.fromJson(Map<String, dynamic> j) =>
      MediaUploadDto(media: MediaDto.fromJson(_m(j['media'])), upload: UploadTarget.fromJson(_m(j['upload'])));
}

class PlayerMiniDto {
  const PlayerMiniDto({required this.id, required this.displayName});
  final String id, displayName;
  factory PlayerMiniDto.fromJson(Map<String, dynamic> j) => PlayerMiniDto(id: j['id'] as String, displayName: _s(j['display_name']) ?? '—');
}

/// Attached match (EC-03: `disputed` / `void` still render, with a label).
class MatchCardDto {
  const MatchCardDto({
    required this.id,
    required this.eventType,
    required this.status,
    required this.teamA,
    required this.teamB,
    required this.score,
    required this.games,
    this.winnerTeam,
    this.authorDelta,
    this.playedAt,
    this.venueName,
  });
  final String id, eventType, status, score;
  final List<PlayerMiniDto> teamA, teamB;
  final List<String> games;
  final String? winnerTeam, venueName;
  final int? authorDelta;
  final DateTime? playedAt;

  bool get disputed => status == 'disputed';
  bool get voided => status == 'void';

  /// Games won "2–1" → (2, 1); anything else → the raw text on the left.
  (String, String) get scoreParts {
    final p = score.split(RegExp('[–-]'));
    return p.length == 2 ? (p[0].trim(), p[1].trim()) : (score, '');
  }

  factory MatchCardDto.fromJson(Map<String, dynamic> j) => MatchCardDto(
    id: j['id'] as String,
    eventType: _s(j['event_type']) ?? '',
    status: _s(j['status']) ?? 'confirmed',
    teamA: [for (final p in _list(j['team_a'])) PlayerMiniDto.fromJson(p)],
    teamB: [for (final p in _list(j['team_b'])) PlayerMiniDto.fromJson(p)],
    winnerTeam: _s(j['winner_team']),
    score: _s(j['score']) ?? '',
    games: [for (final g in (j['games'] as List? ?? const [])) '$g'],
    authorDelta: _iN(j['author_delta']),
    playedAt: _dtN(j['played_at']),
    venueName: _s(j['venue_name']),
  );
}

class SessionCardDto {
  const SessionCardDto({required this.id, required this.title, required this.startAt, required this.slotsTaken, required this.slotsTotal, this.pricePerPerson});
  final String id, title;
  final DateTime startAt;
  final int slotsTaken, slotsTotal;
  final int? pricePerPerson;
  factory SessionCardDto.fromJson(Map<String, dynamic> j) => SessionCardDto(
    id: j['id'] as String,
    title: _s(j['title']) ?? '',
    startAt: _dt(j['start_at']),
    slotsTaken: _i(j['slots_taken']),
    slotsTotal: _i(j['slots_total']),
    pricePerPerson: _iN(j['price_per_person']),
  );
}

class TaggedUserDto {
  const TaggedUserDto({required this.id, required this.displayName, required this.isMember});
  final String id, displayName;

  /// EC-05: left the club → the chip stays, without a profile link.
  final bool isMember;
  factory TaggedUserDto.fromJson(Map<String, dynamic> j) =>
      TaggedUserDto(id: j['id'] as String, displayName: _s(j['display_name']) ?? '—', isMember: _b(j['is_member']));
}

class PostCan {
  const PostCan({this.edit = false, this.delete = false, this.pin = false, this.hide = false, this.comment = false, this.react = false, this.report = false});
  final bool edit, delete, pin, hide, comment, react, report;
  bool get any => edit || delete || pin || hide || report;
  factory PostCan.fromJson(Map<String, dynamic> j) => PostCan(
    edit: _b(j['edit']),
    delete: _b(j['delete']),
    pin: _b(j['pin']),
    hide: _b(j['hide']),
    comment: _b(j['comment']),
    react: _b(j['react']),
    report: _b(j['report']),
  );
}

/// Reaction totals of a post or comment; [at] orders an optimistic / server update against a fetched post.
class ReactionSnap {
  const ReactionSnap({required this.mine, required this.count, required this.counts, required this.at});
  final ReactionKind? mine;
  final int count;
  final Map<ReactionKind, int> counts;
  final DateTime at;

  /// Local result of choosing [next] (null = remove).
  ReactionSnap toggled(ReactionKind? next) {
    final c = {...counts};
    var n = count;
    if (mine != null) {
      c[mine!] = ((c[mine!] ?? 0) - 1).clamp(0, 1 << 30);
      n--;
    }
    if (next != null) {
      c[next] = (c[next] ?? 0) + 1;
      n++;
    }
    return ReactionSnap(mine: next, count: n < 0 ? 0 : n, counts: c, at: DateTime.now());
  }

  /// Kinds with at least one reaction, most used first (the stacked bubbles).
  List<ReactionKind> get mix {
    final ks = [
      for (final k in ReactionKind.values)
        if ((counts[k] ?? 0) > 0) k,
    ]..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    return ks;
  }

  /// `ReactionState` (PUT / DELETE /reactions).
  factory ReactionSnap.fromJson(Map<String, dynamic> j) =>
      ReactionSnap(mine: ReactionKind.parse(j['my_reaction']), count: _i(j['reaction_count']), counts: _counts(j['reactions']), at: DateTime.now());
}

class PostDto {
  const PostDto({
    required this.id,
    required this.clubId,
    required this.clubName,
    required this.type,
    required this.body,
    required this.status,
    required this.isPublic,
    required this.allowComments,
    required this.pinned,
    required this.createdAt,
    required this.author,
    required this.media,
    required this.processing,
    required this.mediaFailed,
    required this.tagged,
    required this.reactions,
    required this.commentCount,
    required this.can,
    this.pinnedUntil,
    this.editedAt,
    this.match,
    this.venueId,
    this.venueName,
    this.session,
    this.hiddenReason,
  });
  final String id, clubId, clubName;
  final FeedType type;
  final String? body;

  /// `published | hidden | deleted`.
  final String status;
  final bool isPublic, allowComments, pinned, processing, mediaFailed;
  final DateTime createdAt;
  final DateTime? pinnedUntil, editedAt;
  final FeedAuthorDto author;
  final List<MediaDto> media;
  final MatchCardDto? match;
  final String? venueId, venueName, hiddenReason;
  final SessionCardDto? session;
  final List<TaggedUserDto> tagged;
  final ReactionSnap reactions;
  final int commentCount;
  final PostCan can;

  bool get hidden => status == 'hidden';
  List<MediaDto> get images => [
    for (final m in media)
      if (!m.isVideo) m,
  ];
  MediaDto? get video => media.where((m) => m.isVideo).firstOrNull;

  factory PostDto.fromJson(Map<String, dynamic> j) {
    final venue = j['venue'] == null ? null : _m(j['venue']);
    return PostDto(
      id: j['id'] as String,
      clubId: j['club_id'] as String,
      clubName: _s(j['club_name']) ?? '',
      type: FeedType.parse(j['type']) ?? FeedType.moment,
      body: _s(j['body']),
      status: _s(j['status']) ?? 'published',
      isPublic: j['visibility'] == 'public',
      allowComments: j['allow_comments'] is bool ? j['allow_comments'] as bool : true,
      pinned: _b(j['pinned']),
      pinnedUntil: _dtN(j['pinned_until']),
      createdAt: _dt(j['created_at']),
      editedAt: _dtN(j['edited_at']),
      author: FeedAuthorDto.fromJson(_m(j['author'])),
      media: [for (final m in _list(j['media'])) MediaDto.fromJson(m)],
      processing: _b(j['processing']),
      mediaFailed: _b(j['media_failed']),
      match: j['match'] == null ? null : MatchCardDto.fromJson(_m(j['match'])),
      venueId: venue == null ? null : _s(venue['id']),
      venueName: venue == null ? null : _s(venue['name']),
      session: j['session'] == null ? null : SessionCardDto.fromJson(_m(j['session'])),
      tagged: [for (final t in _list(j['tagged'])) TaggedUserDto.fromJson(t)],
      reactions: ReactionSnap(mine: ReactionKind.parse(j['my_reaction']), count: _i(j['reaction_count']), counts: _counts(j['reactions']), at: DateTime.now()),
      commentCount: _i(j['comment_count']),
      hiddenReason: _s(j['hidden_reason']),
      can: PostCan.fromJson(_m(j['can'])),
    );
  }
}

class FeedPageDto {
  const FeedPageDto({required this.items, this.nextCursor});
  final List<PostDto> items;
  final String? nextCursor;
  factory FeedPageDto.fromJson(Map<String, dynamic> j) =>
      FeedPageDto(items: [for (final p in _list(j['items'])) PostDto.fromJson(p)], nextCursor: _s(j['next_cursor']));
}

class CommentCan {
  const CommentCan({this.edit = false, this.delete = false, this.hide = false, this.report = false, this.reply = false});
  final bool edit, delete, hide, report, reply;
  bool get any => edit || delete || hide || report;
  factory CommentCan.fromJson(Map<String, dynamic> j) =>
      CommentCan(edit: _b(j['edit']), delete: _b(j['delete']), hide: _b(j['hide']), report: _b(j['report']), reply: _b(j['reply']));
}

class CommentDto {
  const CommentDto({
    required this.id,
    required this.postId,
    required this.author,
    required this.isPostAuthor,
    required this.deleted,
    required this.hidden,
    required this.edited,
    required this.reactions,
    required this.replyCount,
    required this.replies,
    required this.moreReplies,
    required this.createdAt,
    required this.can,
    this.parentId,
    this.body,
  });
  final String id, postId;
  final String? parentId;
  final FeedAuthorDto author;
  final bool isPostAuthor, deleted, hidden, edited;

  /// null when deleted ("Bình luận đã bị xoá") or hidden for others.
  final String? body;
  final ReactionSnap reactions;
  final int replyCount, moreReplies;
  final List<CommentDto> replies;
  final DateTime createdAt;
  final CommentCan can;

  factory CommentDto.fromJson(Map<String, dynamic> j) => CommentDto(
    id: j['id'] as String,
    postId: j['post_id'] as String,
    parentId: _s(j['parent_id']),
    author: FeedAuthorDto.fromJson(_m(j['author'])),
    isPostAuthor: _b(j['is_post_author']),
    body: j['body'] as String?,
    deleted: _b(j['deleted']),
    hidden: _b(j['hidden']),
    edited: _b(j['edited']),
    reactions: ReactionSnap(mine: ReactionKind.parse(j['my_reaction']), count: _i(j['reaction_count']), counts: const {}, at: DateTime.now()),
    replyCount: _i(j['reply_count']),
    replies: [for (final r in _list(j['replies'])) CommentDto.fromJson(r)],
    moreReplies: _i(j['more_replies']),
    createdAt: _dt(j['created_at']),
    can: CommentCan.fromJson(_m(j['can'])),
  );
}

class CommentPageDto {
  const CommentPageDto({required this.items, required this.total, this.nextCursor});
  final List<CommentDto> items;
  final String? nextCursor;
  final int total;
  factory CommentPageDto.fromJson(Map<String, dynamic> j) =>
      CommentPageDto(items: [for (final c in _list(j['items'])) CommentDto.fromJson(c)], nextCursor: _s(j['next_cursor']), total: _i(j['total']));
}

/// One row of the chairman's report queue (`ReportOut`).
class ReportDto {
  const ReportDto({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.status,
    required this.reportCount,
    required this.createdAt,
    this.postId,
    this.author,
    this.excerpt,
    this.targetStatus,
    this.autoHidden = false,
    this.note,
  });
  final String id, targetType, targetId, reason, status;
  final String? postId, excerpt, targetStatus, note;
  final FeedAuthorDto? author;
  final bool autoHidden;
  final int reportCount;
  final DateTime createdAt;

  factory ReportDto.fromJson(Map<String, dynamic> j) {
    final t = _m(j['target']);
    return ReportDto(
      id: j['id'] as String,
      targetType: _s(t['type']) ?? 'post',
      targetId: _s(t['id']) ?? '',
      postId: _s(t['post_id']),
      author: t['author'] == null ? null : FeedAuthorDto.fromJson(_m(t['author'])),
      excerpt: _s(t['excerpt']),
      targetStatus: _s(t['status']),
      autoHidden: _b(t['auto_hidden']),
      reportCount: _i(t['report_count']),
      reason: _s(j['reason']) ?? 'other',
      note: _s(j['note']),
      status: _s(j['status']) ?? 'open',
      createdAt: _dt(j['created_at']),
    );
  }
}

class ReportPageDto {
  const ReportPageDto({required this.items, this.nextCursor});
  final List<ReportDto> items;
  final String? nextCursor;
  factory ReportPageDto.fromJson(Map<String, dynamic> j) =>
      ReportPageDto(items: [for (final r in _list(j['items'])) ReportDto.fromJson(r)], nextCursor: _s(j['next_cursor']));
}

/// A photo picked on the device, checked before upload (UC-09-02 step 2).
class PickedImage {
  const PickedImage({required this.name, required this.mime, required this.bytes});
  final String name, mime;
  final List<int> bytes;
  int get size => bytes.length;
}

const feedMaxImages = 10;
const feedMaxImageBytes = 10 * 1024 * 1024;
const feedImageMimes = {'image/jpeg', 'image/png', 'image/heic', 'image/heif', 'image/webp'};
const feedBodyMax = 1000;
const feedCommentMax = 500;
const feedReportNoteMax = 300;

/// MIME from the picker, or from the file extension when the platform does not say.
String? imageMimeOf(String name, String? mime) {
  if (mime != null && mime.startsWith('image/')) return mime == 'image/jpg' ? 'image/jpeg' : mime;
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'heic' => 'image/heic',
    'heif' => 'image/heif',
    'webp' => 'image/webp',
    _ => mime,
  };
}
