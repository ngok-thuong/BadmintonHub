// Bảng tin CLB Smashers Q7 — mock data (CANON §Bảng tin). UI-only until the posts API lands.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';

/// Reaction set used everywhere (CANON): 👍 Thích · 🔥 Cháy · 🏸 Đỉnh · 😂 Haha.
const feedReactions = <(String, String)>[('👍', 'Thích'), ('🔥', 'Cháy'), ('🏸', 'Đỉnh'), ('😂', 'Haha')];

String feedReactionLabel(String emoji) => feedReactions.firstWhere((r) => r.$1 == emoji, orElse: () => feedReactions.first).$2;

enum FeedPostType { moment, notice, find, qa }

extension FeedPostTypeX on FeedPostType {
  String get label => switch (this) {
        FeedPostType.moment => 'Khoảnh khắc',
        FeedPostType.notice => 'Thông báo',
        FeedPostType.find => 'Tìm kèo',
        FeedPostType.qa => 'Hỏi đáp',
      };

  /// Hint shown under the type chips in post-create.
  String get hint => switch (this) {
        FeedPostType.moment => 'Video, ảnh pha cầu đẹp. Gắn trận để mọi người xem Elo.',
        FeedPostType.notice => 'Chỉ Chủ nhiệm và Ban chuyên môn đăng được. Có thể ghim lên đầu Bảng tin.',
        FeedPostType.find => 'Gắn buổi giao lưu còn slot để người khác vào giữ chỗ.',
        FeedPostType.qa => 'Hỏi về vợt, cước, giày, kỹ thuật. Có thể thêm bình chọn.',
      };

  String get placeholder => switch (this) {
        FeedPostType.moment => 'Hôm nay trên sân có gì vui?',
        FeedPostType.notice => 'Nội dung thông báo cho CLB…',
        FeedPostType.find => 'Thiếu mấy người, mấy giờ, khoảng Elo nào?',
        FeedPostType.qa => 'Bạn muốn hỏi gì?',
      };

  static FeedPostType? parse(String? s) => FeedPostType.values.where((t) => t.name == s).firstOrNull;
}

/// Attached ranked match (Đôi nam · 18/11 · Thần Sơn).
class FeedMatch {
  const FeedMatch({required this.teamA, required this.teamB, required this.score, required this.games, required this.eloDelta, required this.when, required this.venue, this.expectedWin});
  final List<String> teamA, teamB; // player ids
  final String score, when, venue;
  final List<String> games;
  final int eloDelta;
  final int? expectedWin; // %
}

class FeedPollOption {
  const FeedPollOption(this.label, this.votes);
  final String label;
  final int votes;
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.type,
    required this.authorId,
    required this.meta,
    required this.body,
    required this.reactions,
    required this.mix,
    required this.comments,
    this.pinned = false,
    this.videoSeconds,
    this.videoCaption,
    this.match,
    this.attachTonight = false,
    this.poll = const [],
    this.topCommentBy,
    this.topComment,
    this.deadline,
    this.shareable = false,
  });
  final String id;
  final FeedPostType type;
  final String authorId;
  final String meta;

  /// `**bold**` segments are rendered bold (mentions, headlines).
  final String body;
  final int reactions;
  final List<String> mix;
  final int comments;
  final bool pinned;
  final int? videoSeconds;
  final String? videoCaption;
  final FeedMatch? match;
  final bool attachTonight;
  final List<FeedPollOption> poll;
  final String? topCommentBy;
  final String? topComment;
  final String? deadline;
  final bool shareable;

  Player get author => authorId == Canon.me.id ? Canon.me : Canon.byId(authorId);
}

const feedSmashMatch = FeedMatch(
  teamA: ['TK', 'MQ'],
  teamB: ['VD', 'HN'],
  score: '2–1',
  games: ['21–18', '19–21', '21–15'],
  eloDelta: 18,
  when: '18/11',
  venue: 'Thần Sơn',
  expectedWin: 43,
);

const feedPosts = <FeedPost>[
  FeedPost(
    id: 'giai-thang-12',
    type: FeedPostType.notice,
    authorId: 'MH',
    meta: 'Hôm qua 21:40',
    pinned: true,
    body: '**Giải nội bộ tháng 12: đăng ký trước 30/11.** Thi đấu đôi nam và đôi nam nữ, xếp nhánh theo Elo. '
        'Mỗi người đăng ký tối đa 2 nội dung. Kết quả tính Elo như trận xếp hạng.',
    deadline: '30/11',
    reactions: 18,
    mix: ['👍', '🔥'],
    comments: 9,
  ),
  FeedPost(
    id: 'bp-smash',
    type: FeedPostType.moment,
    authorId: 'BP',
    meta: '45 phút trước',
    body: 'Pha smash khép lại game 3 của **@Tuấn Kiệt** tối qua ở Thần Sơn. 9 giây mà xem đi xem lại chục lần 🔥🏸',
    videoSeconds: 9,
    videoCaption: 'Thần Sơn · 18/11',
    match: feedSmashMatch,
    reactions: 24,
    mix: ['👍', '🔥', '🏸'],
    comments: 6,
    shareable: true,
  ),
  FeedPost(
    id: 'tk-tim-keo',
    type: FeedPostType.find,
    authorId: 'TK',
    meta: '2 giờ trước',
    body: 'Tối nay còn đúng 1 slot! Ai trong khoảng Elo 1.250 – 1.650 vào gánh cùng anh em nhé. Hủy trước 4 tiếng không tính phí.',
    attachTonight: true,
    reactions: 11,
    mix: ['🔥', '👍'],
    comments: 3,
  ),
  FeedPost(
    id: 'vd-hoi-cuoc',
    type: FeedPostType.qa,
    authorId: 'VD',
    meta: '5 giờ trước',
    body: 'Vợt nặng đầu nên đan BG80 hay Nanogy 98? Đang căng 10,5 kg, đập thì sướng nhưng phòng thủ hơi đuối. Anh em tư vấn giúp 🙏',
    poll: [FeedPollOption('BG80 · 10,5 kg', 8), FeedPollOption('Nanogy 98 · 10 kg', 5)],
    topCommentBy: 'HN',
    topComment: 'BG80 căng 10 kg thôi, phòng thủ dễ thở hơn hẳn. Tối nay mang vợt ra mình cho thử.',
    reactions: 7,
    mix: ['👍', '😂'],
    comments: 4,
  ),
];

