// Giữ sân cố định cho CLB (F07 UC-07-05): /clubs/:id/court-holds (list, end a hold) and
// /clubs/:id/court-holds/new (venue → courts → weekday + hours → valid range ≥ 4 weeks). Create / end need
// `venue.hold.manage` + step-up (purpose `court_hold.manage:{clubId}`). 409 COURT_UNAVAILABLE lists the taken weeks
// → "Bỏ qua các tuần trùng" resends with skip_conflicts.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../club/data/club_providers.dart' show clubCanProvider;
import '../../club/presentation/widgets/step_up_sheet.dart';
import '../../explore/data/venue_api.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_models.dart';
import '../data/booking_providers.dart';

const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
String weekdayLabel(int iso) => _weekdays[(iso - 1).clamp(0, 6)];
String _purpose(String clubId) => 'court_hold.manage:$clubId';

class CourtHoldsScreen extends ConsumerWidget {
  const CourtHoldsScreen({super.key, required this.clubId});
  final String clubId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final async = ref.watch(clubCourtHoldsProvider(clubId));
    final list = async.value;
    final manage = ref.watch(clubCanProvider((clubId, 'venue.hold.manage')));
    final active = [...?list?.where((h) => h.active)];
    final ended = [...?list?.where((h) => !h.active)];
    return RallyPage(
      appBar: RallyAppBar(title: l.courtHoldsTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/clubs/$clubId')),
      bottomBar: manage
          ? ActionBar(
              children: [
                Expanded(
                  child: RallyButton(
                    key: const Key('court_hold_new'),
                    label: l.courtHoldNew,
                    icon: Symbols.add_rounded,
                    size: ButtonSize.lg,
                    expand: true,
                    onPressed: () => context.push('/clubs/$clubId/court-holds/new'),
                  ),
                ),
              ],
            )
          : null,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.sell_rounded, fill: 1, color: AppColors.lime600, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l.courtHoldIntro, style: AppText.small.copyWith(color: AppColors.ink900, height: 1.4)),
              ),
            ],
          ),
        ),
        if (list == null)
          async.hasError
              ? SessionsError(error: async.error!, onRetry: () => ref.invalidate(clubCourtHoldsProvider(clubId)))
              : const SessionsLoading(cards: 2, hero: false)
        else if (list.isEmpty)
          RallyCard(
            key: const Key('court_holds_empty'),
            child: RallyStateView(icon: Symbols.event_repeat_rounded, title: l.courtHoldsEmptyTitle, message: l.courtHoldsEmptyBody),
          )
        else ...[
          for (final h in active) _HoldCard(clubId: clubId, h: h, manage: manage),
          if (ended.isNotEmpty) ...[
            SectionHeader(title: l.courtHoldsEnded, icon: Symbols.history_rounded),
            for (final h in ended) _HoldCard(clubId: clubId, h: h, manage: false),
          ],
        ],
      ],
    );
  }
}

class _HoldCard extends ConsumerWidget {
  const _HoldCard({required this.clubId, required this.h, required this.manage});
  final String clubId;
  final CourtHoldDto h;
  final bool manage;

