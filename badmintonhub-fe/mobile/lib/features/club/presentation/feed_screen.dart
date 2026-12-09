// Bảng tin CLB — mirrors prototype/pages/club/feed.html, on F09 (GET /clubs/{id}/feed?type=&cursor=).
// Club tabs · Stories (sắp có) · composer · lọc loại bài · bài ghim first, then newest; "Xem bài cũ hơn" pages with
// next_cursor. Reactions: tap = 👍, long-press = picker (optimistic PUT / DELETE /reactions); "⋯" = PostOut.can menu.
// Signed out: a sign-in prompt (no sample posts).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../notifications/presentation/notification_bell.dart';
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../data/club_providers.dart';
import '../data/feed_models.dart';
import '../data/feed_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/feed_media_view.dart';
import 'widgets/feed_parts.dart';
import 'widgets/feed_post_menu.dart';
import 'widgets/feed_reactions.dart';
import 'widgets/feed_video_frame.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  FeedType? _filter;

  /// Cursors of the pages loaded after the first one ("Xem bài cũ hơn").
  final _cursors = <String>[];

  void _setFilter(FeedType? f) => setState(() {
    _filter = f;
    _cursors.clear();
  });

  void _retry() {
    _cursors.clear();
    ref.invalidate(clubFeedProvider);
  }

  RallyAppBar _appBar({String? kicker}) => RallyAppBar(
    kicker: kicker,
    title: context.l10n.clubTabFeed,
    showBack: true,
    onBack: () => context.go('/clubs/${widget.id}'),
    actions: [
      if (ref.watch(clubCanProvider((widget.id, 'feed.moderate'))))
        RallyIconButton(icon: Symbols.flag_rounded, tooltip: context.l10n.feedReportsEntry, onPressed: () => context.push('/clubs/${widget.id}/reports')),
      const NotificationBell(),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final live = ref.watch(clubLiveModeProvider);
    if (live == null) {
      return RallyPage(appBar: _appBar(), children: const [ClubSkeleton(hero: false, cards: 2)]);
    }
    if (!live) {
      return RallyPage(
        appBar: _appBar(),
        children: [
          ClubTabBar(active: ClubTab.feed, clubId: widget.id, bleed: true),
          RallyStateView(
            key: const Key('feed_signed_out'),
            icon: Symbols.forum_rounded,
            title: l.feedSignInTitle,
            message: l.feedSignInBody,
            primaryLabel: l.feedSignInCta,
            onPrimary: () => context.go('/login'),
          ),
        ],
      );
    }

    final clubName = ref.watch(clubDetailProvider(widget.id)).value?.name;
    final canPost = ref.watch(clubCanProvider((widget.id, 'feed.post')));
    final first = ref.watch(clubFeedProvider((widget.id, _filter, null)));
    final pages = [first, for (final c in _cursors) ref.watch(clubFeedProvider((widget.id, _filter, c)))];
    final posts = [
      for (final p in pages)
        if (p.value != null) ...p.value!.items,
    ];
    final last = pages.last;
    final next = last.value?.nextCursor;
    final inShell = StatefulNavigationShell.maybeOf(context) != null;
    final ios = isIOS(context);
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w);

    final forbidden = first.error is ApiException && (first.error as ApiException).code == 'FEED_FORBIDDEN';
    final sections = <Widget>[
      ClubTabBar(active: ClubTab.feed, clubId: widget.id),
      if (!forbidden) ...[const _Stories(), if (canPost) pad(_Composer(clubId: widget.id)), _FilterChips(value: _filter, onChanged: _setFilter)],
    ];

    final body = <Widget>[];
    if (first.value == null) {
      if (first.hasError) {
        body.add(
          pad(
            forbidden
                ? RallyStateView(key: const Key('feed_forbidden'), icon: Symbols.lock_person_rounded, title: l.feedForbiddenTitle, message: l.feedErrForbidden)
                : RallyCard(
                    child: ClubErrorView(error: first.error!, onRetry: _retry),
                  ),
          ),
        );
      } else {
        body.add(pad(const ClubSkeleton(hero: false, cards: 2)));
      }
    } else if (posts.isEmpty) {
      body.add(
        pad(
          RallyCard(
            key: const Key('feed_empty'),
            tone: CardTone.flat,
            child: Column(
              children: [
                const Icon(Symbols.inbox_rounded, size: 28, color: AppColors.muted),
                const SizedBox(height: 4),
                Text(_filter == null ? l.feedEmptyAll : l.feedEmptyFilter, style: AppText.label, textAlign: TextAlign.center),
                if (canPost)
                  Semantics(
                    button: true,
                    child: InkWell(
                      key: const Key('feed_write_first'),
                      onTap: () => context.push('/clubs/${widget.id}/posts/new${_filter == null ? '' : '?type=${_filter!.api}'}'),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Center(
                          child: Text(l.feedWriteFirst, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms),
        ),
      );
    } else {
      for (final (i, p) in posts.indexed) {
        body.add(
          KeyedSubtree(
            key: ValueKey('${_filter?.api}-${p.id}'),
            child: pad(
              i < 6
                  ? Reveal(
                      index: i + sections.length,
                      child: FeedPostCard(post: p, clubId: widget.id),
                    )
                  : FeedPostCard(post: p, clubId: widget.id),
            ),
          ),
        );
      }
      if (last.isLoading) {
        body.add(
          const Center(
            child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator.adaptive()),
          ),
        );
      } else if (last.hasError) {
        body.add(
          pad(
            RallyButton(
              label: l.commonRetry,
              icon: Symbols.refresh_rounded,
              variant: ButtonVariant.ghost,
              expand: true,
              onPressed: () => ref.invalidate(clubFeedProvider((widget.id, _filter, _cursors.isEmpty ? null : _cursors.last))),
            ),
          ),
        );
      } else if (next != null) {
        body.add(
          pad(
            RallyButton(
              key: const Key('feed_load_more'),
              label: l.feedLoadMore,
              icon: Symbols.expand_more_rounded,
              variant: ButtonVariant.ghost,
              expand: true,
              onPressed: () => setState(() => _cursors.add(next)),
            ),
          ),
        );
      } else {
        body.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Symbols.done_all_rounded, size: 20, color: AppColors.lime600),
                const SizedBox(width: 8),
                Flexible(child: Text(l.feedAllCaughtUp, style: AppText.small)),
              ],
            ),
          ),
        );
      }
    }

    return RallyPage(
      appBar: _appBar(kicker: clubName),
      // Keep the last card and the "all caught up" line clear of the floating "Viết bài" button.
      padding: EdgeInsets.fromLTRB(0, 8, 0, (inShell && ios ? 100 : 24) + (canPost && !forbidden ? 72 : 0)),
      floating: canPost && !forbidden
          ? Padding(
              padding: EdgeInsets.only(bottom: inShell && ios ? 84 : 0),
              child: _Fab(clubId: widget.id),
            )
          : null,
      children: [
        for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i]),
        ...body,
      ],
    );
  }
}

