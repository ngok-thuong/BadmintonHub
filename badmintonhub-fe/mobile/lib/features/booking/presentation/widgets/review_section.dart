// Venue reviews (F07 UC-07-06): rating summary + star distribution + top tags + latest reviews, "Viết đánh giá"
// (only after a check-in at the venue in 180 days: `can_review`; otherwise the server says REVIEW_NOT_ELIGIBLE).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../explore/presentation/widgets/explore_venue_card.dart' show fmtRating;
import '../../../sessions/data/api_error.dart';
import '../../data/booking_models.dart';
import '../../data/booking_providers.dart';

/// Tag suggestions in the write sheet (UC-07-06 step 1).
const reviewTagSuggestions = ['Thảm êm', 'Đèn không chói', 'Sạch sẽ', 'Giá hợp lý', 'Dễ gửi xe', 'Chủ sân thân thiện', 'Thoáng mát'];

class Stars extends StatelessWidget {
  const Stars({super.key, required this.value, this.size = 14});
  final double value;
  final double size;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          value >= i ? Symbols.star_rounded : (value >= i - .5 ? Symbols.star_half_rounded : Symbols.star_rounded),
          size: size,
          fill: value >= i - .5 ? 1 : 0,
          color: AppColors.gold500,
        ),
    ],
  );
}

