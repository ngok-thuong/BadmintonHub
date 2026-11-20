// Port of prototype/pages/matches/match-live.html (light version, route /matches/:id/live).
// BWF engine (domain/scoring_engine.dart), flip scoreboard, CustomPainter court with parabolic shuttle,
// 72px +1 buttons, undo / serve change / break, keep-screen-on toggle (toast only), result sheet with Elo ±.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../data/match_mock.dart';
import '../domain/elo.dart';
import '../domain/scoring_engine.dart';
import 'widgets/flip_score.dart';
import 'widgets/live_court.dart';
import 'widgets/match_toggle.dart';
import 'widgets/match_result_sheet.dart';

class MatchLiveScreen extends ConsumerStatefulWidget {
  const MatchLiveScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<MatchLiveScreen> createState() => _MatchLiveScreenState();
}

class _MatchLiveScreenState extends ConsumerState<MatchLiveScreen> {
  final _engine = ScoringEngine.canonTonight();
  final _courtKey = GlobalKey<LiveCourtState>();
  final _tl = ScrollController();
  final _rnd = math.Random();
  late MatchState _shown = _engine.state; // what the UI displays (updates when the shuttle lands)
  late int _secs;
  Timer? _clock, _break, _sim;
  int _breakLeft = 0;
  bool _wake = false;
  bool _newest = false;
  int _shakeA = 0, _shakeB = 0;
  int _flightToken = 0;

  LiveMatchInfo get _info => ref.read(liveMatchProvider);

