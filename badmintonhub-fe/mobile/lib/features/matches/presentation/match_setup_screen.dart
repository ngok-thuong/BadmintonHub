// Port of prototype/pages/matches/match-setup.html (route /sessions/:id/matches/new).
// Lineup arena (one hero), Elo win probability (F06 §3.1), auto pairing with shuffle animation, random draw, format sheet.
// Signed in: bench = GET /sessions/{id}/bench, auto pairing / draw = POST …/pairing/suggest, "Bắt đầu" =
// POST /sessions/{id}/matches then /matches/{id}/live (which sends `start`). Signed out: CANON preview.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import '../../sessions/data/session_models.dart' show SessionDto;
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/match_api.dart';
import '../data/match_mock.dart';
import '../data/match_models.dart';
import '../domain/elo.dart';
import 'widgets/match_actions.dart' show showGamesEntrySheet;
import 'widgets/match_result_sheet.dart' show showLiveMatchResultSheet;
import 'widgets/match_toggle.dart';
import 'widgets/shuffle_slot.dart';
import '../../../l10n/l10n.dart';

enum _Kind { md, xd, wd }

class MatchSetupScreen extends ConsumerStatefulWidget {
  const MatchSetupScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends ConsumerState<MatchSetupScreen> {
  final _rnd = math.Random();
  late final bool _live = ref.read(signedInProvider);
  late List<String?> _team = _live ? List<String?>.filled(4, null) : [...defaultLineup];
  bool _busy = false;
  String? _startKey; // one Idempotency-Key per line-up (a retry after a timeout replays the same match)
  String? _entryKey; // same for an entered result (UC-06-09)
  (String, String)? _queueKey; // (line-up, Idempotency-Key) of "Lưu đội hình chờ"
  _Kind _kind = _Kind.md;
  bool _rated = true;
  int _games = 3, _points = 21;
  int _shuffleTick = 0, _landTick = 0;
  final _landed = <int, int>{}; // per-slot land tick for manual picks
  Timer? _flicker;
  int _diceTurns = 0, _autoTurns = 0;

  Map<_Kind, String> _kindLabel(AppLocalizations l) => {_Kind.md: l.matchKindMd, _Kind.xd: l.matchKindXd, _Kind.wd: l.matchKindWd};

  EventType get _type => switch (_kind) { _Kind.md => EventType.md, _Kind.xd => EventType.xd, _Kind.wd => EventType.wd };

  static MatchPlayer _fromBench(BenchPlayer b) => MatchPlayer(player: b.toPlayer(), male: b.male, waited: b.waitedTurns);

  List<MatchPlayer> get _players => _live
      ? [for (final b in ref.read(benchProvider(widget.id)).value ?? const <BenchPlayer>[]) _fromBench(b)]
      : ref.read(checkedInPlayersProvider);
  MatchPlayer _p(String id) => _players.firstWhere((p) => p.id == id);
  bool _eligible(MatchPlayer p) => switch (_kind) { _Kind.md => p.male, _Kind.wd => !p.male, _Kind.xd => true };
  bool get _full => _team.every((x) => x != null);

  @override
  void dispose() {
    _flicker?.cancel();
    super.dispose();
  }

  void _toggle(MatchPlayer p) {
    if (_flicker != null) return;
    if (!_eligible(p)) return showRallyToast(context, context.l10n.matchSetupNotEligible(p.name, _kindLabel(context.l10n)[_kind]!), icon: Symbols.block_rounded);
    setState(() {
      final k = _team.indexOf(p.id);
      if (k >= 0) {
        _team[k] = null;
      } else {
        final free = _team.indexOf(null);
        if (free < 0) {
          showRallyToast(context, context.l10n.matchSetupTeamFull, icon: Symbols.info_rounded);
          return;
        }
        _team[free] = p.id;
        _landed[free] = (_landed[free] ?? 0) + 1;
      }
    });
  }

  void _shuffleTo(List<String> next, String msg) {
    _flicker?.cancel();
    setState(() => _shuffleTick++);
    var ticks = 0;
    final pool = [...next];
    _flicker = Timer.periodic(const Duration(milliseconds: 110), (t) {
      if (!mounted) return t.cancel();
      ticks++;
      if (ticks >= 5) {
        t.cancel();
        _flicker = null;
        setState(() {
          _team = [...next];
          _landTick++;
        });
        showRallyToast(context, msg, icon: Symbols.auto_awesome_rounded);
      } else {
        pool.shuffle(_rnd);
        setState(() => _team = [...pool]);
      }
    });
  }

  /// Server-side pairing (§3.1 balanced, or the random draw); the shuffle animation lands on its answer.
  Future<void> _suggest({required bool random}) async {
    if (_flicker != null || _busy) return;
    final l = context.l10n;
    final locked = random ? const <String>[] : _team.whereType<String>().where((id) => _eligible(_p(id))).toList();
    setState(() {
      _busy = true;
      if (random) {
        _diceTurns++;
      } else {
        _autoTurns++;
      }
    });
    try {
      final s = await ref.read(matchRepositoryProvider).suggest(widget.id, _type, locked: locked, random: random);
      if (!mounted) return;
      _startKey = null;
      _entryKey = null;
      _shuffleTo(s.lineup, random ? l.matchSetupDrawDone : l.matchSetupBalanced(s.preview.diff));
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.group_off_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _auto() {
    if (_live) {
      _suggest(random: false);
      return;
    }
    if (_flicker != null) return;
    final pool = [for (final p in _players.where(_eligible)) PairCandidate(id: p.id, elo: p.elo, waited: p.waited)];
    final locked = _team.whereType<String>().where((id) => _eligible(_p(id))).toList();
    final next = autoPair(locked: locked, pool: pool, keepOnA: 'TK');
    if (next == null) return showRallyToast(context, context.l10n.matchSetupNotEnough, icon: Symbols.group_off_rounded);
    final elo = {for (final p in _players) p.id: p.elo};
    final d = (((elo[next[0]]! + elo[next[1]]!) - (elo[next[2]]! + elo[next[3]]!)) / 2).abs().round();
    setState(() => _autoTurns++);
    _shuffleTo(next, context.l10n.matchSetupBalanced(d));
  }

  void _random() {
    if (_live) {
      _suggest(random: true);
      return;
    }
    if (_flicker != null) return;
    final pool = _players.where(_eligible).map((p) => p.id).toList()..shuffle(_rnd);
    if (pool.length < 4) return showRallyToast(context, context.l10n.matchSetupNotEnough, icon: Symbols.group_off_rounded);
    setState(() => _diceTurns++);
    _shuffleTo(pool.take(4).toList(), context.l10n.matchSetupDrawDone);
  }

  void _setKind(_Kind k) {
    setState(() {
      _kind = k;
      _team = [for (final id in _team) id != null && _eligible(_p(id)) ? id : null];
    });
    if (k == _Kind.wd && (!_live || _players.where((p) => !p.male).length < 4)) {
      showRallyToast(context, _live ? context.l10n.matchSetupNotEnough : context.l10n.matchSetupFewWomen, icon: Symbols.info_rounded);
    }
  }

  void _openFormat() {
    var g = _games, pts = _points;
    showRallySheet<void>(
      context,
      title: context.l10n.matchSetupFormatTitle,
      subtitle: context.l10n.matchSetupFormatSubtitle,
      child: StatefulBuilder(
        builder: (ctx, setSheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.matchSetupGameCount, style: AppText.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            RallyChoiceChip(label: context.l10n.matchSetupGames(1), selected: g == 1, onTap: () => setSheet(() => g = 1)),
            RallyChoiceChip(label: context.l10n.matchSetupBestOf3, selected: g == 3, onTap: () => setSheet(() => g = 3)),
          ]),
          const SizedBox(height: 16),
          Text(context.l10n.matchSetupPointsPerGame, style: AppText.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final v in const [11, 15, 21]) RallyChoiceChip(label: '$v', selected: pts == v, onTap: () => setSheet(() => pts = v)),
          ]),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Symbols.info_rounded, size: 18, color: AppColors.court600),
              const SizedBox(width: 8),
              Expanded(child: Text(context.l10n.matchSetupRulesNote, style: AppText.small.copyWith(color: AppColors.ink700, fontSize: 12.5))),
            ]),
          ),
          const SizedBox(height: 16),
          RallyButton(
            label: context.l10n.commonApply,
            expand: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _games = g;
                _points = pts;
              });
              showRallyToast(context, context.l10n.matchSetupFormatUpdated, icon: Symbols.scoreboard_rounded);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _start() async {
    if (!_full) return showRallyToast(context, context.l10n.matchSetupPickFour, icon: Symbols.info_rounded);
    if (!_live) {
      context.push('/matches/tonight-1/live');
      return;
    }
    if (_busy) return;
    final session = ref.read(setupSessionProvider(widget.id)).value;
    final ids = _team.whereType<String>().toList();
    setState(() => _busy = true);
    try {
      _startKey ??= const Uuid().v4();
      final m = await ref.read(matchRepositoryProvider).create(
        widget.id,
        MatchCreateInput(
          eventType: _type,
          teamA: ids.sublist(0, 2),
          teamB: ids.sublist(2),
          courtLabel: session?.courts.firstOrNull?.name,
          isRanked: _rated,
          bestOf: _games,
          pointsToWin: _points,
        ),
        idempotencyKey: _startKey,
      );
      if (!mounted) return;
      _startKey = null;
      ref.invalidate(benchProvider(widget.id));
      context.push('/matches/${m.id}/live');
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Lưu đội hình chờ" (UC-06-01 A3): the line-up becomes a scheduled match (`queue: true`, the court may be busy)
  /// listed under "Trận trong buổi"; the picker is cleared for the next one. The preview keeps its toast.
  Future<void> _queue() async {
    final l = context.l10n;
    if (!_live) return showRallyToast(context, l.matchSetupDraftSaved, icon: Symbols.bookmark_rounded);
    if (!_full) return showRallyToast(context, l.matchSetupPickFour, icon: Symbols.info_rounded);
    if (_busy) return;
    final session = ref.read(setupSessionProvider(widget.id)).value;
    final ids = _team.whereType<String>().toList();
    final lineup = '${_type.code}:${ids.join(',')}:$_rated:$_games:$_points';
    if (_queueKey?.$1 != lineup) _queueKey = (lineup, const Uuid().v4());
    setState(() => _busy = true);
    try {
      await ref.read(matchRepositoryProvider).create(
        widget.id,
        MatchCreateInput(
          eventType: _type,
          teamA: ids.sublist(0, 2),
          teamB: ids.sublist(2),
          courtLabel: session?.courts.firstOrNull?.name,
          isRanked: _rated,
          bestOf: _games,
          pointsToWin: _points,
          queue: true,
        ),
        idempotencyKey: _queueKey!.$2,
      );
      if (!mounted) return;
      _queueKey = null;
      ref.invalidate(benchProvider(widget.id));
      ref.invalidate(sessionMatchesProvider(widget.id));
      setState(() => _team = List<String?>.filled(4, null));
      showRallyToast(context, l.matchSetupQueued, icon: Symbols.bookmark_added_rounded);
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "⋯" → "Nhập kết quả đã đấu" (UC-06-09, signed in); the preview keeps the "coming soon" toast.
  void _openOptions() {
    if (!_live) return comingSoon(context, context.l10n.matchOptions);
    final l = context.l10n;
    showRallySheet<void>(
      context,
      title: l.matchOptions,
      child: Builder(
        builder: (ctx) => RallyCard(
          key: const Key('match_entry_option'),
          tone: CardTone.soft,
          padding: const EdgeInsets.all(14),
          onTap: () {
            Navigator.of(ctx).pop();
            _enterResult();
          },
          child: Row(
            children: [
              const IconTile(icon: Symbols.edit_note_rounded, bg: AppColors.ink900, fg: AppColors.lime400),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(l.matchEntryOption, style: AppText.label), Text(l.matchEntryOptionSub, style: AppText.small)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// UC-06-09: the picked line-up + game scores → POST /sessions/{id}/matches/results → result sheet (confirmations).
  Future<void> _enterResult() async {
    final l = context.l10n;
    if (!_full) return showRallyToast(context, l.matchEntryPickFour, icon: Symbols.info_rounded);
    final cap = (_points + 9).clamp(_points, 30);
    final games = await showGamesEntrySheet(context, bestOf: _games, pointsToWin: _points, pointCap: cap);
    if (games == null || !mounted) return;
    final session = ref.read(setupSessionProvider(widget.id)).value;
    final ids = _team.whereType<String>().toList();
    setState(() => _busy = true);
    try {
      _entryKey ??= const Uuid().v4();
      final m = await ref.read(matchRepositoryProvider).enterResult(
        widget.id,
        MatchCreateInput(
          eventType: _type,
          teamA: ids.sublist(0, 2),
          teamB: ids.sublist(2),
          courtLabel: session?.courts.firstOrNull?.name,
          isRanked: _rated,
          bestOf: _games,
          pointsToWin: _points,
        ),
        games,
        idempotencyKey: _entryKey,
      );
      if (!mounted) return;
      _entryKey = null;
      ref.invalidate(benchProvider(widget.id));
      ref.invalidate(sessionMatchesProvider(widget.id));
      showRallyToast(context, l.matchEntrySaved, icon: Symbols.verified_rounded);
      await showLiveMatchResultSheet(context, matchId: m.id);
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _liveBody(BuildContext context) {
    final sessionAsync = ref.watch(setupSessionProvider(widget.id));
    final benchAsync = ref.watch(benchProvider(widget.id));
    final error = sessionAsync.error ?? benchAsync.error;
    final body = error != null
        ? SessionsError(
            error: error,
            onRetry: () {
              ref.invalidate(setupSessionProvider(widget.id));
              ref.invalidate(benchProvider(widget.id));
            },
          )
        : const SessionsLoading(cards: 3);
    return RallyPage(
      appBar: RallyAppBar(kicker: '', title: context.l10n.matchSetupTitle, showBack: true),
      children: [body],
    );
  }

  @override
  Widget build(BuildContext context) {
    final _ContextCard context0;
    final DateTime start;
    final String court;
    final List<MatchPlayer> players;
    if (_live) {
      final SessionDto? s = ref.watch(setupSessionProvider(widget.id)).value;
      final bench = ref.watch(benchProvider(widget.id)).value;
      if (s == null || bench == null) return _liveBody(context);
      players = [for (final b in bench) _fromBench(b)];
      start = s.start;
      court = s.courts.firstOrNull?.name ?? context.l10n.matchLiveDefaultCourt;
      final courts = s.courts.map((c) => c.name).join(', ');
      context0 = _ContextCard(
        club: s.clubName ?? '',
        title: s.title,
        line: [fmtTimeRange(s.start, s.end), ?s.venue?.shortName, if (courts.isNotEmpty) courts].join(' · '),
        checkedIn: '${s.checkedInCount}/${s.capacity}',
        sessionId: widget.id,
        court: court,
      );
    } else {
      final session = ref.watch(tonightSessionProvider);
      players = ref.watch(checkedInPlayersProvider);
      start = session.start;
      court = 'Sân 3';
      context0 = _ContextCard(court: court, club: 'CLB Smashers Q7', title: session.title, line: '${fmtTimeRange(session.start, session.end)} · Tân Phong · ${session.courts}', checkedIn: '${session.registered.length}/${session.capacity}');
    }
    final sections = <Widget>[
      context0,
      Column(children: [
        RallySegmented<_Kind>(segments: _kindLabel(context.l10n), value: _kind, onChanged: _setKind),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _RatedCard(rated: _rated, onChanged: (v) => setState(() => _rated = v))),
            const SizedBox(width: 10),
            Expanded(child: _FormatCard(label: context.l10n.matchSetupFormatSummary(_games == 3 ? 3 : 1, _points), onTap: _openFormat)),
          ]),
        ),
      ]),
      _Arena(court: court, team: _team, lookup: _p, shuffleTick: _shuffleTick, landTick: _landTick, landed: _landed),
      _Forecast(team: _team, lookup: _p, rated: _rated),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _BenchHeader(
          count: players.where(_eligible).length,
          trailing: Tooltip(
            message: context.l10n.matchSetupRandomDraw,
            child: GestureDetector(
              onTap: _random,
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.buttonSm)),
                child: AnimatedRotation(turns: _diceTurns.toDouble(), duration: 700.ms, curve: AppMotion.easeOut, child: const Icon(Symbols.casino_rounded, size: 20)),
              ),
            ),
          ),
        ),
        for (var r = 0; r < players.length; r += 2) ...[
          if (r > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var c = r; c < r + 2; c++) ...[
                if (c > r) const SizedBox(width: 8),
                Expanded(child: c < players.length ? _Pick(player: players[c], slot: _team.indexOf(players[c].id), eligible: _eligible(players[c]), onTap: () => _toggle(players[c])) : const SizedBox()),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 12),
        _AutoButton(turns: _autoTurns, onTap: _auto),
        const SizedBox(height: 8),
        Center(child: Text(context.l10n.matchSetupAutoHint, style: AppText.small.copyWith(fontSize: 11.5))),
      ]),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.matchSetupKicker(fmtWeekdayShort(start), fmtDate(start), court),
        title: context.l10n.matchSetupTitle,
        showBack: true,
        actions: [RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: context.l10n.commonOptions, onPressed: _openOptions)],
      ),
      bottomBar: ActionBar(children: [
        SizedBox(
          width: 56,
          child: Tooltip(
            message: context.l10n.matchSetupQueue,
            child: RallyButton(key: const Key('match_setup_queue'), label: '', icon: Symbols.bookmark_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, onPressed: _queue),
          ),
        ),
        Expanded(
          child: AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: _full ? 1 : .5,
            child: RallyButton(label: context.l10n.matchSetupStart, icon: Symbols.play_circle_rounded, size: ButtonSize.lg, expand: true, loading: _busy, onPressed: _start),
          ),
        ),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({required this.club, required this.title, required this.line, required this.checkedIn, required this.court, this.sessionId = 'tonight'});
  final String club, title, line, checkedIn, sessionId, court;
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: () => context.canPop() ? context.pop() : context.go('/sessions/$sessionId'),
        child: Row(children: [
          const IconTile(icon: Symbols.sports_tennis_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(club.toUpperCase(), style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
              Text(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(line, style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted, height: 16 / 12)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            RallyChip(label: context.l10n.matchSetupCourtFree(court), tone: ChipTone.limeSoft, leading: LiveDot(color: AppColors.lime600, size: 6)),
            const SizedBox(height: 4),
            Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600), children: [
              TextSpan(text: checkedIn, style: AppText.num(11.5, color: AppColors.ink900)),
              TextSpan(text: context.l10n.matchSetupCheckedInSuffix),
            ])),
          ]),
        ]),
      );
}

class _RatedCard extends StatelessWidget {
  const _RatedCard({required this.rated, required this.onChanged});
  final bool rated;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => RallyCard(
        padding: const EdgeInsets.all(12),
        onTap: () => onChanged(!rated),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(context.l10n.matchSetupNature, style: AppText.micro.copyWith(letterSpacing: .8))),
            MatchToggle(value: rated, onChanged: onChanged, semanticLabel: context.l10n.matchSetupRated),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const IconTile(icon: Symbols.military_tech_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 32, filled: true),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rated ? context.l10n.matchSetupRated : context.l10n.matchSetupFriendly, style: AppText.label),
                Text(rated ? 'Elo · K = 32' : context.l10n.matchSetupNoElo, style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
              ]),
            ),
          ]),
        ]),
      );
}

