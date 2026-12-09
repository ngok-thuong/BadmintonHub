// "⋯" menus of a post / comment (entries from `can`), plus their sheets: sửa, xoá (confirm), ghim / bỏ ghim,
// ẩn bài vi phạm (reason), báo cáo (reason + note ≤ 300 → POST /reports; 409 REPORT_DUPLICATE explained).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/feed_models.dart';
import '../../data/feed_providers.dart';
import 'feed_parts.dart';

enum _PostAct { edit, delete, pin, unpin, hide, unhide, report }

enum _CommentAct { edit, delete, hide, report }

Future<T?> _pick<T>(BuildContext context, {required String title, String? subtitle, required List<(T, IconData, String, bool)> items}) => showRallySheet<T>(
  context,
  title: title,
  subtitle: subtitle,
  child: Builder(
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (v, icon, label, danger)) in items.indexed)
          RallyListRow(
            key: Key('feed_menu_${v is Enum ? v.name : i}'),
            divider: i > 0,
            leading: IconTile(icon: icon, bg: danger ? AppColors.coral100 : AppColors.ink100, fg: danger ? AppColors.coral600 : AppColors.ink900),
            title: label,
            onTap: () => Navigator.pop(ctx, v),
          ),
      ],
    ),
  ),
);

Future<void> _run(BuildContext context, Future<void> Function() call, String done, {IconData icon = Symbols.check_circle_rounded}) async {
  try {
    await call();
    if (context.mounted) showRallyToast(context, done, icon: icon);
  } catch (e) {
    if (context.mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
  }
}

/// Post "⋯": the entries allowed by `PostOut.can`. [onDeleted] runs after a successful delete (detail → back).
Future<void> showPostMenu(BuildContext context, WidgetRef ref, PostDto p, {VoidCallback? onDeleted}) async {
  final l = context.l10n;
  final act = await _pick<_PostAct>(
    context,
    title: l.feedMenuTitle,
    items: [
      if (p.can.edit) (_PostAct.edit, Symbols.edit_rounded, l.feedMenuEdit, false),
      if (p.can.pin && !p.hidden)
        p.pinned ? (_PostAct.unpin, Symbols.keep_off_rounded, l.feedMenuUnpin, false) : (_PostAct.pin, Symbols.push_pin_rounded, l.feedMenuPin, false),
      if (p.can.hide)
        p.hidden
            ? (_PostAct.unhide, Symbols.visibility_rounded, l.feedMenuUnhide, false)
            : (_PostAct.hide, Symbols.visibility_off_rounded, l.feedMenuHide, false),
      if (p.can.report) (_PostAct.report, Symbols.flag_rounded, l.feedMenuReport, false),
      if (p.can.delete) (_PostAct.delete, Symbols.delete_rounded, l.feedMenuDelete, true),
    ],
  );
  if (act == null || !context.mounted) return;
  final actions = ref.read(feedActionsProvider);
  switch (act) {
    case _PostAct.edit:
      final body = await showRallySheet<String>(
        context,
        title: l.feedEditTitle,
        subtitle: l.feedEditNote,
        child: _TextSheet(initial: p.body ?? '', max: feedBodyMax, submitKey: 'feed_edit_save'),
      );
      if (body == null || !context.mounted) return;
      await _run(context, () => actions.editPost(p.id, body), l.feedEditedToast);
    case _PostAct.delete:
      final ok = await _confirmDelete(context, l.feedDeleteTitle, l.feedDeleteBody, l.feedMenuDelete);
      if (!ok || !context.mounted) return;
      try {
        await actions.deletePost(p.id);
        if (context.mounted) showRallyToast(context, l.feedDeletedToast, icon: Symbols.delete_rounded);
        onDeleted?.call();
      } catch (e) {
        if (context.mounted) showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
      }
    case _PostAct.pin || _PostAct.unpin:
      final on = act == _PostAct.pin;
      await _run(context, () => actions.pin(p.id, on: on), on ? l.feedPinnedToast : l.feedUnpinnedToast, icon: Symbols.push_pin_rounded);
    case _PostAct.hide:
      final reason = await pickFeedReason(context, title: l.feedHideTitle, subtitle: l.feedHideSubtitle);
      if (reason == null || !context.mounted) return;
      await _run(context, () => actions.hidePost(p.id, reason.name), l.feedHiddenToast, icon: Symbols.visibility_off_rounded);
    case _PostAct.unhide:
      await _run(context, () => actions.unhidePost(p.id), l.feedUnhiddenToast, icon: Symbols.visibility_rounded);
    case _PostAct.report:
      await showFeedReportSheet(context, targetType: 'post', targetId: p.id);
  }
}

/// Comment "⋯" (`CommentOut.can`).
Future<void> showCommentMenu(BuildContext context, WidgetRef ref, CommentDto c) async {
  final l = context.l10n;
  final act = await _pick<_CommentAct>(
    context,
    title: l.feedCommentMenuTitle,
    items: [
      if (c.can.edit) (_CommentAct.edit, Symbols.edit_rounded, l.feedCommentEdit, false),
      if (c.can.hide) (_CommentAct.hide, Symbols.visibility_off_rounded, l.feedCommentHide, false),
      if (c.can.report) (_CommentAct.report, Symbols.flag_rounded, l.feedMenuReport, false),
      if (c.can.delete) (_CommentAct.delete, Symbols.delete_rounded, l.feedCommentDelete, true),
    ],
  );
  if (act == null || !context.mounted) return;
  final actions = ref.read(feedActionsProvider);
  switch (act) {
    case _CommentAct.edit:
      final body = await showRallySheet<String>(
        context,
        title: l.feedCommentEditTitle,
        child: _TextSheet(initial: c.body ?? '', max: feedCommentMax, submitKey: 'feed_comment_edit_save'),
      );
      if (body == null || !context.mounted) return;
      await _run(context, () => actions.editComment(c.postId, c.id, body), l.feedEditedToast);
    case _CommentAct.delete:
      await _run(context, () => actions.deleteComment(c.postId, c.id), l.feedCommentDeletedToast, icon: Symbols.delete_rounded);
    case _CommentAct.hide:
      final reason = await pickFeedReason(context, title: l.feedHideCommentTitle, subtitle: l.feedHideSubtitle);
      if (reason == null || !context.mounted) return;
      await _run(context, () => actions.hideComment(c.postId, c.id, reason.name), l.feedCommentHiddenToast, icon: Symbols.visibility_off_rounded);
    case _CommentAct.report:
      await showFeedReportSheet(context, targetType: 'comment', targetId: c.id);
  }
}

Future<bool> _confirmDelete(BuildContext context, String title, String body, String confirm) async =>
    await showRallySheet<bool>(
      context,
      title: title,
      subtitle: body,
      child: Builder(
        builder: (ctx) => Row(
          children: [
            Expanded(
              child: RallyButton(label: ctx.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx, false)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                key: const Key('feed_delete_confirm'),
                label: confirm,
                variant: ButtonVariant.danger,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ),
    ) ??
    false;

/// One of the six reasons (hide reason_code / report reason).
Future<ReportReason?> pickFeedReason(BuildContext context, {required String title, String? subtitle}) =>
    showRallySheet<ReportReason>(context, title: title, subtitle: subtitle, child: const _ReasonPicker());

class _ReasonPicker extends StatefulWidget {
  const _ReasonPicker();
  @override
  State<_ReasonPicker> createState() => _ReasonPickerState();
}

class _ReasonPickerState extends State<_ReasonPicker> {
  ReportReason? _r;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FeedReasonChips(value: _r, onChanged: (r) => setState(() => _r = r)),
      const SizedBox(height: 16),
      RallyButton(
        key: const Key('feed_hide_submit'),
        label: context.l10n.feedHideSubmit,
        variant: ButtonVariant.danger,
        expand: true,
        onPressed: _r == null ? null : () => Navigator.pop(context, _r),
      ),
    ],
  );
}

/// Reason chips (wrap, so long labels never clip at 390 px).
class FeedReasonChips extends StatelessWidget {
  const FeedReasonChips({super.key, required this.value, required this.onChanged});
  final ReportReason? value;
  final ValueChanged<ReportReason> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final r in ReportReason.values)
        Semantics(
          selected: value == r,
          child: FeedSelectChip(key: Key('feed_reason_${r.name}'), label: feedReasonLabel(context, r.name), selected: value == r, onTap: () => onChanged(r)),
        ),
    ],
  );
}