  @override
  void initState() {
    super.initState();
    _secs = ref.read(liveMatchProvider).elapsedSeconds;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_engine.isFinished && mounted) setState(() => _secs++);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTimeline());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _break?.cancel();
    _sim?.cancel();
    _tl.dispose();
    super.dispose();
  }

  CourtView _viewOf(MatchState s, {required bool done}) {
    final probe = ScoringEngine(initial: s);
    return CourtView(
      teamA: [for (final p in _info.teamA) p.initials],
      teamB: [for (final p in _info.teamB) p.initials],
      rightA: s.rightA,
      rightB: s.rightB,
      server: s.server,
      box: probe.serveBox,
      serverIndex: probe.serverIndex,
      aOnLeft: s.aOnLeft,
      done: done,
    );
  }

  bool get _shownDone => identical(_shown, _engine.state) && _engine.isFinished;

  void _scrollTimeline() {
    if (_tl.hasClients) _tl.animateTo(_tl.position.maxScrollExtent, duration: 300.ms, curve: AppMotion.easeOut);
  }

  void _sync({bool newest = false}) {
    final prevServer = _shown.server;
    setState(() {
      _shown = _engine.state;
      _newest = newest;
      if (prevServer != _shown.server && !_engine.isFinished) {
        if (_shown.server == Team.a) {
          _shakeA++;
        } else {
          _shakeB++;
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTimeline());
  }

  Future<void> _point(Team w, {Duration dur = const Duration(milliseconds: 640)}) async {
    if (_engine.isFinished) return;
    _courtKey.currentState?.finishFlight();
    final before = _viewOf(_engine.state, done: false);
    final ev = _engine.point(w);
    if (ev == null) return;
    if (isIOS(context)) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    final token = ++_flightToken;
    await (_courtKey.currentState?.fly(w, before, duration: dur) ?? Future<void>.value());
    if (!mounted || token != _flightToken) return;
    _sync(newest: true);
    if (dur.inMilliseconds < 400) {
      if (ev.type == ScoreEventType.matchEnd) Future.delayed(600.ms, _openResult);
      return;
    }
    switch (ev.type) {
      case ScoreEventType.interval:
        showRallyToast(context, ev.switchEnds ? 'Đội ${w.label} chạm 11 · nghỉ 60 giây và đổi sân!' : 'Đội ${w.label} chạm 11 · nghỉ 60 giây', icon: Symbols.hourglass_top_rounded);
        _startBreak(60, label: ev.switchEnds ? 'Nghỉ & đổi sân' : 'Nghỉ giữa game');
      case ScoreEventType.gameEnd:
        showRallyToast(context, 'Đội ${ev.winner.label} thắng game ${_engine.state.games.length} · ${ev.game!.a}–${ev.game!.b}. Đổi sân!', icon: Symbols.sports_score_rounded);
        _startBreak(120, label: 'Nghỉ giữa hai game');
      case ScoreEventType.matchEnd:
        showRallyToast(context, 'Đội ${ev.winner.label} thắng trận!', icon: Symbols.emoji_events_rounded);
        Future.delayed(900.ms, _openResult);
      case ScoreEventType.point:
        break;
    }
  }

  void _undo() {
    if (!_engine.canUndo) return;
    _flightToken++;
    _courtKey.currentState?.finishFlight();
    _engine.undo();
    _sync();
    showRallyToast(context, 'Đã hoàn tác · ${_engine.state.scoreA}–${_engine.state.scoreB}', icon: Symbols.undo_rounded);
  }

  void _swap() {
    _courtKey.currentState?.finishFlight();
    if (!_engine.switchServer()) return;
    _flightToken++;
    _sync();
    final e = _engine;
    final name = (e.state.server == Team.a ? _info.teamA : _info.teamB)[e.serverIndex].name;
    showRallyToast(context, 'Đã sửa quyền giao: Đội ${e.state.server.label} · $name giao', icon: Symbols.swap_horiz_rounded);
  }

  String _breakLabel = 'Nghỉ giữa game';
  void _startBreak(int secs, {String label = 'Nghỉ giữa game'}) {
    _break?.cancel();
    setState(() {
      _breakLeft = secs;
      _breakLabel = label;
    });
    _break = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _breakLeft--);
      if (_breakLeft <= 0) t.cancel();
    });
  }

  void _skipBreak() {
    _break?.cancel();
    setState(() => _breakLeft = 0);
  }

  void _toggleWake(bool v) {
    setState(() => _wake = v);
    showRallyToast(context, v ? 'Màn hình sẽ luôn sáng trong lúc ghi điểm' : 'Đã tắt giữ màn hình sáng', icon: Symbols.light_mode_rounded);
  }

  void _openResult() {
    if (!mounted) return;
    if (!_engine.isFinished) {
      var guard = 0;
      while (!_engine.isFinished && guard++ < 200) {
        _engine.point(_rnd.nextDouble() < .7 ? Team.a : Team.b);
      }
      _sync();
    }
    _skipBreak();
    showMatchResultSheet(context, games: _engine.state.games, winner: _engine.matchWinner!, teamA: _info.teamA, teamB: _info.teamB);
  }

  void _simulate() {
    _sim?.cancel();
    _sim = Timer.periodic(const Duration(milliseconds: 300), (t) {
      if (!mounted || _engine.isFinished) return t.cancel();
      final s = _engine.state;
      final lead = s.gamesWon(Team.a) >= s.gamesWon(Team.b) ? Team.a : Team.b;
      _point(_rnd.nextDouble() < .68 ? lead : lead.other, dur: const Duration(milliseconds: 230));
    });
  }

  void _finish() {
    if (_engine.isFinished) return _openResult();
    final s = _engine.state;
    // `#end-confirm`: centred icon tile, title and message (not the left-aligned sheet title).
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Symbols.flag_rounded, size: 28, color: AppColors.goldText),
          ),
          const SizedBox(height: 8),
          Text('Trận chưa kết thúc', style: AppText.h2, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              'Đang game ${_engine.gameNumber} · ${s.scoreA}–${s.scoreB} (game ${s.gamesWon(Team.a)}–${s.gamesWon(Team.b)}). Một đội cần thắng 2 game thì kết quả mới được ghi Elo.',
              style: AppText.small,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          RallyButton(label: 'Tiếp tục ghi điểm', expand: true, onPressed: () => Navigator.of(ctx).pop()),
          const SizedBox(height: 8),
          RallyButton(
            label: 'Mô phỏng nhanh đến hết trận',
            icon: Symbols.fast_forward_rounded,
            variant: ButtonVariant.ghost,
            expand: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _simulate();
            },
          ),
          const SizedBox(height: 8),
          RallyButton(
            label: 'Hủy trận (không tính Elo)',
            variant: ButtonVariant.dangerSoft,
            expand: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              showRallyToast(context, 'Đã hủy trận · không tính Elo, sân 3 được trả lại', icon: Symbols.cancel_rounded);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(liveMatchProvider);
    final s = _shown;
    final view = ScoringEngine(initial: s);
    final done = _shownDone;
    final eA = expectedScore((info.teamA[0].elo! + info.teamA[1].elo!) / 2, (info.teamB[0].elo! + info.teamB[1].elo!) / 2);
    final winA = eloDelta(eA, won: true), winB = eloDelta(1 - eA, won: true);
    final lastGame = s.games.isEmpty ? null : s.games.last;
    final scoreA = done ? lastGame!.a : s.scoreA, scoreB = done ? lastGame!.b : s.scoreB;
    final gameNo = done ? s.games.length : s.games.length + 1;
    final rallies = done ? s.lastGameRallies : s.rallies;

    final sections = <Widget>[
      _MetaRow(clock: '${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}', game: done ? 'Hết trận · ${s.gamesWon(Team.a)}–${s.gamesWon(Team.b)}' : 'Game $gameNo · chạm 21', games: s.games),
      _Scoreboard(info: info, scoreA: scoreA, scoreB: scoreB, server: done ? null : s.server, games: s.games, shakeA: _shakeA, shakeB: _shakeB),
      SizedBox(height: 26, child: Center(child: _Status(engine: view, done: done, info: info))),
      RallyCard(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Row(children: [
              const Icon(Symbols.grid_on_rounded, size: 18, color: AppColors.court600),
              const SizedBox(width: 6),
              Expanded(child: Text('Sơ đồ giao cầu', style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
              RallyChip(
                label: done ? 'Trận đã kết thúc' : '${s.server.label} giao · ô ${view.serveBox == ServeBox.right ? 'phải (chẵn)' : 'trái (lẻ)'}',
                tone: ChipTone.court,
              ),
            ]),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children: [
              Container(
                decoration: BoxDecoration(color: const Color(0xFFF1F8F2), border: Border.all(color: const Color(0xFFD5E6D9))),
                child: LiveCourt(key: _courtKey, view: _viewOf(s, done: done)),
              ),
              if (_breakLeft > 0)
                Positioned.fill(
                  child: Container(
                    color: AppColors.paper.withValues(alpha: .88),
                    alignment: Alignment.center,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_breakLabel.toUpperCase(), style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
                      Text('${_breakLeft ~/ 60}:${(_breakLeft % 60).toString().padLeft(2, '0')}', style: AppText.num(44, height: 48 / 44)),
                      const SizedBox(height: 6),
                      RallyButton(label: 'Bỏ qua', variant: ButtonVariant.ink, size: ButtonSize.sm, onPressed: _skipBreak),
                    ]),
                  ).animate().fadeIn(duration: 250.ms),
                ),
            ]),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: _PlusButton(label: 'Đội A', color: AppColors.court600, shadow: AppShadows.court, enabled: !_engine.isFinished, onTap: () => _point(Team.a))),
        const SizedBox(width: 10),
        Expanded(
          child: _PlusButton(
            label: 'Đội B',
            color: AppColors.ink900,
            shadow: const [BoxShadow(color: Color(0x990B1026), blurRadius: 24, spreadRadius: -10, offset: Offset(0, 10))],
            enabled: !_engine.isFinished,
            onTap: () => _point(Team.b),
          ),
        ),
      ]),
      Row(children: [
        Expanded(child: _Tool(icon: Symbols.undo_rounded, label: 'Hoàn tác', onTap: _engine.canUndo ? _undo : null)),
        const SizedBox(width: 8),
        Expanded(child: _Tool(icon: Symbols.swap_horiz_rounded, label: 'Đổi giao cầu', onTap: _engine.isFinished ? null : _swap)),
        const SizedBox(width: 8),
        Expanded(child: _Tool(icon: Symbols.hourglass_top_rounded, iconColor: AppColors.gold600, label: 'Nghỉ 60s', onTap: () => _startBreak(60))),
      ]),
      RallyCard(
        tone: CardTone.flat,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        onTap: () => _toggleWake(!_wake),
        child: Row(children: [
          const IconTile(icon: Symbols.light_mode_rounded, bg: AppColors.gold100, fg: AppColors.goldText, size: 36, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Giữ màn hình sáng', style: AppText.label),
              Text(_wake ? 'Đang bật · màn hình không tự tắt' : 'Không tự tắt màn hình khi đang ghi điểm', style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ),
          MatchToggle(value: _wake, onChanged: _toggleWake, semanticLabel: 'Giữ màn hình sáng'),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Symbols.timeline_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text('Diễn biến game $gameNo', style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
            Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
              TextSpan(text: '${rallies.length}', style: AppText.num(11, color: AppColors.muted)),
              const TextSpan(text: ' điểm · mới nhất bên phải'),
            ])),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: rallies.isEmpty
                ? Align(alignment: Alignment.centerLeft, child: Text('Game mới · chưa có điểm', style: AppText.small))
                : ListView.separated(
                    controller: _tl,
                    scrollDirection: Axis.horizontal,
                    itemCount: rallies.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final r = rallies[i];
                      final chip = _RallyChip(rally: r, highlight: _newest && i == rallies.length - 1);
                      return _newest && i == rallies.length - 1
                          ? chip.animate(key: ValueKey('r$i${r.a}${r.b}')).scaleXY(begin: .7, end: 1, duration: 500.ms, curve: AppMotion.spring).fadeIn(duration: 250.ms).slideY(begin: .25, end: 0)
                          : chip;
                    },
                  ),
          ),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Symbols.trending_up_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text('Elo đang chờ', style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
            Text('A ${fmtPercent(eA)} · B ${fmtPercent(1 - eA)}', style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
          ]),
          const SizedBox(height: 8),
          // Table (not IntrinsicHeight) so wrapped names keep both stake cards equally tall like the CSS grid.
          Table(
            columnWidths: const {0: FlexColumnWidth(), 1: FixedColumnWidth(8), 2: FlexColumnWidth()},
            defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
            children: [
              TableRow(children: [
                _Stake(title: 'Nếu A thắng', titleColor: AppColors.court600, bg: const Color(0xFFEEF3FF), winners: info.teamA, losers: info.teamB, d: winA),
                const SizedBox(),
                _Stake(title: 'Nếu B thắng', titleColor: AppColors.ink900, bg: AppColors.surfaceSoft, winners: info.teamB, losers: info.teamA, d: winB),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.verified_user_rounded, size: 14, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text('Elo được ghi khi đội trưởng hai bên xác nhận hoặc quét mã QR sau trận.', style: AppText.small.copyWith(fontSize: 11))),
          ]),
        ]),
      ),
    ];

    return RallyPage(
      gap: 14,
      appBar: RallyAppBar(
        kicker: info.kind,
        title: '${info.court} · Trực tiếp',
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: 'Chia sẻ', onPressed: () => showRallyToast(context, 'Đã sao chép link livescore cho khán giả', icon: Symbols.live_tv_rounded)),
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: 'Tuỳ chọn', onPressed: () => comingSoon(context, 'Tuỳ chọn trận')),
        ],
      ),
      bottomBar: ActionBar(children: [
        SizedBox(
          width: 56,
          child: Tooltip(
            message: 'Chia sẻ livescore',
            child: RallyButton(label: '', icon: Symbols.live_tv_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => showRallyToast(context, 'Đã sao chép link livescore cho khán giả', icon: Symbols.live_tv_rounded)),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.base,
            child: _engine.isFinished
                ? RallyButton(key: const ValueKey('done'), label: 'Kết thúc & xem Elo', icon: Symbols.emoji_events_rounded, size: ButtonSize.lg, expand: true, onPressed: _finish)
                : RallyButton(key: const ValueKey('live'), label: 'Kết thúc trận', icon: Symbols.flag_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, expand: true, onPressed: _finish),
          ),
        ),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 450.ms, curve: AppMotion.easeOut).slideY(begin: .05, end: 0, duration: 550.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.clock, required this.game, required this.games});
  final String clock, game;
  final List<GameResult> games;
  @override
  Widget build(BuildContext context) {
    Widget white(Widget child) => DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), boxShadow: AppShadows.card), child: child);
    return SizedBox(
      height: 24,
      child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: [
        const RallyChip(label: 'TRỰC TIẾP', tone: ChipTone.coral, leading: LiveDot(color: AppColors.coral500, size: 6)),
        const SizedBox(width: 8),
        white(Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
          child: Row(children: [
            const Icon(Symbols.timer_rounded, size: 14, color: AppColors.ink700),
            const SizedBox(width: 4),
            Text(clock, style: AppText.num(11.5, color: AppColors.ink700)),
          ]),
        )),
        const SizedBox(width: 8),
        white(Container(
          height: 24,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
          child: Text(game, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.ink700)),
        )),
        const SizedBox(width: 12),
        for (var i = 0; i < games.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          RallyChip(label: 'G${i + 1} ${games[i].a}–${games[i].b}', tone: games[i].winner == Team.a ? ChipTone.court : ChipTone.ink),
        ],
      ]),
    ),
    );
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.info, required this.scoreA, required this.scoreB, required this.server, required this.games, required this.shakeA, required this.shakeB});
  final LiveMatchInfo info;
  final int scoreA, scoreB;
  final Team? server;
  final List<GameResult> games;
  final int shakeA, shakeB;

  @override
  Widget build(BuildContext context) => RallyCard(
        padding: const EdgeInsets.all(10),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _Side(team: Team.a, players: info.teamA, score: scoreA, serving: server == Team.a, shake: shakeA)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Semantics(
                label: 'Số game thắng',
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    AnimatedScale(
                      scale: i < games.length ? 1.15 : 1,
                      duration: AppMotion.base,
                      curve: AppMotion.spring,
                      child: AnimatedContainer(
                        duration: AppMotion.base,
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i >= games.length ? AppColors.ink200 : (games[i].winner == Team.a ? AppColors.court600 : AppColors.ink900),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
            Expanded(child: _Side(team: Team.b, players: info.teamB, score: scoreB, serving: server == Team.b, shake: shakeB)),
          ]),
        ),
      );
}