class _FormatCard extends StatelessWidget {
  const _FormatCard({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => RallyCard(
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 28,
            child: Row(children: [
              Expanded(child: Text(context.l10n.matchSetupFormat, style: AppText.micro.copyWith(letterSpacing: .8))),
              Text(context.l10n.matchSetupChange, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 11.5)),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const IconTile(icon: Symbols.scoreboard_rounded, size: 32),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: AppText.label.copyWith(height: 16 / 13)),
                Text(context.l10n.matchSetupDeuceNote, style: AppText.small.copyWith(fontSize: 11)),
              ]),
            ),
          ]),
        ]),
      );
}

class _Arena extends StatelessWidget {
  final String court;
  const _Arena({required this.court, required this.team, required this.lookup, required this.shuffleTick, required this.landTick, required this.landed});
  final List<String?> team;
  final MatchPlayer Function(String) lookup;
  final int shuffleTick, landTick;
  final Map<int, int> landed;

  @override
  Widget build(BuildContext context) {
    final full = team.every((x) => x != null);
    int elo(int i) => lookup(team[i]!).elo;
    final sumA = full ? elo(0) + elo(1) : null, sumB = full ? elo(2) + elo(3) : null;
    final avgA = sumA == null ? null : sumA / 2, avgB = sumB == null ? null : sumB / 2;
    final e = full ? expectedScore(avgA!, avgB!) : .5;
    final pA = (e * 100).round();
    return RallyHeroCard(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Row(children: [
          const Icon(Symbols.stadium_rounded, size: 18, color: AppColors.lime400),
          const SizedBox(width: 6),
          Expanded(child: Text(context.l10n.matchSetupLineup(court.toUpperCase()), style: AppText.micro.copyWith(color: AppColors.lime400, letterSpacing: .8))),
          Text(context.l10n.matchSetupTapToSwap, style: AppText.small.copyWith(color: Colors.white54, fontSize: 11)),
        ]),
        const SizedBox(height: 10),
        _TeamBox(label: context.l10n.matchTeamUpper('A'), accent: AppColors.court500, posColor: AppColors.court600, sum: sumA, avg: avgA, slots: [0, 1], team: team, lookup: lookup, shuffleTick: shuffleTick, landTick: landTick, landed: landed),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(children: [
            Row(children: [
              Expanded(child: _Prob(value: full ? pA : null, color: AppColors.court400, alignEnd: true)),
              Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.lime400,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.lime400.withValues(alpha: .12), spreadRadius: 6)],
                ),
                child: Text('VS', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.ink900)),
              ),
              Expanded(child: _Prob(value: full ? 100 - pA : null, color: AppColors.gold400, alignEnd: false)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 12,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: .5, end: e),
                  duration: 1100.ms,
                  curve: AppMotion.easeOut,
                  builder: (_, v, _) => Row(children: [
                    Expanded(
                      flex: (v * 1000).round().clamp(1, 999),
                      child: const _ShimmerBar(colors: [AppColors.court600, AppColors.court400]),
                    ),
                    Expanded(
                      flex: ((1 - v) * 1000).round().clamp(1, 999),
                      child: const _ShimmerBar(colors: [AppColors.gold400, AppColors.gold500]),
                    ),
                  ]),
                ),
              ),
             ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Symbols.balance_rounded, size: 18, color: AppColors.lime400),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  full ? balanceLabel(avgA!, avgB!) : context.l10n.matchSetupNeedMore(team.where((x) => x == null).length),
                  style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .75)),
                ),
              ),
            ]),
          ]),
        ),
        _TeamBox(label: context.l10n.matchTeamUpper('B'), accent: AppColors.gold400, posColor: AppColors.gold600, sum: sumB, avg: avgB, slots: [2, 3], team: team, lookup: lookup, shuffleTick: shuffleTick, landTick: landTick, landed: landed),
      ]),
    );
  }
}

