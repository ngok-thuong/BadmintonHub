// Two-level comment thread for Bài viết (`.cmt`): bubble, like toggle (bump), reply; replies sit behind a 2px rail;
// new comments slide in from the right (translateX 28 + scale .96, spring) and flash a lime ring.
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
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
    final isFresh = widget.fresh.contains(c);
    final chip = switch (c.badge) {
      'author' => FeedRoleChip(context.l10n.clubWidgetsAuthor, tone: ChipTone.ink, icon: Symbols.edit_rounded),
      'chairman' => FeedRoleChip(context.l10n.clubsRoleChairman, tone: ChipTone.gold, icon: Symbols.shield_person_rounded),
      _ => FeedRoleChip(p.tier, tone: feedTierTone(p.tier)),
    };
    Widget bubble = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isAuthor ? AppColors.court100 : const Color(0xFFF1F3F8),
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(p.name, style: AppText.label),
              chip,
              Text(c.time, style: AppText.small.copyWith(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 2),
          _MentionText(c.text),
        ],
      ),
    );
    if (isFresh) {
      // @keyframes flash: 0 0 0 2px lime → transparent over 1.8s
      bubble = TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: 1800.ms,
        curve: Curves.easeOut,
        builder: (_, t, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
            boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: t), spreadRadius: 2)],
          ),
          child: child,
        ),
        child: bubble,
      );
    }
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: p.isMe ? () => context.go('/me') : () => context.push('/players/${p.id}'),
          child: RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, size: AvatarSize.sm),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bubble,
              Padding(
                padding: const EdgeInsets.only(left: 10, top: 4),
                child: Row(
                  children: [
                    _LikeButton(comment: c, onToggle: () => setState(() => c.liked = !c.liked)),
                    const SizedBox(width: 14),
                    _MetaLink(label: context.l10n.clubWidgetsReply, onTap: () => widget.onReply(c)),
                  ],
                ),
              ),
              if (c.replies.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.only(left: 12),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: AppColors.ink200, width: 2)),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < c.replies.length; i++)
                        Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                          child: FeedCommentTile(key: ObjectKey(c.replies[i]), comment: c.replies[i], isReply: true, onReply: widget.onReply, fresh: widget.fresh, freshKey: widget.freshKey),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    if (!isFresh) return body;
    return KeyedSubtree(
      key: widget.freshKey,
      child: body.animate().fadeIn(duration: 300.ms).moveX(begin: 28, end: 0, duration: 600.ms, curve: AppMotion.spring).scaleXY(begin: .96, end: 1, duration: 600.ms, curve: AppMotion.spring),
    );
  }
}

class _MentionText extends StatelessWidget {
  const _MentionText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(@\S+(?:\s[A-ZÀ-Ỹ]\S*)?)').firstMatch(text);
    final style = AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5);
    if (m == null) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(
            text: m.group(1),
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.court600),
          ),
          TextSpan(text: text.substring(m.end)),
        ],
      ),
    );
  }
}

/// `.cmt__meta button` — 11.5px/700 muted, hover court.
class _MetaLink extends StatefulWidget {
  const _MetaLink({required this.label, required this.onTap, this.active = false});
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  State<_MetaLink> createState() => _MetaLinkState();
}

class _MetaLinkState extends State<_MetaLink> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: Text(widget.label, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: widget.active || _hover ? AppColors.court600 : AppColors.muted)),
    ),
  );
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.comment, required this.onToggle});
  final FeedComment comment;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final on = comment.liked;
    return _MetaLink(label: '${on ? context.l10n.clubWidgetsLiked : context.l10n.clubWidgetsLike} · ${comment.likes + (on ? 1 : 0)}', active: on, onTap: onToggle)
        .animate(key: ValueKey(on), autoPlay: on, value: on ? 0 : 1)
        .custom(
          duration: 300.ms,
          builder: (_, v, child) => Transform.scale(scale: 1 + .2 * math.sin(math.pi * v), alignment: Alignment.centerLeft, child: child),
        );
  }
}