class _Side extends StatelessWidget {
  const _Side({required this.team, required this.players, required this.score, required this.serving, required this.shake});
  final Team team;
  final List<Player> players;
  final int score;
  final bool serving;
  final int shake;

  @override
  Widget build(BuildContext context) {
    final isA = team == Team.a;
    final label = Text('ĐỘI ${team.label}', style: AppText.micro.copyWith(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: isA ? AppColors.court600 : AppColors.ink900));
    final serve = AnimatedScale(
      scale: serving ? 1 : .6,
      duration: AppMotion.base,
      curve: AppMotion.spring,
      child: AnimatedOpacity(
        opacity: serving ? 1 : 0,
        duration: AppMotion.fast,
        child: const RallyChip(label: 'GIAO', icon: Symbols.sports_tennis_rounded, tone: ChipTone.lime),
      ),
    );
    Widget nameLine(Player p, bool strong) {
      final name = Text(p.name, style: strong ? AppText.label.copyWith(fontSize: 12) : AppText.body.copyWith(fontSize: 12, color: AppColors.ink600), overflow: TextOverflow.ellipsis);
      final elo = Text(fmtElo(p.elo!), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted));
      return Row(mainAxisAlignment: isA ? MainAxisAlignment.start : MainAxisAlignment.end, children: isA ? [Flexible(child: name), const SizedBox(width: 4), elo] : [elo, const SizedBox(width: 4), Flexible(child: name)]);
    }

