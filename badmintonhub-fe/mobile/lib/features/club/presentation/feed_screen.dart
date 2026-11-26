// Bảng tin CLB — mirrors prototype/pages/club/feed.html.
// Club tabs (scroll with content) · Stories (sắp có) · composer · lọc loại bài · bài ghim · video moment · tìm kèo · hỏi đáp;
// reaction tap/long-press + emojis bay lên; video có thanh tiến trình; FAB "Viết bài" spring-in.
import '../../notifications/presentation/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/club_providers.dart';
import '../data/feed_mock.dart';
import 'widgets/club_async.dart';
import 'widgets/feed_parts.dart';
import 'widgets/feed_reactions.dart';
import 'widgets/feed_video_frame.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  FeedPostType? _filter;

  /// Signed in: F09 has no backend yet → "sắp ra mắt" under the real club name (never the sample posts).
  Widget _comingSoon() {
    final l = context.l10n;
    return RallyPage(
      appBar: RallyAppBar(
        kicker: ref.watch(clubDetailProvider(widget.id)).value?.name,
        title: l.clubTabFeed,
        showBack: true,
        onBack: () => context.go('/clubs/${widget.id}'),
        actions: const [NotificationBell()],
      ),
      children: [
        ClubTabBar(active: ClubTab.feed, clubId: widget.id, bleed: true),
        ClubComingSoon(
          icon: Symbols.forum_rounded,
          title: l.feedComingSoonTitle,
          message: l.feedComingSoonBody,
          actionLabel: l.feedComingSoonCta,
          onAction: () => context.go('/clubs/${widget.id}'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(clubLiveModeProvider) != false) return _comingSoon();
    final posts = ref.watch(feedPostsProvider);
    final shown = posts.where((p) => _filter == null || p.type == _filter).toList();
    final inShell = StatefulNavigationShell.maybeOf(context) != null;
    final ios = isIOS(context);
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w);
    final sections = <Widget>[
      ClubTabBar(active: ClubTab.feed, clubId: widget.id),
      const _Stories(),
      pad(_Composer(clubId: widget.id)),
      _FilterChips(value: _filter, onChanged: (f) => setState(() => _filter = f)),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: context.l10n.clubTabFeed,
        showBack: true,
        onBack: () => context.go('/clubs/${widget.id}'),
        actions: [
          RallyIconButton(icon: Symbols.search_rounded, tooltip: context.l10n.commonSearch, onPressed: () => context.push('/search')),
          const NotificationBell(),
        ],
      ),
      padding: EdgeInsets.fromLTRB(0, 8, 0, inShell ? (ios ? 100 : 24) : 24),
      floating: Padding(
        padding: EdgeInsets.only(bottom: inShell && ios ? 84 : 0),
        child: _Fab(clubId: widget.id),
      ),
      children: [
        for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i]),
        for (var i = 0; i < shown.length; i++)
          KeyedSubtree(
            key: ValueKey('${_filter?.name}-${shown[i].id}'),
            child: pad(
              _filter == null
                  ? Reveal(
                      index: i + sections.length,
                      child: _PostCard(post: shown[i], clubId: widget.id),
                    )
                  : _PostCard(post: shown[i], clubId: widget.id).animate().fadeIn(duration: 400.ms, curve: AppMotion.easeOut).moveY(begin: 12, end: 0, duration: 400.ms, curve: AppMotion.easeOut),
            ),
          ),
        if (shown.isEmpty)
          pad(
            RallyCard(
              tone: CardTone.flat,
              child: Column(
                children: [
                  const Icon(Symbols.inbox_rounded, size: 28, color: AppColors.muted),
                  const SizedBox(height: 4),
                  Text(context.l10n.feedEmptyFilter, style: AppText.label),
                  GestureDetector(
                    onTap: () => context.push('/clubs/${widget.id}/posts/new?type=${_filter!.name}'),
                    child: Text(context.l10n.feedWriteFirst, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 300.ms),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Symbols.done_all_rounded, size: 20, color: AppColors.lime600),
                const SizedBox(width: 8),
                Text(context.l10n.feedAllCaughtUp, style: AppText.small),
              ],
            ),
          ),
      ],
    );
  }
}