  Future<void> _end(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final ok = await showRallySheet<bool>(
      context,
      title: l.courtHoldEndTitle,
      child: Builder(
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.courtHoldEndBody(h.upcomingBookings), style: AppText.body),
            const SizedBox(height: 16),
            RallyButton(
              key: const Key('court_hold_end_yes'),
              label: l.courtHoldEndYes,
              variant: ButtonVariant.danger,
              expand: true,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final out = await runWithStepUp<CourtHoldDto>(
        context,
        clubId: clubId,
        purpose: _purpose(clubId),
        action: (t) => ref.read(bookingActionsProvider).endCourtHold(clubId, h, stepUpToken: t),
      );
      if (out != null && context.mounted) showRallyToast(context, l.courtHoldEndedToast, icon: Symbols.event_busy_rounded);
    } on ApiException catch (e) {
      if (context.mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return RallyCard(
      key: Key('court_hold_${h.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(
                icon: Symbols.event_repeat_rounded,
                bg: h.active ? AppColors.court100 : AppColors.ink100,
                fg: h.active ? AppColors.court600 : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${h.venueName} · ${h.courtName}', style: AppText.label),
                    Text(l.courtHoldWhen(weekdayLabel(h.weekday), '${h.startTime.substring(0, 5)}–${h.endTime.substring(0, 5)}'), style: AppText.small),
                  ],
                ),
              ),
              RallyChip(label: '−${h.discountPct}%', tone: ChipTone.limeSoft),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(l.courtHoldRange(fmtDate(h.validFrom), fmtDate(h.validTo)), style: AppText.small)),
              Text.rich(
                TextSpan(
                  children: [
                    if (h.priceBase != h.pricePerSession)
                      TextSpan(
                        text: '${fmtMoney(h.priceBase)} ',
                        style: AppText.small.copyWith(decoration: TextDecoration.lineThrough),
                      ),
                    TextSpan(text: fmtMoney(h.pricePerSession), style: AppText.num(15)),
                    TextSpan(text: l.courtHoldPerSession, style: AppText.small),
                  ],
                ),
              ),
            ],
          ),
          if (h.active) ...[
            const SizedBox(height: 4),
            Text(
              h.nextDate == null
                  ? l.courtHoldUpcoming(h.upcomingBookings)
                  : '${l.courtHoldUpcoming(h.upcomingBookings)} · ${l.courtHoldNext(fmtDate(h.nextDate!))}',
              style: AppText.small.copyWith(fontSize: 11.5),
            ),
          ],
          if (manage && h.active) ...[
            const SizedBox(height: 10),
            RallyButton(
              key: Key('court_hold_end_${h.id}'),
              label: l.courtHoldEnd,
              variant: ButtonVariant.dangerSoft,
              size: ButtonSize.sm,
              expand: true,
              onPressed: () => unawaited(_end(context, ref)),
            ),
          ],
        ],
      ),
    );
  }
}

/// 30' steps 05:00 … 23:00.
final holdTimes = [for (var m = 5 * 60; m <= 23 * 60; m += 30) '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}'];

class CourtHoldCreateScreen extends ConsumerStatefulWidget {
  const CourtHoldCreateScreen({super.key, required this.clubId});
  final String clubId;
  @override
  ConsumerState<CourtHoldCreateScreen> createState() => _CourtHoldCreateScreenState();
}

class _CourtHoldCreateScreenState extends ConsumerState<CourtHoldCreateScreen> {
  String? _venueId;
  final Set<String> _courts = {};
  int _weekday = 2; // T3
  String _start = '19:00', _end = '21:00';
  late DateTime _from = _nextWeekday(DateTime.now(), _weekday);
  int _weeks = 12;
  bool _busy = false;

  static DateTime _nextWeekday(DateTime now, int iso) {
    final d = DateTime(now.year, now.month, now.day + 1);
    return d.add(Duration(days: (iso - d.weekday) % 7));
  }

  DateTime get _to => _from.add(Duration(days: _weeks * 7 - 1));