/// `.fab` — court-blue 56px, radius 18, springs in (scale .4 + 30px) after 250ms; press = scale .92.
class _Fab extends StatelessWidget {
  const _Fab({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) =>
      PressScale(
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
          )
          .animate(delay: 250.ms)
          .fadeIn(duration: 300.ms)
          .scaleXY(begin: .4, end: 1, duration: 600.ms, curve: AppMotion.spring)
          .moveY(begin: 30, end: 0, duration: 600.ms, curve: AppMotion.spring);
}

// ───────────── Stories (coming soon) ─────────────

/// saturate(.75) + opacity(.9) — `.story-soon`.
const _desat = ColorFilter.matrix(<double>[
  .8164, .1788, .0048, 0, 0, //
  .0532, .9420, .0048, 0, 0,
  .0532, .1788, .7680, 0, 0,
  0, 0, 0, .9, 0,
]);

/// Stories have no backend yet: only "Tin của bạn", dimmed, with a "Sắp có" chip (tap → toast).
class _Stories extends ConsumerWidget {
  const _Stories();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initials = ref.watch(myProfileProvider).value?.initials ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Text(context.l10n.feedStoriesTitle, style: AppText.section.copyWith(fontSize: 15)),
              const SizedBox(width: 6),
              RallyChip(label: context.l10n.feedSoon, tone: ChipTone.gold),
              const Spacer(),
              Text(context.l10n.feedNextRelease, style: AppText.small),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GestureDetector(
            onTap: () => showRallyToast(context, context.l10n.feedStoryComingSoon, icon: Symbols.auto_awesome_rounded),
            child: ColorFiltered(
              colorFilter: _desat,
              child: SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      padding: const EdgeInsets.all(.8),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFD6DAE6)),
                      child: Container(
                        decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
                        padding: const EdgeInsets.all(1.7),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: FittedBox(
                                child: RallyAvatar(initials: initials, me: true, size: AvatarSize.lg),
                              ),
                            ),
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
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.feedYourStory,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.text),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────── Composer ─────────────

class _Composer extends ConsumerWidget {
  const _Composer({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open([String q = '']) => context.push('/clubs/$clubId/posts/new$q');
    final initials = ref.watch(myProfileProvider).value?.initials ?? '';
    return RallyCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          GestureDetector(
            key: const Key('feed_composer'),
            onTap: open,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Row(
                children: [
                  RallyAvatar(initials: initials, me: true),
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
                child: FeedPillButton(
                  icon: Symbols.image_rounded,
                  iconColor: AppColors.court600,
                  label: context.l10n.clubWidgetsPhoto,
                  expand: true,
                  onTap: () => open('?type=moment&photos=1'),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FeedPillButton(
                  icon: Symbols.scoreboard_rounded,
                  iconColor: AppColors.gold600,
                  label: context.l10n.feedAttachMatch,
                  expand: true,
                  onTap: () => open('?sheet=match'),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FeedPillButton(
                  icon: Symbols.person_search_rounded,
                  iconColor: AppColors.lime600,
                  label: context.l10n.feedFindGame,
                  expand: true,
                  onTap: () => open('?type=${FeedType.findPartner.api}'),
                ),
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
  final FeedType? value;
  final ValueChanged<FeedType?> onChanged;

  static const _icons = {
    FeedType.moment: Symbols.photo_camera_rounded,
    FeedType.announcement: Symbols.campaign_rounded,
    FeedType.findPartner: Symbols.person_search_rounded,
    FeedType.qa: Symbols.help_rounded,
  };

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('feed_filters'),
    height: 34,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        FeedSelectChip(key: const Key('feed_filter_all'), label: context.l10n.commonAll, selected: value == null, onTap: () => onChanged(null)),
        for (final t in FeedType.values) ...[
          const SizedBox(width: 8),
          FeedSelectChip(key: Key('feed_filter_${t.api}'), label: feedTypeLabel(context, t), icon: _icons[t], selected: value == t, onTap: () => onChanged(t)),
        ],
      ],
    ),
  );
}

// ───────────── Posts ─────────────

/// One post in the feed (`PostOut`).
class FeedPostCard extends ConsumerWidget {
  const FeedPostCard({super.key, required this.post, required this.clubId});
  final PostDto post;
  final String clubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final p = post;
    final meId = ref.watch(feedMeIdProvider);
    final isMe = meId != null && p.author.id == meId;
    final key = reactionKey('post', p.id);
    final snap = effectiveReaction(ref.watch(reactionOverridesProvider.select((m) => m[key])), p.reactions);
    void openDetail() => context.push('/posts/${p.id}');
    final meta = [feedTimeAgo(context, p.createdAt), feedTypeLabel(context, p.type), if (p.editedAt != null) l.feedEdited].join(' · ');
    return Container(
      key: Key('feed_post_${p.id}'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: p.pinned
            ? const [
                BoxShadow(color: Color(0xFFFFE08A), spreadRadius: 1.5),
                BoxShadow(color: Color(0x59C98A00), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8)),
              ]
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
                Expanded(
                  child: Text(l.feedPinnedLabel(feedTypeLabel(context, p.type)), style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.gold600)),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          FeedPostFlags(post: p),
          FeedAuthorRow(
            author: p.author,
            isMe: isMe,
            meta: meta,
            trailing: p.can.any ? FeedMoreButton(key: const Key('feed_more'), onTap: () => showPostMenu(context, ref, p)) : null,
          ),
          if (p.body != null) ...[const SizedBox(height: 10), GestureDetector(onTap: openDetail, child: FeedRichText(p.body!))],
          FeedPostAttachments(post: p, clubId: clubId),
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 1, color: AppColors.ink100),
          const SizedBox(height: 10),
          Row(
            children: [
              FeedReactButton(
                key: Key('feed_react_${p.id}'),
                mine: snap.mine,
                enabled: p.can.react,
                onChanged: (k) => ref.read(feedActionsProvider).react('post', p.id, snap, k).catchError((Object e) {
                  if (context.mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
                  return snap;
                }),
              ),
              const SizedBox(width: 6),
              FeedPillButton(key: Key('feed_comments_${p.id}'), icon: Symbols.chat_bubble_rounded, label: fmtInt(p.commentCount), onTap: openDetail),
              const Spacer(),
              FeedReactSummary(key: Key('feed_react_sum_${p.id}'), snap: snap),
            ],
          ),
        ],
      ),
    );
  }
}

/// Status lines only the author / moderators see: "Đã bị ẩn", media still processing or failed; "Công khai".
class FeedPostFlags extends StatelessWidget {
  const FeedPostFlags({super.key, required this.post});
  final PostDto post;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = post;
    final chips = <Widget>[
      if (p.hidden)
        RallyChip(
          key: const Key('feed_hidden_chip'),
          label: p.hiddenReason == null ? l.feedHiddenLabel : l.feedHiddenReason(feedReasonLabel(context, p.hiddenReason!)),
          icon: Symbols.visibility_off_rounded,
          tone: ChipTone.coral,
        ),
      if (p.mediaFailed)
        RallyChip(label: l.feedMediaFailedLabel, icon: Symbols.error_rounded, tone: ChipTone.coral)
      else if (p.processing && p.video == null)
        RallyChip(key: const Key('feed_processing_chip'), label: l.feedProcessingPhotos, icon: Symbols.progress_activity_rounded, tone: ChipTone.gold),
      if (p.isPublic) RallyChip(label: l.feedPublicChip, icon: Symbols.public_rounded),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(spacing: 6, runSpacing: 6, children: chips),
    );
  }
}

/// Media, tags, venue, match and session of a post (feed card and detail share it).
class FeedPostAttachments extends StatelessWidget {
  const FeedPostAttachments({super.key, required this.post, required this.clubId, this.detailed = false});
  final PostDto post;
  final String clubId;
  final bool detailed;
  @override
  Widget build(BuildContext context) {
    final p = post;
    final video = p.video;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (p.tagged.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in p.tagged)
                GestureDetector(
                  onTap: t.isMember ? () => context.push('/players/${t.id}') : null,
                  child: RallyChip(label: '@${t.displayName}', tone: t.isMember ? ChipTone.court : ChipTone.neutral),
                ),
            ],
          ),
        ],
        if (p.venueName != null) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: p.venueId == null ? null : () => context.push('/venues/${p.venueId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Symbols.location_on_rounded, size: 16, color: AppColors.court600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      p.venueName!,
                      style: AppText.smallStrong.copyWith(color: AppColors.court700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (video != null) ...[const SizedBox(height: 12), FeedVideoFrame(media: video, processing: p.processing)],
        if (p.images.isNotEmpty) ...[const SizedBox(height: 12), FeedImageGrid(images: p.images, processing: p.processing)],
        if (p.match != null) ...[
          const SizedBox(height: 12),
          detailed ? FeedMatchHero(match: p.match!, clubId: clubId) : FeedMatchCard(match: p.match!, clubId: clubId),
        ],
        if (p.session != null) ...[const SizedBox(height: 12), _SessionAttach(session: p.session!)],
      ],
    );
  }
}

