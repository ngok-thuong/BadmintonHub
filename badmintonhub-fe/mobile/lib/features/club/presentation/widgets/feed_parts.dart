// Shared building blocks for Bảng tin / Bài viết / Tạo bài viết.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_mock.dart';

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

/// Role chips for a player as shown in the feed.
List<Widget> feedRoleChips(BuildContext context, Player p, {bool showTier = true, bool withElo = false}) => [
  if (p.isMe) FeedRoleChip(context.l10n.clubWidgetsYou),
  if (p.role == ClubRole.chairman) FeedRoleChip(context.l10n.clubsRoleChairman, tone: ChipTone.gold, icon: Symbols.shield_person_rounded),
  if (p.role == ClubRole.proCommittee) FeedRoleChip(context.l10n.clubsRoleCommittee, tone: ChipTone.court),
  if (showTier && p.role != ClubRole.chairman && !p.isMe) FeedRoleChip(withElo ? '${p.tier} · ${fmtElo(p.elo ?? 0)}' : p.tier, tone: feedTierTone(p.tier)),
];

/// Tier chips are gold for Vàng, court for Bạch Kim (prototype `.chip-gold` / `.chip-court`).
ChipTone feedTierTone(String tier) => tier.startsWith('Vàng') ? ChipTone.gold : (tier.startsWith('Bạch Kim') ? ChipTone.court : ChipTone.neutral);

