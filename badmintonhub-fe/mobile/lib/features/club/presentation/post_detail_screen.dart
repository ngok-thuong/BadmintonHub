// Bài viết — mirrors prototype/pages/club/post-detail.html.
// Video moment + attached match, one-per-user reactions (emoji flies up), 2-level comments, sticky composer with reply-to.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/club_providers.dart' show clubLiveModeProvider;
import '../data/feed_mock.dart';
import 'widgets/club_async.dart';
import 'widgets/feed_comments.dart';
import 'widgets/feed_parts.dart';
import 'widgets/feed_reactions.dart';
import 'widgets/feed_video_frame.dart';

enum _Sort { top, latest }

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _comments = feedDetailComments();
  final _fresh = <FeedComment>{};
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _freshKey = GlobalKey();
  FeedComment? _replyTo; // top-level thread
  String? _replyName;
  String? _mine;
  _Sort _sort = _Sort.top;
  int _count = 6;
  int _bump = 0;
  int _sent = 0;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _reply(FeedComment target) {
    final top = _comments.firstWhere((c) => c == target || c.replies.contains(target), orElse: () => target);
    final who = target.author.name;
    setState(() {
      _replyTo = top;
      _replyName = who;
      _input.text = target.author.isMe ? '' : '@$who ';
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    });
    _focus.requestFocus();
  }

  void _cancelReply() => setState(() {
    _replyTo = null;
    _replyName = null;
  });

  void _send() {
    final txt = _input.text.trim();
    if (txt.isEmpty) return;
    final c = FeedComment(authorId: Canon.me.id, time: context.l10n.postJustNow, text: txt, likes: 0);
    setState(() {
      if (_replyTo != null) {
        _replyTo!.replies.add(c);
      } else {
        _comments.add(c);
      }
      _fresh
        ..clear()
        ..add(c);
      _count++;
      _bump++;
      _sent++;
      _replyTo = null;
      _replyName = null;
      _input.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _freshKey.currentContext;
      if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: .5, duration: 450.ms, curve: AppMotion.easeOut);
    });
  }

  void _react(BuildContext from, String e) {
    final next = _mine == e ? null : e;
    setState(() => _mine = next);
    if (next != null) feedFlyEmoji(from, next, count: 5);
  }

  List<FeedComment> get _ordered {
    if (_sort == _Sort.top) return _comments;
    // newest first; comments added this session (minutesAgo 0) on top
    final l = [..._comments];
    int latest(FeedComment c) => [c.minutesAgo, ...c.replies.map((r) => r.minutesAgo)].reduce((a, b) => a < b ? a : b);
    l.sort((a, b) => latest(a).compareTo(latest(b)));
    return l;
  }

  void _back() => context.canPop() ? context.pop() : context.go('/clubs');

  @override
  Widget build(BuildContext context) {
    // Signed in: posts (F09) are not served yet → no sample post, an honest "sắp ra mắt".
    if (ref.watch(clubLiveModeProvider) != false) {
      return RallyPage(
        appBar: RallyAppBar(title: context.l10n.postDetailTitle, showBack: true, onBack: _back),
        children: [
          ClubComingSoon(icon: Symbols.article_rounded, title: context.l10n.postComingSoonTitle, message: context.l10n.postComingSoonBody, actionLabel: context.l10n.commonBack, onAction: _back),
        ],
      );
    }
    final post = ref.watch(feedPostByIdProvider(widget.id));
    final author = post.author;
    final sections = <Widget>[
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FeedAuthorRow(player: author, nameSize: 14.5, gap: 12, meta: context.l10n.postDetailMeta('${context.l10n.commonToday} 18:52', post.type.label), chips: feedRoleChips(context, author, withElo: true)),
            const SizedBox(height: 12),
            FeedRichText(
              post.body,
              style: AppText.body.copyWith(fontSize: 15, height: 23 / 15),
              mentionColor: AppColors.court600,
            ),
            if (post.videoSeconds != null) ...[const SizedBox(height: 12), FeedVideoFrame(seconds: post.videoSeconds!, caption: '${post.videoCaption} · game 3')],
            if (post.match != null) ...[const SizedBox(height: 12), FeedMatchHero(match: post.match!, clubId: Canon.smashers.id)],
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('👍🔥🏸', style: TextStyle(fontSize: 15, height: 1)),
                const SizedBox(width: 6),
                _Bumping(value: post.reactions + (_mine != null ? 1 : 0), suffix: context.l10n.postLikesSuffix),
                const Spacer(),
                _Bumping(value: _count, suffix: context.l10n.postCommentsSuffix, key: ValueKey('c$_bump')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (e, _) in feedReactions) ...[
                  if (e != feedReactions.first.$1) const SizedBox(width: 6),
                  Expanded(
                    child: _ReactTile(emoji: e, count: feedDetailReactionCounts[e]! + (_mine == e ? 1 : 0), on: _mine == e, onTap: (ctx) => _react(ctx, e)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(context.l10n.postComments, style: AppText.section),
                const SizedBox(width: 6),
                RallyChip(label: '$_count')
                    .animate(key: ValueKey('chip$_bump'), autoPlay: _bump > 0, value: _bump > 0 ? 0 : 1)
                    .custom(
                      duration: 400.ms,
                      curve: AppMotion.spring,
                      builder: (_, v, child) => Transform.scale(scale: 1 + .35 * (1 - (2 * v - 1).abs()), child: child),
                    ),
                const Spacer(),
                _SortSeg(value: _sort, onChanged: (s) => setState(() => _sort = s)),
              ],
            ),
            const SizedBox(height: 10),
            Column(
              key: ValueKey(_sort),
              children: [
                for (final (i, c) in _ordered.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
                    child: FeedCommentTile(key: ObjectKey(c), comment: c, onReply: _reply, fresh: _fresh, freshKey: _freshKey),
                  ),
              ],
            ).animate(key: ValueKey(_sort)).fadeIn(duration: 300.ms),
          ],
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.postDetailKicker('Smashers Q7'),
        title: context.l10n.postDetailTitle,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${Canon.smashers.id}/feed'),
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: context.l10n.commonShare,
            onPressed: () => showRallyToast(context, context.l10n.feedLinkCopied, icon: Symbols.link_rounded),
          ),
          FeedMoreButton(actions: context.l10n.feedMoreActionsOther),
        ],
      ),
      bottomBar: _CommentComposer(controller: _input, focus: _focus, replyName: _replyName, onCancelReply: _cancelReply, onSend: _send, sent: _sent),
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
  ).animate(key: ValueKey(value)).scaleXY(begin: 1.15, end: 1, duration: 400.ms, curve: AppMotion.spring);
}

