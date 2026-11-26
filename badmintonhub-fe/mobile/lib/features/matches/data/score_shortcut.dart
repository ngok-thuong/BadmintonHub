// "Ghi điểm" shortcut (home quick action, offline / states screens, T-8): where the scorer should land right now.
// Signed in: the live / paused / scheduled match I score or play in my next session (GET /sessions/{id}/matches),
// else that session's detail, else nothing. Signed out: the CANON sample match of the preview.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import '../../sessions/data/sessions_providers.dart' show nextSessionProvider;
import 'match_api.dart';
import 'match_models.dart';

/// Route of the preview's sample match (signed out only).
const previewLiveMatchRoute = '/matches/tonight-1/live';

class ScoreShortcut {
  ScoreShortcut(this._ref);
  final Ref _ref;

  /// The route to push, or null when there is nothing to score yet.
  Future<String?> route() async {
    if (!_ref.read(signedInProvider)) return previewLiveMatchRoute;
    final String? sessionId;
    try {
      sessionId = (await _ref.read(nextSessionProvider.future))?.session.id;
    } on ApiError {
      return null;
    }
    if (sessionId == null) return null;
    try {
      final match = pickMyScoringMatch(await _ref.read(matchRepositoryProvider).sessionMatches(sessionId));
      if (match != null) return '/matches/${match.id}/live';
    } on ApiError {
      // not a member / offline: the session detail still lists and starts the matches
    }
    return '/sessions/$sessionId';
  }
}

final scoreShortcutProvider = Provider<ScoreShortcut>(ScoreShortcut.new);
