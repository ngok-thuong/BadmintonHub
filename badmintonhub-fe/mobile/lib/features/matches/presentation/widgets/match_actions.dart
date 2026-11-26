// F06 actions around a finished match (T-8): enter a played result game by game (UC-06-09), dispute it (UC-06-05
// step 1), BCM resolution keep / edit / void (UC-06-05 step 3) and voiding a confirmed match with step-up (A1).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../club/data/club_providers.dart' show clubDetailProvider;
import '../../../club/presentation/widgets/step_up_sheet.dart' show runWithStepUp;
import '../../../sessions/data/api_error.dart';
import '../../data/match_api.dart';
import '../../data/match_models.dart';
import '../../domain/scoring_engine.dart' show TeamX;

/// Vietnamese message for a [checkGames] failure.
String gamesErrorText(AppLocalizations l, (int, String) e) => switch (e.$2) {
  'score' => l.matchEntryBadScore(e.$1),
  'extra' => l.matchEntryExtraGame(e.$1),
  _ => l.matchEntryUnfinished,
};

// ───────────────────────────────────────────────────────────── games entry

/// Sheet with one row per game (two score fields). Pops the games, or null when dismissed. [initial] pre-fills
/// the rows (BCM correcting a disputed score).
Future<List<GameScoreInput>?> showGamesEntrySheet(
  BuildContext context, {
  required int bestOf,
  required int pointsToWin,
  required int pointCap,
  String? title,
  String? subtitle,
  String? saveLabel,
  List<GameScoreInput> initial = const [],
}) => showRallySheet<List<GameScoreInput>>(
  context,
  title: title ?? context.l10n.matchEntryTitle,
  subtitle: subtitle ?? context.l10n.matchEntrySubtitle,
  child: GamesEntryPanel(bestOf: bestOf, pointsToWin: pointsToWin, pointCap: pointCap, initial: initial, saveLabel: saveLabel),
);

class GamesEntryPanel extends StatefulWidget {
  const GamesEntryPanel({super.key, required this.bestOf, required this.pointsToWin, required this.pointCap, this.initial = const [], this.saveLabel});
  final int bestOf, pointsToWin, pointCap;
  final List<GameScoreInput> initial;
  final String? saveLabel;
  @override
  State<GamesEntryPanel> createState() => _GamesEntryPanelState();
}

class _GamesEntryPanelState extends State<GamesEntryPanel> {
  late final List<(TextEditingController, TextEditingController)> _rows;
  String? _error;

  int get _minRows => (widget.bestOf + 1) ~/ 2;

  @override
  void initState() {
    super.initState();
    final n = widget.initial.isEmpty ? _minRows : widget.initial.length;
    _rows = [
      for (var i = 0; i < n; i++)
        (
          TextEditingController(text: i < widget.initial.length ? '${widget.initial[i].a}' : ''),
          TextEditingController(text: i < widget.initial.length ? '${widget.initial[i].b}' : ''),
        ),
    ];
  }

