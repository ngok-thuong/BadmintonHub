// Sticky selection bar + "Giữ chỗ" sheet (F07 UC-07-03 steps 3–4, UC-07-04 step 1): server quote, book for myself or
// for a club I manage (then a session can be created from the hold), POST /bookings with an Idempotency-Key.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../sessions/data/api_error.dart';
import '../../../sessions/data/sessions_providers.dart' show managedClubsProvider;
import '../../data/booking_api.dart';
import '../../data/booking_models.dart';
import '../../data/booking_providers.dart';
import 'venue_booking_section.dart';

String _hours(int minutes) {
  final h = minutes / 60;
  return h == h.roundToDouble() ? '${h.round()}' : h.toString().replaceAll('.', ',');
}

/// "Sân 2 · 20:00 – 21:00" / "Hôm nay 19/11 · 1 giờ · 60 phút cao điểm".
(String, String) selectionText(BuildContext context, BookingSelection s) {
  final l = context.l10n;
  final m = s.summary;
  final now = DateTime.now();
  final today = m.start.year == now.year && m.start.month == now.month && m.start.day == now.day;
  final dayName = today ? l.commonToday : fmtWeekdayShort(m.start);
  final label = '${s.court.name} · ${fmtTimeRange(m.start, m.end)}';
  final sub =
      '${l.venueSelSub(dayName, fmtDate(m.start), _hours(m.end.difference(m.start).inMinutes))}${m.peakMinutes > 0 ? l.venueSelPeak(m.peakMinutes) : ''}';
  return (label, sub);
}

class LiveBookingBar extends StatelessWidget {
  const LiveBookingBar({super.key, required this.selection, required this.onHold, required this.onCreateSession});
  final BookingSelection? selection;
  final VoidCallback onHold;
  final VoidCallback onCreateSession;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = selection;
    final (label, sub) = s == null ? (l.venueNoSlotSelected, l.venueNoSlotHint) : selectionText(context, s);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)],
          stops: const [0, .8, 1],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.soft), boxShadow: AppShadows.lift),
            child: Row(
              children: [
                const IconTile(icon: Symbols.schedule_rounded, bg: AppColors.ink900, fg: AppColors.lime400, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Column(
                      key: ValueKey(label + sub),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fmtMoney(s?.summary.total ?? 0),
                      key: const Key('booking_bar_total'),
                      style: AppText.num(18, height: 24 / 18),
                    ),
                    Text(l.venueEstimated, style: AppText.small.copyWith(fontSize: 10.5)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RallyButton(
                  key: const Key('booking_create_session'),
                  label: l.bookingForSession,
                  icon: Symbols.add_circle_rounded,
                  variant: ButtonVariant.outline,
                  size: ButtonSize.lg,
                  expand: true,
                  onPressed: onCreateSession,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(
                  key: const Key('booking_hold'),
                  label: l.bookingHold,
                  icon: Symbols.lock_clock_rounded,
                  size: ButtonSize.lg,
                  expand: true,
                  onPressed: s == null ? null : onHold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the sheet; pops the created hold (or null when dismissed).
Future<BookingGroupDto?> showHoldSheet(BuildContext context, BookingSelection s) => showRallySheet<BookingGroupDto>(
  context,
  title: context.l10n.bookingHoldTitle,
  subtitle: context.l10n.bookingHoldSubtitle,
  child: _HoldSheet(selection: s),
);

class _HoldSheet extends ConsumerStatefulWidget {
  const _HoldSheet({required this.selection});
  final BookingSelection selection;
  @override
  ConsumerState<_HoldSheet> createState() => _HoldSheetState();
}

class _HoldSheetState extends ConsumerState<_HoldSheet> {
  String? _club; // null = cá nhân
  int? _quote;
  bool _busy = false;
  String? _error;
  final String _idem = '${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 30)}';

  List<BookingItem> get _items {
    final m = widget.selection.summary;
    return [BookingItem(courtId: widget.selection.court.courtId, start: m.start, end: m.end)];
  }

  @override
  void initState() {
    super.initState();
    _loadQuote();
  }

  Future<void> _loadQuote() async {
    try {
      final q = await ref.read(bookingActionsProvider).quote(_items);
      if (mounted) setState(() => _quote = q);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _hold() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final g = await ref
          .read(bookingActionsProvider)
          .hold(widget.selection.venueId, _items, clubId: _club, expectedTotal: _quote, idempotencyKey: '$_idem-${_club ?? 'me'}');
      if (mounted) Navigator.of(context).pop(g);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        if (e.code == 'PRICE_CHANGED') _quote = (e.details['price_total'] as num?)?.toInt();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (label, sub) = selectionText(context, widget.selection);
    final clubs = ref.watch(managedClubsProvider).value ?? const [];
    final m = widget.selection.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RallyCard(
          tone: CardTone.soft,
          child: Row(
            children: [
              const IconTile(icon: Symbols.sports_tennis_rounded, bg: AppColors.court100, fg: AppColors.court600),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppText.label),
                    Text(sub, style: AppText.small),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_quote == null ? '…' : fmtMoney(_quote!), key: const Key('hold_quote'), style: AppText.num(18)),
                  Text(_quote != null && _quote != m.total ? l.bookingQuoteUpdated : l.venueEstimated, style: AppText.small.copyWith(fontSize: 10.5)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(l.bookingFor, style: AppText.label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            RallyChoiceChip(
              key: const Key('hold_for_me'),
              label: l.bookingForMe,
              icon: Symbols.person_rounded,
              selected: _club == null,
              onTap: () => setState(() => _club = null),
            ),
            for (final c in clubs)
              RallyChoiceChip(
                key: Key('hold_for_${c.id}'),
                label: c.name,
                icon: Symbols.groups_rounded,
                selected: _club == c.id,
                onTap: () => setState(() => _club = c.id),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(_club == null ? l.bookingForMeHint : l.bookingForClubHint, style: AppText.small.copyWith(height: 1.4)),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(AppRadius.soft)),
            child: Row(
              children: [
                const Icon(Symbols.error_rounded, color: AppColors.coral600, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    key: const Key('hold_error'),
                    style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        RallyButton(
          key: const Key('hold_submit'),
          label: l.bookingHoldSubmit,
          icon: Symbols.lock_clock_rounded,
          size: ButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : _hold,
        ),
        const SizedBox(height: 8),
        Text(l.venueNoCourtFee, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 11, height: 1.4)),
      ],
    );
  }
}
