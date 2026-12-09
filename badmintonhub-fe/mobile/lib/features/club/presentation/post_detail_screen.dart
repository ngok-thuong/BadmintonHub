// Bài viết — mirrors prototype/pages/club/post-detail.html, on F09: GET /posts/{id}, reactions (optimistic PUT / DELETE
// /reactions), 2-level comments (GET /posts/{id}/comments?sort=top|new, GET /comments/{id}/replies, POST / PATCH / DELETE),
// "⋯" menu from PostOut.can, sticky composer with reply-to.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../data/club_providers.dart' show clubLiveModeProvider;
import '../data/feed_models.dart';
import '../data/feed_providers.dart';
import 'feed_screen.dart' show FeedPostAttachments, FeedPostFlags;
import 'widgets/club_async.dart';
import 'widgets/feed_comments.dart';
import 'widgets/feed_parts.dart';
import 'widgets/feed_post_menu.dart';
import 'widgets/feed_reactions.dart';

enum _Sort { top, latest }

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _freshKey = GlobalKey();
  final _cursors = <String>[];
  CommentDto? _replyTo;
  String? _freshId;
  _Sort _sort = _Sort.top;
  int _bump = 0;
  int _sent = 0;
  bool _sending = false;

  String get _sortApi => _sort == _Sort.top ? 'top' : 'new';

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _reply(CommentDto target) {
    setState(() => _replyTo = target);
    _focus.requestFocus();
  }

  void _cancelReply() => setState(() => _replyTo = null);

  Future<void> _send() async {
    final txt = _input.text.trim();
    if (txt.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final c = await ref.read(feedActionsProvider).comment(widget.id, txt, parentId: _replyTo?.id);
      if (!mounted) return;
      setState(() {
        _freshId = c.id;
        _bump++;
        _sent++;
        _replyTo = null;
        _sending = false;
        _cursors.clear();
        _input.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Future.delayed(400.ms, () {
          final ctx = _freshKey.currentContext;
          if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: .5, duration: 450.ms, curve: AppMotion.easeOut);
        }),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
    }
  }

  void _react(BuildContext from, ReactionSnap snap, ReactionKind k) {
    final next = snap.mine == k ? null : k;
    if (next != null) feedFlyEmoji(from, next.emoji, count: 5);
    ref.read(feedActionsProvider).react('post', widget.id, snap, next).catchError((Object e) {
      if (mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
      return snap;
    });
  }

  void _back([String? clubId]) => context.canPop() ? context.pop() : context.go(clubId == null ? '/clubs' : '/clubs/$clubId/feed');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final live = ref.watch(clubLiveModeProvider);
    if (live != true) {
      return RallyPage(
        appBar: RallyAppBar(title: l.postDetailTitle, showBack: true, onBack: _back),
        children: [
          if (live == false)
            RallyStateView(
              icon: Symbols.article_rounded,
              title: l.feedSignInTitle,
              message: l.feedSignInBody,
              primaryLabel: l.feedSignInCta,
              onPrimary: () => context.go('/login'),
            )
          else
            const ClubSkeleton(hero: false, cards: 2),
        ],
      );
    }
    final async = ref.watch(postProvider(widget.id));
    final post = async.value;
    if (post == null) {
      final e = async.error;
      final gone = e is ApiException && (e.code == 'POST_NOT_FOUND' || e.code == 'NOT_FOUND' || e.status == 404);
      return RallyPage(
        appBar: RallyAppBar(title: l.postDetailTitle, showBack: true, onBack: _back),
        children: [
          if (e == null)
            const ClubSkeleton(hero: false, cards: 2)
          else if (gone)
            RallyStateView(
              key: const Key('post_not_found'),
              icon: Symbols.article_rounded,
              title: l.feedErrNotFound,
              message: '',
              primaryLabel: l.commonBack,
              onPrimary: _back,
            )
          else
            ClubErrorView(error: e, onRetry: () => ref.invalidate(postProvider(widget.id))),
        ],
      );
    }
    return _build(post);
  }

  Widget _build(PostDto post) {
    final l = context.l10n;
    final meId = ref.watch(feedMeIdProvider);
    final isMe = meId != null && post.author.id == meId;
    final rKey = reactionKey('post', post.id);
    final snap = effectiveReaction(ref.watch(reactionOverridesProvider.select((m) => m[rKey])), post.reactions);
    final first = ref.watch(postCommentsProvider((widget.id, _sortApi, null)));
    final pages = [first, for (final c in _cursors) ref.watch(postCommentsProvider((widget.id, _sortApi, c)))];
    final comments = [
      for (final p in pages)
        if (p.value != null) ...p.value!.items,
    ];
    final next = pages.last.value?.nextCursor;
    final count = first.value?.total ?? post.commentCount;
    final meta = [feedTimeAgo(context, post.createdAt), feedTypeLabel(context, post.type), if (post.editedAt != null) l.feedEdited].join(' · ');
    final mix = snap.mix;
    final sections = <Widget>[
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FeedPostFlags(post: post),
            FeedAuthorRow(
              author: post.author,
              isMe: isMe,
              nameSize: 14.5,
              gap: 12,
              meta: meta,
              chips: feedRoleChips(context, post.author, isMe: isMe, withElo: true),
            ),
            if (post.body != null) ...[
              const SizedBox(height: 12),
              FeedRichText(
                post.body!,
                style: AppText.body.copyWith(fontSize: 15, height: 23 / 15),
                mentionColor: AppColors.court600,
              ),
            ],
            FeedPostAttachments(post: post, clubId: post.clubId, detailed: true),
            const SizedBox(height: 16),
            Row(
              children: [
                if (mix.isNotEmpty) ...[
                  Text(mix.take(3).map((k) => k.emoji).join(), style: const TextStyle(fontSize: 15, height: 1)),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: _Bumping(key: const Key('post_reaction_total'), value: snap.count, suffix: l.postLikesSuffix),
                ),
                const SizedBox(width: 8),
                const Spacer(),
                Flexible(
                  child: _Bumping(value: count, suffix: l.postCommentsSuffix, key: ValueKey('c$_bump')),
                ),
              ],
            ),
            if (post.can.react) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final k in ReactionKind.values) ...[
                    if (k != ReactionKind.values.first) const SizedBox(width: 6),
                    Expanded(
                      child: _ReactTile(
                        key: Key('post_react_${k.api}'),
                        kind: k,
                        count: snap.counts[k] ?? 0,
                        on: snap.mine == k,
                        onTap: (ctx) => _react(ctx, snap, k),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(l.postComments, style: AppText.section),
                const SizedBox(width: 6),
                RallyChip(label: fmtInt(count))
                    .animate(key: ValueKey('chip$_bump'), autoPlay: _bump > 0, value: _bump > 0 ? 0 : 1)
                    .custom(
                      duration: 400.ms,
                      curve: AppMotion.spring,
                      builder: (_, v, child) => Transform.scale(scale: 1 + .35 * (1 - (2 * v - 1).abs()), child: child),
                    ),
                const Spacer(),
                _SortSeg(
                  value: _sort,
                  onChanged: (s) => setState(() {
                    _sort = s;
                    _cursors.clear();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (first.value == null)
              first.hasError
                  ? ClubErrorView(error: first.error!, onRetry: () => ref.invalidate(postCommentsProvider))
                  : const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator.adaptive()),
                    )
            else if (comments.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(post.allowComments ? l.feedNoComments : l.feedCommentsOff, key: const Key('post_no_comments'), style: AppText.small),
              )
            else
              Column(
                key: ValueKey(_sort),
                children: [
                  for (final (i, c) in comments.indexed)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
                      child: FeedCommentTile(key: ValueKey(c.id), comment: c, onReply: _reply, freshId: _freshId, freshKey: _freshKey),
                    ),
                ],
              ).animate(key: ValueKey(_sort)).fadeIn(duration: 300.ms),
            if (next != null && !pages.last.isLoading)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: RallyButton(
                  key: const Key('post_more_comments'),
                  label: l.feedLoadMoreComments,
                  variant: ButtonVariant.ghost,
                  size: ButtonSize.sm,
                  expand: true,
                  onPressed: () => setState(() => _cursors.add(next)),
                ),
              ),
          ],
        ),
      ),
    ];
    final canComment = post.allowComments && post.can.comment;
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.postDetailKicker(post.clubName),
        title: l.postDetailTitle,
        showBack: true,
        onBack: () => _back(post.clubId),
        actions: [
          if (post.can.any)
            FeedMoreButton(
              key: const Key('feed_more'),
              onTap: () => showPostMenu(context, ref, post, onDeleted: () => _back(post.clubId)),
            ),
        ],
      ),
      bottomBar: canComment
          ? _CommentComposer(
              controller: _input,
              focus: _focus,
              initials: ref.watch(myProfileProvider).value?.initials ?? '',
              replyName: _replyTo?.author.displayName,
              onCancelReply: _cancelReply,
              onSend: _send,
              sent: _sent,
              busy: _sending,
            )
          : null,
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }
}