/// `.fab` — court-blue 56px, radius 18, springs in (scale .4 + 30px) after 250ms; press = scale .92.
class _Fab extends StatelessWidget {
  const _Fab({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) => PressScale(
    scale: .92,
    onTap: () => context.push('/clubs/$clubId/posts/new'),
    child: Semantics(
      button: true,
      label: context.l10n.feedWritePost,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.court600,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0xBF1E5BFF), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 14))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Symbols.edit_square_rounded, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Text(
              context.l10n.feedWritePost,
              style: AppText.button.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    ),
  ).animate(delay: 250.ms).fadeIn(duration: 300.ms).scaleXY(begin: .4, end: 1, duration: 600.ms, curve: AppMotion.spring).moveY(begin: 30, end: 0, duration: 600.ms, curve: AppMotion.spring);
}

// ───────────── Stories (coming soon) ─────────────

/// saturate(.75) + opacity(.9) — `.story-soon`.
const _desat = ColorFilter.matrix(<double>[
  .8164, .1788, .0048, 0, 0, //
  .0532, .9420, .0048, 0, 0,
  .0532, .1788, .7680, 0, 0,
  0, 0, 0, .9, 0,
]);

class _Stories extends StatelessWidget {
  const _Stories();
  @override
  Widget build(BuildContext context) {
    Widget story(Widget avatar, String label, {bool seen = false}) => SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            padding: const EdgeInsets.all(.8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: seen ? const Color(0xFFD6DAE6) : null,
              gradient: seen ? null : const SweepGradient(startAngle: 3.5, colors: [AppColors.lime400, AppColors.court600, AppColors.lime400]),
            ),
            child: Container(
              decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
              padding: const EdgeInsets.all(1.7),
              child: avatar,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.text),
          ),
        ],
      ),
    );
    Widget av(String ini, {int tint = 0, bool me = false}) => FittedBox(
      child: RallyAvatar(initials: ini, tint: tint, me: me, size: AvatarSize.lg),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Text('Story 24h', style: AppText.section.copyWith(fontSize: 15)),
              const SizedBox(width: 6),
              RallyChip(label: context.l10n.feedSoon, tone: ChipTone.gold),
              const Spacer(),
              Text(context.l10n.feedNextRelease, style: AppText.small),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => showRallyToast(context, context.l10n.feedStoryComingSoon, icon: Symbols.auto_awesome_rounded),
          child: ColorFiltered(
            colorFilter: _desat,
            child: SizedBox(
              height: 82,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  story(
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(child: av('TK', me: true)),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: AppColors.court600,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.paper, width: 2),
                            ),
                            child: const Icon(Symbols.add_rounded, size: 14, color: Colors.white, weight: 700),
                          ),
                        ),
                      ],
                    ),
                    context.l10n.feedYourStory,
                    seen: true,
                  ),
                  for (final id in feedStoryIds) ...[const SizedBox(width: 8), story(av(Canon.byId(id).initials, tint: Canon.byId(id).tint), Canon.byId(id).name, seen: id == 'VD' || id == 'MQ')],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────── Composer ─────────────

