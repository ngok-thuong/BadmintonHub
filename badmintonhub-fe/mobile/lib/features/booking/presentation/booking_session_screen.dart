// /bookings/:id/session — "Tạo buổi tại khung giờ này" (F07 UC-07-04): the venue, courts, date and time come from
// the club hold; the court fee line is suggested as Σ price_total (editable). POST /clubs/{id}/sessions with
// booking_ids confirms the hold in the same transaction; an expired hold answers 410 BOOKING_EXPIRED.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_models.dart' show ExpenseLine, SessionCreateInput;
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/booking_models.dart';
import '../data/booking_providers.dart';

class BookingSessionScreen extends ConsumerStatefulWidget {
  const BookingSessionScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<BookingSessionScreen> createState() => _BookingSessionScreenState();
}

class _BookingSessionScreenState extends ConsumerState<BookingSessionScreen> {
  final _title = TextEditingController();
  final _fee = TextEditingController();
  int? _slots;
  bool _guests = false, _busy = false, _feeInit = false;
  Timer? _tick;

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
    _title.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _create(BookingGroupDto g) async {
    final l = context.l10n;
    final b = g.first;
    if (_title.text.trim().isEmpty) return showRallyToast(context, l.sessionCreateNameRequired, icon: Symbols.edit_note_rounded);
    final fee = int.tryParse(_fee.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final input = SessionCreateInput(
      title: _title.text.trim(),
      venueId: b.venueId,
      courtIds: [for (final x in g.items) x.courtId],
      start: b.start,
      end: b.end,
      capacity: _slots ?? g.items.length * 4,
      audience: _guests ? 'members_and_guests' : 'club_members',
      allowWaitlist: true,
      fundSubsidy: 0,
      rankedDefault: true,
      expenses: [if (fee > 0) ExpenseLine(category: 'court', label: l.sessionDetailCourtFee, amount: fee)],
    );
    setState(() => _busy = true);
    try {
      final id = await ref.read(bookingActionsProvider).createSession(b.clubId!, input, g);
      if (!mounted) return;
      showRallyToast(context, l.bookingSessionCreated, icon: Symbols.celebration_rounded);
      context.pushReplacement('/sessions/$id/invite', extra: {'new': true});
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
      ref.invalidate(bookingGroupProvider(widget.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(bookingGroupProvider(widget.id));
    final v = async.value;
    final appBar = RallyAppBar(title: l.bookingSessionTitle, showBack: true);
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
    if (!_feeInit) {
      _feeInit = true;
      _fee.text = '${g.priceTotal}';
      _slots = g.items.length * 4;
    }
    final left = g.leftAt(at, DateTime.now());
    final minSlots = g.items.length * 2;
    final courts = [for (final x in g.items) x.courtName].join(' & ');
    return RallyPage(
      appBar: appBar,
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              key: const Key('booking_session_submit'),
              label: l.bookingSessionSubmit,
              icon: Symbols.celebration_rounded,
              size: ButtonSize.lg,
              expand: true,
              loading: _busy,
              onPressed: _busy || (g.status == 'held' && left == Duration.zero) ? null : () => _create(g),
            ),
          ),
        ],
      ),
      children: [
        if (g.status == 'held')
          Container(
            key: const Key('booking_session_countdown'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: left == Duration.zero ? AppColors.coral100 : AppColors.lime100,
              borderRadius: BorderRadius.circular(AppRadius.soft),
            ),
            child: Row(
              children: [
                Icon(Symbols.timer_rounded, color: left == Duration.zero ? AppColors.coral600 : AppColors.limeText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    left == Duration.zero
                        ? l.bookingExpiredTitle
                        : l.bookingSessionHoldLeft('${left.inMinutes.toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'),
                    style: AppText.smallStrong,
                  ),
                ),
              ],
            ),
          ),
        RallyCard(
          child: Row(
            children: [
              const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.court100, fg: AppColors.court600),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.venueName, style: AppText.label),
                    Text('$courts · ${fmtTimeRange(b.start, b.end)} · ${fmtWeekdayShort(b.start)} ${fmtDate(b.start)}', style: AppText.small),
                    if (b.clubName != null)
                      Text(
                        b.clubName!,
                        style: AppText.small.copyWith(color: AppColors.court600, fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.sessionCreateNameLabel, style: AppText.label),
              const SizedBox(height: 8),
              TextField(
                key: const Key('booking_session_title'),
                controller: _title,
                maxLength: 60,
                decoration: InputDecoration(hintText: l.bookingSessionTitleHint, counterText: ''),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Text(l.bookingSessionSlots, style: AppText.label)),
                  RallyIconButton(
                    icon: Symbols.remove_rounded,
                    tooltip: '−',
                    onPressed: (_slots ?? 0) > minSlots ? () => setState(() => _slots = _slots! - 1) : null,
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('${_slots ?? 0}', textAlign: TextAlign.center, style: AppText.num(18)),
                  ),
                  RallyIconButton(icon: Symbols.add_rounded, tooltip: '+', onPressed: (_slots ?? 0) < 24 ? () => setState(() => _slots = _slots! + 1) : null),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.bookingSessionGuests, style: AppText.label),
                        Text(l.bookingSessionGuestsHint, style: AppText.small),
                      ],
                    ),
                  ),
                  RallyToggle(value: _guests, onChanged: (x) => setState(() => _guests = x)),
                ],
              ),
            ],
          ),
        ),
        RallyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.bookingSessionCourtFee, style: AppText.label),
              const SizedBox(height: 8),
              TextField(
                key: const Key('booking_session_fee'),
                controller: _fee,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(suffixText: '₫'),
              ),
              const SizedBox(height: 6),
              Text(l.bookingSessionCourtFeeHint(fmtMoney(g.priceTotal)), style: AppText.small.copyWith(height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}
