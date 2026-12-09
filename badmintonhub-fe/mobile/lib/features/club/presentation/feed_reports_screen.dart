// /clubs/:id/reports — "Báo cáo nội dung" (F09 UC-09-07 step 5, `feed.moderate`): GET /clubs/{id}/reports?status=,
// "Giữ nguyên" / "Ẩn" → POST /reports/{id}/resolve. Reporter identities are never shown (BR-09-25).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/club_providers.dart' show clubCanProvider, clubDetailProvider;
import '../data/feed_models.dart';
import '../data/feed_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/feed_parts.dart';

class FeedReportsScreen extends ConsumerStatefulWidget {
  const FeedReportsScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<FeedReportsScreen> createState() => _FeedReportsScreenState();
}

class _FeedReportsScreenState extends ConsumerState<FeedReportsScreen> {
  String _status = 'open';
  final _busy = <String>{};

  Future<void> _resolve(ReportDto r, String action) async {
    setState(() => _busy.add(r.id));
    try {
      await ref.read(feedActionsProvider).resolveReport(widget.id, r, action);
      if (mounted) showRallyToast(context, context.l10n.feedReportsResolvedToast, icon: Symbols.task_alt_rounded);
    } catch (e) {
      if (mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final club = ref.watch(clubDetailProvider(widget.id)).value;
    final allowed = ref.watch(clubCanProvider((widget.id, 'feed.moderate')));
    final async = allowed ? ref.watch(clubReportsProvider((widget.id, _status))) : null;
    final rows = async?.value?.items;
    return RallyPage(
      appBar: RallyAppBar(
        kicker: club?.name,
        title: l.feedReportsTitle,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed'),
      ),
      children: [
        if (club != null && !allowed)
          const ClubNoAccessView()
        else ...[
          RallySegmented<String>(
            segments: {'open': l.feedReportsTabOpen, 'all': l.feedReportsTabAll},
            value: _status,
            onChanged: (s) => setState(() => _status = s),
          ),
          if (rows == null)
            async?.hasError ?? false
                ? ClubErrorView(error: async!.error!, onRetry: () => ref.invalidate(clubReportsProvider))
                : const ClubSkeleton(hero: false, cards: 2)
          else if (rows.isEmpty)
            RallyCard(
              key: const Key('reports_empty'),
              child: RallyStateView(icon: Symbols.verified_user_rounded, title: l.feedReportsEmptyTitle, message: l.feedReportsEmptyBody),
            )
          else
            for (final r in rows) _ReportCard(report: r, busy: _busy.contains(r.id), onResolve: (a) => _resolve(r, a)),
        ],
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.busy, required this.onResolve});
  final ReportDto report;
  final bool busy;
  final ValueChanged<String> onResolve;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = report;
    final postId = r.postId ?? (r.targetType == 'post' ? r.targetId : null);
    final status = switch (r.status) {
      'reviewed' => l.feedReportStatusReviewed,
      'actioned' => l.feedReportStatusActioned,
      'dismissed' => l.feedReportStatusDismissed,
      _ => l.feedReportStatusOpen,
    };
    return RallyCard(
      key: Key('report_${r.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              RallyChip(label: feedReasonLabel(context, r.reason), icon: Symbols.flag_rounded, tone: ChipTone.coral),
              RallyChip(
                label: switch (r.targetType) {
                  'comment' => l.feedReportTargetComment,
                  'user' => l.feedReportTargetUser,
                  _ => l.feedReportTargetPost,
                },
              ),
              RallyChip(label: l.feedReportsCount(r.reportCount)),
              if (r.autoHidden) RallyChip(label: l.feedReportsAutoHidden, icon: Symbols.visibility_off_rounded, tone: ChipTone.gold),
              if (r.status != 'open') RallyChip(label: status, tone: ChipTone.court),
            ],
          ),
          if (r.author != null) ...[
            const SizedBox(height: 10),
            FeedAuthorRow(author: r.author!, isMe: false, meta: feedTimeAgo(context, r.createdAt), chips: const []),
          ],
          if (r.excerpt != null) ...[const SizedBox(height: 8), Text(r.excerpt!, style: AppText.body, maxLines: 4, overflow: TextOverflow.ellipsis)],
          if (r.note != null) ...[const SizedBox(height: 6), Text('“${r.note!}”', style: AppText.small.copyWith(fontStyle: FontStyle.italic))],
          const SizedBox(height: 12),
          Row(
            children: [
              if (postId != null)
                Expanded(
                  child: RallyButton(
                    label: l.feedReportOpenPost,
                    variant: ButtonVariant.ghost,
                    size: ButtonSize.sm,
                    onPressed: () => context.push('/posts/$postId'),
                  ),
                ),
              if (r.status == 'open') ...[
                if (postId != null) const SizedBox(width: 8),
                Expanded(
                  child: RallyButton(
                    key: Key('report_keep_${r.id}'),
                    label: l.feedReportsKeep,
                    variant: ButtonVariant.outline,
                    size: ButtonSize.sm,
                    onPressed: busy ? null : () => onResolve('dismiss'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RallyButton(
                    key: Key('report_hide_${r.id}'),
                    label: l.feedReportsHide,
                    variant: ButtonVariant.dangerSoft,
                    size: ButtonSize.sm,
                    loading: busy,
                    onPressed: busy ? null : () => onResolve('hide'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
