// Shared building blocks for Bảng tin / Bài viết / Tạo bài viết.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../data/feed_mock.dart';

/// Renders `**bold**` segments in bold.
class FeedRichText extends StatelessWidget {
  const FeedRichText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final base = style ?? AppText.body.copyWith(height: 21 / 14);
    final parts = text.split('**');
    return Text.rich(TextSpan(style: base, children: [
      for (var i = 0; i < parts.length; i++)
        TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null),
    ]));
  }
}

/// Small 20px role / tier chip (`.role`).
class FeedRoleChip extends StatelessWidget {
  const FeedRoleChip(this.label, {super.key, this.tone = ChipTone.neutral, this.icon});
  final String label;
  final ChipTone tone;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      ChipTone.court => (AppColors.court100, AppColors.court700),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      ChipTone.ink => (AppColors.ink900, Colors.white),
      _ => (AppColors.ink100, AppColors.ink700),
    };
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 3)],
        Text(label, style: AppText.smallStrong.copyWith(fontSize: 10.5, color: fg)),
      ]),
    );
  }
}

/// Role chips for a player as shown in the feed.
List<Widget> feedRoleChips(Player p, {bool showTier = true, bool withElo = false}) => [
      if (p.isMe) const FeedRoleChip('Bạn', tone: ChipTone.ink),
      if (p.role == ClubRole.chairman) const FeedRoleChip('Chủ nhiệm', tone: ChipTone.gold, icon: Symbols.shield_person_rounded),
      if (p.role == ClubRole.proCommittee) const FeedRoleChip('Ban chuyên môn', tone: ChipTone.court),
      if (showTier && p.role != ClubRole.chairman && !p.isMe) FeedRoleChip(withElo ? '${p.tier} · ${fmtElo(p.elo ?? 0)}' : p.tier),
    ];

/// Author row: avatar + name + chips + meta line + optional trailing.
class FeedAuthorRow extends StatelessWidget {
  const FeedAuthorRow({super.key, required this.player, required this.meta, this.trailing, this.chips});
  final Player player;
  final String meta;
  final Widget? trailing;
  final List<Widget>? chips;
  @override
  Widget build(BuildContext context) => Row(children: [
        GestureDetector(
          onTap: player.isMe ? () => context.go('/me') : () => context.push('/players/${player.id}'),
          child: RallyAvatar(initials: player.initials, tint: player.tint, me: player.isMe),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(player.name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              ...?chips,
              if (chips == null) ...feedRoleChips(player),
            ]),
            const SizedBox(height: 2),
            Text(meta, style: AppText.small),
          ]),
        ),
        ?trailing,
      ]);
}

/// "⋯" more button that shows a toast with the available actions.
class FeedMoreButton extends StatelessWidget {
  const FeedMoreButton({super.key, required this.actions, this.icon = Symbols.more_horiz_rounded});
  final String actions;
  final IconData icon;
  @override
  Widget build(BuildContext context) => RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: 'Tuỳ chọn', color: AppColors.muted, onPressed: () => showRallyToast(context, actions, icon: icon));
}

/// Attached ranked match (soft card) → club leaderboard.
class FeedMatchCard extends StatelessWidget {
  const FeedMatchCard({super.key, required this.match, this.detailed = false});
  final FeedMatch match;
  final bool detailed;
  @override
  Widget build(BuildContext context) {
    String name(String id) => id == Canon.me.id ? Canon.me.name : Canon.byId(id).name;
    final names = AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w800);
    return RallyCard(
      tone: CardTone.soft,
      onTap: () => context.go('/clubs/smashers-q7/leaderboard'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const RallyChip(label: 'Đôi nam · Xếp hạng', tone: ChipTone.court),
          const SizedBox(width: 8),
          Expanded(child: Text('${match.when} · ${detailed ? 'Sân ' : ''}${match.venue}', style: AppText.small.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
          RallyChip(label: '${fmtSigned(match.eloDelta)} Elo', icon: Symbols.arrow_upward_rounded, tone: ChipTone.limeSoft),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (detailed) ...[Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle)), const SizedBox(width: 5)],
                Text(name(match.teamA[0]), style: names),
              ]),
              Text(name(match.teamA[1]), style: AppText.small),
              if (detailed) Text('THẮNG', style: AppText.micro.copyWith(color: AppColors.court600)),
            ]),
          ),
          Text.rich(TextSpan(style: AppText.num(detailed ? 30 : 26, height: 1), children: [
            TextSpan(text: match.score.split('–')[0]),
            TextSpan(text: ' – ', style: TextStyle(color: AppColors.muted.withValues(alpha: .8))),
            TextSpan(text: match.score.split('–')[1]),
          ])),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(name(match.teamB[0]), style: names.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700)),
              Text(name(match.teamB[1]), style: AppText.small),
              if (detailed) Text('THUA', style: AppText.micro),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        if (detailed) ...[
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < match.games.length; i++)
              Text.rich(TextSpan(style: AppText.small, children: [
                TextSpan(text: 'G${i + 1} '),
                TextSpan(text: match.games[i], style: AppText.num(12.5, color: AppColors.text)),
              ])),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text('Kỳ vọng thắng ${match.expectedWin}% · K = 32', style: AppText.small.copyWith(fontSize: 11.5))),
            Text('Xem bảng xếp hạng ›', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
          ]),
        ] else
          Row(children: [
            Expanded(child: Text(match.games.join(' · '), style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted))),
            Text('Xem BXH ›', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
          ]),
      ]),
    );
  }
}

/// Fire a success toast plus a little 🎉 burst from [context].
void feedCelebrate(BuildContext context, String message) {
  showRallyToast(context, message, icon: Symbols.celebration_rounded);
}
