// Loading / error placeholders for API-backed sections (Rally skeleton + RallyStateView), shared by sessions,
// home and explore screens.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/api_error.dart';

/// Server's Vietnamese message when we have one.
String errorText(BuildContext context, Object e) => e is ApiException ? e.message : context.l10n.sessionLoadErrorBody;

/// Skeleton cards while the first page loads.
class SessionsLoading extends StatelessWidget {
  const SessionsLoading({super.key, this.cards = 2, this.hero = true});
  final int cards;
  final bool hero;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.sessionLoading,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hero) ...[const Skeleton(height: 180, radius: AppRadius.card), const SizedBox(height: 16)],
        for (var i = 0; i < cards; i++) ...[
          RallyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Skeleton(width: 120, height: 12),
                const SizedBox(height: 10),
                const Skeleton(height: 18),
                const SizedBox(height: 8),
                Skeleton(width: i.isEven ? 200 : 160, height: 12),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

/// Error card with the server message and a retry button.
class SessionsError extends StatelessWidget {
  const SessionsError({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final network = error is ApiException && (error as ApiException).isNetwork;
    return RallyCard(
      key: const Key('sessions_error'),
      child: RallyStateView(
        icon: network ? Symbols.cloud_off_rounded : Symbols.error_rounded,
        tint: network ? AppColors.ink100 : AppColors.coral100,
        iconColor: network ? AppColors.ink700 : AppColors.coral600,
        title: context.l10n.sessionLoadErrorTitle,
        message: errorText(context, error),
        primaryLabel: context.l10n.commonRetry,
        onPrimary: onRetry,
      ),
    );
  }
}
