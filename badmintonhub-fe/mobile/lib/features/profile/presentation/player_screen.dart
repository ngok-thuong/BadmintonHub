// Hồ sơ người chơi — mirrors prototype/pages/profile/player.html (route /players/:id). F02 UC-02-03.
// Data: GET /players/{id}, /head-to-head, /rating-events, /matches (signed in) or the CANON preview.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/presentation/widgets/club_async.dart';
import '../../sessions/data/sessions_providers.dart' show nextSessionProvider;
import '../data/player_models.dart';
import '../data/players_mock.dart';
import '../data/profile_providers.dart';
import 'widgets/profile_widgets.dart';
import 'widgets/rich_segmented.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key, required this.id});
  final String id;

  static IconData _icon(String k) => switch (k) {
        'fire' => Symbols.local_fire_department_rounded,
        'premium' => Symbols.workspace_premium_rounded,
        'calendar' => Symbols.calendar_month_rounded,
        'shield' => Symbols.shield_rounded,
        'groups' => Symbols.groups_rounded,
        'video' => Symbols.videocam_rounded,
        'whistle' => Symbols.sports_rounded,
        'wallet' => Symbols.account_balance_wallet_rounded,
        'handshake' => Symbols.handshake_rounded,
        'qr' => Symbols.qr_code_scanner_rounded,
        _ => Symbols.favorite_rounded,
      };

  static String _eventLabel(BuildContext context, String code) {
    final l = context.l10n;
    return switch (code) { 'MS' => l.matchKindMs, 'WS' => l.matchKindWs, 'WD' => l.matchKindWd, 'XD' => l.matchKindXd, _ => l.matchKindMd };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(playerViewProvider(id));
    final v = async.value;
    Widget page(List<Widget> children, {List<Widget> actions = const []}) =>
        RallyPage(appBar: RallyAppBar(kicker: l.playerKicker, title: l.playerTitle, showBack: true, actions: actions), children: children);
    if (v == null) {
      // UC-02-03 E1/E2: unknown, deleted or blocked players all answer PLAYER_NOT_FOUND.
      return page([
        if (async.hasError)
          ClubErrorView(key: const Key('player_error'), error: async.error!, onRetry: () => ref.invalidate(playerViewProvider(id)))
        else
          const ClubSkeleton(key: Key('player_loading')),
      ]);
    }
    final p = v.profile;
    if (p.isMe || v.pending) {
      // A2: my own id → the Cá nhân tab.
      final club = p.clubs.firstOrNull;
      return page([
        RallyStateView(
          icon: p.isMe ? Symbols.person_rounded : Symbols.hourglass_top_rounded,
          title: p.isMe ? l.playerIsMeTitle : l.playerPendingTitle(p.name),
          message: p.isMe ? l.playerIsMeMessage : l.playerPendingMessage,
          primaryLabel: p.isMe ? l.playerOpenProfileTab : l.playerBackToMembers,
          onPrimary: () => context.go(p.isMe || club == null ? '/me' : '/clubs/${club.id}/members'),
        ),
      ]);
    }
    final preview = v.mock != null;
    final shared = p.clubs.where((c) => c.shared).firstOrNull;
    final nextSession = preview ? null : ref.watch(nextSessionProvider).value?.session.id;
    final inviteRoute = preview ? '/sessions/tonight/invite' : (nextSession == null ? null : '/sessions/$nextSession/invite');
    final trend = v.trend;
    final sections = <Widget>[
      _hero(context, v, inviteRoute),
      _stats(context, p),
      _h2h(context, v),
      if (trend != null && trend.series.length > 1) _chart(context, trend, p.rating?.peakElo),
      _recent(context, v, shared),
      // Badges are not served by the API yet (F02 UC-02-09, P1).
      if (v.mock != null) _badges(context, v.mock!),
      Center(
        child: PressScale(
          onTap: () => _more(context, p.name, preview: preview),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Symbols.flag_rounded, size: 18, color: AppColors.muted),
            const SizedBox(width: 4),
            Text(l.playerReportOrBlock, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.playerKicker,
        title: l.playerTitle,
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: l.playerMoreOptions, onPressed: () => _more(context, p.name, preview: preview)),
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: l.commonShare, onPressed: () => showRallyToast(context, l.playerLinkCopied, icon: Symbols.link_rounded)),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  // `.card-dark[data-tilt=4]`
  Widget _hero(BuildContext context, PlayerView v, String? inviteRoute) {
    final l = context.l10n;
    final p = v.profile;
    final r = p.rating;
    final club = p.clubs.where((c) => c.shared).firstOrNull ?? p.clubs.firstOrNull;
    final next = r?.nextTierName;
    final tags = v.mock?.tags ?? [
      if (p.handedness == 'right') l.profileEditHandRight,
      if (p.handedness == 'left') l.profileEditHandLeft,
      for (final e in p.events) _eventLabel(context, e),
    ];
    final where = [if (club != null) ...[club.name, club.roleLabel], ?v.area].join(' · ');
    return RallyTilt(
        maxDeg: 4,
        child: RallyHeroCard(
        key: const Key('player_hero'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // `.ring-wrap` 96px, r=43, stroke 7; avatar at inset 12 (72px, 24px initials)
            EloRing(
              value: r?.tierProgress ?? 0,
              size: 96,
              stroke: 7,
              radius: 43,
              showTip: false,
              child: Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.ink900, shape: BoxShape.circle),
                child: Text(p.initials, style: AppText.h2.copyWith(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.48, color: AppColors.lime400)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: AppText.h2.copyWith(fontWeight: FontWeight.w800, color: Colors.white), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                if (r == null)
                  // A1 (BR-02-15): no Elo, tier, ring or win probability.
                  RallyChip(key: const Key('player_elo_hidden'), label: l.playerEloHidden, icon: Symbols.visibility_off_rounded, tone: ChipTone.glass)
                else ...[
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    RallyChip(label: r.tierName, tone: ChipTone.glass, leading: const Icon(Symbols.military_tech_rounded, fill: 1, size: 14, color: AppColors.lime400)),
                    if (p.clubRank != null) RallyChip(label: '#${p.clubRank} CLB', tone: ChipTone.lime),
                  ]),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    CountUpText(value: r.elo, style: AppText.num(30, color: Colors.white, height: 32 / 30)),
                    const SizedBox(width: 4),
                    Text('Elo', style: AppText.smallStrong.copyWith(color: Colors.white60)),
                  ]),
                  if (next == null || r.tierProgress != null)
                    Text(
                      next == null ? l.playerTopTier : l.playerTierProgress(fmtPercent(r.tierProgress!), next, fmtElo(r.elo + (r.toNextTier ?? 0))),
                      style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65)),
                    ),
                ],
              ]),
            ),
          ]),
          if (where.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Symbols.location_on_rounded, size: 18, color: AppColors.lime400),
              const SizedBox(width: 6),
              Expanded(child: Text(where, style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .75)))),
            ]),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tags) RallyChip(label: t, tone: ChipTone.glass)]),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: RallyButton(
                label: l.playerInvite,
                icon: Symbols.bolt_rounded,
                variant: ButtonVariant.lime,
                onPressed: () => inviteRoute == null ? showRallyToast(context, l.playerInviteNoSession, icon: Symbols.event_busy_rounded) : context.push(inviteRoute),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: l.playerMessage,
                icon: Symbols.chat_bubble_rounded,
                variant: ButtonVariant.glass,
                onPressed: () => showRallyToast(context, l.playerMessageLater(p.name), icon: Symbols.chat_bubble_rounded),
              ),
            ),
          ]),
        ]),
        ),
      );
  }

  /// This year's confirmed matches (GET /players/{id} `stats_year`) and the season's peak Elo.
  Widget _stats(BuildContext context, PlayerProfile p) {
    final l = context.l10n;
    final rate = p.yearMatches == 0 ? 0.0 : p.yearWins / p.yearMatches;
    final peak = p.rating?.peakElo;
    Widget tile(String label, Widget value, Widget foot) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)), value, foot]),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tile(l.playerStatMatchesYear(p.year), CountUpText(value: p.yearMatches, style: AppText.num(24, height: 32 / 24)), Text(l.playerWinsLosses(p.yearWins, p.yearLosses), style: AppText.small.copyWith(fontSize: 10.5))),
        const SizedBox(width: 10),
        tile(
          l.playerStatWinRate,
          Text(p.yearMatches == 0 ? '—' : fmtPercent(rate), style: AppText.num(24, height: 32 / 24, color: AppColors.court600)),
          Padding(padding: const EdgeInsets.only(top: 4), child: RallyProgressBar(value: rate, height: 6)),
        ),
        const SizedBox(width: 10),
        tile(
          l.playerStatPeakElo,
          Text(peak == null ? '—' : fmtElo(peak), style: AppText.num(24, height: 32 / 24)),
          Text(peak == null ? l.playerEloHidden : tierBands[tierIndex(peak)].$1, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.gold600)),
        ),
      ]),
    );
  }

  /// "Đối đầu với bạn" (GET /players/{id}/head-to-head): the win/loss count always shows, the Elo figures and
  /// the win probability only when the Elo is visible.
  Widget _h2h(BuildContext context, PlayerView v) {
    final l = context.l10n;
    final p = v.profile, me = v.me, h = v.h2h;
    final myElo = me.rating?.elo, elo = p.rating?.elo;
    final meP = h.myWinPct;
    final last = h.lastMatch;
    final String? lastLine = v.mock?.last ??
        (last == null
            ? (h.meetings == 0 ? l.playerH2hNever : null)
            : (last.won ? l.playerH2hLastWon : l.playerH2hLastLost)([fmtDate(last.playedAt), if (last.venueName != null) '(${last.venueName})'].join(' '), '${last.gamesWon}–${last.gamesLost}'));
    return RallyCard(
      key: const Key('player_h2h'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead(title: l.playerH2hTitle, icon: Symbols.swords_rounded, trailing: RallyChip(label: l.playerH2hCount(h.meetings)), size: 15),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            RallyAvatar(initials: me.initials, me: true, size: AvatarSize.sm),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (myElo != null) Text(l.playerEloYou(fmtElo(myElo)), style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: AppShadows.card),
              child: Text.rich(TextSpan(style: AppText.num(20), children: [
                TextSpan(text: '${h.myWins}'),
                TextSpan(text: ' : ', style: AppText.num(20, color: AppColors.muted)),
                TextSpan(text: '${h.theirWins}', style: AppText.num(20, color: AppColors.court600)),
              ])),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(p.name, style: AppText.label, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (elo != null) Text(fmtElo(elo), style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            const SizedBox(width: 8),
            RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.sm),
          ]),
        ),
        if (meP != null && elo != null && myElo != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(l.playerYouPercent(meP), style: AppText.num(11.5, weight: FontWeight.w700))),
            Text('${p.name} ${100 - meP}%', style: AppText.num(11.5, color: AppColors.court600, weight: FontWeight.w700)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 12,
              // `.prob i`: width 50% → p, 1.3s cubic(.16,1,.3,1) .3s
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .5, end: meP / 100),
                duration: const Duration(milliseconds: 1600),
                curve: const Interval(300 / 1600, 1, curve: AppMotion.easeOut),
                builder: (_, x, _) => Row(children: [
                  Expanded(flex: (x * 1000).round().clamp(1, 999), child: Container(color: AppColors.ink900)),
                  Expanded(flex: 1000 - (x * 1000).round().clamp(1, 999), child: Container(color: AppColors.court600)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
            TextSpan(text: l.playerWinProbability),
            TextSpan(text: '1 / (1 + 10^((${fmtElo(elo)} − ${fmtElo(myElo)})/400)) ≈ $meP%', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
          ])),
        ],
        if (lastLine != null) ...[
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.history_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 8),
            Expanded(child: Text(lastLine, style: AppText.small.copyWith(fontSize: 12))),
          ]),
        ],
      ]),
    );
  }

  /// Elo over the last 90 days (GET /players/{id}/rating-events).
  Widget _chart(BuildContext context, EloTrend t, int? peak) {
    final l = context.l10n;
    final s = t.series;
    final delta = t.delta;
    final now = t.start.add(const Duration(days: playerTrendDays));
    return RallyCard(
      key: const Key('player_chart'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Symbols.show_chart_rounded, size: 20, color: AppColors.court600),
                const SizedBox(width: 6),
                Text(l.playerEloTrend90d, style: AppText.section.copyWith(fontSize: 15)),
              ]),
              const SizedBox(height: 2),
              Text((delta >= 0 ? l.playerEloTrendUp : l.playerEloTrendDown)(fmtElo(t.from), fmtElo(t.to), fmtElo(math.max(peak ?? 0, t.peak))), style: AppText.small),
            ]),
          ),
          RallyChip(label: '${fmtSigned(delta)} Elo', tone: delta >= 0 ? ChipTone.limeSoft : ChipTone.coral),
        ]),
        const SizedBox(height: 10),
        Semantics(
          label: l.playerEloChart90dSemantics,
          child: SizedBox(
            height: 144,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 2200),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 2200),
              builder: (_, ms, _) => ClipRect(
                child: CustomPaint(
                  painter: _SeriesPainter(
                    s,
                    AppMotion.easeOut.transform(((ms - 200) / 1800).clamp(0, 1)),
                    Curves.ease.transform(((ms - 900) / 1000).clamp(0, 1)),
                    Curves.ease.transform(((ms - 1800) / 400).clamp(0, 1)),
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final x in [fmtDate(t.start), fmtDate(t.start.add(now.difference(t.start) ~/ 2)), l.commonToday]) Text(x, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }

  /// "Trận gần đây" (GET /players/{id}/matches?limit=4), from that player's side.
  Widget _recent(BuildContext context, PlayerView v, PlayerClub? shared) {
    final l = context.l10n;
    // (won, title, Elo change, who played, score line)
    final rows = <(bool, String, int?, String, String)>[
      if (v.mock != null)
        for (final m in v.mock!.recent) (m.win, m.win ? l.playerMatchWin(m.score) : l.playerMatchLoss(m.score), m.delta, m.who, '${m.sets} · ${m.venue} · ${m.date}')
      else
        for (final m in v.recent)
          (
            m.won,
            (m.won ? l.playerMatchWinOf : l.playerMatchLossOf)('${m.gamesWon}–${m.gamesLost}', _eventLabel(context, m.eventType)),
            m.delta,
            () {
              final partner = m.mine.where((x) => x.id != v.profile.id).map((x) => x.name).join(' & ');
              final opponents = m.theirs.map((x) => x.name).join(' & ');
              return partner.isEmpty ? l.playerMatchVs(opponents) : l.playerMatchWith(partner, opponents);
            }(),
            [m.myGames.map((g) => '${g.$1}–${g.$2}').join(', '), ?m.venueName, fmtDate(m.playedAt)].where((x) => x.isNotEmpty).join(' · '),
          ),
    ];
    return RallyCard(
        key: const Key('player_recent'),
        child: Column(children: [
          SectionHead(
            title: l.playerRecentMatches,
            icon: Symbols.scoreboard_rounded,
            size: 15,
            linkLabel: shared == null ? null : l.playerLeaderboardLink,
            onLink: shared == null ? null : () => context.go('/clubs/${shared.id}/leaderboard'),
          ),
          if (rows.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(l.playerNoMatches, style: AppText.small)),
          for (final (i, m) in rows.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: m.$1 ? AppColors.lime100 : AppColors.coral100, borderRadius: BorderRadius.circular(10)),
                  child: Text(m.$1 ? l.playerWinShort : l.playerLossShort, style: AppText.num(13, color: m.$1 ? AppColors.limeText : AppColors.coral600, weight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(m.$2, style: AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w700))),
                      // Null for friendly matches and when the Elo is hidden.
                      if (m.$3 != null) Text('${fmtSigned(m.$3!)} Elo', style: AppText.num(12, color: m.$3! > 0 ? AppColors.limeText : AppColors.coral600)),
                    ]),
                    Text(m.$4, style: AppText.small.copyWith(fontSize: 12, color: AppColors.ink700)),
                    Text(m.$5, style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
                  ]),
                ),
              ]),
            ),
        ]),
      );
  }

  Widget _badges(BuildContext context, PlayerDetail d) => RallyCard(
        child: Column(children: [
          SectionHead(title: context.l10n.profileBadges, icon: Symbols.military_tech_rounded, iconColor: AppColors.gold500, iconFill: true, size: 15, trailing: Text(context.l10n.playerBadgeCount(d.badges.length), style: AppText.small)),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 96,
            children: [
              for (final b in d.badges)
                Column(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: Color(b.bg), borderRadius: BorderRadius.circular(16)),
                    child: Icon(_icon(b.icon), fill: 1, color: Color(b.fg)),
                  ),
                  const SizedBox(height: 4),
                  Text(b.title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.text)),
                  Text(b.sub, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 10)),
                ]),
            ],
          ),
        ]),
      );

  /// Block / report have no API yet (UC-02-07, P1). Signed in, both rows say "Sắp có" and the tap only explains
  /// that, instead of a confirmation that pretends to have blocked or reported someone. Preview keeps the mock flow.
  void _more(BuildContext context, String name, {required bool preview}) => showRallySheet<void>(
        context,
        title: name,
        subtitle: context.l10n.playerOptionsSubtitle,
        child: Builder(
          builder: (ctx) {
            Widget opt(IconData ic, Color c, String t, String? s, VoidCallback onTap, {Color? tc, bool soon = false}) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RallyCard(
                    tone: CardTone.soft,
                    color: AppColors.paper,
                    padding: const EdgeInsets.all(14),
                    onTap: onTap,
                    child: Row(children: [
                      Icon(ic, color: c),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: soon ? AppColors.muted : tc)),
                          if (s != null) Text(s, style: AppText.small),
                        ]),
                      ),
                      if (soon) RallyChip(label: context.l10n.settingsSoon, tone: ChipTone.gold),
                    ]),
                  ),
                );
            return Column(children: [
              // No public profile link exists yet: only the preview pretends to copy one.
              if (preview)
                opt(Symbols.link_rounded, AppColors.court600, context.l10n.playerCopyLink, null, () {
                Navigator.pop(ctx);
                showRallyToast(context, context.l10n.playerLinkCopied, icon: Symbols.link_rounded);
              }),
              opt(Symbols.block_rounded, preview ? AppColors.ink700 : AppColors.ink300, context.l10n.playerBlock, context.l10n.playerBlockSub, soon: !preview, () {
                Navigator.pop(ctx);
                if (!preview) return showRallyToast(context, context.l10n.playerSafetySoonToast, icon: Symbols.info_rounded);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _block(context, name);
                });
              }),
              opt(Symbols.flag_rounded, preview ? AppColors.coral500 : AppColors.ink300, context.l10n.playerReport, context.l10n.playerReportSub, soon: !preview, () {
                Navigator.pop(ctx);
                if (!preview) return showRallyToast(context, context.l10n.playerSafetySoonToast, icon: Symbols.info_rounded);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _report(context, name);
                });
              }, tc: AppColors.coral600),
            ]);
          },
        ),
      );

  void _block(BuildContext context, String name) => showRallySheet<void>(
        context,
        title: context.l10n.playerBlockTitle(name),
        subtitle: context.l10n.playerBlockMessage,
        child: Builder(
          builder: (ctx) => Row(children: [
            Expanded(child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx))),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: context.l10n.playerBlock,
                variant: ButtonVariant.ink,
                onPressed: () {
                  Navigator.pop(ctx);
                  showRallyToast(context, context.l10n.playerBlocked(name), icon: Symbols.block_rounded);
                },
              ),
            ),
          ]),
        ),
      );

  void _report(BuildContext context, String name) => showRallySheet<void>(
        context,
        title: context.l10n.playerReportTitle(name),
        subtitle: context.l10n.playerReportSubtitle,
        child: _ReportForm(onSent: () => showRallyToast(context, context.l10n.playerReportSent, icon: Symbols.flag_rounded)),
      );
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.onSent});
  final VoidCallback onSent;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _sel = <String>{};
  @override
  Widget build(BuildContext context) => Column(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in reportReasons) SelectChip(label: r, activeColor: AppColors.ink900, selected: _sel.contains(r), onTap: () => setState(() => _sel.contains(r) ? _sel.remove(r) : _sel.add(r))),
        ]),
        const SizedBox(height: 12),
        TextField(minLines: 3, maxLines: 4, decoration: InputDecoration(hintText: context.l10n.playerReportHint)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context))),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: context.l10n.playerSendReport,
              icon: Symbols.send_rounded,
              variant: ButtonVariant.danger,
              onPressed: _sel.isEmpty
                  ? null
                  : () {
                      Navigator.pop(context);
                      widget.onSent();
                    },
            ),
          ),
        ]),
      ]);
}

