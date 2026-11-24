// Giờ yên lặng (BR-11-06): toggle + from/to time, saved with PUT /me/notifications/quiet-hours.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../data/notification_api.dart';
import '../data/notification_models.dart';
import '../data/notification_providers.dart';

Future<void> showQuietHoursSheet(BuildContext context) =>
    showRallySheet<void>(context, title: context.l10n.notifQuietTitle, subtitle: context.l10n.notifQuietSub, child: const QuietHoursForm());

TimeOfDay _parse(String hhmm) {
  final p = hhmm.split(':');
  return TimeOfDay(hour: int.tryParse(p[0]) ?? 0, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
}

String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class QuietHoursForm extends ConsumerStatefulWidget {
  const QuietHoursForm({super.key});

  @override
  ConsumerState<QuietHoursForm> createState() => _QuietHoursFormState();
}

class _QuietHoursFormState extends ConsumerState<QuietHoursForm> {
  QuietHours? _q;
  bool _saving = false;

  /// Optimistic: show the new value, PUT it, roll back with the server's message when refused.
  Future<void> _save(QuietHours next) async {
    final before = _q;
    setState(() {
      _q = next;
      _saving = true;
    });
    try {
      final saved = await ref.read(notificationRepositoryProvider).setQuietHours(next);
      ref.invalidate(quietHoursProvider);
      if (!mounted) return;
      setState(() => _q = saved);
      showRallyToast(context, context.l10n.notifQuietSaved, icon: Symbols.bedtime_rounded);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _q = before);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pick(bool start) async {
    final q = _q!;
    final t = await showTimePicker(context: context, initialTime: _parse(start ? q.start : q.end));
    if (t == null) return;
    await _save(start ? q.copyWith(start: _fmt(t)) : q.copyWith(end: _fmt(t)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(quietHoursProvider);
    _q ??= async.asData?.value;
    final q = _q;
    if (q == null) {
      return async.hasError
          ? Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(async.error is ApiException ? (async.error as ApiException).message : '${async.error}', key: const Key('quiet_error')))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Skeleton(height: 56, radius: AppRadius.card));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(l.notifQuietEnable, style: AppText.bodyStrong)),
        RallyToggle(key: const Key('quiet_toggle'), value: q.enabled, onChanged: _saving ? null : (v) => _save(q.copyWith(enabled: v))),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _TimeBox(key: const Key('quiet_start'), label: l.notifQuietFrom, value: q.start, enabled: q.enabled && !_saving, onTap: () => _pick(true))),
        const SizedBox(width: 12),
        Expanded(child: _TimeBox(key: const Key('quiet_end'), label: l.notifQuietTo, value: q.end, enabled: q.enabled && !_saving, onTap: () => _pick(false))),
      ]),
    ]);
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({super.key, required this.label, required this.value, required this.enabled, required this.onTap});
  final String label, value;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : .5,
    child: GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.small),
          const SizedBox(height: 2),
          Text(value, style: AppText.num(18, color: AppColors.ink900)),
        ]),
      ),
    ),
  );
}