class _Prob extends StatelessWidget {
  const _Prob({required this.value, required this.color, required this.alignEnd});
  final int? value;
  final Color color;
  final bool alignEnd;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        value == null
            ? Text('—', style: AppText.num(26, color: color, height: 28 / 26))
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 50, end: value!.toDouble()),
                duration: 900.ms,
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Text('${v.round()}%', style: AppText.num(26, color: color, height: 28 / 26)),
              ),
        Text(context.l10n.matchSetupWinChance, style: AppText.small.copyWith(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.w600)),
      ]);
}

class _TeamBox extends StatelessWidget {
  const _TeamBox({
    required this.label,
    required this.accent,
    required this.posColor,
    required this.sum,
    required this.avg,
    required this.slots,
    required this.team,
    required this.lookup,
    required this.shuffleTick,
    required this.landTick,
    required this.landed,
  });
  final String label;
  final Color accent, posColor;
  final int? sum;
  final double? avg;
  final List<int> slots;
  final List<String?> team;
  final MatchPlayer Function(String) lookup;
  final int shuffleTick, landTick;
  final Map<int, int> landed;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .06),
          border: Border(left: BorderSide(color: accent, width: 3)),
        ),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(label, style: AppText.label.copyWith(color: Colors.white, letterSpacing: .6))),
            Text.rich(TextSpan(style: AppText.small.copyWith(color: Colors.white60, fontSize: 11.5), children: [
              TextSpan(text: context.l10n.matchSetupTotalPrefix),
              TextSpan(text: sum == null ? '—' : fmtElo(sum!), style: AppText.num(11.5, color: Colors.white)),
              TextSpan(text: context.l10n.matchSetupAvgSep),
              TextSpan(text: avg == null ? '—' : fmtElo(avg!), style: AppText.num(11.5, color: Colors.white)),
            ])),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (final s in slots) ...[
              if (s != slots.first) const SizedBox(width: 8),
              Expanded(
                child: ShuffleSlot(
                  index: s,
                  shuffleTick: shuffleTick,
                  landTick: landTick + (landed[s] ?? 0),
                  child: _PSlot(id: team[s], pos: s % 2 + 1, posColor: posColor, lookup: lookup),
                ),
              ),
            ],
          ]),
        ]),
      ),
      );
}

