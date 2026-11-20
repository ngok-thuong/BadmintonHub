// Bảng tin CLB — mirrors prototype/pages/club/feed.html.
// Stories (sắp có) · composer · lọc loại bài · bài ghim · video moment · tìm kèo · hỏi đáp; reaction tap/long-press; FAB "Viết bài".
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/feed_mock.dart';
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

  @override
  Widget build(BuildContext context) {
    final posts = ref.watch(feedPostsProvider);
    final shown = posts.where((p) => _filter == null || p.type == _filter).toList();
    final inShell = StatefulNavigationShell.maybeOf(context) != null;
    final sections = <Widget>[
      const _Stories(),
      _Composer(clubId: widget.id),
      _FilterChips(value: _filter, onChanged: (f) => setState(() => _filter = f)),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: 'Bảng tin',
        showBack: true,
        onBack: () => context.go('/clubs/${widget.id}'),
        actions: [
          RallyIconButton(icon: Symbols.search_rounded, tooltip: 'Tìm kiếm', onPressed: () => context.push('/search')),
          RallyIconButton(icon: Symbols.notifications_rounded, tooltip: 'Thông báo', badge: true, onPressed: () => context.go('/notifications')),
        ],
      ),
      top: ClubTabBar(active: ClubTab.feed, clubId: widget.id),
      gap: 14,
      floating: Padding(
        padding: EdgeInsets.only(bottom: inShell && isIOS(context) ? 84 : 0),
        child: FloatingActionButton.extended(
          heroTag: 'feed-fab',
          onPressed: () => context.push('/clubs/smashers-q7/posts/new'),
          backgroundColor: AppColors.court600,
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Symbols.edit_square_rounded, fill: 1),
          label: Text('Viết bài', style: AppText.button.copyWith(color: Colors.white)),
        ).animate().scaleXY(begin: .6, end: 1, delay: 300.ms, duration: 500.ms, curve: AppMotion.spring).fadeIn(delay: 300.ms),
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
        for (var i = 0; i < shown.length; i++)
          KeyedSubtree(
            key: ValueKey('${_filter?.name}-${shown[i].id}'),
            child: _PostCard(post: shown[i]).animate(delay: AppMotion.stagger * (i + (_filter == null ? 3 : 0))).fadeIn(duration: 400.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 400.ms, curve: AppMotion.easeOut),
          ),
        if (shown.isEmpty)
          RallyStateView(
            icon: Symbols.inbox_rounded,
            title: 'Chưa có bài ở mục này',
            message: 'Hãy là người mở đầu cho mục ${_filter!.label}.',
            primaryLabel: 'Viết bài đầu tiên',
            onPrimary: () => context.push('/clubs/smashers-q7/posts/new?type=${_filter!.name}'),
          ).animate().fadeIn(duration: 300.ms)
        else
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 60),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Symbols.done_all_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 6),
              Text('Bạn đã xem hết bài trong tuần', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
      ],
    );
  }
}

// ───────────── Stories (coming soon) ─────────────

