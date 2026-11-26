// Port of prototype/pages/matches/match-live.html (light version, route /matches/:id/live).
// BWF engine (domain/scoring_engine.dart), flip scoreboard, CustomPainter court with parabolic shuttle,
// 72px +1 buttons, undo / serve change / break, keep-screen-on toggle (wakelock), result sheet with Elo ±.
// Signed in: GET /matches/{id} (+ `start` when still scheduled), the engine is rebuilt from GET …/events and every
// tap goes through [LiveScorer] (optimistic, offline outbox → POST …/events). Viewers follow `match:{id}` (WebSocket).
// "⋯" (T-8): take the scoring lock on this device (POST /matches/{id}/scorer, BR-06-14) and void the match.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/realtime/realtime_protocol.dart';
import '../../../core/realtime/realtime_providers.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubDetailProvider;
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/live_scorer.dart';
import '../data/match_api.dart';
import '../data/match_mock.dart';
import '../data/match_models.dart';
import '../data/screen_wake.dart';
import '../data/sqlite_outbox_store.dart';
import '../domain/elo.dart';
import '../domain/scoring_engine.dart';
import 'widgets/flip_score.dart';
import 'widgets/live_court.dart';
import 'widgets/match_toggle.dart';
import 'widgets/match_result_sheet.dart';
import '../../../l10n/l10n.dart';

class MatchLiveScreen extends ConsumerStatefulWidget {
  const MatchLiveScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<MatchLiveScreen> createState() => _MatchLiveScreenState();
}

/// SQLite on Android / iOS / macOS, shared_preferences elsewhere; overridden in tests (in-memory outbox).
final outboxStoreProvider = Provider<OutboxStore>((_) => defaultOutboxStore());

class _MatchLiveScreenState extends ConsumerState<MatchLiveScreen> {
  late final bool _live = ref.read(signedInProvider);
  ScoringEngine? _mockEngine;
  LiveScorer? _scorer;
  MatchDto? _match;
  Object? _loadError;
  VoidCallback? _unsub;
  StreamSubscription<SyncNotice>? _noticeSub;
  bool _resultOpen = false;
  ScoringEngine? _seenEngine;

  ScoringEngine get _engine => _scorer?.engine ?? (_mockEngine ??= ScoringEngine.canonTonight());
  final _courtKey = GlobalKey<LiveCourtState>();
  final _tl = ScrollController();
  final _rnd = math.Random();
  late MatchState _shown = _engine.state; // what the UI displays (updates when the shuttle lands)
  int _secs = 0;
  Timer? _clock, _break, _sim;
  int _breakLeft = 0;
  bool _wake = false;
  late final ScreenWake _wakeLock = ref.read(screenWakeProvider);
  bool _lockBusy = false;
  bool _newest = false;
  int _shakeA = 0, _shakeB = 0;
  int _flightToken = 0;

  LiveMatchInfo? _liveInfo;
  LiveMatchInfo get _info => _liveInfo ?? ref.read(liveMatchProvider);