/// Compact `.seg !p-[3px]` 168px wide, 30px buttons, 12px labels, sliding white thumb.
class _SortSeg extends StatelessWidget {
  const _SortSeg({required this.value, required this.onChanged});
  final _Sort value;
  final ValueChanged<_Sort> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    width: 168,
    height: 36,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
    child: Stack(
      children: [
        AnimatedAlign(
          duration: AppMotion.base,
          curve: AppMotion.spring,
          alignment: value == _Sort.top ? Alignment.centerLeft : Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: .5,
            heightFactor: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final (s, l) in [(_Sort.top, context.l10n.postSortTop), (_Sort.latest, context.l10n.postSortLatest)])
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(s),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: AppMotion.fast,
                      style: AppText.label.copyWith(fontSize: 12, color: s == value ? AppColors.ink900 : AppColors.muted),
                      child: Text(l),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Bumping extends StatelessWidget {
  const _Bumping({super.key, required this.value, required this.suffix});
  final int value;
  final String suffix;
  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      style: AppText.small,
      children: [
        TextSpan(text: fmtInt(value), style: AppText.smallStrong),
        TextSpan(text: suffix),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  ).animate(key: ValueKey(value)).scaleXY(begin: 1.15, end: 1, duration: 400.ms, curve: AppMotion.spring);
}

class _ReactTile extends StatelessWidget {
  const _ReactTile({super.key, required this.kind, required this.count, required this.on, required this.onTap});
  final ReactionKind kind;
  final int count;
  final bool on;
  final void Function(BuildContext) onTap;
  @override
  Widget build(BuildContext context) => Builder(
    builder: (ctx) => Semantics(
      button: true,
      selected: on,
      label: feedReactionLabel(context, kind),
      child: PressScale(
        scale: .92,
        onTap: () => onTap(ctx),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          height: 48,
          decoration: BoxDecoration(
            color: on ? AppColors.court100 : AppColors.ink100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? AppColors.court600 : Colors.transparent, width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedRotation(
                turns: on ? -8 / 360 : 0,
                duration: 350.ms,
                curve: AppMotion.spring,
                child: AnimatedScale(
                  scale: on ? 1.2 : 1,
                  duration: 350.ms,
                  curve: AppMotion.spring,
                  child: Text(kind.emoji, style: const TextStyle(fontSize: 20)),
                ),
              ),
              const SizedBox(width: 6),
              Text(fmtInt(count), style: AppText.num(13, color: on ? AppColors.court700 : AppColors.text)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CommentComposer extends StatelessWidget {
  const _CommentComposer({
    required this.controller,
    required this.focus,
    required this.initials,
    required this.replyName,
    required this.onCancelReply,
    required this.onSend,
    required this.sent,
    required this.busy,
  });
  final TextEditingController controller;
  final String initials;
  final bool busy;
  final FocusNode focus;
  final String? replyName;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;
  final int sent;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 10 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .94),
          border: const Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: AppMotion.fast,
              curve: AppMotion.easeOut,
              child: replyName == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Symbols.reply_rounded, size: 16, color: AppColors.court600),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: AppText.small,
                                children: [
                                  TextSpan(text: context.l10n.postReplyingTo),
                                  TextSpan(text: replyName, style: AppText.smallStrong),
                                ],
                              ),
                            ),
                          ),
                          FeedIconBtn(
                            icon: Symbols.close_rounded,
                            size: 44,
                            iconSize: 18,
                            color: AppColors.muted,
                            tooltip: context.l10n.commonCancel,
                            onTap: onCancelReply,
                          ),
                        ],
                      ),
                    ),
            ),
            Row(
              children: [
                RallyAvatar(initials: initials, me: true, size: AvatarSize.sm),
                const SizedBox(width: 8),
                Expanded(
                  child: ListenableBuilder(
                    listenable: focus,
                    builder: (_, _) => TextField(
                      key: const Key('post_comment_input'),
                      controller: controller,
                      focusNode: focus,
                      maxLength: feedCommentMax,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      style: AppText.body,
                      decoration: InputDecoration(
                        hintText: context.l10n.postCommentHint,
                        counterText: '',
                        isDense: true,
                        filled: true,
                        fillColor: focus.hasFocus ? Colors.white : AppColors.ink50,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(color: AppColors.line, width: 1.5),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(color: AppColors.line, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(color: AppColors.court600, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (_, v, _) {
                    final enabled = v.text.trim().isNotEmpty && !busy;
                    return AnimatedOpacity(
                      duration: AppMotion.fast,
                      opacity: enabled ? 1 : .35,
                      child: Semantics(
                        button: true,
                        label: context.l10n.postCommentSend,
                        child: GestureDetector(
                          key: const Key('post_comment_send'),
                          onTap: enabled ? onSend : null,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: AppColors.court600, shape: BoxShape.circle, boxShadow: enabled ? AppShadows.court : null),
                            child: const Icon(Symbols.send_rounded, fill: 1, size: 20, color: Colors.white)
                                .animate(key: ValueKey(sent), autoPlay: sent > 0, value: sent > 0 ? 0 : 1)
                                .moveX(begin: 14, end: 0, duration: 450.ms, curve: AppMotion.spring)
                                .moveY(begin: -14, end: 0, duration: 450.ms, curve: AppMotion.spring)
                                .fadeIn(duration: 250.ms),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