Future<bool> showFeedReportSheet(BuildContext context, {required String targetType, required String targetId}) async {
  final l = context.l10n;
  final ok = await showRallySheet<bool>(
    context,
    title: targetType == 'comment' ? l.feedReportCommentTitle : l.feedReportTitle,
    subtitle: l.feedReportSubtitle,
    child: FeedReportSheet(targetType: targetType, targetId: targetId),
  );
  if (ok == true && context.mounted) showRallyToast(context, l.feedReportedToast, icon: Symbols.flag_rounded);
  return ok == true;
}

class FeedReportSheet extends ConsumerStatefulWidget {
  const FeedReportSheet({super.key, required this.targetType, required this.targetId});
  final String targetType, targetId;
  @override
  ConsumerState<FeedReportSheet> createState() => _FeedReportSheetState();
}

class _FeedReportSheetState extends ConsumerState<FeedReportSheet> {
  final _note = TextEditingController();
  ReportReason? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final r = _reason;
    if (r == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      await ref.read(feedActionsProvider).report(widget.targetType, widget.targetId, r, note: note.isEmpty ? null : note);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = feedErrorText(context, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FeedReasonChips(value: _reason, onChanged: (r) => setState(() => _reason = r)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('feed_report_note'),
          controller: _note,
          maxLength: feedReportNoteMax,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(hintText: l.feedReportNoteHint),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(
            _error!,
            key: const Key('feed_report_error'),
            style: AppText.small.copyWith(color: AppColors.coral600),
          ),
        ],
        const SizedBox(height: 12),
        RallyButton(
          key: const Key('feed_report_submit'),
          label: l.feedReportSubmit,
          icon: Symbols.flag_rounded,
          expand: true,
          loading: _busy,
          onPressed: _reason == null || _busy ? null : _send,
        ),
      ],
    );
  }
}

/// Text editor sheet (sửa bài / sửa bình luận); pops the trimmed text.
class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.initial, required this.max, required this.submitKey});
  final String initial, submitKey;
  final int max;
  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(controller: _c, maxLength: widget.max, minLines: 3, maxLines: 8, autofocus: true),
      const SizedBox(height: 12),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _c,
        builder: (_, v, _) => RallyButton(
          key: Key(widget.submitKey),
          label: context.l10n.commonSave,
          expand: true,
          onPressed: v.text.trim().isEmpty ? null : () => Navigator.pop(context, v.text.trim()),
        ),
      ),
    ],
  );
}