  @override
  void initState() {
    super.initState();
    if (_live) {
      _load();
    } else {
      _secs = ref.read(liveMatchProvider).elapsedSeconds;
    }
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _engine.isFinished) return;
      final started = _match?.startedAt;
      setState(() => _secs = started != null ? DateTime.now().difference(started).inSeconds.clamp(0, 359999) : _secs + 1);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTimeline());
  }

  LiveMatchInfo _infoOf(MatchDto m) {
    final l = context.l10n;
    final kind = switch (m.eventType) { EventType.md => l.matchKindMd, EventType.xd => l.matchKindXd, EventType.wd => l.matchKindWd, _ => m.eventType.code };
    return LiveMatchInfo(
      teamA: [for (final p in m.team(Team.a)) p.toPlayer()],
      teamB: [for (final p in m.team(Team.b)) p.toPlayer()],
      court: m.courtLabel ?? l.matchLiveDefaultCourt,
      kind: m.kindLine(kind, l.matchSetupRated, l.matchSetupFriendly),
      elapsedSeconds: m.startedAt == null ? 0 : DateTime.now().difference(m.startedAt!).inSeconds,
    );
  }

  /// Snapshot → (start if scheduled) → event log → local engine; then follow `match:{id}`.
  Future<void> _load() async {
    final repo = ref.read(matchRepositoryProvider);
    try {
      var m = await repo.get(widget.id);
      if (m.status == MatchStatus.scheduled && m.iAmScorer) m = await repo.start(widget.id);
      final log = await repo.events(widget.id);
      final scorer = LiveScorer(matchId: m.id, repo: repo, store: ref.read(outboxStoreProvider), rules: m.rules);
      await scorer.hydrate(log, serverLastSeq: m.lastSeq);
      if (!m.iAmScorer || m.isOver || m.status == MatchStatus.voided) scorer.markReadOnly();
      if (!mounted) return scorer.dispose();
      _noticeSub?.cancel();
      _scorer?.removeListener(_onScorer);
      _scorer?.dispose();
      _scorer = scorer..addListener(_onScorer);
      _seenEngine = scorer.engine;
      _noticeSub = scorer.notices.listen(_onNotice);
      setState(() {
        _match = m;
        _liveInfo = _infoOf(m);
        _secs = _liveInfo!.elapsedSeconds;
        _shown = scorer.engine.state;
        _loadError = null;
      });
      _subscribe();
      if (m.isOver) WidgetsBinding.instance.addPostFrameCallback((_) => _openResult());
    } on ApiError catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _subscribe() {
    if (_unsub != null) return;
    final rt = ref.read(realtimeClientProvider);
    _unsub = rt.subscribe(Rt.match(widget.id), (e) {
      if (!mounted) return;
      // The scorer's own taps echo back as `score`: only viewers follow them.
      if (e.event == 'score' && _scorer?.readOnly == true) _refreshFromServer();
      if (e.event == 'match_end' && _scorer?.readOnly == true) _refreshFromServer(openResult: true);
    });
  }

  Future<void> _refreshFromServer({bool openResult = false}) async {
    final s = _scorer;
    if (s == null) return;
    final repo = ref.read(matchRepositoryProvider);
    try {
      final m = await repo.get(widget.id);
      await s.hydrate(await repo.events(widget.id), serverLastSeq: m.lastSeq);
      if (!mounted) return;
      _match = m;
      _sync();
      if (openResult && m.isOver) _openResult();
    } on ApiError {
      // keep the last state; the next event retries
    }
  }

  void _onScorer() {
    if (!mounted) return;
    // A resync / refresh replaced the engine: show its state right away (taps update [_shown] when the shuttle lands).
    if (!identical(_seenEngine, _engine)) {
      _seenEngine = _engine;
      _flightToken++;
      _shown = _engine.state;
    }
    setState(() {});
  }

  void _onNotice(SyncNotice n) {
    if (!mounted) return;
    final l = context.l10n;
    if (n.code == 'NOT_SCORER' || n.code == 'SCORER_CONFLICT' || n.code == 'MATCH_FINISHED' || n.code == 'MATCH_NOT_STARTED') {
      showRallyToast(context, n.message, icon: Symbols.lock_rounded);
    } else {
      showRallyToast(context, l.matchLiveResynced(n.message), icon: Symbols.sync_problem_rounded);
    }
    _sync();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _break?.cancel();
    _sim?.cancel();
    _tl.dispose();
    _unsub?.call();
    _noticeSub?.cancel();
    _scorer?.removeListener(_onScorer);
    _scorer?.dispose();
    if (_wake) _wakeLock.set(false);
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
    final ev = _scorer != null ? _scorer!.point(w) : _engine.point(w);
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
        final l = context.l10n;
        showRallyToast(context, ev.switchEnds ? l.matchLiveIntervalSwitch(w.label) : l.matchLiveInterval(w.label), icon: Symbols.hourglass_top_rounded);
        _startBreak(60, label: ev.switchEnds ? l.matchLiveBreakSwitch : l.matchLiveBreakInGame);
      case ScoreEventType.gameEnd:
        showRallyToast(context, context.l10n.matchLiveGameWon(ev.winner.label, _engine.state.games.length, ev.game!.a, ev.game!.b), icon: Symbols.sports_score_rounded);
        _startBreak(120, label: context.l10n.matchLiveBreakBetweenGames);
      case ScoreEventType.matchEnd:
        showRallyToast(context, context.l10n.matchLiveMatchWon(ev.winner.label), icon: Symbols.emoji_events_rounded);
        Future.delayed(900.ms, _openResult);
      case ScoreEventType.point:
        break;
    }
  }

  bool get _canUndo => _scorer != null ? _scorer!.canUndo : _engine.canUndo;
  bool get _canScore => !_engine.isFinished && _scorer?.readOnly != true;

  void _undo() {
    if (!_canUndo) return;
    _flightToken++;
    _courtKey.currentState?.finishFlight();
    if (_scorer != null) {
      _scorer!.undo();
    } else {
      _engine.undo();
    }
    _sync();
    showRallyToast(context, context.l10n.matchLiveUndone(_engine.state.scoreA, _engine.state.scoreB), icon: Symbols.undo_rounded);
  }

  void _swap() {
    _courtKey.currentState?.finishFlight();
    if (!(_scorer != null ? _scorer!.serveChange() : _engine.switchServer())) return;
    _flightToken++;
    _sync();
    final e = _engine;
    final name = (e.state.server == Team.a ? _info.teamA : _info.teamB)[e.serverIndex].name;
    showRallyToast(context, context.l10n.matchLiveServeFixed(e.state.server.label, name), icon: Symbols.swap_horiz_rounded);
  }

  String? _breakLabel; // null → matchLiveBreakInGame (resolved in build)

  /// "Nghỉ 60s": a `pause` event (the server refuses points while paused); the end of the break sends `resume`.
  void _manualBreak() {
    _scorer?.pause();
    _startBreak(60);
  }

  void _startBreak(int secs, {String? label}) {
    _break?.cancel();
    setState(() {
      _breakLeft = secs;
      _breakLabel = label;
    });
    _break = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _breakLeft--);
      if (_breakLeft <= 0) {
        t.cancel();
        _scorer?.resume();
      }
    });
  }

  void _skipBreak() {
    _break?.cancel();
    _scorer?.resume();
    setState(() => _breakLeft = 0);
  }

  void _toggleWake(bool v) {
    setState(() => _wake = v);
    _wakeLock.set(v);
    showRallyToast(context, v ? context.l10n.matchLiveWakeOn : context.l10n.matchLiveWakeOff, icon: Symbols.light_mode_rounded);
  }

  Future<void> _openResult() async {
    if (!mounted) return;
    if (_scorer != null) {
      if (_resultOpen) return;
      _skipBreak();
      await _scorer!.drained();
      if (!mounted) return;
      _resultOpen = true;
      await showLiveMatchResultSheet(context, matchId: widget.id);
      _resultOpen = false;
      return;
    }
    if (!_engine.isFinished) {
      var guard = 0;
      while (!_engine.isFinished && guard++ < 200) {
        _engine.point(_rnd.nextDouble() < .7 ? Team.a : Team.b);
      }
      _sync();
    }
    _skipBreak();
    showMatchResultSheet(context, games: _engine.state.games, winner: _engine.matchWinner!, teamA: _info.teamA, teamB: _info.teamB, clubId: _match?.clubId);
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

  Future<void> _voidMatch() async {
    try {
      final m = await ref.read(matchRepositoryProvider).voidMatch(widget.id, context.l10n.matchLiveVoidReason);
      _scorer?.markReadOnly();
      if (!mounted) return;
      setState(() => _match = m);
      showRallyToast(context, context.l10n.matchLiveVoided, icon: Symbols.cancel_rounded);
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  // ── "⋯" options: scoring lock (BR-06-14) and void (UC-06-02 A5) ──

  /// [permission] in the match's club (false while loading / not a member). [scoreAdmin] = the server's
  /// `is_score_admin`: chairman / pro committee (members only score the matches they were given).
  bool _clubCan(String permission, {bool scoreAdmin = false}) {
    final m = _match;
    if (m == null) return false;
    final club = ref.read(clubDetailProvider(m.clubId)).value;
    if (club == null || !club.can(permission)) return false;
    return !scoreAdmin || club.myRole == ClubRole.chairman || club.myRole == ClubRole.proCommittee;
  }

  /// This device does not hold the lock (someone else scores, or I score on another device) and I may take it.
  bool get _canTakeLock {
    final m = _match, s = _scorer;
    if (m == null || s == null || !m.openForScoring) return false;
    if (m.iAmScorer && !s.readOnly) return false;
    return m.iAmScorer || _clubCan('match.score', scoreAdmin: true);
  }

  /// The scorer or a BCM (match.create) may void a match that is still open (server rule of `POST …/void`).
  bool get _canVoidLive {
    final m = _match;
    if (m == null || _scorer == null || !m.openForScoring) return false;
    return m.iAmScorer || _clubCan('match.create');
  }

  /// Centred confirmation like `#end-confirm`; true when confirmed.
  Future<bool> _confirm({required IconData icon, required String title, required String body, required String confirm, bool danger = false}) async {
    final ok = await showModalBottomSheet<bool>(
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
            decoration: BoxDecoration(color: danger ? AppColors.coral100 : AppColors.court100, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, size: 28, color: danger ? AppColors.coral600 : AppColors.court600),
          ),
          const SizedBox(height: 8),
          Text(title, style: AppText.h2, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(body, style: AppText.small, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 20),
          RallyButton(
            key: const Key('match_confirm_yes'),
            label: confirm,
            variant: danger ? ButtonVariant.danger : ButtonVariant.primary,
            expand: true,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
          const SizedBox(height: 8),
          RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(ctx).pop(false)),
        ]),
      ),
    );
    return ok == true;
  }

  /// "Chuyển khoá ghi điểm về máy này": POST /matches/{id}/scorer, then the screen is rebuilt from the server's log.
  Future<void> _takeLock() async {
    if (_lockBusy) return;
    final l = context.l10n;
    final ok = await _confirm(icon: Symbols.lock_open_rounded, title: l.matchLockConfirmTitle, body: l.matchLockConfirmBody, confirm: l.matchLockConfirm);
    if (!ok || !mounted) return;
    setState(() => _lockBusy = true);
    try {
      await ref.read(matchRepositoryProvider).takeScorerLock(widget.id);
      // Taps queued here without the lock are not sent: the server's score is the truth from now on.
      _scorer?.discardPending();
      await ref.read(outboxStoreProvider).save(widget.id, const []);
      await _load();
      if (mounted) showRallyToast(context, l.matchLockTaken, icon: Symbols.lock_rounded);
    } on ApiError catch (e) {
      if (!mounted) return;
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
      // MATCH_FINISHED: the match ended (or was voided) meanwhile → show what the server has.
      if (e.code == 'MATCH_FINISHED') await _load();
    } finally {
      if (mounted) setState(() => _lockBusy = false);
    }
  }

  Future<void> _confirmVoid() async {
    final l = context.l10n;
    final ok = await _confirm(icon: Symbols.cancel_rounded, title: l.matchVoidLiveTitle, body: l.matchVoidLiveBody, confirm: l.matchLiveCancelMatch, danger: true);
    if (ok && mounted) await _voidMatch();
  }

  Widget _option(
    BuildContext ctx, {
    required Key key,
    required IconData icon,
    required Color bg,
    required Color fg,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) => RallyCard(
    key: key,
    tone: CardTone.soft,
    padding: const EdgeInsets.all(14),
    onTap: () {
      Navigator.of(ctx).pop();
      onTap();
    },
    child: Row(children: [
      IconTile(icon: icon, bg: bg, fg: fg),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.label), Text(sub, style: AppText.small)]),
      ),
    ]),
  );

  /// Signed in: lock transfer / void when allowed; the preview keeps the "coming soon" toast.
  void _openOptions() {
    final l = context.l10n;
    if (_scorer == null) return comingSoon(context, l.matchOptions);
    final lock = _canTakeLock, voidable = _canVoidLive;
    showRallySheet<void>(
      context,
      title: l.matchOptions,
      child: Builder(
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (lock)
            _option(
              ctx,
              key: const Key('match_option_take_lock'),
              icon: Symbols.lock_open_rounded,
              bg: AppColors.court100,
              fg: AppColors.court600,
              title: l.matchLockTake,
              sub: l.matchLockTakeSub,
              onTap: _takeLock,
            ),
          if (lock && voidable) const SizedBox(height: 10),
          if (voidable)
            _option(
              ctx,
              key: const Key('match_option_void'),
              icon: Symbols.cancel_rounded,
              bg: AppColors.coral100,
              fg: AppColors.coral600,
              title: l.matchLiveCancelMatch,
              sub: l.matchOptionsVoidSub,
              onTap: _confirmVoid,
            ),
          if (!lock && !voidable) Text(l.matchOptionsNone, key: const Key('match_options_none'), style: AppText.small),
        ]),
      ),
    );
  }

  void _finish() {
    if (_engine.isFinished) {
      _openResult();
      return;
    }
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
          Text(context.l10n.matchLiveNotFinishedTitle, style: AppText.h2, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              context.l10n.matchLiveNotFinishedBody(_engine.gameNumber, s.scoreA, s.scoreB, s.gamesWon(Team.a), s.gamesWon(Team.b)),
              style: AppText.small,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          RallyButton(label: context.l10n.matchLiveKeepScoring, expand: true, onPressed: () => Navigator.of(ctx).pop()),
          const SizedBox(height: 8),
          if (_scorer == null) ...[
          RallyButton(
            label: context.l10n.matchLiveSimulate,
            icon: Symbols.fast_forward_rounded,
            variant: ButtonVariant.ghost,
            expand: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _simulate();
            },
          ),
          const SizedBox(height: 8),
          ],
          RallyButton(
            label: context.l10n.matchLiveCancelMatch,
            variant: ButtonVariant.dangerSoft,
            expand: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              if (_scorer != null) {
                _voidMatch();
              } else {
                showRallyToast(context, context.l10n.matchLiveCancelled, icon: Symbols.cancel_rounded);
              }
            },
          ),
        ]),
      ),
    );
  }

  Widget? _syncBanner(BuildContext context) {
    final s = _scorer;
    if (s == null) return null;
    final l = context.l10n;
    final (String label, ChipTone tone, IconData icon) = switch (s.sync) {
      SyncState.offline => (l.matchLiveOffline(s.pendingCount), ChipTone.coral, Symbols.cloud_off_rounded),
      SyncState.readOnly when !_engine.isFinished => (l.matchLiveReadOnly, ChipTone.ink, Symbols.visibility_rounded),
      _ => ('', ChipTone.ink, Symbols.cloud_done_rounded),
    };
    if (label.isEmpty) return null;
    final chip = Center(child: RallyChip(label: label, tone: tone, icon: icon));
    if (s.sync != SyncState.readOnly || !_canTakeLock) return chip;
    return Column(children: [
      chip,
      const SizedBox(height: 8),
      RallyButton(
        key: const Key('match_take_lock'),
        label: l.matchLockShort,
        icon: Symbols.lock_open_rounded,
        variant: ButtonVariant.outline,
        size: ButtonSize.sm,
        loading: _lockBusy,
        onPressed: _takeLock,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_live && _liveInfo == null) {
      return RallyPage(
        appBar: RallyAppBar(kicker: context.l10n.matchLiveBadge, title: context.l10n.matchLiveTitle(context.l10n.matchLiveDefaultCourt), showBack: true),
        children: [
          _loadError != null
              ? SessionsError(
                  error: _loadError!,
                  onRetry: () {
                    setState(() => _loadError = null);
                    _load();
                  },
                )
              : const SessionsLoading(cards: 3),
        ],
      );
    }
    final LiveMatchInfo info = _liveInfo ?? ref.watch(liveMatchProvider);
    // My permissions in the match's club decide the lock / void options (F04 §2.2 match.score, match.create).
    if (_match != null) ref.watch(clubDetailProvider(_match!.clubId));
    final banner = _syncBanner(context);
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
      _MetaRow(clock: '${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}', game: done ? context.l10n.matchLiveMatchOver(s.gamesWon(Team.a), s.gamesWon(Team.b)) : context.l10n.matchLiveGameTo21(gameNo), games: s.games),
      _Scoreboard(info: info, scoreA: scoreA, scoreB: scoreB, server: done ? null : s.server, games: s.games, shakeA: _shakeA, shakeB: _shakeB),
      SizedBox(height: 26, child: Center(child: _Status(engine: view, done: done, info: info))),
      ?banner,
      RallyCard(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Row(children: [
              const Icon(Symbols.grid_on_rounded, size: 18, color: AppColors.court600),
              const SizedBox(width: 6),
              Expanded(child: Text(context.l10n.matchLiveServeDiagram, style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
              RallyChip(
                label: done
                    ? context.l10n.matchLiveFinished
                    : context.l10n.matchLiveServeBox(s.server.label, view.serveBox == ServeBox.right ? context.l10n.matchLiveBoxRight : context.l10n.matchLiveBoxLeft),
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
                      Text((_breakLabel ?? context.l10n.matchLiveBreakInGame).toUpperCase(), style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
                      Text('${_breakLeft ~/ 60}:${(_breakLeft % 60).toString().padLeft(2, '0')}', style: AppText.num(44, height: 48 / 44)),
                      const SizedBox(height: 6),
                      RallyButton(label: context.l10n.commonSkip, variant: ButtonVariant.ink, size: ButtonSize.sm, onPressed: _skipBreak),
                    ]),
                  ).animate().fadeIn(duration: 250.ms),
                ),
            ]),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: _PlusButton(label: context.l10n.matchTeamName(Team.a.label), color: AppColors.court600, shadow: AppShadows.court, enabled: _canScore, onTap: () => _point(Team.a))),
        const SizedBox(width: 10),
        Expanded(
          child: _PlusButton(
            label: context.l10n.matchTeamName(Team.b.label),
            color: AppColors.ink900,
            shadow: const [BoxShadow(color: Color(0x990B1026), blurRadius: 24, spreadRadius: -10, offset: Offset(0, 10))],
            enabled: _canScore,
            onTap: () => _point(Team.b),
          ),
        ),
      ]),
      Row(children: [
        Expanded(child: _Tool(icon: Symbols.undo_rounded, label: context.l10n.matchLiveUndo, onTap: _canUndo ? _undo : null)),
        const SizedBox(width: 8),
        Expanded(child: _Tool(icon: Symbols.swap_horiz_rounded, label: context.l10n.matchLiveSwitchServe, onTap: _canScore ? _swap : null)),
        const SizedBox(width: 8),
        Expanded(child: _Tool(icon: Symbols.hourglass_top_rounded, iconColor: AppColors.gold600, label: context.l10n.matchLiveBreak60, onTap: _canScore ? _manualBreak : null)),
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
              Text(context.l10n.matchLiveKeepScreenOn, style: AppText.label),
              Text(_wake ? context.l10n.matchLiveWakeOnHint : context.l10n.matchLiveWakeOffHint, style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ),
          MatchToggle(value: _wake, onChanged: _toggleWake, semanticLabel: context.l10n.matchLiveKeepScreenOn),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Symbols.timeline_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.matchLiveTimeline(gameNo), style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
            Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
              TextSpan(text: '${rallies.length}', style: AppText.num(11, color: AppColors.muted)),
              TextSpan(text: context.l10n.matchLiveTimelineSuffix),
            ])),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: rallies.isEmpty
                ? Align(alignment: Alignment.centerLeft, child: Text(context.l10n.matchLiveNoPoints, style: AppText.small))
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
            Expanded(child: Text(context.l10n.matchLiveEloPending, style: AppText.smallStrong.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800))),
            Text('A ${fmtPercent(eA)} · B ${fmtPercent(1 - eA)}', style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted)),
          ]),
          const SizedBox(height: 8),
          // Table (not IntrinsicHeight) so wrapped names keep both stake cards equally tall like the CSS grid.
          Table(
            columnWidths: const {0: FlexColumnWidth(), 1: FixedColumnWidth(8), 2: FlexColumnWidth()},
            defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
            children: [
              TableRow(children: [
                _Stake(title: context.l10n.matchIfTeamAWins, titleColor: AppColors.court600, bg: const Color(0xFFEEF3FF), winners: info.teamA, losers: info.teamB, d: winA),
                const SizedBox(),
                _Stake(title: context.l10n.matchIfTeamBWins, titleColor: AppColors.ink900, bg: AppColors.surfaceSoft, winners: info.teamB, losers: info.teamA, d: winB),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.verified_user_rounded, size: 14, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.matchLiveEloNote, style: AppText.small.copyWith(fontSize: 11))),
          ]),
        ]),
      ),
    ];

    return RallyPage(
      gap: 14,
      appBar: RallyAppBar(
        kicker: info.kind,
        title: context.l10n.matchLiveTitle(info.court),
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: context.l10n.commonShare, onPressed: () => showRallyToast(context, context.l10n.matchLiveLinkCopied, icon: Symbols.live_tv_rounded)),
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: context.l10n.commonOptions, onPressed: _openOptions),
        ],
      ),
      bottomBar: ActionBar(children: [
        SizedBox(
          width: 56,
          child: Tooltip(
            message: context.l10n.matchLiveShareLivescore,
            child: RallyButton(label: '', icon: Symbols.live_tv_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => showRallyToast(context, context.l10n.matchLiveLinkCopied, icon: Symbols.live_tv_rounded)),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.base,
            child: _engine.isFinished
                ? RallyButton(key: const ValueKey('done'), label: context.l10n.matchLiveFinishAndElo, icon: Symbols.emoji_events_rounded, size: ButtonSize.lg, expand: true, onPressed: _finish)
                : RallyButton(key: const ValueKey('live'), label: context.l10n.matchLiveFinishMatch, icon: Symbols.flag_rounded, variant: ButtonVariant.outline, size: ButtonSize.lg, expand: true, onPressed: _finish),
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
        RallyChip(label: context.l10n.matchLiveBadge, tone: ChipTone.coral, leading: LiveDot(color: AppColors.coral500, size: 6)),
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
                label: context.l10n.matchLiveGamesWon,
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
    final label = Text(context.l10n.matchTeamUpper(team.label), style: AppText.micro.copyWith(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: isA ? AppColors.court600 : AppColors.ink900));
    final serve = AnimatedScale(
      scale: serving ? 1 : .6,
      duration: AppMotion.base,
      curve: AppMotion.spring,
      child: AnimatedOpacity(
        opacity: serving ? 1 : 0,
        duration: AppMotion.fast,
        child: RallyChip(label: context.l10n.matchLiveServing, icon: Symbols.sports_tennis_rounded, tone: ChipTone.lime),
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
      w = RallyChip(label: context.l10n.matchLiveTeamWonMatch(win.label, s.gamesWon(Team.a), s.gamesWon(Team.b)), icon: Symbols.emoji_events_rounded, tone: ChipTone.lime);
    } else {
      switch (engine.phase) {
        case MatchPhase.goldenPoint:
          w = RallyChip(label: context.l10n.matchLiveGoldenPoint, tone: ChipTone.stripe);
        case MatchPhase.deuce:
          w = RallyChip(label: context.l10n.matchLiveDeuce, icon: Symbols.balance_rounded, tone: ChipTone.gold);
        case MatchPhase.matchPoint:
          w = RallyChip(label: context.l10n.matchLiveMatchPoint(engine.pointHolder!.label), icon: Symbols.bolt_rounded, tone: ChipTone.stripe);
        case MatchPhase.gamePoint:
          w = RallyChip(label: context.l10n.matchLiveGamePoint(engine.pointHolder!.label), icon: Symbols.bolt_rounded, tone: ChipTone.lime);
        case MatchPhase.normal || MatchPhase.finished:
          final srv = (s.server == Team.a ? info.teamA : info.teamB)[engine.serverIndex];
          final rcv = (s.server == Team.a ? info.teamB : info.teamA)[engine.receiverIndex];
          w = Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 11.5), children: [
              TextSpan(text: context.l10n.matchLiveServerPrefix),
              TextSpan(text: srv.name, style: AppText.smallStrong.copyWith(fontSize: 11.5)),
              const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.symmetric(horizontal: 3), child: Icon(Symbols.arrow_right_alt_rounded, size: 14, color: AppColors.muted))),
              TextSpan(text: context.l10n.matchLiveReceiverPrefix),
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
