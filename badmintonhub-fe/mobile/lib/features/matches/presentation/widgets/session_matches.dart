// "Trận trong buổi" on the session detail (T-8): GET /sessions/{id}/matches with each match's status and score.
// Live / scheduled matches open the scoring screen; finished ones open the result sheet (confirm, dispute, BCM).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../sessions/data/api_error.dart';
import '../../data/match_api.dart';
import '../../data/match_models.dart';
import '../../domain/scoring_engine.dart' show Team;
import 'match_result_sheet.dart' show showLiveMatchResultSheet;

/// Hidden while loading and when the session has no match yet.
class SessionMatchesCard extends ConsumerWidget {
  const SessionMatchesCard({super.key, required this.sessionId});
  final String sessionId;

  static (String, ChipTone) _status(AppLocalizations l, MatchStatus s) => switch (s) {
    MatchStatus.scheduled => (l.matchStatusScheduled, ChipTone.neutral),
    MatchStatus.live => (l.matchStatusLive, ChipTone.lime),
    MatchStatus.paused => (l.matchStatusPaused, ChipTone.gold),
    MatchStatus.finished => (l.matchStatusFinished, ChipTone.court),
    MatchStatus.confirmed => (l.matchStatusConfirmed, ChipTone.limeSoft),
    MatchStatus.disputed => (l.matchStatusDisputed, ChipTone.coral),
    MatchStatus.voided => (l.matchStatusVoided, ChipTone.outline),
  };

  static String _score(MatchDto m) {
    final st = m.state;
    if ((m.status == MatchStatus.live || m.status == MatchStatus.paused) && st != null) return '${st.scoreA}–${st.scoreB}';
    if (m.games.isEmpty) return '';
    final a = m.games.where((g) => g.winner == Team.a).length;
    return '$a–${m.games.length - a}';
  }

  Future<void> _open(BuildContext context, WidgetRef ref, MatchDto m) async {
    final live = m.status == MatchStatus.scheduled || m.status == MatchStatus.live || m.status == MatchStatus.paused;
    if (live) {
      await context.push('/matches/${m.id}/live');
    } else {
      await showLiveMatchResultSheet(context, matchId: m.id);
    }
    ref.invalidate(sessionMatchesProvider(sessionId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(sessionMatchesProvider(sessionId));
    // Not a member of the club (public session, 403 NOT_A_MEMBER) or any other refusal: nothing to show.
    // Only a network failure offers a retry.
    final err = async.error;
    if (err is ApiError && !err.isNetwork && !async.hasValue) return const SizedBox.shrink();
    if (async.hasError && !async.hasValue) {
      return RallyCard(
        key: const Key('session_matches_error'),
        onTap: () => ref.invalidate(sessionMatchesProvider(sessionId)),
        child: Row(
          children: [
            const Icon(Symbols.cloud_off_rounded, color: AppColors.coral600),
            const SizedBox(width: 8),
            Expanded(child: Text(l.sessionMatchesLoadError, style: AppText.small)),
            Text(l.commonRetry, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
          ],
        ),
      );
    }
    final matches = async.value ?? const <MatchDto>[];
    if (matches.isEmpty) return const SizedBox.shrink();
    // Playing first, then waiting for confirmation / disputed, then the rest (newest first inside each group).
    int rank(MatchStatus s) => switch (s) {
      MatchStatus.live || MatchStatus.paused => 0,
      MatchStatus.scheduled => 1,
      MatchStatus.finished || MatchStatus.disputed => 2,
      _ => 3,
    };
    final sorted = [...matches.reversed]..sort((a, b) => rank(a.status).compareTo(rank(b.status)));
    return RallyCard(
      key: const Key('session_matches'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: l.sessionMatchesTitle,
            icon: Symbols.scoreboard_rounded,
            trailing: Text('${matches.length}', style: AppText.small),
          ),
          for (final (i, m) in sorted.indexed)
            GestureDetector(
              key: Key('session_match_${m.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(context, ref, m),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              RallyChip(label: _status(l, m.status).$1, tone: _status(l, m.status).$2),
                              if (m.courtLabel != null) ...[const SizedBox(width: 6), Text(m.courtLabel!, style: AppText.small)],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${m.team(Team.a).map((p) => p.name).join(' & ')}  vs  ${m.team(Team.b).map((p) => p.name).join(' & ')}',
                            style: AppText.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(_score(m), style: AppText.num(18, color: m.status == MatchStatus.voided ? AppColors.muted : AppColors.ink900)),
                    const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
