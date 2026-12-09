// /me/saved-venues — "Sân đã lưu" (D-07-05: POST/DELETE /venues/{id}/bookmark, GET /me/venue-bookmarks).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../explore/data/venue_api.dart';
import '../../explore/presentation/widgets/explore_venue_card.dart' show fmtRating;
import '../../sessions/data/api_error.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_providers.dart';

class SavedVenuesScreen extends ConsumerWidget {
  const SavedVenuesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(savedVenuesProvider);
    final list = async.value;
    return RallyPage(
      appBar: RallyAppBar(title: l.bookingSavedTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/me')),
      children: [
        if (list == null)
          async.hasError ? SessionsError(error: async.error!, onRetry: () => ref.invalidate(savedVenuesProvider)) : const SessionsLoading(cards: 2, hero: false)
        else if (list.isEmpty)
          RallyCard(
            key: const Key('saved_empty'),
            child: RallyStateView(
              icon: Symbols.bookmark_rounded,
              title: l.bookingSavedEmptyTitle,
              message: l.bookingSavedEmptyBody,
              primaryLabel: l.bookingFindCourt,
              onPrimary: () => context.go('/explore'),
            ),
          )
        else
          for (final v in list) _SavedCard(v: v),
      ],
    );
  }
}

class _SavedCard extends ConsumerWidget {
  const _SavedCard({required this.v});
  final VenueDto v;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return RallyCard(
      key: Key('saved_${v.id}'),
      onTap: () => context.push('/venues/${v.id}'),
      child: Row(
        children: [
          const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.court100, fg: AppColors.court600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.name, style: AppText.label),
                Text(v.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Symbols.star_rounded, size: 14, fill: 1, color: AppColors.gold500),
                    const SizedBox(width: 2),
                    Text('${fmtRating(v.ratingAvg ?? 0)} · ${l.venueReviewCount(v.reviewCount)}', style: AppText.small.copyWith(fontSize: 11.5)),
                    if (v.isPartner) ...[const SizedBox(width: 6), RallyChip(label: l.bookingPartnerChip, tone: ChipTone.limeSoft)],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l.venueUnsave,
            icon: const Icon(Symbols.bookmark_rounded, fill: 1, color: AppColors.court600),
            onPressed: () async {
              try {
                await ref.read(bookingActionsProvider).bookmark(v.id, on: false);
                if (context.mounted) showRallyToast(context, l.venueUnsavedToast, icon: Symbols.bookmark_remove_rounded);
              } on ApiException catch (e) {
                if (context.mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
              }
            },
          ),
        ],
      ),
    );
  }
}
