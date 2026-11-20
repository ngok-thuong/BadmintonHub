// Two-level comment thread for Bài viết: bubble, like toggle (bump), reply; new comments slide in.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/feed_mock.dart';
import 'feed_parts.dart';

class FeedCommentTile extends StatefulWidget {
  const FeedCommentTile({super.key, required this.comment, required this.onReply, this.isReply = false, this.fresh = const {}, this.freshKey});
  final FeedComment comment;
  final ValueChanged<FeedComment> onReply; // the tapped comment (top-level resolved by parent)
  final bool isReply;

  /// Comments added this session — they slide in.
  final Set<FeedComment> fresh;
  final GlobalKey? freshKey;

  @override
  State<FeedCommentTile> createState() => _FeedCommentTileState();
}

class _FeedCommentTileState extends State<FeedCommentTile> {
  @override
  Widget build(BuildContext context) {
    final c = widget.comment;
    final p = c.author;
    final isAuthor = c.badge == 'author';
    final chip = switch (c.badge) {
      'author' => const FeedRoleChip('Tác giả', tone: ChipTone.court, icon: Symbols.edit_rounded),
      'chairman' => const FeedRoleChip('Chủ nhiệm', tone: ChipTone.gold, icon: Symbols.shield_person_rounded),
      _ => FeedRoleChip(p.tier),
    };
    final body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        onTap: p.isMe ? () => context.go('/me') : () => context.push('/players/${p.id}'),
        child: RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, size: widget.isReply ? AvatarSize.sm : AvatarSize.md),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: isAuthor ? AppColors.court100 : const Color(0xFFF1F3F8),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(p.name, style: AppText.label),
                chip,
                Text(c.time, style: AppText.small.copyWith(fontSize: 11)),
              ]),
              const SizedBox(height: 3),
              _MentionText(c.text),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 10, top: 2),
            child: Row(children: [
              _LikeButton(comment: c, onToggle: () => setState(() => c.liked = !c.liked)),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => widget.onReply(c),
                style: TextButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 6), foregroundColor: AppColors.muted),
                child: Text('Trả lời', style: AppText.smallStrong.copyWith(color: AppColors.muted)),
              ),
            ]),
          ),
          if (c.replies.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(children: [
                for (final r in c.replies)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FeedCommentTile(key: ObjectKey(r), comment: r, isReply: true, onReply: widget.onReply, fresh: widget.fresh, freshKey: widget.freshKey),
                  ),
              ]),
            ),
        ]),
      ),
    ]);
    if (!widget.fresh.contains(c)) return body;
    return KeyedSubtree(
      key: widget.freshKey,
      child: body.animate().fadeIn(duration: 350.ms).slideX(begin: .25, end: 0, duration: 500.ms, curve: AppMotion.spring).then().shimmer(duration: 900.ms, color: AppColors.court100),
    );
  }
}

class _MentionText extends StatelessWidget {
  const _MentionText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(@\S+(?:\s[A-ZÀ-Ỹ]\S*)?)').firstMatch(text);
    final style = AppText.body.copyWith(fontSize: 13.5);
    if (m == null) return Text(text, style: style);
    return Text.rich(TextSpan(style: style, children: [
      TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.court700)),
      TextSpan(text: text.substring(m.end)),
    ]));
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.comment, required this.onToggle});
  final FeedComment comment;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final on = comment.liked;
    return TextButton(
      onPressed: onToggle,
      style: TextButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 6)),
      child: Text(
        '${on ? 'Đã thích' : 'Thích'} · ${comment.likes + (on ? 1 : 0)}',
        style: AppText.smallStrong.copyWith(color: on ? AppColors.court600 : AppColors.muted),
      ).animate(key: ValueKey(on), autoPlay: on, value: on ? 0 : 1).scaleXY(begin: 1.25, end: 1, duration: 350.ms, curve: AppMotion.spring),
    );
  }
}
