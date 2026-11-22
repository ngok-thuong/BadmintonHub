// Hồ sơ người chơi — mirrors prototype/pages/profile/player.html (route /players/:id).
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/players_mock.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Canon.byId(id);
    final me = ref.watch(meProvider);
    final d = ref.watch(playerDetailProvider(p.id)) ?? ref.watch(playerDetailProvider('HN'))!;
    if (p.isMe || p.elo == null) {
      return RallyPage(
        appBar: RallyAppBar(kicker: context.l10n.playerKicker, title: context.l10n.playerTitle, showBack: true),
        children: [
          RallyStateView(
            icon: p.isMe ? Symbols.person_rounded : Symbols.hourglass_top_rounded,
            title: p.isMe ? context.l10n.playerIsMeTitle : context.l10n.playerPendingTitle(p.name),
            message: p.isMe ? context.l10n.playerIsMeMessage : context.l10n.playerPendingMessage,
            primaryLabel: p.isMe ? context.l10n.playerOpenProfileTab : context.l10n.playerBackToMembers,
            onPrimary: () => context.go(p.isMe ? '/me' : '/clubs/smashers-q7/members'),
          ),
        ],
      );
    }
    final elo = p.elo!;
    final ti = tierIndex(elo);
    final band = tierBands[ti];
    final next = ti + 1 < tierBands.length ? tierBands[ti + 1] : null;
    final pct = (elo - band.$2) / (band.$3 + 1 - band.$2);
    final pMe = eloWinProbability(me.elo!, elo);
    final sections = <Widget>[
      _hero(context, p, d, band.$1, next, pct),
      _stats(context, d),
      _h2h(context, me, p, d, pMe),
      _chart(context, d),
      _recent(context, d),
      _badges(context, d),
      Center(
        child: PressScale(
          onTap: () => _more(context, p),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Symbols.flag_rounded, size: 18, color: AppColors.muted),
            const SizedBox(width: 4),
            Text(context.l10n.playerReportOrBlock, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.playerKicker,
        title: context.l10n.playerTitle,
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: context.l10n.playerMoreOptions, onPressed: () => _more(context, p)),
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: context.l10n.commonShare, onPressed: () => showRallyToast(context, context.l10n.playerLinkCopied, icon: Symbols.link_rounded)),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  // `.card-dark[data-tilt=4]`
  Widget _hero(BuildContext context, Player p, PlayerDetail d, String tier, (String, int, int)? next, double pct) => RallyTilt(
        maxDeg: 4,
        child: RallyHeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // `.ring-wrap` 96px, r=43, stroke 7; avatar at inset 12 (72px, 24px initials)
            EloRing(
              value: pct,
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
                Row(children: [
                  Flexible(child: Text(p.name, style: AppText.h2.copyWith(fontWeight: FontWeight.w800, color: Colors.white), overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 6),
                  const Icon(Symbols.verified_rounded, fill: 1, size: 18, color: AppColors.court400),
                ]),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  RallyChip(label: tier, tone: ChipTone.glass, leading: const Icon(Symbols.military_tech_rounded, fill: 1, size: 14, color: AppColors.lime400)),
                  RallyChip(label: '#${d.rank} CLB', tone: ChipTone.lime),
                ]),
                const SizedBox(height: 6),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  CountUpText(value: p.elo!, style: AppText.num(30, color: Colors.white, height: 32 / 30)),
                  const SizedBox(width: 4),
                  Text('Elo', style: AppText.smallStrong.copyWith(color: Colors.white60)),
                ]),
                Text(
                  next == null ? context.l10n.playerTopTier : context.l10n.playerTierProgress(fmtPercent(pct), next.$1, fmtElo(next.$2)),
                  style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65)),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Symbols.location_on_rounded, size: 18, color: AppColors.lime400),
            const SizedBox(width: 6),
            Expanded(child: Text('${Canon.smashers.name} · ${p.role.label} · ${d.area}', style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .75)))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final t in d.tags) RallyChip(label: t, tone: ChipTone.glass)]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: context.l10n.playerInvite, icon: Symbols.bolt_rounded, variant: ButtonVariant.lime, onPressed: () => context.push('/sessions/tonight/invite'))),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: context.l10n.playerMessage,
                icon: Symbols.chat_bubble_rounded,
                variant: ButtonVariant.glass,
                onPressed: () => showRallyToast(context, context.l10n.playerMessageLater(p.name), icon: Symbols.chat_bubble_rounded),
              ),
            ),
          ]),
        ]),
        ),
      );

  Widget _stats(BuildContext context, PlayerDetail d) {
    final rate = d.wins / d.matches;
    Widget tile(String label, Widget value, Widget foot) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)), value, foot]),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tile(context.l10n.playerStatMatches, CountUpText(value: d.matches, style: AppText.num(24, height: 32 / 24)), Text(context.l10n.playerWinsLosses(d.wins, d.matches - d.wins), style: AppText.small.copyWith(fontSize: 10.5))),
        const SizedBox(width: 10),
        tile(context.l10n.playerStatWinRate, Text(fmtPercent(rate), style: AppText.num(24, height: 32 / 24, color: AppColors.court600)), Padding(padding: const EdgeInsets.only(top: 4), child: RallyProgressBar(value: rate, height: 6))),
        const SizedBox(width: 10),
        tile(context.l10n.playerStatPeakElo, Text(fmtElo(d.peak), style: AppText.num(24, height: 32 / 24)), Text(tierBands[tierIndex(d.peak)].$1, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.gold600))),
      ]),
    );
  }

  Widget _h2h(BuildContext context, Player me, Player p, PlayerDetail d, double pMe) {
    final meP = (pMe * 100).round();
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead(title: context.l10n.playerH2hTitle, icon: Symbols.swords_rounded, trailing: RallyChip(label: context.l10n.playerH2hCount(d.h2hMe + d.h2hThem)), size: 15),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            RallyAvatar(initials: me.initials, me: true, size: AvatarSize.sm),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: AppText.label),
                Text(context.l10n.playerEloYou(fmtElo(me.elo!)), style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: AppShadows.card),
              child: Text.rich(TextSpan(style: AppText.num(20), children: [
                TextSpan(text: '${d.h2hMe}'),
                TextSpan(text: ' : ', style: AppText.num(20, color: AppColors.muted)),
                TextSpan(text: '${d.h2hThem}', style: AppText.num(20, color: AppColors.court600)),
              ])),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(p.name, style: AppText.label, textAlign: TextAlign.right),
                Text(fmtElo(p.elo!), style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            const SizedBox(width: 8),
            RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.sm),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(context.l10n.playerYouPercent(meP), style: AppText.num(11.5, weight: FontWeight.w700))),
          Text('${p.name} ${100 - meP}%', style: AppText.num(11.5, color: AppColors.court600, weight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 12,
            // `.prob i`: width 50% → p, 1.3s cubic(.16,1,.3,1) .3s
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .5, end: pMe),
              duration: const Duration(milliseconds: 1600),
              curve: const Interval(300 / 1600, 1, curve: AppMotion.easeOut),
              builder: (_, v, _) => Row(children: [
                Expanded(flex: (v * 1000).round().clamp(1, 999), child: Container(color: AppColors.ink900)),
                Expanded(flex: 1000 - (v * 1000).round().clamp(1, 999), child: Container(color: AppColors.court600)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
          TextSpan(text: context.l10n.playerWinProbability),
          TextSpan(text: '1 / (1 + 10^((${fmtElo(p.elo!)} − ${fmtElo(me.elo!)})/400)) ≈ $meP%', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
        ])),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Symbols.history_rounded, size: 18, color: AppColors.court600),
          const SizedBox(width: 8),
          Expanded(child: Text(d.last, style: AppText.small.copyWith(fontSize: 12))),
        ]),
      ]),
    );
  }

  Widget _chart(BuildContext context, PlayerDetail d) {
    final s = d.series;
    final delta = s.last - s.first;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Symbols.show_chart_rounded, size: 20, color: AppColors.court600),
                const SizedBox(width: 6),
                Text(context.l10n.playerEloTrend90d, style: AppText.section.copyWith(fontSize: 15)),
              ]),
              const SizedBox(height: 2),
              Text((delta >= 0 ? context.l10n.playerEloTrendUp : context.l10n.playerEloTrendDown)(fmtElo(s.first), fmtElo(s.last), fmtElo(d.peak)), style: AppText.small),
            ]),
          ),
          RallyChip(label: '${fmtSigned(delta)} Elo', tone: delta >= 0 ? ChipTone.limeSoft : ChipTone.coral),
        ]),
        const SizedBox(height: 10),
        Semantics(
          label: context.l10n.playerEloChart90dSemantics,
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
          for (final l in ['21/08', context.l10n.playerAxisOctober, context.l10n.commonToday]) Text(l, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }

  Widget _recent(BuildContext context, PlayerDetail d) => RallyCard(
        child: Column(children: [
          SectionHead(title: context.l10n.playerRecentMatches, icon: Symbols.scoreboard_rounded, size: 15, linkLabel: context.l10n.playerLeaderboardLink, onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
          for (final (i, m) in d.recent.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: m.win ? AppColors.lime100 : AppColors.coral100, borderRadius: BorderRadius.circular(10)),
                  child: Text(m.win ? context.l10n.playerWinShort : context.l10n.playerLossShort, style: AppText.num(13, color: m.win ? AppColors.limeText : AppColors.coral600, weight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(m.win ? context.l10n.playerMatchWin(m.score) : context.l10n.playerMatchLoss(m.score), style: AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w700))),
                      Text('${fmtSigned(m.delta)} Elo', style: AppText.num(12, color: m.delta > 0 ? AppColors.limeText : AppColors.coral600)),
                    ]),
                    Text(m.who, style: AppText.small.copyWith(fontSize: 12, color: AppColors.ink700)),
                    Text('${m.sets} · ${m.venue} · ${m.date}', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
                  ]),
                ),
              ]),
            ),
        ]),
      );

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

  void _more(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: p.name,
        subtitle: context.l10n.playerOptionsSubtitle,
        child: Builder(
          builder: (ctx) {
            Widget opt(IconData ic, Color c, String t, String? s, VoidCallback onTap, {Color? tc}) => Padding(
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
                          Text(t, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: tc)),
                          if (s != null) Text(s, style: AppText.small),
                        ]),
                      ),
                    ]),
                  ),
                );
            return Column(children: [
              opt(Symbols.link_rounded, AppColors.court600, context.l10n.playerCopyLink, null, () {
                Navigator.pop(ctx);
                showRallyToast(context, context.l10n.playerLinkCopied, icon: Symbols.link_rounded);
              }),
              opt(Symbols.block_rounded, AppColors.ink700, context.l10n.playerBlock, context.l10n.playerBlockSub, () {
                Navigator.pop(ctx);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _block(context, p);
                });
              }),
              opt(Symbols.flag_rounded, AppColors.coral500, context.l10n.playerReport, context.l10n.playerReportSub, () {
                Navigator.pop(ctx);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _report(context, p);
                });
              }, tc: AppColors.coral600),
            ]);
          },
        ),
      );

  void _block(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: context.l10n.playerBlockTitle(p.name),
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
                  showRallyToast(context, context.l10n.playerBlocked(p.name), icon: Symbols.block_rounded);
                },
              ),
            ),
          ]),
        ),
      );

  void _report(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: context.l10n.playerReportTitle(p.name),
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
