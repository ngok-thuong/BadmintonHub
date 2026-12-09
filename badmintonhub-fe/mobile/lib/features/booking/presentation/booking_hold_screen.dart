// /bookings/:id — one hold / booking (F07 UC-07-03 step 7, UC-07-04). Held: a 10:00 countdown by the server clock
// (hold_expires_at − server_now), "Xác nhận đặt sân", "Huỷ giữ chỗ", and for a club hold "Tạo buổi tại khung giờ này".
// Confirmed: the booking card; a court-fee reminder (the app never takes court money, BR-07-13).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_models.dart';
import '../data/booking_providers.dart';
import 'widgets/booking_status_chip.dart';

class BookingHoldScreen extends ConsumerStatefulWidget {
  const BookingHoldScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<BookingHoldScreen> createState() => _BookingHoldScreenState();
}

class _BookingHoldScreenState extends ConsumerState<BookingHoldScreen> {
  Timer? _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on ApiException catch (e) {
      if (mounted) showRallyToast(context, e.message, icon: Symbols.error_rounded);
      ref.invalidate(bookingGroupProvider(widget.id));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(BookingGroupDto g) => _run(() async {
    await ref.read(bookingActionsProvider).confirm(g);
    if (mounted) showRallyToast(context, context.l10n.bookingConfirmedToast, icon: Symbols.event_available_rounded);
  });

  Future<void> _cancel(BookingGroupDto g) async {
    final l = context.l10n;
    final ok = await showRallySheet<bool>(
      context,
      title: g.status == 'held' ? l.bookingCancelHoldTitle : l.bookingCancelTitle,
      subtitle: l.bookingCancelBody,
      child: Row(
        children: [
          Expanded(
            child: RallyButton(label: l.commonBack, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(context).pop(false)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              key: const Key('booking_cancel_yes'),
              label: l.bookingCancelYes,
              variant: ButtonVariant.danger,
              expand: true,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(bookingActionsProvider).cancel(g.first);
      if (mounted) showRallyToast(context, l.bookingCancelledToast, icon: Symbols.event_busy_rounded);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(bookingGroupProvider(widget.id));
    final v = async.value;
    final appBar = RallyAppBar(title: l.bookingDetailTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/me/bookings'));
    if (v == null) {
      return RallyPage(
        appBar: appBar,
        children: [
          if (async.hasError)
            SessionsError(error: async.error!, onRetry: () => ref.invalidate(bookingGroupProvider(widget.id)))
          else
            const SessionsLoading(cards: 2),
        ],
      );
    }
    final (g, at) = v;
    final b = g.first;
    final left = g.leftAt(at, DateTime.now());
    final held = g.status == 'held';
    final lapsed = held && left == Duration.zero;
    final status = lapsed ? 'expired' : g.status;
    final courts = [for (final x in g.items) x.courtName].join(' & ');
    final mm = left.inMinutes.toString().padLeft(2, '0'), ss = (left.inSeconds % 60).toString().padLeft(2, '0');

    final children = <Widget>[
      RallyHeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BookingStatusChip(status: status, dark: true),
                const Spacer(),
                if (b.clubName != null) RallyChip(label: b.clubName!, tone: ChipTone.glass, icon: Symbols.groups_rounded),
              ],
            ),
            const SizedBox(height: 12),
            Text(b.venueName, style: AppText.h2.copyWith(color: Colors.white)),
            const SizedBox(height: 4),
            Text('$courts · ${fmtTimeRange(b.start, b.end)}', style: AppText.bodyStrong.copyWith(color: Colors.white)),
            Text('${fmtWeekday(b.start)} ${fmtDateFull(b.start)}', style: AppText.small.copyWith(color: Colors.white70)),
            if (held && !lapsed) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$mm:$ss',
                    key: const Key('hold_countdown'),
                    style: AppText.num(40, color: AppColors.lime400, height: 1),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(l.bookingHoldLeft, style: AppText.small.copyWith(color: Colors.white70)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RallyProgressBar(value: left.inSeconds / 600, color: AppColors.lime400, track: Colors.white12, height: 6),
            ],
          ],
        ),
      ),
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: l.bookingPriceTitle, icon: Symbols.payments_rounded),
            for (final x in g.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text('${x.courtName} · ${fmtTimeRange(x.start, x.end)}', style: AppText.body)),
                    if (x.discountAmount > 0) Text(fmtMoney(x.priceBase), style: AppText.small.copyWith(decoration: TextDecoration.lineThrough)),
                    const SizedBox(width: 6),
                    Text(fmtMoney(x.priceTotal), style: AppText.num(15)),
                  ],
                ),
              ),
            const Divider(height: 16, color: AppColors.line),
            Row(
              children: [
                Expanded(child: Text(l.bookingTotal, style: AppText.label)),
                Text(fmtMoney(g.priceTotal), key: const Key('booking_total'), style: AppText.num(20)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.info_rounded, size: 15, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(l.venueNoCourtFee, style: AppText.small.copyWith(height: 1.4))),
              ],
            ),
          ],
        ),
      ),
      if (b.sessionId != null)
        RallyCard(
          onTap: () => context.push('/sessions/${b.sessionId}'),
          child: Row(
            children: [
              const IconTile(icon: Symbols.event_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
              const SizedBox(width: 12),
              Expanded(child: Text(l.bookingLinkedSession, style: AppText.label)),
              const Icon(Symbols.chevron_right_rounded, color: AppColors.ink300),
            ],
          ),
        ),
      if (lapsed)
        RallyCard(
          child: RallyStateView(
            icon: Symbols.timer_off_rounded,
            title: l.bookingExpiredTitle,
            message: l.bookingExpiredBody,
            tint: AppColors.coral100,
            iconColor: AppColors.coral600,
            primaryLabel: l.bookingPickAgain,
            onPrimary: () => context.pushReplacement('/venues/${b.venueId}'),
          ),
        ),
    ];

    Widget? bar;
    if (held && !lapsed) {
      bar = ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              key: const Key('booking_cancel'),
              label: l.bookingCancelHold,
              variant: ButtonVariant.ghost,
              size: ButtonSize.lg,
              expand: true,
              onPressed: _busy ? null : () => _cancel(g),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: b.clubId != null
                ? RallyButton(
                    key: const Key('booking_to_session'),
                    label: l.bookingCreateSessionHere,
                    icon: Symbols.add_circle_rounded,
                    size: ButtonSize.lg,
                    expand: true,
                    onPressed: _busy ? null : () => context.push('/bookings/${widget.id}/session'),
                  )
                : RallyButton(
                    key: const Key('booking_confirm'),
                    label: l.bookingConfirm,
                    icon: Symbols.event_available_rounded,
                    size: ButtonSize.lg,
                    expand: true,
                    loading: _busy,
                    onPressed: _busy ? null : () => _confirm(g),
                  ),
          ),
        ],
      );
    } else if (g.status == 'confirmed' && b.sessionId == null && b.courtHoldId == null) {
      bar = ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              key: const Key('booking_cancel'),
              label: l.bookingCancel,
              variant: ButtonVariant.dangerSoft,
              size: ButtonSize.lg,
              expand: true,
              onPressed: _busy ? null : () => _cancel(g),
            ),
          ),
        ],
      );
    }
    return RallyPage(
      appBar: appBar,
      bottomBar: bar,
      children: [
        for (var i = 0; i < children.length; i++)
          children[i]
              .animate(delay: AppMotion.stagger * i)
              .fadeIn(duration: 400.ms, curve: AppMotion.easeOut)
              .slideY(begin: .05, end: 0, duration: 500.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}
