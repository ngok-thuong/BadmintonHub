// /me/bookings — "Đơn đặt sân" (F07 GET /me/bookings): Sắp tới · Đang giữ · Đã qua. Holds and bookings of one
// request are grouped into one card; tap → /bookings/:id.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_models.dart';
import '../data/booking_providers.dart';
import 'widgets/booking_status_chip.dart';

class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});
  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen> {
  String _tab = 'upcoming';

  /// One card per hold (group), in the order the API returned.
  static List<List<BookingDto>> _groups(List<BookingDto> rows) {
    final by = <String, List<BookingDto>>{};
    for (final b in rows) {
      by.putIfAbsent(b.groupId, () => []).add(b);
    }
    return by.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(myBookingsProvider(_tab));
    final rows = async.value;
    return RallyPage(
      appBar: RallyAppBar(title: l.bookingMineTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/me')),
      children: [
        RallySegmented<String>(
          segments: {'upcoming': l.bookingTabUpcoming, 'held': l.bookingTabHeld, 'past': l.bookingTabPast},
          value: _tab,
          onChanged: (t) => setState(() => _tab = t),
        ),
        if (rows == null)
          async.hasError
              ? SessionsError(error: async.error!, onRetry: () => ref.invalidate(myBookingsProvider(_tab)))
              : const SessionsLoading(cards: 2, hero: false)
        else if (rows.isEmpty)
          RallyCard(
            key: const Key('my_bookings_empty'),
            child: RallyStateView(
              icon: Symbols.event_note_rounded,
              title: l.bookingMineEmptyTitle,
              message: l.bookingMineEmptyBody,
              primaryLabel: l.bookingFindCourt,
              onPrimary: () => context.go('/explore'),
            ),
          )
        else
          for (final (i, g) in _groups(rows).indexed)
            _BookingCard(items: g)
                .animate(delay: AppMotion.stagger * i)
                .fadeIn(duration: 350.ms)
                .slideY(begin: .05, end: 0, duration: 450.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.items});
  final List<BookingDto> items;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final b = items.first;
    final total = items.fold<int>(0, (a, x) => a + x.priceTotal);
    final courts = [for (final x in items) x.courtName].join(' & ');
    final status = b.held && b.holdExpiresAt != null && b.holdExpiresAt!.isBefore(DateTime.now()) ? 'expired' : b.status;
    return RallyCard(
      key: Key('booking_card_${b.groupId}'),
      onTap: () => context.push('/bookings/${b.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BookingStatusChip(status: status),
              const SizedBox(width: 6),
              if (b.clubName != null) RallyChip(label: b.clubName!, tone: ChipTone.court),
              if (b.courtHoldId != null) ...[const SizedBox(width: 6), RallyChip(label: l.bookingFixedHoldChip, tone: ChipTone.lime)],
              const Spacer(),
              Text(fmtMoney(total), style: AppText.num(16)),
            ],
          ),
          const SizedBox(height: 10),
          Text(b.venueName, style: AppText.h3),
          Text('$courts · ${fmtTimeRange(b.start, b.end)} · ${fmtWeekdayShort(b.start)} ${fmtDate(b.start)}', style: AppText.small),
          if (b.held && status == 'held' && b.holdExpiresAt != null) ...[
            const SizedBox(height: 6),
            Text(
              l.bookingHoldUntil(fmtTime(b.holdExpiresAt!)),
              style: AppText.small.copyWith(color: AppColors.goldText, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}