class _Stories extends StatelessWidget {
  const _Stories();
  @override
  Widget build(BuildContext context) {
    Widget story(Widget avatar, String label, {bool seen = false}) => SizedBox(
          width: 64,
          child: Column(children: [
            Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: seen ? const Color(0xFFD6DAE6) : null,
                gradient: seen ? null : const SweepGradient(startAngle: 3.5, colors: [AppColors.lime400, AppColors.court600, AppColors.lime400]),
              ),
              child: Container(
                decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
                padding: const EdgeInsets.all(2.5),
                child: FittedBox(child: avatar),
              ),
            ),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.text)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(
        title: 'Story 24h',
        trailing: Row(children: [const RallyChip(label: 'Sắp có', tone: ChipTone.gold), const SizedBox(width: 8), Text('Bản sau', style: AppText.small)]),
      ),
      GestureDetector(
        onTap: () => showRallyToast(context, 'Story 24 giờ sẽ có ở bản sau', icon: Symbols.auto_awesome_rounded),
        child: Opacity(
          opacity: .9,
          child: SizedBox(
            height: 84,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                story(
                  Stack(clipBehavior: Clip.none, children: [
                    const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.lg),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(color: AppColors.court600, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 2)),
                        child: const Icon(Symbols.add_rounded, size: 14, color: Colors.white, weight: 700),
                      ),
                    ),
                  ]),
                  'Tin của bạn',
                  seen: true,
                ),
                for (final id in feedStoryIds) ...[
                  const SizedBox(width: 8),
                  story(RallyAvatar(initials: Canon.byId(id).initials, tint: Canon.byId(id).tint, size: AvatarSize.lg), Canon.byId(id).name, seen: id == 'VD'),
                ],
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

// ───────────── Composer ─────────────

class _Composer extends StatelessWidget {
  const _Composer({required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context) {
    void open([String q = '']) => context.push('/clubs/smashers-q7/posts/new$q');
    Widget quick(IconData icon, String label, Color color, String q) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => open(q),
            child: SizedBox(
              height: 36,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 19, color: color, fill: 1),
                const SizedBox(width: 5),
                Text(label, style: AppText.label.copyWith(fontSize: 12.5, color: AppColors.ink700)),
              ]),
            ),
          ),
        );
    return RallyCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Column(children: [
        InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Row(children: [
            const RallyAvatar(initials: 'TK', me: true),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 42,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text('Chia sẻ khoảnh khắc, tìm kèo…', style: AppText.body.copyWith(color: AppColors.muted)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1, color: AppColors.ink100),
        const SizedBox(height: 4),
        Row(children: [
          quick(Symbols.videocam_rounded, 'Video', AppColors.coral500, '?type=moment&video=1'),
          quick(Symbols.scoreboard_rounded, 'Gắn trận', AppColors.gold600, '?sheet=match'),
          quick(Symbols.person_search_rounded, 'Tìm kèo', AppColors.court600, '?type=find'),
        ]),
      ]),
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
          clipBehavior: Clip.none,
          children: [
            RallyChoiceChip(label: 'Tất cả', selected: value == null, onTap: () => onChanged(null)),
            for (final t in FeedPostType.values) ...[
              const SizedBox(width: 8),
              RallyChoiceChip(label: t.label, icon: _icons[t], selected: value == t, onTap: () => onChanged(t)),
            ],
          ],
        ),
      );
}

// ───────────── Posts ─────────────

class _PostCard extends StatefulWidget {
  const _PostCard({required this.post});
  final FeedPost post;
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
    final more = p.pinned ? 'Lưu · Bỏ ghim · Báo cáo' : (author.isMe ? 'Sửa · Xoá bài' : 'Lưu · Ẩn · Báo cáo');
    final card = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: p.pinned
            ? const [BoxShadow(color: Color(0xFFFFE08A), spreadRadius: 1.5), BoxShadow(color: Color(0x59C98A00), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8))]
            : AppShadows.card,
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p.pinned) ...[
          Row(children: [
            const Icon(Symbols.push_pin_rounded, size: 16, fill: 1, color: AppColors.gold600),
            const SizedBox(width: 4),
            Text('Bài ghim · ${p.type.label}', style: AppText.smallStrong.copyWith(color: AppColors.goldText)),
          ]),
          const SizedBox(height: 10),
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
            onFinished: () => showRallyToast(context, 'Hết video · chạm để xem lại', icon: Symbols.replay_rounded),
          ),
        ],
        if (p.match != null) ...[const SizedBox(height: 12), FeedMatchCard(match: p.match!)],
        if (p.attachTonight) ...[const SizedBox(height: 12), const _TonightAttach()],
        if (p.poll.isNotEmpty) ...[const SizedBox(height: 12), _Poll(options: p.poll)],
        if (p.topComment != null) ...[const SizedBox(height: 10), _TopComment(by: Canon.byId(p.topCommentBy!), text: p.topComment!, onTap: openDetail)],
        const SizedBox(height: 12),
        const Divider(height: 1, color: AppColors.ink100),
        const SizedBox(height: 6),
        Row(children: [
          FeedReactButton(mine: _mine, onChanged: (e) => setState(() => _mine = e)),
          _PillButton(icon: Symbols.chat_bubble_rounded, label: '${p.comments}', onTap: openDetail),
          if (p.shareable) _PillButton(icon: Symbols.ios_share_rounded, onTap: () => showRallyToast(context, 'Đã sao chép liên kết bài viết', icon: Symbols.link_rounded)),
          const Spacer(),
          FeedReactSummary(count: p.reactions, mix: p.mix, mine: _mine),
        ]),
      ]),
    );
    return card;
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, this.label, required this.onTap});
  final IconData icon;
  final String? label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: AppColors.ink700),
            if (label != null) ...[const SizedBox(width: 6), Text(label!, style: AppText.label.copyWith(color: AppColors.ink700))],
          ]),
        ),
      );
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
      color: AppColors.gold100,
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('HẠN', style: AppText.micro.copyWith(color: AppColors.goldText)),
            Text(widget.deadline, style: AppText.num(15)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Còn 11 ngày · $n/24 đã đăng ký', style: AppText.label.copyWith(fontSize: 12.5)),
            const SizedBox(height: 6),
            RallyProgressBar(value: n / 24, color: AppColors.gold500, track: Colors.white),
          ]),
        ),
        const SizedBox(width: 10),
        Builder(
          builder: (bctx) => RallyButton(
            label: _joined ? 'Đã đăng ký' : 'Đăng ký',
            icon: _joined ? Symbols.check_rounded : null,
            size: ButtonSize.sm,
            variant: _joined ? ButtonVariant.ghost : ButtonVariant.ink,
            onPressed: () {
              if (_joined) return;
              setState(() => _joined = true);
              feedFlyEmoji(bctx, '🎉', count: 6);
              feedCelebrate(context, 'Đã đăng ký Giải nội bộ tháng 12');
            },
          ),
        ),
      ]),
    );
  }
}