class _PSlot extends StatelessWidget {
  const _PSlot({required this.id, required this.pos, required this.posColor, required this.lookup});
  final String? id;
  final int pos;
  final Color posColor;
  final MatchPlayer Function(String) lookup;
  @override
  Widget build(BuildContext context) {
    final p = id == null ? null : lookup(id!);
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: p == null ? Colors.transparent : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: p == null ? Border.all(color: Colors.white.withValues(alpha: .25), width: 1.5) : null,
        ),
        child: p == null
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Symbols.person_add_rounded, size: 18, color: Colors.white.withValues(alpha: .6)),
                const SizedBox(width: 4),
                Text(context.l10n.matchSetupPickPlayer, style: AppText.smallStrong.copyWith(color: Colors.white.withValues(alpha: .6), fontSize: 12.5)),
              ])
            : Row(children: [
                RallyAvatar(initials: p.initials, tint: p.tint, me: p.isMe, size: AvatarSize.sm),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: AppText.label.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text.rich(
                      TextSpan(style: AppText.small.copyWith(fontSize: 10.5), children: [
                        TextSpan(text: p.player.tier, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const TextSpan(text: ' · '),
                        TextSpan(text: fmtElo(p.elo), style: AppText.num(10.5, weight: FontWeight.w500, color: AppColors.muted)),
                      ]),
                    ),
                  ]),
                ),
              ]),
      ),
      Positioned(
        top: -6,
        left: -6,
        child: Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: posColor, shape: BoxShape.circle),
          child: Text('$pos', style: AppText.num(10, color: Colors.white)),
        ),
      ),
    ]);
  }
}

