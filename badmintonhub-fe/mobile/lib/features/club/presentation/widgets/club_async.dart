// Loading (skeleton) and error (message + retry) states shared by the club / admin screens.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/data/auth_models.dart';
import '../../data/club_models.dart' show ClubNoPermission;

/// User-facing text for any failure (server `message` when we have one).
String clubErrorText(BuildContext context, Object error) => error is ApiException ? error.message : context.l10n.clubLoadErrorMessage;

/// Skeleton blocks shaped like a hero card + list cards.
class ClubSkeleton extends StatelessWidget {
  const ClubSkeleton({super.key, this.hero = true, this.cards = 3});
  final bool hero;
  final int cards;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.clubLoading,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hero) const Skeleton(height: 168, radius: AppRadius.card),
        for (var i = 0; i < cards; i++) ...[
          SizedBox(height: hero || i > 0 ? 16 : 0),
          RallyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Skeleton(width: 52, height: 52, radius: 16),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Skeleton(width: 140), SizedBox(height: 8), Skeleton(width: 96, height: 10)],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Skeleton(height: 44, radius: AppRadius.soft),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Error card with the server message and a retry button.
class ClubErrorView extends StatelessWidget {
  const ClubErrorView({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => error is ClubNoPermission
      ? const ClubNoAccessView()
      : RallyStateView(
    icon: Symbols.cloud_off_rounded,
    tint: AppColors.coral100,
    iconColor: AppColors.coral600,
    title: context.l10n.clubLoadErrorTitle,
    message: clubErrorText(context, error),
    primaryLabel: context.l10n.commonRetry,
    onPrimary: onRetry,
  );
}

/// The user's role does not include the permission this screen needs (F04 §2.2). Nothing was requested; no retry.
class ClubNoAccessView extends StatelessWidget {
  const ClubNoAccessView({super.key});
  @override
  Widget build(BuildContext context) => RallyStateView(
    icon: Symbols.lock_person_rounded,
    title: context.l10n.clubNoAccessTitle,
    message: context.l10n.clubNoAccessMessage,
  );
}

/// Honest "sắp ra mắt" state for signed-in users on features the backend does not serve yet (F09 feed, F12 Pro,
/// club discovery). DESIGN-SYSTEM "Trạng thái rỗng": 96px soft circle + icon, h3 title, muted copy, one main
/// action. The prototype content stays reachable in the signed-out preview only.
class ClubComingSoon extends StatelessWidget {
  const ClubComingSoon({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 8),
      RallyChip(label: context.l10n.clubComingSoonChip, tone: ChipTone.gold, icon: Symbols.construction_rounded),
      RallyStateView(icon: icon, title: title, message: message, primaryLabel: actionLabel, onPrimary: onAction),
    ],
  );
}
