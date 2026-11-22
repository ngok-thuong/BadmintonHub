// Result sheet: winning hero (allowed dark block §2.3), games, Elo ± per player with count-up and tier change.
import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../domain/elo.dart';
import '../../domain/scoring_engine.dart';
import '../../../../l10n/l10n.dart';

Future<void> showMatchResultSheet(BuildContext context, {required List<GameResult> games, required Team winner, required List<Player> teamA, required List<Player> teamB}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (ctx) => _ResultSheet(games: games, winner: winner, teamA: teamA, teamB: teamB, hostContext: context),
  );
}

class _ResultSheet extends StatefulWidget {
  const _ResultSheet({required this.games, required this.winner, required this.teamA, required this.teamB, required this.hostContext});
  final List<GameResult> games;
  final Team winner;
  final List<Player> teamA, teamB;
  final BuildContext hostContext;

  @override
  State<_ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<_ResultSheet> {
  final _shuttle = Shuttle3DController();
  Timer? _celebrate;

  List<GameResult> get games => widget.games;
  Team get winner => widget.winner;
  List<Player> get teamA => widget.teamA;
  List<Player> get teamB => widget.teamB;
  BuildContext get hostContext => widget.hostContext;

  @override
  void initState() {
    super.initState();
    // Prototype: 380 ms after the sheet opens → SC.confetti(110) + hero shuttle smash().
    _celebrate = Timer(const Duration(milliseconds: 380), () {
      if (!mounted) return;
      showConfetti(context, count: 110);
      _shuttle.smash();
    });
  }

  @override
  void dispose() {
    _celebrate?.cancel();
    _shuttle.dispose();
    super.dispose();
  }

  double _avg(List<Player> t) => t.map((p) => p.elo!).reduce((a, b) => a + b) / t.length;

  @override
  Widget build(BuildContext context) {
    final w = winner == Team.a ? teamA : teamB, l = winner == Team.a ? teamB : teamA;
    final eA = expectedScore(_avg(teamA), _avg(teamB));
    final d = eloDelta(winner == Team.a ? eA : 1 - eA, won: true);
    final wonW = games.where((g) => g.winner == winner).length, wonL = games.length - wonW;
    final rows = [for (final p in w) (p, d), for (final p in l) (p, -d)];
    final me = rows.where((r) => r.$1.isMe).firstOrNull;
    final meUp = me != null && me.$2 > 0 && tierOf(me.$1.elo! + me.$2) != tierOf(me.$1.elo);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RallyHeroCard(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(children: [
              SizedBox(height: 170, width: double.infinity, child: Shuttle3D(variant: ShuttleVariant.hero, interactive: true, controller: _shuttle)),
              Transform.translate(
                offset: const Offset(0, -16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    RallyChip(label: context.l10n.matchResultBadge, icon: Symbols.emoji_events_rounded, tone: ChipTone.stripe),
                    const SizedBox(height: 8),
                    Text(context.l10n.matchResultTeamWon(winner.label, wonW, wonL), textAlign: TextAlign.center, style: AppText.h1.copyWith(color: Colors.white, fontSize: 26, height: 32 / 26, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(w.map((p) => p.name).join(' & '), style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .7), fontSize: 13)),
                    const SizedBox(height: 12),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
                      for (var i = 0; i < games.length; i++)
                        Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: games[i].winner == winner ? AppColors.lime400 : Colors.transparent, width: 1.5),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text.rich(TextSpan(style: AppText.num(12, weight: FontWeight.w600, color: Colors.white, height: 1), children: [
                              TextSpan(text: 'G${i + 1} '),
                              TextSpan(text: ' ${games[i].a}–${games[i].b}', style: const TextStyle(fontWeight: FontWeight.w800)),
                            ])),
                          ]),
                        ),
                    ]),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++)
                _EloRow(player: rows[i].$1, delta: rows[i].$2, divider: i > 0)
                    .animate(delay: (300 + i * 110).ms)
                    .fadeIn(duration: 500.ms, curve: AppMotion.easeOut)
                    .slideY(begin: .4, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
              if (meUp)
                Container(
                  margin: const EdgeInsets.only(top: 8, bottom: 6),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
                  child: CustomPaint(
                    painter: const _RallyStripePainter(),
                    child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    const Icon(Symbols.workspace_premium_rounded, fill: 1, color: AppColors.ink900),
                    const SizedBox(width: 8),
                    Text(context.l10n.matchResultTierUp(tierOf(me.$1.elo! + me.$2)), style: AppText.label.copyWith(color: AppColors.ink900)),
                  ]),
                    ),
                  ),
                ).animate(delay: 1400.ms).scaleXY(begin: .4, end: 1, duration: 1200.ms, curve: AppMotion.spring).fadeIn(duration: 300.ms),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Symbols.verified_user_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.matchResultConfirmStatus('Tuấn Kiệt', 'Văn Đức'), style: AppText.small.copyWith(fontSize: 11.5))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              flex: 5,
              child: RallyButton(
                label: context.l10n.matchResultConfirmCode,
                icon: Symbols.qr_code_2_rounded,
                variant: ButtonVariant.ghost,
                onPressed: () => showRallyToast(context, context.l10n.matchResultShowQr, icon: Symbols.qr_code_2_rounded),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 7,
              child: RallyButton(
                label: context.l10n.matchResultViewLeaderboard,
                icon: Symbols.leaderboard_rounded,
                onPressed: () {
                  Navigator.of(context).pop();
                  hostContext.go('/clubs/smashers-q7/leaderboard');
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _EloRow extends StatelessWidget {
  const _EloRow({required this.player, required this.delta, required this.divider});
  final Player player;
  final int delta;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final from = player.elo!, to = from + delta;
    final up = tierOf(to) != tierOf(from);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.line)) : null),
      child: Row(children: [
        RallyAvatar(initials: player.initials, tint: player.tint, me: player.isMe, size: AvatarSize.sm),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(style: AppText.bodyStrong.copyWith(fontSize: 13.5), children: [
              TextSpan(text: player.name),
              if (player.isMe) TextSpan(text: context.l10n.matchResultYouSuffix, style: AppText.small.copyWith(fontWeight: FontWeight.w600, fontSize: 13)),
            ])),
            Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
              TextSpan(text: tierOf(from)),
              if (up) ...[
                const TextSpan(text: ' → '),
                TextSpan(text: tierOf(to), style: TextStyle(fontWeight: FontWeight.w800, color: delta > 0 ? AppColors.limeText : AppColors.coral600)),
              ],
            ])),
          ]),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: from.toDouble(), end: to.toDouble()),
          duration: 1100.ms,
          curve: Curves.easeOutQuart,
          builder: (_, v, _) => Text(fmtElo(v), style: AppText.num(15)),
        ),
        const SizedBox(width: 10),
        RallyChip(label: fmtSigned(delta), tone: delta > 0 ? ChipTone.lime : ChipTone.coral),
      ]),
    );
  }
}


/// `.rally-stripe`: repeating -45° lime / #C2EE22 bands, 8px each.
class _RallyStripePainter extends CustomPainter {
  const _RallyStripePainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.lime400);
    final p = Paint()..color = const Color(0xFFC2EE22);
    const band = 8 * 1.41421356; // 8px measured perpendicular to the stripes
    for (var x = -size.height; x < size.width + size.height; x += band * 2) {
      canvas.drawPath(
        Path()
          ..moveTo(x + band + size.height, 0)
          ..lineTo(x + band * 2 + size.height, 0)
          ..lineTo(x + band * 2, size.height)
          ..lineTo(x + band, size.height)
          ..close(),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
