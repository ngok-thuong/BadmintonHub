// Venue detail → "Chọn khung giờ" (F07 UC-07-03): 7-day strip with free counts, the real grid, legend. The grid
// refreshes on `availability.changed` (WebSocket `venue:{id}:availability:{date}`, F07 §7.2) and on pull.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/realtime/realtime_providers.dart';
import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../explore/presentation/widgets/explore_slot_timeline.dart' show ExploreDateStrip;
import '../../../sessions/presentation/widgets/async_states.dart';
import '../../data/booking_models.dart';
import '../../data/booking_providers.dart';
import '../../domain/slot_selection.dart';
import 'booking_grid.dart';

/// What the bottom bar needs to show / hold.
class BookingSelection {
  const BookingSelection({required this.venueId, required this.court, required this.pick});
  final String venueId;
  final CourtSlots court;
  final SlotPick pick;
  ({int total, int peakMinutes, DateTime start, DateTime end}) get summary => pickSummary(pick, court.slots);
}

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

class VenueBookingSection extends ConsumerStatefulWidget {
  const VenueBookingSection({super.key, required this.venueId, required this.onSelection, this.resetToken = 0});
  final String venueId;
  final ValueChanged<BookingSelection?> onSelection;

  /// Bump to clear the selection (after a hold was made).
  final int resetToken;

  @override
  ConsumerState<VenueBookingSection> createState() => _VenueBookingSectionState();
}

class _VenueBookingSectionState extends ConsumerState<VenueBookingSection> {
  final DateTime _first = _today();
  int _day = 0;
  SlotPick? _sel;
  VoidCallback? _unsub;
  String? _channel;

  (String, DateTime) get _key => (widget.venueId, _first);

  @override
  void didUpdateWidget(VenueBookingSection old) {
    super.didUpdateWidget(old);
    // The parent cleared its copy already; calling back here would setState it during build.
    if (old.resetToken != widget.resetToken) _sel = null;
  }

  @override
  void dispose() {
    _unsub?.call();
    super.dispose();
  }

  void _listen(DateTime date) {
    final ch =
        'venue:${widget.venueId}:availability:${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    if (ch == _channel) return;
    _unsub?.call();
    _channel = ch;
    try {
      _unsub = ref.read(realtimeClientProvider).subscribe(ch, (_) {
        if (mounted) ref.invalidate(availabilityProvider(_key));
      });
    } catch (_) {
      _unsub = null; // no socket (tests / offline): the grid still refreshes after every action
    }
  }

  void _set(SlotPick? p, [AvailabilityDay? d]) {
    setState(() => _sel = p);
    final day = d ?? ref.read(availabilityProvider(_key)).value?.days.elementAtOrNull(_day);
    widget.onSelection(p == null || day == null ? null : BookingSelection(venueId: widget.venueId, court: day.courts[p.court], pick: p));
  }

  void _tap(AvailabilityDay d, int c, int i) {
    final (next, res) = tapSlot(_sel, c, i, d.courts[c].slots);
    if (res == PickResult.capped) showRallyToast(context, context.l10n.venueMaxThreeHours, icon: Symbols.info_rounded);
    _set(next, d);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(availabilityProvider(_key));
    final a = async.value;
    // A refresh that removed my selected cells (taken meanwhile) drops the selection.
    ref.listen(availabilityProvider(_key), (_, next) {
      final s = _sel, v = next.value;
      if (s == null || v == null) return;
      final row = v.days[_day].courts.elementAtOrNull(s.court)?.slots;
      if (row == null || [for (var i = s.a; i <= s.b; i++) row[i]].any((x) => x.status != SlotStatus.free)) {
        scheduleMicrotask(() {
          if (mounted) _set(null);
        });
      }
    });
    final header = SectionHeader(
      title: l.venuePickSlot,
      icon: Symbols.calendar_month_rounded,
      trailing: Text(l.venueCellIs30Min, style: AppText.small),
    );
    if (a == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (async.hasError)
            SessionsError(error: async.error!, onRetry: () => ref.invalidate(availabilityProvider(_key)))
          else
            const SessionsLoading(cards: 1, hero: false),
        ],
      );
    }
    final day = a.days[_day.clamp(0, a.days.length - 1)];
    _listen(day.date);
    return Column(
      key: const Key('venue_booking_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        ExploreDateStrip(
          days: [for (final d in a.days) d.date],
          freeCounts: [for (final d in a.days) d.freeCount],
          selected: _day,
          onSelect: (k) {
            setState(() => _day = k);
            _set(null, a.days[k]);
          },
        ),
        const SizedBox(height: 10),
        BookingGrid(day: day, sel: _sel, onTap: (c, i) => _tap(day, c, i)),
        const SizedBox(height: 10),
        const BookingLegend(),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Symbols.info_rounded, size: 15, color: AppColors.muted),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(l.bookingHoldInfo(a.holdMinutes), style: AppText.small.copyWith(height: 1.4))),
          ],
        ),
      ],
    );
  }
}