class _Composer extends StatelessWidget {
  const _Composer({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) {
    void open([String q = '']) => context.push('/clubs/$clubId/posts/new$q');
    return RallyCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          GestureDetector(
            onTap: open,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Row(
                children: [
                  const RallyAvatar(initials: 'TK', me: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 44,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(14)),
                      child: Text(
                        context.l10n.feedComposerHint,
                        style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FeedPillButton(icon: Symbols.videocam_rounded, iconColor: AppColors.court600, label: 'Video', expand: true, onTap: () => open('?type=moment&video=1')),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FeedPillButton(icon: Symbols.scoreboard_rounded, iconColor: AppColors.gold600, label: context.l10n.feedAttachMatch, expand: true, onTap: () => open('?sheet=match')),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FeedPillButton(icon: Symbols.person_search_rounded, iconColor: AppColors.lime600, label: context.l10n.feedFindGame, expand: true, onTap: () => open('?type=find')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.value, required this.onChanged});
  final FeedPostType? value;
  final ValueChanged<FeedPostType?> onChanged;

  static const _icons = {
    FeedPostType.moment: Symbols.photo_camera_rounded,
    FeedPostType.notice: Symbols.campaign_rounded,
    FeedPostType.find: Symbols.person_search_rounded,
    FeedPostType.qa: Symbols.help_rounded,
  };

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        FeedSelectChip(label: context.l10n.commonAll, selected: value == null, onTap: () => onChanged(null)),
        for (final t in FeedPostType.values) ...[const SizedBox(width: 8), FeedSelectChip(label: t.label, icon: _icons[t], selected: value == t, onTap: () => onChanged(t))],
      ],
    ),
  );
}

// ───────────── Posts ─────────────

class _PostCard extends StatefulWidget {
  const _PostCard({required this.post, required this.clubId});
  final FeedPost post;
  final String clubId;
  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard> {
  String? _mine;

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final author = p.author;
    void openDetail() => context.push('/posts/${p.id}');
    final more = p.pinned ? context.l10n.feedMoreActionsPinned : (author.isMe ? context.l10n.feedMoreActionsMine : context.l10n.feedMoreActionsOther);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: p.pinned
            ? const [BoxShadow(color: Color(0xFFFFE08A), spreadRadius: 1.5), BoxShadow(color: Color(0x59C98A00), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8))]
            : AppShadows.card,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (p.pinned) ...[
            Row(
              children: [
                const Icon(Symbols.push_pin_rounded, size: 16, fill: 1, color: AppColors.gold600),
                const SizedBox(width: 6),
                Text(context.l10n.feedPinnedLabel(p.type.label), style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.gold600)),
              ],
            ),
            const SizedBox(height: 12),
          ],
          FeedAuthorRow(
            player: author,
            meta: p.pinned ? '${p.meta} · ${author.tier}' : '${p.meta} · ${p.type.label}',
            trailing: FeedMoreButton(actions: more, icon: author.isMe ? Symbols.edit_rounded : Symbols.more_horiz_rounded),
          ),
          const SizedBox(height: 10),
          GestureDetector(onTap: openDetail, child: FeedRichText(p.body)),
          if (p.deadline != null) ...[const SizedBox(height: 12), _Deadline(deadline: p.deadline!)],
          if (p.videoSeconds != null) ...[
            const SizedBox(height: 12),
            FeedVideoFrame(
              seconds: p.videoSeconds!,
              caption: p.videoCaption ?? '',
              onFinished: () => showRallyToast(context, context.l10n.feedVideoEnded, icon: Symbols.replay_rounded),
            ),
          ],
          if (p.match != null) ...[const SizedBox(height: 12), FeedMatchCard(match: p.match!, clubId: widget.clubId)],
          if (p.attachTonight) ...[const SizedBox(height: 12), const _TonightAttach()],
          if (p.poll.isNotEmpty) ...[const SizedBox(height: 12), _Poll(options: p.poll)],
          if (p.topComment != null) ...[const SizedBox(height: 12), _TopComment(by: Canon.byId(p.topCommentBy!), text: p.topComment!, onTap: openDetail)],
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 1, color: AppColors.ink100),
          const SizedBox(height: 10),
          Row(
            children: [
              FeedReactButton(mine: _mine, onChanged: (e) => setState(() => _mine = e)),
              const SizedBox(width: 6),
              FeedPillButton(icon: Symbols.chat_bubble_rounded, label: '${p.comments}', onTap: openDetail),
              if (p.shareable) ...[
                const SizedBox(width: 6),
                FeedPillButton(
                  icon: Symbols.ios_share_rounded,
                  onTap: () => showRallyToast(context, context.l10n.feedLinkCopied, icon: Symbols.link_rounded),
                ),
              ],
              const Spacer(),
              FeedReactSummary(count: p.reactions, mix: p.mix, mine: _mine),
            ],
          ),
        ],
      ),
    );
  }
}