  Future<void> _submit({bool skip = false}) async {
    final l = context.l10n;
    final venueId = _venueId;
    if (venueId == null || _courts.isEmpty) return showRallyToast(context, l.courtHoldPickCourt, icon: Symbols.info_rounded);
    if (_end.compareTo(_start) <= 0) return showRallyToast(context, l.courtHoldBadTime, icon: Symbols.info_rounded);
    setState(() => _busy = true);
    try {
      final out = await runWithStepUp(
        context,
        clubId: widget.clubId,
        purpose: _purpose(widget.clubId),
        action: (t) => ref
            .read(bookingActionsProvider)
            .createCourtHold(
              widget.clubId,
              venueId: venueId,
              courtIds: [..._courts],
              weekday: _weekday,
              startTime: _start,
              endTime: _end,
              validFrom: _from,
              validTo: _to,
              skipConflicts: skip,
              stepUpToken: t,
            ),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (out == null) return;
      showRallyToast(context, l.courtHoldCreatedToast(out.created, out.skipped), icon: Symbols.event_available_rounded);
      context.canPop() ? context.pop() : context.go('/clubs/${widget.clubId}/court-holds');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == 'COURT_UNAVAILABLE' && !skip) {
        final dates = [for (final d in (e.details['conflicts'] as List? ?? const [])) '$d'];
        final again = await showRallySheet<bool>(
          context,
          title: l.courtHoldConflictTitle,
          child: Builder(
            builder: (ctx) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.courtHoldConflictBody(dates.length), style: AppText.body),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in dates.take(12)) RallyChip(label: DateTime.tryParse(d) == null ? d : fmtDate(DateTime.parse(d)), tone: ChipTone.coral),
                  ],
                ),
                const SizedBox(height: 16),
                RallyButton(key: const Key('court_hold_skip'), label: l.courtHoldSkipConflicts, expand: true, onPressed: () => Navigator.of(ctx).pop(true)),
              ],
            ),
          ),
        );
        if (again == true && mounted) await _submit(skip: true);
        return;
      }
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  Future<void> _pickFrom() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 120)),
    );
    if (d != null) setState(() => _from = d);
  }

  Widget _timeField(String label, String value, ValueChanged<String> onChanged, Key key) => Expanded(
    child: DropdownButtonFormField<String>(
      key: key,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [for (final t in holdTimes) DropdownMenuItem(value: t, child: Text(t))],
      onChanged: (v) => v == null ? null : setState(() => onChanged(v)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final venues = ref.watch(partnerVenuesProvider);
    final vid = _venueId;
    final detail = vid == null ? null : ref.watch(venueDetailProvider(vid));
    final courts = detail?.value?.dto?.courts.where((c) => c.active).toList() ?? const <VenueCourt>[];
    return RallyPage(
      appBar: RallyAppBar(
        title: l.courtHoldNew,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.clubId}/court-holds'),
      ),
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              key: const Key('court_hold_submit'),
              label: l.courtHoldSubmit,
              icon: Symbols.event_available_rounded,
              size: ButtonSize.lg,
              expand: true,
              loading: _busy,
              onPressed: _busy ? null : () => unawaited(_submit()),
            ),
          ),
        ],
      ),
      children: [
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: l.courtHoldVenue, icon: Symbols.stadium_rounded),
              switch (venues) {
                AsyncData(:final value) when value.isEmpty => Text(l.courtHoldNoPartner, style: AppText.small),
                AsyncData(:final value) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in value)
                      RallyChoiceChip(
                        key: Key('court_hold_venue_${v.id}'),
                        label: v.name.replaceFirst('Sân Cầu Lông ', 'Sân '),
                        selected: v.id == vid,
                        onTap: () => setState(() {
                          _venueId = v.id;
                          _courts.clear();
                        }),
                      ),
                  ],
                ),
                AsyncError(:final error) => Text(toApiError(error).message, style: AppText.small),
                _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              },
              if (vid != null) ...[
                const SizedBox(height: 16),
                SectionHeader(title: l.courtHoldCourts, icon: Symbols.grid_view_rounded),
                if (courts.isEmpty)
                  const Center(child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in courts)
                        RallyChoiceChip(
                          key: Key('court_hold_court_${c.id}'),
                          label: c.name,
                          selected: _courts.contains(c.id),
                          onTap: () => setState(() => _courts.contains(c.id) ? _courts.remove(c.id) : _courts.add(c.id)),
                        ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: l.courtHoldSchedule, icon: Symbols.event_repeat_rounded),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 1; i <= 7; i++)
                    RallyChoiceChip(
                      key: Key('court_hold_wd_$i'),
                      label: weekdayLabel(i),
                      selected: _weekday == i,
                      large: false,
                      onTap: () => setState(() {
                        _weekday = i;
                        _from = _nextWeekday(DateTime.now(), i);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _timeField(l.courtHoldFrom, _start, (v) => _start = v, const Key('court_hold_start')),
                  const SizedBox(width: 12),
                  _timeField(l.courtHoldTo, _end, (v) => _end = v, const Key('court_hold_end_time')),
                ],
              ),
            ],
          ),
        ),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: l.courtHoldValidity, icon: Symbols.date_range_rounded),
              GestureDetector(
                key: const Key('court_hold_from'),
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(_pickFrom()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.courtHoldStartDate, style: AppText.label),
                            Text('${fmtWeekday(_from)} ${fmtDate(_from)}', style: AppText.small),
                          ],
                        ),
                      ),
                      const Icon(Symbols.edit_calendar_rounded, color: AppColors.court600),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(child: Text(l.courtHoldWeeks(_weeks), style: AppText.label)),
                  IconButton(
                    key: const Key('court_hold_weeks_minus'),
                    onPressed: _weeks > 4 ? () => setState(() => _weeks--) : null,
                    icon: const Icon(Symbols.remove_rounded),
                  ),
                  IconButton(
                    key: const Key('court_hold_weeks_plus'),
                    onPressed: _weeks < 52 ? () => setState(() => _weeks++) : null,
                    icon: const Icon(Symbols.add_rounded),
                  ),
                ],
              ),
              Text(l.courtHoldRange(fmtDate(_from), fmtDate(_to)), style: AppText.small),
              const SizedBox(height: 8),
              Text(l.courtHoldRules, style: AppText.small.copyWith(fontSize: 11.5, height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}
