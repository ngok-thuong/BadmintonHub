// "Ghi điểm" / "Tiếp tục ghi điểm" buttons outside the matches screens (home, offline, states): resolve the target
// with [scoreShortcutProvider] and open it, or say there is nothing to score yet.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/score_shortcut.dart';

Future<void> openScoreShortcut(BuildContext context, WidgetRef ref) async {
  final route = await ref.read(scoreShortcutProvider).route();
  if (!context.mounted) return;
  if (route == null) {
    showRallyToast(context, context.l10n.homeScoreNoSession, icon: Symbols.scoreboard_rounded);
  } else {
    context.push(route);
  }
}