/// Attached session ("Tìm kèo"): title, time, live slots and fee per head → /sessions/:id.
class _SessionAttach extends StatelessWidget {
  const _SessionAttach({required this.session});
  final SessionCardDto session;
  @override
  Widget build(BuildContext context) {
    final s = session;
    final total = s.slotsTotal <= 0 ? 1 : s.slotsTotal;
    return RallyCard(
      key: Key('feed_session_${s.id}'),
      tone: CardTone.soft,
      onTap: () => context.push('/sessions/${s.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: '${fmtWeekdayShort(s.startAt)} ${fmtDate(s.startAt)}', icon: Symbols.event_rounded, tone: ChipTone.court),
              const SizedBox(width: 8),
              Text(fmtTime(s.startAt), style: AppText.num(12.5)),
            ],
          ),
          const SizedBox(height: 8),
          Text(s.title, style: AppText.h3, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: RallyProgressBar(value: (s.slotsTaken / total).clamp(0, 1).toDouble())),
              const SizedBox(width: 12),
              Text('${s.slotsTaken}/${s.slotsTotal}', style: AppText.num(12)),
              if (s.pricePerPerson != null) ...[
                const SizedBox(width: 12),
                Text(fmtMoney(s.pricePerPerson!), style: AppText.num(15, color: AppColors.court700)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