class _Forecast extends StatelessWidget {
  const _Forecast({required this.team, required this.lookup, required this.rated});
  final List<String?> team;
  final MatchPlayer Function(String) lookup;
  final bool rated;

  @override
  Widget build(BuildContext context) {
    final full = team.every((x) => x != null);
    Widget body;
    if (!full) {
      body = _note(context.l10n.matchSetupForecastNeedFour);
    } else if (!rated) {
      body = _note(context.l10n.matchSetupForecastFriendly);
    } else {
      final ps = [for (final id in team) lookup(id!)];
      final e = expectedScore((ps[0].elo + ps[1].elo) / 2, (ps[2].elo + ps[3].elo) / 2);
      final winA = eloDelta(e, won: true), winB = eloDelta(1 - e, won: true);
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _col(context.l10n.matchIfTeamAWins, AppColors.court600, winA, ps.sublist(0, 2), ps.sublist(2))),
        const SizedBox(width: 8),
        Expanded(child: _col(context.l10n.matchIfTeamBWins, AppColors.goldText, winB, ps.sublist(2), ps.sublist(0, 2))),
      ]);
    }
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.matchSetupForecastTitle, icon: Symbols.trending_up_rounded, trailing: const RallyChip(label: 'K = 32')),
        AnimatedSwitcher(duration: AppMotion.base, child: KeyedSubtree(key: ValueKey('${team.join()}$rated'), child: body)),
        const SizedBox(height: 8),
        Text(context.l10n.matchSetupForecastFormula, style: AppText.small.copyWith(fontSize: 11)),
      ]),
    );
  }

  Widget _note(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Center(child: Text(t, style: AppText.small)));

  Widget _col(String label, Color color, int d, List<MatchPlayer> winners, List<MatchPlayer> losers) => RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.smallStrong.copyWith(color: color, fontSize: 11.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final p in winners) _row(p.name, '+$d', AppColors.limeText, false),
          for (final p in losers) _row(p.name, '−$d', AppColors.coral600, true),
        ]),
      );

  Widget _row(String name, String v, Color c, bool muted) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(children: [
          Expanded(child: Text(name, style: AppText.body.copyWith(fontSize: 12.5, color: muted ? AppColors.muted : AppColors.text), overflow: TextOverflow.ellipsis)),
          Text(v, style: AppText.num(12.5, color: c)),
        ]),
      );
}