class ReviewSummaryCard extends StatelessWidget {
  const ReviewSummaryCard({super.key, required this.summary});
  final ReviewSummaryDto summary;
  @override
  Widget build(BuildContext context) {
    final total = summary.distribution.fold<int>(0, (a, b) => a + b.$2);
    final r = summary.ratingAvg ?? 0;
    return Row(
      children: [
        Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: r),
              duration: AppMotion.count,
              curve: Curves.easeOutQuart,
              builder: (_, x, _) => Text(fmtRating(x), key: const Key('review_avg'), style: AppText.num(44, height: 1)),
            ),
            const SizedBox(height: 4),
            Stars(value: r),
            const SizedBox(height: 4),
            Text(context.l10n.venueReviewCount(summary.reviewCount), style: AppText.small.copyWith(fontSize: 11)),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            children: [
              for (final (star, n) in summary.distribution)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 14,
                        child: Text('$star', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RallyProgressBar(value: total == 0 ? 0 : n / total, color: AppColors.gold500, height: 6),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$n',
                          textAlign: TextAlign.right,
                          style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.r, this.divider = false, this.mine = false});
  final ReviewDto r;
  final bool divider, mine;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RallyAvatar(initials: r.initials, tint: r.authorId.hashCode % 4, size: AvatarSize.sm, me: mine),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(r.authorName ?? l.bookingReviewAnonymous, overflow: TextOverflow.ellipsis, style: AppText.label),
                    ),
                    if (r.authorTier != null) ...[
                      const SizedBox(width: 6),
                      RallyChip(label: r.authorTier!, tone: (r.authorRating ?? 0) >= 1500 ? ChipTone.gold : ChipTone.neutral),
                    ],
                    const Spacer(),
                    Text(fmtDate(r.createdAt), style: AppText.small.copyWith(fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 2),
                Stars(value: r.stars.toDouble(), size: 13),
                if ((r.body ?? '').isNotEmpty) ...[const SizedBox(height: 6), Text(r.body!, style: AppText.body.copyWith(fontSize: 13, height: 1.45))],
                if (r.tags.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final t in r.tags) RallyChip(label: t)]),
                ],
                const SizedBox(height: 4),
                Text(l.venueReviewerCheckins(r.checkinsHere), style: AppText.small.copyWith(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Venue detail card: summary + 2 latest + "Viết / Sửa đánh giá" + "Xem tất cả".
class VenueReviewSection extends ConsumerWidget {
  const VenueReviewSection({super.key, required this.venueId});
  final String venueId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(venueReviewsPageProvider(venueId));
    final p = async.value;
    return RallyCard(
      key: const Key('venue_reviews'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: l.venueReviews,
            icon: Symbols.reviews_rounded,
            trailing: p == null
                ? null
                : GestureDetector(
                    key: const Key('review_write'),
                    onTap: () => p.canReview || p.mine != null
                        ? showReviewSheet(context, venueId, mine: p.mine)
                        : showRallyToast(context, l.venueReviewCheckinOnly, icon: Symbols.rate_review_rounded),
                    child: Text(
                      p.mine != null ? l.bookingReviewEdit : l.venueWriteReview,
                      style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5),
                    ),
                  ),
          ),
          if (p == null)
            async.hasError
                ? Text(toApiError(async.error!).message, style: AppText.small)
                : const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
          else ...[
            ReviewSummaryCard(summary: p.summary),
            if (p.summary.tags.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: p.summary.tags.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => RallyChip(label: '${p.summary.tags[i].$1} · ${p.summary.tags[i].$2}', large: true),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (p.mine != null) ReviewTile(r: p.mine!, mine: true),
            for (final (i, r) in p.items.where((r) => r.id != p.mine?.id).take(2).indexed) ReviewTile(r: r, divider: i > 0 || p.mine != null),
            if (p.items.isEmpty && p.mine == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(l.bookingReviewNoneInApp, style: AppText.small),
              ),
            const SizedBox(height: 4),
            RallyButton(
              key: const Key('review_see_all'),
              label: l.venueSeeAllReviews(p.summary.reviewCount),
              variant: ButtonVariant.outline,
              size: ButtonSize.sm,
              expand: true,
              onPressed: () => context.push('/venues/$venueId/reviews'),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showReviewSheet(BuildContext context, String venueId, {ReviewDto? mine}) => showRallySheet<void>(
  context,
  title: mine == null ? context.l10n.venueWriteReview : context.l10n.bookingReviewEdit,
  child: _ReviewSheet(venueId: venueId, mine: mine),
);

class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.venueId, this.mine});
  final String venueId;
  final ReviewDto? mine;
  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  late int _stars = widget.mine?.stars ?? 0;
  late final _body = TextEditingController(text: widget.mine?.body ?? '');
  late final Set<String> _tags = {...?widget.mine?.tags};
  bool _busy = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    if (_stars == 0) return showRallyToast(context, l.bookingReviewPickStars, icon: Symbols.star_rounded);
    setState(() => _busy = true);
    try {
      final text = _body.text.trim();
      await ref.read(bookingActionsProvider).saveReview(widget.venueId, stars: _stars, body: text.isEmpty ? null : text, tags: [..._tags]);
      if (!mounted) return;
      Navigator.of(context).pop();
      showRallyToast(context, l.bookingReviewSaved, icon: Symbols.reviews_rounded);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await ref.read(bookingActionsProvider).deleteReview(widget.venueId);
      if (!mounted) return;
      Navigator.of(context).pop();
      showRallyToast(context, context.l10n.bookingReviewDeleted, icon: Symbols.delete_rounded);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                key: Key('review_star_$i'),
                tooltip: l.bookingReviewStarsN(i),
                iconSize: 36,
                onPressed: () => setState(() => _stars = i),
                icon: Icon(Symbols.star_rounded, fill: i <= _stars ? 1 : 0, color: AppColors.gold500),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('review_body'),
          controller: _body,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(hintText: l.bookingReviewBodyHint),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in reviewTagSuggestions)
              RallyChoiceChip(
                label: t,
                selected: _tags.contains(t),
                large: false,
                onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        RallyButton(
          key: const Key('review_submit'),
          label: l.bookingReviewSubmit,
          icon: Symbols.send_rounded,
          size: ButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
        if (widget.mine != null) ...[
          const SizedBox(height: 8),
          RallyButton(
            key: const Key('review_delete'),
            label: l.bookingReviewDelete,
            variant: ButtonVariant.dangerSoft,
            expand: true,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
