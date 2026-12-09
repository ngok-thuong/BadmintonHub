// Shared building blocks for Bảng tin / Bài viết / Tạo bài viết.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart' show ClubRole;
import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/data/auth_models.dart' show ApiException;
import '../../data/club_models.dart' show initialsOf, tintOf;
import '../../data/feed_models.dart';
import '../../data/feed_providers.dart' show feedAvatarUrlProvider;

/// Renders `**bold**` segments in bold.
class FeedRichText extends StatelessWidget {
  const FeedRichText(this.text, {super.key, this.style, this.mentionColor});
  final String text;
  final TextStyle? style;

  /// Colour for bold segments that start with "@" (post detail: court-600).
  final Color? mentionColor;
  @override
  Widget build(BuildContext context) {
    final base = style ?? AppText.body.copyWith(height: 21 / 14);
    final parts = text.split('**');
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd ? TextStyle(fontWeight: FontWeight.w700, color: parts[i].startsWith('@') ? mentionColor : null) : null,
            ),
        ],
      ),
    );
  }
}

/// Small 20px role / tier chip (`.role`).
class FeedRoleChip extends StatelessWidget {
  const FeedRoleChip(this.label, {super.key, this.tone = ChipTone.neutral, this.icon, this.fontSize = 10.5});
  final String label;
  final ChipTone tone;
  final IconData? icon;
  final double fontSize;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      ChipTone.court => (AppColors.court100, AppColors.court700),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      ChipTone.coral => (AppColors.coral100, AppColors.coral600),
      ChipTone.ink => (AppColors.ink900, Colors.white),
      _ => (AppColors.ink100, AppColors.ink700),
    };
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 1.5, color: fg, fill: 1), const SizedBox(width: 3)],
          Text(
            label,
            style: AppText.smallStrong.copyWith(fontSize: fontSize, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Role chips for a feed author (`role_label` / `tier` from the API).
List<Widget> feedRoleChips(BuildContext context, FeedAuthorDto a, {required bool isMe, bool showTier = true, bool withElo = false}) => [
  if (isMe) FeedRoleChip(context.l10n.clubWidgetsYou),
  if (a.role == ClubRole.chairman) FeedRoleChip(a.roleLabel ?? context.l10n.clubsRoleChairman, tone: ChipTone.gold, icon: Symbols.shield_person_rounded),
  if (a.role == ClubRole.proCommittee) FeedRoleChip(a.roleLabel ?? context.l10n.clubsRoleCommittee, tone: ChipTone.court),
  if (showTier && a.tier != null && a.role != ClubRole.chairman && !isMe)
    FeedRoleChip(withElo && a.rating != null ? '${a.tier} · ${fmtElo(a.rating!)}' : a.tier!, tone: feedTierTone(a.tier!)),
];

/// Tier chips are gold for Vàng, court for Bạch Kim (prototype `.chip-gold` / `.chip-court`).
ChipTone feedTierTone(String tier) => tier.startsWith('Vàng') ? ChipTone.gold : (tier.startsWith('Bạch Kim') ? ChipTone.court : ChipTone.neutral);

/// Avatar with the public `avatar_key` picture when there is one; the monogram otherwise (and while it loads).
class FeedAvatar extends ConsumerWidget {
  const FeedAvatar({super.key, required this.name, this.userId, this.avatarKey, this.isMe = false, this.size = AvatarSize.md});
  final String name;
  final String? userId, avatarKey;
  final bool isMe;
  final AvatarSize size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mono = RallyAvatar(initials: initialsOf(name), tint: userId == null ? 0 : tintOf(userId!), me: isMe, size: size);
    final url = ref.watch(feedAvatarUrlProvider(avatarKey));
    if (url == null) return mono;
    final d = RallyAvatar.diameter(size);
    return Stack(
      children: [
        mono,
        ClipOval(
          child: Image.network(url, width: d, height: d, fit: BoxFit.cover, semanticLabel: name, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        ),
      ],
    );
  }
}

/// Author row: avatar + name + chips + meta line + optional trailing.
class FeedAuthorRow extends StatelessWidget {
  const FeedAuthorRow({super.key, required this.author, required this.isMe, required this.meta, this.trailing, this.chips, this.nameSize = 14, this.gap = 10});
  final FeedAuthorDto author;
  final bool isMe;
  final double nameSize;
  final double gap;
  final String meta;
  final Widget? trailing;
  final List<Widget>? chips;
  @override
  Widget build(BuildContext context) {
    final open = isMe ? () => context.go('/me') : (author.id == null || author.deleted ? null : () => context.push('/players/${author.id}'));
    return Row(
      children: [
        GestureDetector(
          onTap: open,
          child: FeedAvatar(name: author.displayName, userId: author.id, avatarKey: author.avatarKey, isMe: isMe),
        ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    author.displayName,
                    style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, fontSize: nameSize),
                  ),
                  ...?chips,
                  if (chips == null) ...feedRoleChips(context, author, isMe: isMe),
                ],
              ),
              const SizedBox(height: 1),
              Text(meta, style: AppText.small.copyWith(fontSize: 11.5), maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// "⋯" more button (`.icon-btn !w-9 !h-9`) that opens the post / comment menu.
class FeedMoreButton extends StatelessWidget {
  const FeedMoreButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => FeedIconBtn(icon: Symbols.more_horiz_rounded, size: 44, tooltip: context.l10n.commonMore, onTap: onTap);
}

/// Feed label for a post type.
String feedTypeLabel(BuildContext context, FeedType t) => switch (t) {
  FeedType.moment => context.l10n.feedTypeMoment,
  FeedType.announcement => context.l10n.feedTypeAnnouncement,
  FeedType.findPartner => context.l10n.feedTypeFindPartner,
  FeedType.qa => context.l10n.feedTypeQa,
};

String feedReactionLabel(BuildContext context, ReactionKind k) => switch (k) {
  ReactionKind.like => context.l10n.feedReactLike,
  ReactionKind.fire => context.l10n.feedReactFire,
  ReactionKind.shuttle => context.l10n.feedReactShuttle,
  ReactionKind.haha => context.l10n.feedReactHaha,
};

String feedReasonLabel(BuildContext context, String reason) => switch (reason) {
  'spam' => context.l10n.feedReasonSpam,
  'harassment' => context.l10n.feedReasonHarassment,
  'sensitive' => context.l10n.feedReasonSensitive,
  'violence' => context.l10n.feedReasonViolence,
  'misinformation' => context.l10n.feedReasonMisinformation,
  'auto' => context.l10n.feedReasonAuto,
  _ => context.l10n.feedReasonOther,
};

String feedEventLabel(BuildContext context, String code) {
  final l = context.l10n;
  return switch (code) {
    'MS' => l.matchKindMs,
    'WS' => l.matchKindWs,
    'WD' => l.matchKindWd,
    'XD' => l.matchKindXd,
    _ => l.matchKindMd,
  };
}

/// "Vừa xong" · "12 phút trước" · "3 giờ trước" · "Hôm qua 21:40" · "18/11 19:30".
String feedTimeAgo(BuildContext context, DateTime at, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = n.difference(at);
  final l = context.l10n;
  if (d.inMinutes < 1) return l.postJustNow;
  if (d.inMinutes < 60) return l.feedTimeMinutes(d.inMinutes);
  final today = DateTime(n.year, n.month, n.day);
  if (!at.isBefore(today)) return l.feedTimeHours(d.inHours);
  if (!at.isBefore(today.subtract(const Duration(days: 1)))) return l.feedTimeYesterday(fmtTime(at));
  return '${fmtDate(at)} ${fmtTime(at)}';
}

/// User-facing text for a feed failure: F09 codes in Vietnamese (ARB), the server message otherwise.
String feedErrorText(BuildContext context, Object e) {
  final l = context.l10n;
  if (e is! ApiException) return l.clubLoadErrorMessage;
  return switch (e.code) {
    'POST_EMPTY' => l.feedErrPostEmpty,
    'POST_BODY_TOO_LONG' => l.feedErrBodyTooLong,
    'MEDIA_TOO_MANY' => l.feedErrMediaTooMany,
    'MEDIA_MIXED_NOT_ALLOWED' => l.feedErrMediaMixed,
    'POST_TYPE_FORBIDDEN' => l.feedErrTypeForbidden,
    'MATCH_TAG_FORBIDDEN' => l.feedErrMatchTag,
    'TAG_INVALID' => l.feedErrTagInvalid,
    'CONTENT_BLOCKED' => l.feedErrContentBlocked,
    'RATE_LIMITED' => l.feedErrRateLimited,
    'MEDIA_NOT_READY' => l.feedErrMediaNotReady,
    'MEDIA_FAILED' => l.feedErrMediaFailed,
    'MEDIA_TOO_LARGE' => l.feedErrMediaTooLarge,
    'MEDIA_UNSUPPORTED_TYPE' => l.feedErrMediaType,
    'MEDIA_UPLOAD_EXPIRED' => l.feedErrUploadExpired,
    'PIN_LIMIT_REACHED' => l.feedErrPinLimit,
    'POST_HIDDEN' => l.feedErrPostHidden,
    'REPORT_DUPLICATE' => l.feedErrReportDuplicate,
    'REPORT_SELF' => l.feedErrReportSelf,
    'COMMENTS_DISABLED' => l.feedErrCommentsDisabled,
    'COMMENT_BODY_INVALID' => l.feedErrCommentInvalid,
    'MEMBER_RESTRICTED_DEBT' => l.feedErrRestricted,
    'FEED_FORBIDDEN' => l.feedErrForbidden,
    'POST_NOT_FOUND' => l.feedErrNotFound,
    'REASON_REQUIRED' => l.feedErrReasonRequired,
    'PERMISSION_DENIED' => l.feedErrPermission,
    _ => e.message.isNotEmpty ? e.message : l.clubLoadErrorMessage,
  };
}

/// Round `.icon-btn`: hover tint rgba(11,16,38,.06), press scale .9 (spring).
class FeedIconBtn extends StatefulWidget {
  const FeedIconBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.iconSize = 24,
    this.color = AppColors.ink900,
    this.bg,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback onTap;
  final double size, iconSize;
  final Color color;
  final Color? bg;
  final String? tooltip;
  @override
  State<FeedIconBtn> createState() => _FeedIconBtnState();
}

class _FeedIconBtnState extends State<FeedIconBtn> {
  bool _hover = false, _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.tooltip,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? .9 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.spring,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.bg ?? (_hover ? const Color(0x0F0B1026) : Colors.transparent)),
            child: Icon(widget.icon, size: widget.iconSize, color: widget.color),
          ),
        ),
      ),
    ),
  );
}