    final box = AnimatedContainer(
      duration: AppMotion.base,
      padding: const EdgeInsets.fromLTRB(11, 11, 11, 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: serving ? Colors.white : null,
        gradient: serving
            ? null
            : LinearGradient(
                begin: isA ? Alignment.topLeft : Alignment.topRight,
                end: isA ? Alignment.bottomRight : Alignment.bottomLeft,
                colors: isA ? const [Color(0xFFEAF0FF), Color(0xFFF5F7FD)] : const [Color(0xFFEEF0F6), Color(0xFFF7F8FB)],
              ),
        border: Border.all(color: serving ? AppColors.court600 : Colors.transparent, width: 2.5),
        boxShadow: serving ? const [BoxShadow(color: Color(0x991E5BFF), blurRadius: 24, spreadRadius: -14, offset: Offset(0, 10))] : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 24, child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: isA ? [label, serve] : [serve, label])),
        const SizedBox(height: 4),
        Center(child: FlipScore(value: score, style: AppText.num(84, height: 1, color: AppColors.ink900).copyWith(letterSpacing: -4))),
        const SizedBox(height: 4),
        nameLine(players[0], true),
        nameLine(players[1], false),
      ]),
    );
    return shake == 0 ? box : box.animate(key: ValueKey(shake)).shake(hz: 5, offset: const Offset(4, 0), duration: 450.ms);
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.engine, required this.done, required this.info});
  final ScoringEngine engine;
  final bool done;
  final LiveMatchInfo info;

  @override
  Widget build(BuildContext context) {
    final s = engine.state;
    Widget w;
    if (done) {
      final win = engine.matchWinner!;
      w = RallyChip(label: 'Đội ${win.label} thắng trận ${s.gamesWon(Team.a)}–${s.gamesWon(Team.b)}', icon: Symbols.emoji_events_rounded, tone: ChipTone.lime);
    } else {
      switch (engine.phase) {
        case MatchPhase.goldenPoint:
          w = const RallyChip(label: 'ĐIỂM VÀNG · AI CHẠM 30 THẮNG', tone: ChipTone.stripe);
        case MatchPhase.deuce:
          w = const RallyChip(label: 'DEUCE · phải hơn 2 điểm', icon: Symbols.balance_rounded, tone: ChipTone.gold);
        case MatchPhase.matchPoint:
          w = RallyChip(label: 'MATCH POINT · Đội ${engine.pointHolder!.label}', icon: Symbols.bolt_rounded, tone: ChipTone.stripe);
        case MatchPhase.gamePoint:
          w = RallyChip(label: 'GAME POINT · Đội ${engine.pointHolder!.label}', icon: Symbols.bolt_rounded, tone: ChipTone.lime);
        case MatchPhase.normal || MatchPhase.finished:
          final srv = (s.server == Team.a ? info.teamA : info.teamB)[engine.serverIndex];
          final rcv = (s.server == Team.a ? info.teamB : info.teamA)[engine.receiverIndex];
          w = Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 11.5), children: [
              const TextSpan(text: 'Giao: '),
              TextSpan(text: srv.name, style: AppText.smallStrong.copyWith(fontSize: 11.5)),
              const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.symmetric(horizontal: 3), child: Icon(Symbols.arrow_right_alt_rounded, size: 14, color: AppColors.muted))),
              const TextSpan(text: 'nhận: '),
              TextSpan(text: rcv.name, style: AppText.smallStrong.copyWith(fontSize: 11.5)),
            ]),
          );
      }
    }
    return AnimatedSwitcher(
      duration: AppMotion.base,
      transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.spring), child: FadeTransition(opacity: a, child: c)),
      child: KeyedSubtree(key: ValueKey('${engine.phase}${s.scoreA}${s.scoreB}${s.server}'), child: w),
    );
  }
}