  @override
  void dispose() {
    for (final (a, b) in _rows) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  List<GameScoreInput>? _games() {
    final out = <GameScoreInput>[];
    for (final (a, b) in _rows) {
      final x = int.tryParse(a.text.trim()), y = int.tryParse(b.text.trim());
      if (x == null || y == null) return null;
      out.add(GameScoreInput(x, y));
    }
    return out;
  }

  void _save() {
    final l = context.l10n;
    final games = _games();
    if (games == null) {
      final empty = _rows.indexWhere((r) => int.tryParse(r.$1.text) == null || int.tryParse(r.$2.text) == null);
      return setState(() => _error = l.matchEntryBadScore(empty + 1));
    }
    final e = checkGames(games, bestOf: widget.bestOf, pointsToWin: widget.pointsToWin, pointCap: widget.pointCap);
    if (e != null) return setState(() => _error = gamesErrorText(l, e));
    Navigator.of(context).pop(games);
  }

  Widget _field(TextEditingController c, String key) => SizedBox(
    width: 72,
    child: TextField(
      key: Key(key),
      controller: c,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
      style: AppText.num(20),
      decoration: const InputDecoration(hintText: '0', isDense: true),
      onChanged: (_) => setState(() => _error = null),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Spacer(),
            SizedBox(
              width: 72,
              child: Text(l.matchEntryScoreA, textAlign: TextAlign.center, style: AppText.smallStrong),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 72,
              child: Text(l.matchEntryScoreB, textAlign: TextAlign.center, style: AppText.smallStrong),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (i, (a, b)) in _rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(child: Text(l.matchEntryGame(i + 1), style: AppText.label)),
                _field(a, 'game_${i + 1}_a'),
                SizedBox(
                  width: 24,
                  child: Text(
                    '–',
                    textAlign: TextAlign.center,
                    style: AppText.num(20, color: AppColors.muted),
                  ),
                ),
                _field(b, 'game_${i + 1}_b'),
              ],
            ),
          ),
        Row(
          children: [
            if (_rows.length < widget.bestOf)
              RallyButton(
                label: l.matchEntryAddGame,
                icon: Symbols.add_rounded,
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () => setState(() {
                  _rows.add((TextEditingController(), TextEditingController()));
                  _error = null;
                }),
              ),
            const Spacer(),
            if (_rows.length > _minRows)
              RallyButton(
                label: l.matchEntryRemoveGame,
                icon: Symbols.remove_rounded,
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () => setState(() {
                  final (a, b) = _rows.removeLast();
                  a.dispose();
                  b.dispose();
                  _error = null;
                }),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            key: const Key('games_error'),
            style: AppText.small.copyWith(color: AppColors.coral600),
          ),
        ],
        const SizedBox(height: 16),
        RallyButton(label: widget.saveLabel ?? l.matchEntrySave, icon: Symbols.check_rounded, expand: true, onPressed: _save),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── note sheet

/// Sheet asking for a reason (≥ 3 characters, the server's minimum). Pops the trimmed text or null.
Future<String?> showMatchNoteSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String hint,
  required String confirmLabel,
  bool danger = false,
}) => showRallySheet<String>(
  context,
  title: title,
  subtitle: subtitle,
  child: _NotePanel(hint: hint, confirmLabel: confirmLabel, danger: danger),
);

class _NotePanel extends StatefulWidget {
  const _NotePanel({required this.hint, required this.confirmLabel, required this.danger});
  final String hint, confirmLabel;
  final bool danger;
  @override
  State<_NotePanel> createState() => _NotePanelState();
}

class _NotePanelState extends State<_NotePanel> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('match_note'),
        controller: _c,
        minLines: 2,
        maxLines: 4,
        maxLength: 300,
        decoration: InputDecoration(hintText: widget.hint, errorText: _error),
        onChanged: (_) => _error == null ? null : setState(() => _error = null),
      ),
      const SizedBox(height: 12),
      RallyButton(
        label: widget.confirmLabel,
        variant: widget.danger ? ButtonVariant.danger : ButtonVariant.primary,
        expand: true,
        onPressed: () {
          final t = _c.text.trim();
          if (t.length < 3) return setState(() => _error = context.l10n.matchNoteTooShort);
          Navigator.of(context).pop(t);
        },
      ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── result-sheet actions

/// Banners and buttons under the live result sheet: dispute (my team, 24 h), BCM resolution of a dispute and
/// voiding a confirmed match. [onChanged] receives the updated match.
class MatchStatusActions extends ConsumerStatefulWidget {
  const MatchStatusActions({super.key, required this.match, required this.onChanged});
  final MatchDto match;
  final ValueChanged<MatchDto> onChanged;
  @override
  ConsumerState<MatchStatusActions> createState() => _MatchStatusActionsState();
}

class _MatchStatusActionsState extends ConsumerState<MatchStatusActions> {
  bool _busy = false;

  Future<void> _run(Future<MatchDto?> Function() call, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final m = await call();
      if (m == null || !mounted) return;
      showRallyToast(context, done, icon: Symbols.verified_rounded);
      widget.onChanged(m);
    } on ApiError catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dispute(MatchDto m) async {
    final l = context.l10n;
    final note = await showMatchNoteSheet(
      context,
      title: l.matchDisputeTitle,
      subtitle: l.matchDisputeSubtitle,
      hint: l.matchDisputeHint,
      confirmLabel: l.matchDisputeSend,
    );
    if (note == null || !mounted) return;
    await _run(() => ref.read(matchRepositoryProvider).dispute(m.id, teamCode(m.mine!.team), note), l.matchDisputeSent);
  }

  Future<void> _resolve(MatchDto m, ResolveAction action) async {
    final l = context.l10n;
    List<GameScoreInput>? games;
    if (action == ResolveAction.edit) {
      games = await showGamesEntrySheet(
        context,
        bestOf: m.bestOf,
        pointsToWin: m.pointsToWin,
        pointCap: m.pointCap,
        title: l.matchResolveEdit,
        initial: [for (final g in m.games) GameScoreInput(g.a, g.b)],
      );
      if (games == null || !mounted) return;
    }
    final note = await showMatchNoteSheet(
      context,
      title: l.matchResolveNoteTitle,
      subtitle: m.dispute?.note ?? '',
      hint: l.matchResolveNoteHint,
      confirmLabel: switch (action) {
        ResolveAction.keep => l.matchResolveKeepConfirm,
        ResolveAction.edit => l.matchEntrySave,
        ResolveAction.void_ => l.matchResolveVoidConfirm,
      },
      danger: action == ResolveAction.void_,
    );
    if (note == null || !mounted) return;
    await _run(() => ref.read(matchRepositoryProvider).resolve(m.id, action, note: note, games: games), switch (action) {
      ResolveAction.keep => l.matchResolvedKeep,
      ResolveAction.edit => l.matchResolvedEdit,
      ResolveAction.void_ => l.matchResolvedVoid,
    });
  }

  Future<void> _voidConfirmed(MatchDto m) async {
    final l = context.l10n;
    final reason = await showMatchNoteSheet(
      context,
      title: l.matchVoidTitle,
      subtitle: l.matchVoidSubtitle,
      hint: l.matchVoidHint,
      confirmLabel: l.matchVoidConfirmed,
      danger: true,
    );
    if (reason == null || !mounted) return;
    // First call answers 403 STEP_UP_REQUIRED; the OTP sheet gets a token and the call is retried once.
    await _run(
      () => runWithStepUp<MatchDto>(
        context,
        purpose: 'match.void',
        clubId: m.clubId,
        action: (token) => ref.read(matchRepositoryProvider).voidMatch(m.id, reason, stepUpToken: token),
      ),
      l.matchVoidDone,
    );
  }

  Widget _banner(IconData icon, String text, Color bg, Color fg, {Key? key}) => Container(
    key: key,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.soft)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: fg),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppText.small.copyWith(color: fg, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final m = widget.match;
    final now = DateTime.now();
    // CN / BCM hold match.void (F04 §2.2); the server enforces the exact rule (and SELF_RESOLVE_FORBIDDEN).
    final admin = ref.watch(clubDetailProvider(m.clubId)).value?.can('match.void') ?? false;
    final children = <Widget>[];
    if (m.status == MatchStatus.disputed) {
      final d = m.dispute;
      children.add(
        _banner(
          Symbols.gavel_rounded,
          d?.note == null ? l.matchDisputedWaiting : l.matchDisputedBanner(d!.team.label, d.note!),
          AppColors.gold100,
          AppColors.goldText,
          key: const Key('match_disputed'),
        ),
      );
      if (admin) {
        children.addAll([
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: RallyButton(
                  label: l.matchResolveKeep,
                  icon: Symbols.check_rounded,
                  size: ButtonSize.sm,
                  loading: _busy,
                  onPressed: () => _resolve(m, ResolveAction.keep),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(
                  label: l.matchResolveEdit,
                  icon: Symbols.edit_rounded,
                  variant: ButtonVariant.outline,
                  size: ButtonSize.sm,
                  onPressed: _busy ? null : () => _resolve(m, ResolveAction.edit),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(
                  label: l.matchResolveVoid,
                  icon: Symbols.cancel_rounded,
                  variant: ButtonVariant.dangerSoft,
                  size: ButtonSize.sm,
                  onPressed: _busy ? null : () => _resolve(m, ResolveAction.void_),
                ),
              ),
            ],
          ),
        ]);
      }
    } else if (m.status == MatchStatus.voided) {
      children.add(
        _banner(
          Symbols.cancel_rounded,
          m.voidReason == null ? l.matchVoidedNoReason : l.matchVoidedBanner(m.voidReason!),
          AppColors.coral100,
          AppColors.coral600,
          key: const Key('match_voided'),
        ),
      );
    } else if (m.canDispute(now)) {
      children.add(
        RallyButton(
          key: const Key('match_dispute'),
          label: l.matchDispute,
          icon: Symbols.flag_rounded,
          variant: ButtonVariant.ghost,
          expand: true,
          loading: _busy,
          onPressed: () => _dispute(m),
        ),
      );
    } else if (admin && m.voidableAfterConfirm(now)) {
      children.add(
        RallyButton(
          key: const Key('match_void_confirmed'),
          label: l.matchVoidConfirmed,
          icon: Symbols.cancel_rounded,
          variant: ButtonVariant.dangerSoft,
          expand: true,
          loading: _busy,
          onPressed: () => _voidConfirmed(m),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}