class _SeriesPainter extends CustomPainter {
  _SeriesPainter(this.s, this.t, this.fade, this.dot);
  final List<int> s;
  final double t, fade, dot;
  @override
  void paint(Canvas canvas, Size size) {
    final lo = s.reduce(math.min) - 10, hi = s.reduce(math.max) + 10;
    final sy = size.height / 130;
    final grid = Paint()..color = AppColors.ink100;
    for (final y in [25.0, 65, 105]) {
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y * sy), Offset(x + 3, y * sy), grid);
      }
    }
    Offset pt(int i) => Offset(i * size.width / (s.length - 1), (120 - (s[i] - lo) / (hi - lo) * 110) * sy);
    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < s.length; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court600.withValues(alpha: .24 * fade), AppColors.court600.withValues(alpha: 0)]).createShader(Offset.zero & size));
    final m = line.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * t), Paint()
      ..color = AppColors.court600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round);
    if (dot > 0) {
      final last = Rect.fromCenter(center: pt(s.length - 1), width: 10 * size.width / 320, height: 10 * sy);
      canvas.drawOval(last, Paint()..color = AppColors.lime400.withValues(alpha: dot));
      canvas.drawOval(last, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.ink900.withValues(alpha: dot));
    }
  }

  @override
  bool shouldRepaint(_SeriesPainter old) => old.t != t || old.fade != fade || old.dot != dot;
}
