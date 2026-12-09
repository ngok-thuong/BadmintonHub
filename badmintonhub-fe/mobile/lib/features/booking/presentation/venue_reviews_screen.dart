// /venues/:id/reviews — "Tất cả đánh giá" (F07 UC-07-06): summary, my review on top, cursor pages of 20.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_models.dart';
import '../data/booking_providers.dart';
import 'widgets/review_section.dart';

class VenueReviewsScreen extends ConsumerStatefulWidget {
  const VenueReviewsScreen({super.key, required this.venueId});
  final String venueId;
  @override
  ConsumerState<VenueReviewsScreen> createState() => _VenueReviewsScreenState();
}

class _VenueReviewsScreenState extends ConsumerState<VenueReviewsScreen> {
  /// Cursors of the pages loaded after the first one.
  final _cursors = <String>[];

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(venueReviewsPageProvider(widget.venueId));
    final p = async.value;
    final more = [for (final c in _cursors) ref.watch(venueReviewsMoreProvider((widget.venueId, c)))];
    final items = <ReviewDto>[...?p?.items, for (final m in more) ...?m.value?.items].where((r) => r.id != p?.mine?.id).toList();
    final last = more.isEmpty ? async : more.last;
    final next = last.value?.nextCursor;
    return RallyPage(
      appBar: RallyAppBar(title: l.venueReviews, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/venues/${widget.venueId}')),
      bottomBar: p == null || !(p.canReview || p.mine != null)
          ? null
          : ActionBar(
              children: [
                Expanded(
                  child: RallyButton(
                    key: const Key('reviews_write'),
                    label: p.mine == null ? l.venueWriteReview : l.bookingReviewEdit,
                    icon: Symbols.rate_review_rounded,
                    size: ButtonSize.lg,
                    expand: true,
                    onPressed: () => showReviewSheet(context, widget.venueId, mine: p.mine),
                  ),
                ),
              ],
            ),
      children: [
        if (p == null)
          async.hasError
              ? SessionsError(error: async.error!, onRetry: () => ref.invalidate(venueReviewsPageProvider(widget.venueId)))
              : const SessionsLoading(cards: 2, hero: false)
        else ...[
          RallyCard(child: ReviewSummaryCard(summary: p.summary)),
          if (!p.canReview && p.mine == null)
            Row(
              children: [
                const Icon(Symbols.info_rounded, size: 15, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(l.venueReviewCheckinOnly, style: AppText.small)),
              ],
            ),
          RallyCard(
            key: const Key('reviews_list'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p.mine != null) ReviewTile(r: p.mine!, mine: true),
                for (final (i, r) in items.indexed) ReviewTile(r: r, divider: i > 0 || p.mine != null),
                if (items.isEmpty && p.mine == null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(l.bookingReviewNoneInApp, style: AppText.small),
                  ),
              ],
            ),
          ),
          if (last.isLoading)
            const Center(
              child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (next != null)
            RallyButton(
              key: const Key('reviews_more'),
              label: l.bookingReviewMore,
              variant: ButtonVariant.outline,
              expand: true,
              onPressed: () => setState(() => _cursors.add(next)),
            ),
        ],
      ],
    );
  }
}