/// `.pill-btn`: 36px, radius 12, 13px/700 ink-700; hover = ink-100, press = scale .94 (spring).
class FeedPillButton extends StatefulWidget {
  const FeedPillButton({super.key, this.icon, this.iconColor, this.label, required this.onTap, this.expand = false, this.iconSize = 20, this.active = false});
  final IconData? icon;
  final Color? iconColor;
  final String? label;
  final VoidCallback onTap;
  final bool expand;
  final double iconSize;
  final bool active;
  @override
  State<FeedPillButton> createState() => _FeedPillButtonState();
}

class _FeedPillButtonState extends State<FeedPillButton> {
  bool _hover = false, _down = false;
  @override
  Widget build(BuildContext context) {
    final fg = widget.active ? AppColors.court700 : AppColors.ink700;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? .94 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.spring,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: widget.active ? AppColors.court100 : (_hover ? AppColors.ink100 : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) Icon(widget.icon, size: widget.iconSize, color: widget.iconColor ?? fg),
                if (widget.icon != null && widget.label != null) const SizedBox(width: 6),
                if (widget.label != null) Text(widget.label!, style: AppText.label.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.chip.chip-lg.chip-select`: 32px, ink-100 → ink when active, 13px/700.
class FeedSelectChip extends StatelessWidget {
  const FeedSelectChip({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.trailing});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? trailing;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink700;
    return PressScale(
      onTap: onTap,
      scale: .95,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: selected ? AppColors.ink900 : AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 4)],
              Text(label, style: AppText.label.copyWith(color: fg)),
              if (trailing != null) ...[const SizedBox(width: 4), Text(trailing!, style: AppText.num(13, color: fg.withValues(alpha: .6)))],
            ],
          ),
        ),
      ),
    );
  }
}

/// Venue names usually already start with "Sân" (CANON: "Sân Thần Sơn"); never print it twice.
String _venueLabel(BuildContext context, String name, bool prefix) {
  final p = context.l10n.clubWidgetsVenuePrefix;
  return !prefix || name.toLowerCase().startsWith(p.trim().toLowerCase()) ? name : '$p$name';
}

/// Header of a match card: "18/11 · Sân Thần Sơn".
String _matchWhen(BuildContext context, MatchCardDto m, {bool venuePrefix = false}) =>
    [if (m.playedAt != null) fmtDate(m.playedAt!), if (m.venueName != null) _venueLabel(context, m.venueName!, venuePrefix)].join(' · ');

/// Elo chip of the post author (+18 lime / −11 coral), or the EC-03 status label.
Widget _matchBadge(BuildContext context, MatchCardDto m, {required bool dark}) {
  if (m.disputed || m.voided) {
    return RallyChip(label: m.disputed ? context.l10n.feedMatchDisputed : context.l10n.feedMatchVoid, icon: Symbols.gavel_rounded, tone: ChipTone.gold);
  }
  final d = m.authorDelta;
  if (d == null) return const SizedBox.shrink();
  return RallyChip(
    label: '${fmtSigned(d)} Elo',
    icon: d >= 0 ? Symbols.arrow_upward_rounded : Symbols.arrow_downward_rounded,
    tone: d >= 0 ? (dark ? ChipTone.lime : ChipTone.limeSoft) : ChipTone.coral,
  );
}

String _name(List<PlayerMiniDto> t, int i) => i < t.length ? t[i].displayName : '';

/// Attached match (soft card) → club leaderboard.
class FeedMatchCard extends StatelessWidget {
  const FeedMatchCard({super.key, required this.match, required this.clubId});
  final MatchCardDto match;
  final String clubId;
  @override
  Widget build(BuildContext context) {
    final m = match;
    final names = AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w800);
    final (a, b) = m.scoreParts;
    final bWon = m.winnerTeam == 'B';
    return RallyCard(
      key: Key('feed_match_${m.id}'),
      tone: CardTone.soft,
      onTap: () => context.go('/clubs/$clubId/leaderboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: feedEventLabel(context, m.eventType), tone: ChipTone.court),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_matchWhen(context, m), style: AppText.small.copyWith(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              _matchBadge(context, m, dark: false),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name(m.teamA, 0),
                      style: bWon ? names.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700) : names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (m.teamA.length > 1) Text(_name(m.teamA, 1), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  style: AppText.num(26, height: 1),
                  children: [
                    TextSpan(text: a),
                    TextSpan(
                      text: ' – ',
                      style: TextStyle(color: AppColors.muted.withValues(alpha: .8)),
                    ),
                    TextSpan(text: b),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _name(m.teamB, 0),
                      style: bWon ? names : names.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                    if (m.teamB.length > 1)
                      Text(_name(m.teamB, 1), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  m.games.join(' · '),
                  style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(context.l10n.feedViewLeaderboardShort, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fire a success toast plus a little 🎉 burst from [context].
void feedCelebrate(BuildContext context, String message) {
  showRallyToast(context, message, icon: Symbols.celebration_rounded);
}

/// `.row-scroll` — horizontal row that bleeds 16px past the page gutter on both sides.
class FeedBleedRow extends StatelessWidget {
  const FeedBleedRow({super.key, required this.height, required this.children, this.gap = 8});
  final double height;
  final double gap;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) => SizedBox(
      height: height,
      child: OverflowBox(
        maxWidth: c.maxWidth + 32,
        minWidth: c.maxWidth + 32,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(width: gap), children[i]],
          ],
        ),
      ),
    ),
  );
}

/// Attached match on the post detail — `.card-dark` with glass games row (last game lime) and win/loss labels.
class FeedMatchHero extends StatelessWidget {
  const FeedMatchHero({super.key, required this.match, required this.clubId});
  final MatchCardDto match;
  final String clubId;
  @override
  Widget build(BuildContext context) {
    final m = match;
    final l = context.l10n;
    final w60 = Colors.white.withValues(alpha: .6);
    final (a, b) = m.scoreParts;
    final bWon = m.winnerTeam == 'B';
    final settled = m.winnerTeam != null && !m.voided;
    Widget side(List<PlayerMiniDto> team, {required bool won, required bool end}) => Column(
      crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (won) ...[
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                _name(team, 0),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  fontSize: 13.5,
                  fontWeight: won ? FontWeight.w800 : FontWeight.w700,
                  color: won ? Colors.white : Colors.white.withValues(alpha: .75),
                ),
              ),
            ),
          ],
        ),
        if (team.length > 1)
          Text(
            _name(team, 1),
            style: AppText.small.copyWith(color: w60),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (settled)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              won ? l.clubWidgetsWin : l.feedMatchLose,
              style: AppText.micro.copyWith(color: won ? AppColors.lime400 : Colors.white.withValues(alpha: .4)),
            ),
          ),
      ],
    );
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
        key: Key('feed_match_hero_${m.id}'),
        padding: const EdgeInsets.all(16),
        onTap: () => context.go('/clubs/$clubId/leaderboard'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RallyChip(label: feedEventLabel(context, m.eventType), tone: ChipTone.glass),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _matchWhen(context, m, venuePrefix: true),
                    style: AppText.small.copyWith(fontSize: 11.5, color: w60),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _matchBadge(context, m, dark: true),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: side(m.teamA, won: settled && !bWon, end: false)),
                const SizedBox(width: 8),
                Text.rich(
                  TextSpan(
                    style: AppText.num(34, color: Colors.white, height: 36 / 34),
                    children: [
                      TextSpan(text: a),
                      TextSpan(
                        text: ' – ',
                        style: TextStyle(color: Colors.white.withValues(alpha: .4)),
                      ),
                      TextSpan(text: b),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: side(m.teamB, won: settled && bWon, end: true)),
              ],
            ),
            if (m.games.isNotEmpty) ...[
              const SizedBox(height: 12),
              GlassPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    for (var i = 0; i < m.games.length; i++)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              style: AppText.num(12, weight: FontWeight.w500, color: Colors.white),
                              children: [
                                TextSpan(text: 'G${i + 1} '),
                                TextSpan(
                                  text: m.games[i],
                                  style: TextStyle(fontWeight: FontWeight.w700, color: i == m.games.length - 1 ? AppColors.lime400 : null),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text(l.clubWidgetsViewLeaderboard, style: AppText.smallStrong.copyWith(color: AppColors.lime400)),
            ),
          ],
        ),
      ),
    );
  }
}