/// Author row: avatar + name + chips + meta line + optional trailing.
class FeedAuthorRow extends StatelessWidget {
  const FeedAuthorRow({super.key, required this.player, required this.meta, this.trailing, this.chips, this.nameSize = 14, this.gap = 10});
  final Player player;
  final double nameSize;
  final double gap;
  final String meta;
  final Widget? trailing;
  final List<Widget>? chips;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      GestureDetector(
        onTap: player.isMe ? () => context.go('/me') : () => context.push('/players/${player.id}'),
        child: RallyAvatar(initials: player.initials, tint: player.tint, me: player.isMe),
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
                  player.name,
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, fontSize: nameSize),
                ),
                ...?chips,
                if (chips == null) ...feedRoleChips(context, player),
              ],
            ),
            const SizedBox(height: 1),
            Text(meta, style: AppText.small.copyWith(fontSize: 11.5)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// "⋯" more button (`.icon-btn !w-9 !h-9`) that shows a toast with the available actions.
class FeedMoreButton extends StatelessWidget {
  const FeedMoreButton({super.key, required this.actions, this.icon = Symbols.more_horiz_rounded});
  final String actions;
  final IconData icon;
  @override
  Widget build(BuildContext context) => FeedIconBtn(
    icon: Symbols.more_horiz_rounded,
    size: 36,
    tooltip: context.l10n.commonMore,
    onTap: () => showRallyToast(context, actions, icon: icon),
  );
}

/// Round `.icon-btn`: hover tint rgba(11,16,38,.06), press scale .9 (spring).
class FeedIconBtn extends StatefulWidget {
  const FeedIconBtn({super.key, required this.icon, required this.onTap, this.size = 42, this.iconSize = 24, this.color = AppColors.ink900, this.bg, this.tooltip});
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
            decoration: BoxDecoration(color: widget.active ? AppColors.court100 : (_hover ? AppColors.ink100 : Colors.transparent), borderRadius: BorderRadius.circular(12)),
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

/// Attached ranked match (soft card) → club leaderboard.
class FeedMatchCard extends StatelessWidget {
  const FeedMatchCard({super.key, required this.match, required this.clubId, this.detailed = false});
  final FeedMatch match;
  final String clubId;
  final bool detailed;
  @override
  Widget build(BuildContext context) {
    String name(String id) => id == Canon.me.id ? Canon.me.name : Canon.byId(id).name;
    final names = AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w800);
    return RallyCard(
      tone: CardTone.soft,
      onTap: () => context.go('/clubs/$clubId/leaderboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: context.l10n.clubWidgetsDoublesRanked, tone: ChipTone.court),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${match.when} · ${detailed ? context.l10n.clubWidgetsVenuePrefix : ''}${match.venue}', style: AppText.small.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis),
              ),
              RallyChip(label: '${fmtSigned(match.eloDelta)} Elo', icon: Symbols.arrow_upward_rounded, tone: ChipTone.limeSoft),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (detailed) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(name(match.teamA[0]), style: names),
                      ],
                    ),
                    Text(name(match.teamA[1]), style: AppText.small),
                    if (detailed) Text(context.l10n.clubWidgetsWin, style: AppText.micro.copyWith(color: AppColors.court600)),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  style: AppText.num(detailed ? 30 : 26, height: 1),
                  children: [
                    TextSpan(text: match.score.split('–')[0]),
                    TextSpan(
                      text: ' – ',
                      style: TextStyle(color: AppColors.muted.withValues(alpha: .8)),
                    ),
                    TextSpan(text: match.score.split('–')[1]),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      name(match.teamB[0]),
                      style: names.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700),
                    ),
                    Text(name(match.teamB[1]), style: AppText.small),
                    if (detailed) Text('THUA', style: AppText.micro),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (detailed) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < match.games.length; i++)
                  Text.rich(
                    TextSpan(
                      style: AppText.small,
                      children: [
                        TextSpan(text: 'G${i + 1} '),
                        TextSpan(
                          text: match.games[i],
                          style: AppText.num(12.5, color: AppColors.text),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(context.l10n.clubWidgetsExpectedWin('${match.expectedWin}'), style: AppText.small.copyWith(fontSize: 11.5))),
                Text(context.l10n.clubWidgetsViewLeaderboard, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
              ],
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: Text(
                    match.games.join(' · '),
                    style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted),
                  ),
                ),
                Text('Xem BXH ›', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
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

/// Attached ranked match on the post detail — `.card-dark` with glass games row (G3 lime) and win/loss labels.
class FeedMatchHero extends StatelessWidget {
  const FeedMatchHero({super.key, required this.match, required this.clubId});
  final FeedMatch match;
  final String clubId;
  @override
  Widget build(BuildContext context) {
    String name(String id) => id == Canon.me.id ? Canon.me.name : Canon.byId(id).name;
    final w60 = Colors.white.withValues(alpha: .6);
    final scoreParts = match.score.split('–');
    return RallyTilt(
      maxDeg: 4,
      child: RallyHeroCard(
        padding: const EdgeInsets.all(16),
        onTap: () => context.go('/clubs/$clubId/leaderboard'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RallyChip(label: context.l10n.clubWidgetsDoublesRanked, tone: ChipTone.glass),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${match.when} · ${context.l10n.clubWidgetsVenuePrefix}${match.venue}', style: AppText.small.copyWith(fontSize: 11.5, color: w60)),
                ),
                RallyChip(label: '${fmtSigned(match.eloDelta)} Elo', icon: Symbols.arrow_upward_rounded, tone: ChipTone.lime),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            name(match.teamA[0]),
                            style: AppText.label.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(name(match.teamA[1]), style: AppText.small.copyWith(color: w60)),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 2),
                        child: Text(context.l10n.clubWidgetsWin, style: AppText.micro.copyWith(color: AppColors.lime400)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text.rich(
                  TextSpan(
                    style: AppText.num(34, color: Colors.white, height: 36 / 34),
                    children: [
                      TextSpan(text: scoreParts[0]),
                      TextSpan(
                        text: ' – ',
                        style: TextStyle(color: Colors.white.withValues(alpha: .4)),
                      ),
                      TextSpan(text: scoreParts[1]),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(name(match.teamB[0]), style: AppText.label.copyWith(fontSize: 13.5, color: Colors.white.withValues(alpha: .75))),
                      Text(name(match.teamB[1]), style: AppText.small.copyWith(color: w60)),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('THUA', style: AppText.micro.copyWith(color: Colors.white.withValues(alpha: .4))),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GlassPanel(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < match.games.length; i++)
                    Text.rich(
                      TextSpan(
                        style: AppText.num(12, weight: FontWeight.w500, color: i == 1 ? w60 : Colors.white),
                        children: [
                          TextSpan(text: 'G${i + 1} '),
                          TextSpan(
                            text: match.games[i],
                            style: TextStyle(fontWeight: FontWeight.w700, color: i == match.games.length - 1 ? AppColors.lime400 : null),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(context.l10n.clubWidgetsExpectedWin('${match.expectedWin}'), style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .7))),
                ),
                Text(context.l10n.clubWidgetsViewLeaderboard, style: AppText.smallStrong.copyWith(color: AppColors.lime400)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
