import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// `held | confirmed | cancelled | expired` → Vietnamese chip.
class BookingStatusChip extends StatelessWidget {
  const BookingStatusChip({super.key, required this.status, this.dark = false});
  final String status;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (label, tone, icon) = switch (status) {
      'held' => (l.bookingStatusHeld, ChipTone.gold, Symbols.lock_clock_rounded),
      'confirmed' => (l.bookingStatusConfirmed, dark ? ChipTone.lime : ChipTone.limeSoft, Symbols.event_available_rounded),
      'cancelled' => (l.bookingStatusCancelled, dark ? ChipTone.glass : ChipTone.neutral, Symbols.event_busy_rounded),
      _ => (l.bookingStatusExpired, ChipTone.coral, Symbols.timer_off_rounded),
    };
    return RallyChip(label: label, tone: tone, icon: icon);
  }
}