class _ReactTile extends StatelessWidget {
  const _ReactTile({required this.emoji, required this.count, required this.on, required this.onTap});
  final String emoji;
  final int count;
  final bool on;
  final void Function(BuildContext) onTap;
  @override
  Widget build(BuildContext context) => Builder(
    builder: (ctx) => Semantics(
      button: true,
      selected: on,
      label: feedReactionLabel(emoji),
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
                  child: Text(emoji, style: const TextStyle(fontSize: 20)),
                ),
              ),
              const SizedBox(width: 6),
              Text('$count', style: AppText.num(13, color: on ? AppColors.court700 : AppColors.text)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CommentComposer extends StatelessWidget {
  const _CommentComposer({required this.controller, required this.focus, required this.replyName, required this.onCancelReply, required this.onSend, required this.sent});
  final TextEditingController controller;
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
                          GestureDetector(
                            onTap: onCancelReply,
                            child: const Icon(Symbols.close_rounded, size: 18, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
            ),
            Row(
              children: [
                const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
                const SizedBox(width: 8),
                Expanded(
                  child: ListenableBuilder(
                    listenable: focus,
                    builder: (_, _) => TextField(
                      controller: controller,
                      focusNode: focus,
                      maxLength: 500,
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
                    final enabled = v.text.trim().isNotEmpty;
                    return AnimatedOpacity(
                      duration: AppMotion.fast,
                      opacity: enabled ? 1 : .35,
                      child: GestureDetector(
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
