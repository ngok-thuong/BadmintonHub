// Two-level comment thread for Bài viết (`.cmt`): bubble, like toggle (bump), reply; replies sit behind a 2px rail;
// new comments slide in from the right (translateX 28 + scale .96, spring) and flash a lime ring.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart' show ClubRole;
import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';
import '../../data/feed_providers.dart';
import 'feed_parts.dart';
import 'feed_post_menu.dart';

class FeedCommentTile extends ConsumerStatefulWidget {
  const FeedCommentTile({super.key, required this.comment, required this.onReply, this.isReply = false, this.freshId, this.freshKey});
  final CommentDto comment;

  /// The tapped comment; the server attaches a reply-to-reply to its root and prefixes "@tên".
  final ValueChanged<CommentDto> onReply;
  final bool isReply;

  /// The comment just sent from this screen — it slides in and flashes.
  final String? freshId;
  final GlobalKey? freshKey;

  @override
  ConsumerState<FeedCommentTile> createState() => _FeedCommentTileState();
}

class _FeedCommentTileState extends ConsumerState<FeedCommentTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = widget.comment;
    final a = c.author;
    final meId = ref.watch(feedMeIdProvider);
    final isMe = meId != null && a.id == meId;
    final isFresh = widget.freshId == c.id;
    final gone = c.body == null;
    final chip = c.isPostAuthor
        ? FeedRoleChip(l.clubWidgetsAuthor, tone: ChipTone.ink, icon: Symbols.edit_rounded)
        : a.role == ClubRole.chairman
        ? FeedRoleChip(a.roleLabel ?? l.clubsRoleChairman, tone: ChipTone.gold, icon: Symbols.shield_person_rounded)
        : (a.tier == null ? null : FeedRoleChip(a.tier!, tone: feedTierTone(a.tier!)));
    final time = [feedTimeAgo(context, c.createdAt), if (c.edited) l.feedCommentEdited].join(' · ');
    Widget bubble = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: c.isPostAuthor && !gone ? AppColors.court100 : const Color(0xFFF1F3F8),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!gone) ...[
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(a.displayName, style: AppText.label),
                ?chip,
                Text(time, style: AppText.small.copyWith(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 2),
            _MentionText(c.body!),
          ] else
            Text(
              c.deleted ? l.feedCommentDeleted : l.feedCommentHidden,
              key: Key('feed_comment_gone_${c.id}'),
              style: AppText.small.copyWith(fontStyle: FontStyle.italic),
            ),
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
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
            boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: t), spreadRadius: 2)],
          ),
          child: child,
        ),
        child: bubble,
      );
    }
    final fetched = _expanded && c.moreReplies > 0 ? ref.watch(commentRepliesProvider((c.id, null))) : null;
    final replies = fetched?.value?.items ?? c.replies;
    final more = fetched?.value != null ? 0 : c.moreReplies;
    final rKey = reactionKey('comment', c.id);
    final snap = effectiveReaction(ref.watch(reactionOverridesProvider.select((m) => m[rKey])), c.reactions);
    final body = Row(
      key: Key('feed_comment_${c.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: isMe ? () => context.go('/me') : (a.id == null || a.deleted ? null : () => context.push('/players/${a.id}')),
          child: FeedAvatar(name: a.displayName, userId: a.id, avatarKey: a.avatarKey, isMe: isMe, size: AvatarSize.sm),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bubble,
              if (!gone)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Wrap(
                    spacing: 14,
                    children: [
                      _MetaLink(
                        key: Key('feed_comment_like_${c.id}'),
                        label: '${snap.mine != null ? l.clubWidgetsLiked : l.clubWidgetsLike} · ${fmtInt(snap.count)}',
                        active: snap.mine != null,
                        onTap: () =>
                            ref.read(feedActionsProvider).react('comment', c.id, snap, snap.mine != null ? null : ReactionKind.like).catchError((Object e) {
                              if (context.mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
                              return snap;
                            }),
                      ),
                      if (c.can.reply) _MetaLink(key: Key('feed_comment_reply_${c.id}'), label: l.clubWidgetsReply, onTap: () => widget.onReply(c)),
                      if (c.can.any)
                        _MetaLink(
                          key: Key('feed_comment_more_${c.id}'),
                          label: '⋯',
                          semanticLabel: l.commonMore,
                          onTap: () => showCommentMenu(context, ref, c),
                        ),
                    ],
                  ),
                ),
              if (replies.isNotEmpty || more > 0)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.only(left: 12),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: AppColors.ink200, width: 2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < replies.length; i++)
                        Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                          child: FeedCommentTile(
                            key: ValueKey(replies[i].id),
                            comment: replies[i],
                            isReply: true,
                            onReply: widget.onReply,
                            freshId: widget.freshId,
                            freshKey: widget.freshKey,
                          ),
                        ),
                      if (more > 0)
                        Padding(
                          padding: EdgeInsets.only(top: replies.isEmpty ? 0 : 8),
                          child: fetched?.isLoading ?? false
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator.adaptive(strokeWidth: 2))
                              : _MetaLink(key: Key('feed_more_replies_${c.id}'), label: l.feedMoreReplies(more), onTap: () => setState(() => _expanded = true)),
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
      child: body
          .animate()
          .fadeIn(duration: 300.ms)
          .moveX(begin: 28, end: 0, duration: 600.ms, curve: AppMotion.spring)
          .scaleXY(begin: .96, end: 1, duration: 600.ms, curve: AppMotion.spring),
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
  const _MetaLink({super.key, required this.label, required this.onTap, this.active = false, this.semanticLabel});
  final String label;
  final String? semanticLabel;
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
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        excludeSemantics: widget.semanticLabel != null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(widget.label, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: widget.active || _hover ? AppColors.court600 : AppColors.muted)),
        ),
      ),
    ),
  );
}