class _PlusButton extends StatefulWidget {
  const _PlusButton({required this.label, required this.color, required this.shadow, required this.enabled, required this.onTap});
  final String label;
  final Color color;
  final List<BoxShadow> shadow;
  final bool enabled;
  final VoidCallback onTap;
  @override
  State<_PlusButton> createState() => _PlusButtonState();
}

class _PlusButtonState extends State<_PlusButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '+1 ${widget.label}',
        child: GestureDetector(
          onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.enabled ? widget.onTap : null,
          child: AnimatedScale(
            scale: _down ? .95 : 1,
            duration: AppMotion.fast,
            curve: AppMotion.spring,
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: widget.enabled ? 1 : .4,
              child: Container(
                height: 72,
                decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(18), boxShadow: widget.enabled ? widget.shadow : null),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Symbols.add_rounded, color: Colors.white, size: 24),
                  const SizedBox(width: 6),
                  Text('1', style: AppText.num(24, color: Colors.white)),
                  const SizedBox(width: 6),
                  Text(widget.label, style: AppText.button.copyWith(color: Colors.white.withValues(alpha: .85), fontSize: 13)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.onTap, this.iconColor});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? iconColor;
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: onTap == null ? .45 : 1,
        child: Material(
          color: AppColors.ink100,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: onTap,
            child: SizedBox(
              height: 56,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 24, color: iconColor ?? AppColors.ink900),
                const SizedBox(height: 2),
                Text(label, style: AppText.smallStrong.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.ink900), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        ),
      );
}