class _Pick extends StatelessWidget {
  const _Pick({required this.player, required this.slot, required this.eligible, required this.onTap});
  final MatchPlayer player;
  final int slot;
  final bool eligible;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final sel = slot >= 0;
    final inA = slot >= 0 && slot < 2;
    return AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: eligible ? 1 : .4,
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: sel ? AppColors.court50 : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sel ? AppColors.court600 : AppColors.line, width: 1.5),
          ),
          child: Row(children: [
            RallyAvatar(initials: player.initials, tint: player.tint, me: player.isMe, size: AvatarSize.sm),
            const SizedBox(width: 8),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(player.isMe ? context.l10n.matchYou : player.name, style: AppText.label.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${fmtElo(player.elo)} · ${eligible ? context.l10n.matchSetupWaited(player.waited) : context.l10n.matchSetupIneligible}',
                    style: AppText.num(10.5, weight: FontWeight.w500, color: AppColors.muted, height: 16 / 10.5)),
              ]),
            ),
            AnimatedContainer(
              duration: AppMotion.fast,
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: !sel ? AppColors.ink100 : (inA ? AppColors.court600 : AppColors.gold600), shape: BoxShape.circle),
              child: sel
                  ? Text('${inA ? 'A' : 'B'}${slot % 2 + 1}', style: AppText.num(10, color: Colors.white))
                  : const Icon(Symbols.add_rounded, size: 14, color: AppColors.muted),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AutoButton extends StatelessWidget {
  const _AutoButton({required this.turns, required this.onTap});
  final int turns;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        scale: .97,
        child: Container(
          height: 48,
          decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.button)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedRotation(turns: turns.toDouble(), duration: 700.ms, curve: AppMotion.easeOut, child: const Icon(Symbols.auto_awesome_rounded, color: AppColors.lime400, size: 20)),
            const SizedBox(width: 8),
            Text(context.l10n.matchSetupAutoPair, style: AppText.button.copyWith(color: Colors.white)),
          ]),
        ),
      );
}


/// `.prob i` segment: gradient fill + a white highlight sweeping across every 2.2 s (`shimmer` keyframes).
class _ShimmerBar extends StatefulWidget {
  const _ShimmerBar({required this.colors});
  final List<Color> colors;
  @override
  State<_ShimmerBar> createState() => _ShimmerBarState();
}

class _ShimmerBarState extends State<_ShimmerBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: widget.colors)),
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => FractionalTranslation(
              translation: Offset(-1 + 2 * _c.value, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.transparent, Colors.white.withValues(alpha: .45), Colors.transparent]),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
}

class _BenchHeader extends StatelessWidget {
  const _BenchHeader({required this.count, required this.trailing});
  final int count;
  final Widget trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const Icon(Symbols.how_to_reg_rounded, size: 24, color: AppColors.court600),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.section, children: [
              TextSpan(text: context.l10n.matchSetupCheckedInPrefix),
              TextSpan(text: context.l10n.matchSetupEligibleCount(count), style: AppText.section.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.muted)),
            ])),
          ),
          trailing,
        ]),
      );
}