class _Deadline extends StatefulWidget {
  const _Deadline({required this.deadline});
  final String deadline;
  @override
  State<_Deadline> createState() => _DeadlineState();
}

class _DeadlineState extends State<_Deadline> {
  bool _joined = false;
  @override
  Widget build(BuildContext context) {
    final n = 14 + (_joined ? 1 : 0);
    return RallyCard(
      tone: CardTone.soft,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(14)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(context.l10n.feedDeadline, style: AppText.micro.copyWith(fontSize: 10, height: 1, letterSpacing: 0, color: AppColors.lime400)),
                const SizedBox(height: 1),
                Text(widget.deadline, style: AppText.num(17, color: Colors.white, height: 1)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.feedEventProgress(11, n, 24), style: AppText.label),
                const SizedBox(height: 6),
                RallyProgressBar(value: _joined ? n / 24 : .58),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RallyButton(
            label: _joined ? context.l10n.feedRegistered : context.l10n.feedRegister,
            icon: _joined ? Symbols.check_rounded : null,
            size: ButtonSize.sm,
            variant: _joined ? ButtonVariant.ghost : ButtonVariant.primary,
            onPressed: () {
              if (_joined) return;
              setState(() => _joined = true);
              showConfetti(context);
              feedCelebrate(context, context.l10n.feedRegisteredToast('Giải nội bộ tháng 12'));
            },
          ),
        ],
      ),
    );
  }
}

/// Attached session — `.card-dark` with rally-stripe "TỐI NAY", glass time chip, lime progress + money.
class _TonightAttach extends ConsumerWidget {
  const _TonightAttach();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(tonightSessionProvider);
    final n = s.registered.length;
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
        padding: const EdgeInsets.all(16),
        onTap: () => context.go('/sessions/${s.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RallyChip(
                  label: context.l10n.feedTonight,
                  tone: ChipTone.stripe,
                  leading: const LiveDot(color: AppColors.ink900, size: 8),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(fmtTimeRange(s.start, s.end), style: AppText.num(11.5, color: Colors.white)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(s.title, style: AppText.h3.copyWith(color: Colors.white)),
            Text('${s.venue} · ${s.courts} · Q7', style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: RallyProgressBar(value: n / s.capacity, color: AppColors.lime400, track: Colors.white.withValues(alpha: .12)),
                ),
                const SizedBox(width: 12),
                Text('$n/${s.capacity}', style: AppText.num(12, color: Colors.white)),
                const SizedBox(width: 12),
                Text(fmtMoney(s.feePerPerson(s.capacity)), style: AppText.num(16, color: AppColors.lime400)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Poll extends StatelessWidget {
  const _Poll({required this.options});
  final List<FeedPollOption> options;
  @override
  Widget build(BuildContext context) {
    final total = options.fold<int>(0, (a, b) => a + b.votes);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: PressScale(
              scale: .97,
              onTap: () => showRallyToast(context, context.l10n.feedVotedToast(options[i].label), icon: Symbols.how_to_vote_rounded),
              child: RallyCard(
                tone: CardTone.soft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(options[i].label, style: AppText.label),
                    const SizedBox(height: 8),
                    RallyProgressBar(value: options[i].votes / total, height: 6),
                    const SizedBox(height: 4),
                    Text(context.l10n.feedPollVotes(fmtPercent(options[i].votes / total), options[i].votes), style: AppText.small.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TopComment extends StatelessWidget {
  const _TopComment({required this.by, required this.text, required this.onTap});
  final Player by;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.ink50, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RallyAvatar(initials: by.initials, tint: by.tint, size: AvatarSize.sm),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: AppText.body.copyWith(fontSize: 12.5, height: 1.45),
                children: [
                  TextSpan(
                    text: '${by.name} ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: text),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