class _RallyChip extends StatelessWidget {
  const _RallyChip({required this.rally, required this.highlight});
  final Rally rally;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 48),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: highlight ? AppColors.lime100 : AppColors.paper,
          borderRadius: BorderRadius.circular(12),
          border: Border(bottom: BorderSide(color: rally.winner == Team.a ? AppColors.court600 : AppColors.ink900, width: 3)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(rally.winner.label, style: AppText.small.copyWith(fontSize: 9, fontWeight: FontWeight.w700)),
          Text('${rally.a}–${rally.b}', style: AppText.num(12.5, height: 1.1)),
        ]),
      );
}

class _Stake extends StatelessWidget {
  const _Stake({required this.title, required this.titleColor, required this.bg, required this.winners, required this.losers, required this.d});
  final String title;
  final Color titleColor, bg;
  final List<Player> winners, losers;
  final int d;
  @override
  Widget build(BuildContext context) => RallyCard(
        tone: CardTone.soft,
        color: bg,
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.smallStrong.copyWith(fontSize: 11, fontWeight: FontWeight.w800, color: titleColor)),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(winners.map((p) => p.name).join(', '), style: AppText.body.copyWith(fontSize: 12.5))),
            Text('+$d', style: AppText.num(12.5, color: AppColors.limeText)),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(losers.map((p) => p.name).join(', '), style: AppText.body.copyWith(fontSize: 12.5, color: AppColors.muted))),
            Text('−$d', style: AppText.num(12.5, color: AppColors.coral600)),
          ]),
        ]),
      );
}