class _TonightAttach extends ConsumerWidget {
  const _TonightAttach();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(tonightSessionProvider);
    final n = s.registered.length;
    return RallyCard(
      tone: CardTone.flat,
      color: AppColors.court50,
      onTap: () => context.go('/sessions/${s.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const RallyChip(label: 'TỐI NAY', tone: ChipTone.stripe, leading: LiveDot(color: AppColors.ink900, size: 6)),
          const SizedBox(width: 8),
          Text(fmtTimeRange(s.start, s.end), style: AppText.num(13, color: AppColors.ink700)),
        ]),
        const SizedBox(height: 8),
        Text(s.title, style: AppText.h3),
        Text('${s.venue} · ${s.courts} · Q7', style: AppText.small),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: RallyProgressBar(value: n / s.capacity)),
          const SizedBox(width: 8),
          Text('$n/${s.capacity}', style: AppText.num(12)),
          const SizedBox(width: 12),
          Text(fmtMoney(s.feePerPerson(s.capacity)), style: AppText.num(15, color: AppColors.court600)),
        ]),
      ]),
    );
  }
}

class _Poll extends StatefulWidget {
  const _Poll({required this.options});
  final List<FeedPollOption> options;
  @override
  State<_Poll> createState() => _PollState();
}

class _PollState extends State<_Poll> {
  int? _voted;
  @override
  Widget build(BuildContext context) {
    final votes = [for (var i = 0; i < widget.options.length; i++) widget.options[i].votes + (_voted == i ? 1 : 0)];
    final total = votes.fold<int>(0, (a, b) => a + b);
    return Column(children: [
      for (var i = 0; i < widget.options.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            if (_voted == i) return;
            setState(() => _voted = i);
            showRallyToast(context, 'Đã bình chọn ${widget.options[i].label}', icon: Symbols.how_to_vote_rounded);
          },
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _voted == i ? AppColors.court50 : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _voted == i ? AppColors.court600 : AppColors.line, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(widget.options[i].label, style: AppText.label)),
                if (_voted == i) const Icon(Symbols.check_circle_rounded, size: 18, fill: 1, color: AppColors.court600),
              ]),
              const SizedBox(height: 6),
              RallyProgressBar(key: ValueKey('$i-${votes[i]}'), value: votes[i] / total, height: 6, color: i == 0 ? AppColors.court600 : AppColors.ink400),
              const SizedBox(height: 4),
              Text('${fmtPercent(votes[i] / total)} · ${votes[i]} phiếu', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ],
    ]);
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
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RallyAvatar(initials: by.initials, tint: by.tint, size: AvatarSize.sm),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F3F8),
                borderRadius: BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
              ),
              child: Text.rich(TextSpan(style: AppText.body.copyWith(fontSize: 13), children: [
                TextSpan(text: '${by.name} ', style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: text),
              ])),
            ),
          ),
        ]),
      );
}