/// Stories row (coming soon).
const feedStoryIds = ['BP', 'MH', 'HN', 'MQ', 'VD'];

// ───────────── Post detail ─────────────

class FeedComment {
  FeedComment({required this.authorId, required this.time, required this.text, required this.likes, this.badge, this.minutesAgo = 0, List<FeedComment>? replies})
      : replies = replies ?? [];
  final String authorId;
  final String time;
  final String text;
  final int likes;

  /// Overrides the tier chip: 'author' (Tác giả) or 'chairman' (Chủ nhiệm).
  final String? badge;
  final int minutesAgo;
  final List<FeedComment> replies;
  bool liked = false;

  Player get author => authorId == Canon.me.id ? Canon.me : Canon.byId(authorId);
}

/// Fresh copy per screen instance (comments are mutated locally).
List<FeedComment> feedDetailComments() => [
      FeedComment(
        authorId: 'TK',
        time: '35 phút',
        minutesAgo: 35,
        text: 'Cảm ơn chị quay lại! Cú này em chờ cả game 3 mới có một quả lưới cao vừa tay 😂',
        likes: 5,
        replies: [
          FeedComment(authorId: 'BP', badge: 'author', time: '28 phút', minutesAgo: 28, text: 'Quay chậm mới thấy em bật nhảy sớm hơn hẳn mọi khi. Tối nay nhớ giữ phong độ nha.', likes: 3),
        ],
      ),
      FeedComment(
        authorId: 'VD',
        time: '25 phút',
        minutesAgo: 25,
        text: 'Đứng ngay đường cầu mà không kịp giơ vợt. Game 3 thua 21–15 tâm phục 😤',
        likes: 8,
        replies: [
          FeedComment(authorId: 'MH', badge: 'chairman', time: '20 phút', minutesAgo: 20, text: 'Clip này đưa vào tổng kết tháng 11. Giải nội bộ tháng 12 anh em nhớ đăng ký trước 30/11 nhé.', likes: 6),
        ],
      ),
      FeedComment(
        authorId: 'HN',
        time: '12 phút',
        minutesAgo: 12,
        text: 'Tối nay sân 3 & 4 tái đấu đúng cặp này. Lần này không dễ đâu 😏',
        likes: 4,
        replies: [
          FeedComment(authorId: 'MQ', time: '8 phút', minutesAgo: 8, text: 'App tính bọn mình 43% thắng thôi anh. Hôm qua cũng 43% đấy 😂', likes: 2),
        ],
      ),
    ];

/// Per-emoji counts on the detail post (sum = 24).
const feedDetailReactionCounts = {'👍': 12, '🔥': 7, '🏸': 4, '😂': 1};

// ───────────── Post create ─────────────

class FeedMatchOption {
  const FeedMatchOption({required this.title, required this.when, required this.sets, required this.eloDelta});
  final String title, when, sets;
  final int eloDelta;
}

const feedMatchOptions = <FeedMatchOption>[
  FeedMatchOption(title: 'Kiệt & Quân 2–1 Đức & Hải Nam', when: '18/11 · Thần Sơn', sets: '21–18 · 19–21 · 21–15', eloDelta: 18),
  FeedMatchOption(title: 'Kiệt & Hoàng Nam 2–0 Hồng Đào & Quốc Anh', when: '17/11 · Tân Phong', sets: '21–14 · 21–17', eloDelta: 9),
  FeedMatchOption(title: 'Kiệt & Lan Ngọc 1–2 Minh Hoàng & Bích Phương', when: '15/11 · Tân Phong', sets: '21–19 · 15–21 · 18–21', eloDelta: -11),
];

const feedHashtags = ['#PhaCauCuaNgay', '#GiaoLuuThu5', '#SmashersQ7'];
const feedTaggableIds = ['MQ', 'VD', 'HN', 'BP'];
const feedDraftText = 'Pha smash khép lại game 3 tối qua ở Thần Sơn. Cảm ơn @Minh Quân đã che lưới cực chắc 🔥🏸';

final feedPostsProvider = Provider<List<FeedPost>>((_) => feedPosts);
final feedPostByIdProvider = Provider.family<FeedPost, String>((_, id) => feedPosts.firstWhere((p) => p.id == id, orElse: () => feedPosts[1]));
