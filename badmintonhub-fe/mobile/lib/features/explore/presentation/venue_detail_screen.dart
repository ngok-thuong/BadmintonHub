// Chi tiết sân — mirrors prototype/pages/explore/venue-detail.html.
// 3D court hero, venue info + prices, amenities, booking timeline (courts × 30-min slots) with an animated total,
// open session at the venue, reviews. Sticky CTA → /new/session.
// Signed in: GET /venues/{id} + live booking grid (GET /venues/{id}/availability, WS), hold sheet → /bookings/{id},
// real reviews, bookmark, "Kèo tại sân này" (GET /venues/{id}/open-sessions) and fixed club holds.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../booking/data/booking_models.dart';
import '../../booking/data/booking_providers.dart';
import '../../booking/presentation/widgets/hold_sheet.dart';
import '../../booking/presentation/widgets/review_section.dart';
import '../../booking/presentation/widgets/venue_booking_section.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/explore_mock.dart';
import '../data/venue_api.dart';
import 'widgets/explore_court_hero.dart';
import 'widgets/explore_slot_timeline.dart';
import 'widgets/explore_venue_card.dart' show fmtKm, fmtRating;
import '../../../l10n/l10n.dart';

class VenueDetailScreen extends ConsumerStatefulWidget {
  const VenueDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<VenueDetailScreen> createState() => _VenueDetailScreenState();
}

class _VenueDetailScreenState extends ConsumerState<VenueDetailScreen> {
  int _day = 0;
  SlotSel? _sel;
  bool _saved = false;
  bool? _savedLive; // optimistic bookmark while the request runs
  BookingSelection? _bsel;
  int _reset = 0;
  VenueDetailData? _data;
  late VenueSummary _venue;
  late SlotGrid _slots;
  late List<List<SlotState>> _grid;
  late List<int> _free;

  bool get _mock => _data?.mock ?? true;
  bool get _isHome => _mock && _venue.id == 'tan-phong'; // Smashers Q7 holds courts here

  void _init(VenueDetailData d) {
    if (identical(d, _data)) return;
    final first = _data == null;
    _data = d;
    _venue = d.venue;
    // TODO(api): court availability / booking holds are F07 P1 — the timeline is a deterministic mock grid.
    _slots = SlotGrid.forVenue(_venue.peak, _venue.pricePeak, _venue.priceNormal);
    _grid = _slots.buildDay(_day, clubHolds: _isHome);
    _free = [for (var k = 0; k < SlotGrid.days.length; k++) _slots.freeCount(k, clubHolds: _isHome)];
    if (first && d.mock) {
      // Pre-select Sân 2 · 20:00–21:00 to show the state.
      Future.delayed(700.ms, () {
        if (mounted && _sel == null && _day == 0) setState(() => _sel = (c: 1, a: 8, b: 9));
      });
    }
  }

  void _pickDay(int k) => setState(() {
        _day = k;
        _sel = null;
        _grid = _slots.buildDay(k, clubHolds: _isHome);
      });

  void _tapCell(int c, int i) {
    final s = _sel;
    SlotSel? next;
    var capped = false;
    if (s != null && s.c == c && i == s.b + 1) {
      if (s.b - s.a < SlotGrid.maxSpan - 1) {
        next = (c: c, a: s.a, b: i);
      } else {
        next = s;
        capped = true;
      }
    } else if (s != null && s.c == c && i == s.a - 1) {
      if (s.b - s.a < SlotGrid.maxSpan - 1) {
        next = (c: c, a: i, b: s.b);
      } else {
        next = s;
        capped = true;
      }
    } else if (s != null && s.c == c && i >= s.a && i <= s.b && s.a != s.b) {
      next = i == s.b ? (c: c, a: s.a, b: s.b - 1) : i == s.a ? (c: c, a: s.a + 1, b: s.b) : (c: c, a: i, b: i);
    } else if (s != null && s.c == c && s.a == i && s.b == i) {
      next = null;
    } else {
      next = (c: c, a: i, b: i);
    }
    setState(() => _sel = next);
    if (capped) showRallyToast(context, context.l10n.venueMaxThreeHours, icon: Symbols.info_rounded);
  }

  /// Hold sheet → hold screen (personal: confirm there; club: "Tạo buổi") or straight to the session form.
  Future<void> _hold({bool forSession = false}) async {
    final s = _bsel;
    if (s == null) return;
    final g = await showHoldSheet(context, s);
    if (g == null || !mounted) return;
    setState(() {
      _bsel = null;
      _reset++;
    });
    final id = g.first.id;
    unawaited(context.push(forSession && g.first.clubId != null ? '/bookings/$id/session' : '/bookings/$id'));
  }

  Future<void> _toggleBookmark(VenueDto dto) async {
    final l = context.l10n;
    final on = !(_savedLive ?? dto.bookmarked);
    setState(() => _savedLive = on);
    try {
      await ref.read(bookingActionsProvider).bookmark(dto.id, on: on);
      if (mounted) showRallyToast(context, on ? l.venueSavedToast(dto.name.replaceFirst('Sân Cầu Lông ', 'Sân ')) : l.venueUnsavedToast, icon: Symbols.bookmark_rounded);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _savedLive = !on);
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
    }
  }

  String _dayName(int k) => k == 0 ? context.l10n.commonToday : fmtWeekdayShort(SlotGrid.days[k]);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(venueDetailProvider(widget.id));
    final d = async.value;
    if (d == null) {
      return RallyPage(
        appBar: RallyAppBar(title: context.l10n.exploreTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/explore')),
        children: [
          if (async.hasError) SessionsError(error: async.error!, onRetry: () => ref.invalidate(venueDetailProvider(widget.id))) else const SessionsLoading(cards: 2),
        ],
      );
    }
    _init(d);
    final v = _venue;
    final dto = d.dto;
    final session = ref.watch(tonightSessionProvider);
    final reviews = ref.watch(venueReviewsProvider);
    final peakA = SlotGrid.time(_slots.peakFrom), peakB = SlotGrid.time(_slots.peakTo);
    final district = v.address.split(', ').last;

    // Selection summary
    final s = _sel;
    var total = 0, peakSlots = 0;
    final l = context.l10n;
    String label = l.venueNoSlotSelected, sub = l.venueNoSlotHint;
    if (s != null) {
      for (var i = s.a; i <= s.b; i++) {
        total += _slots.price(i);
        if (_slots.isPeak(i)) peakSlots++;
      }
      final from = SlotGrid.minuteOf(s.a), to = SlotGrid.minuteOf(s.b + 1);
      final hrs = (to - from) / 60;
      final hrsText = hrs == hrs.roundToDouble() ? '${hrs.round()}' : hrs.toString().replaceAll('.', ',');
      final d = SlotGrid.days[_day];
      label = l.venueSelLabel(s.c + 1, SlotGrid.time(from), SlotGrid.time(to));
      sub = '${l.venueSelSub(_dayName(_day), '${d.day}/${d.month}', hrsText)}${peakSlots > 0 ? l.venueSelPeak(peakSlots * 30) : ''}';
    }

    final sections = <Widget>[
      ExploreCourtHero(
        courts: v.courts,
        rating: fmtRating(v.rating),
        reviews: v.reviews,
        onPhotos: () => showRallyToast(context, l.venuePhotosSoon, icon: Symbols.photo_library_rounded),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.name, style: AppText.h1),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Symbols.location_on_rounded, size: 15, color: AppColors.court600)),
            const SizedBox(width: 4),
            Expanded(
              child: Text.rich(TextSpan(style: AppText.small, children: [
                TextSpan(text: dto == null ? '${v.address}, TP.HCM · ' : '${v.address} · '),
                TextSpan(text: fmtKm(v.distanceKm), style: AppText.num(12, color: AppColors.ink900)),
                TextSpan(text: l.venueMotorbikeMinutes((v.distanceKm * 3.3).round().clamp(2, 60))),
              ])),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: RallyButton(
                label: l.venueDirections,
                icon: Symbols.directions_rounded,
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () => showRallyToast(context, l.venueDirectionsToast(v.address.split(',').first), icon: Symbols.directions_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: l.venueCall,
                icon: Symbols.call_rounded,
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () => showRallyToast(context, dto?.phone != null ? '${l.venueCall} · ${dto!.phone}' : l.venueCallToast(v.name.replaceFirst('Sân Cầu Lông ', 'Sân ')), icon: Symbols.call_rounded),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          // CSS grid stretch: both tiles share the taller one's height, content top-aligned.
          Table(
            columnWidths: const {0: FlexColumnWidth(), 1: FixedColumnWidth(8), 2: FlexColumnWidth()},
            defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
            children: [
              TableRow(children: [
                _PriceTile(kicker: l.venuePriceNormal, price: v.priceNormal, hours: '05:00–$peakA · $peakB–23:00'),
                const SizedBox(),
                _PriceTile(kicker: l.venuePricePeak, price: v.pricePeak, hours: '$peakA – $peakB', peak: true),
              ]),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Symbols.sell_rounded, fill: 1, color: AppColors.lime600, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(TextSpan(style: AppText.small.copyWith(color: AppColors.ink900, height: 1.4), children: [
                  TextSpan(text: l.venueFixedDiscount, style: AppText.smallStrong),
                  TextSpan(
                    text: dto != null && dto.clubHolds.isNotEmpty
                        ? ' ${[for (final h in dto.clubHolds) l.bookingClubHoldBadge(h.clubName, h.courts.join(', '), h.weekdays.map(_wd).join(', '), '${h.startTime}–${h.endTime}')].join(' · ')}'
                        : _isHome
                        ? l.venueClubHolding(
                            Canon.smashers.name,
                            session.courts,
                            fmtTimeRange(session.start, session.end).replaceAll(' – ', '–'),
                            Canon.smashers.schedule,
                          )
                        : l.venueFixedDiscountRule,
                  ),
                ])),
              ),
            ]),
          ),
        ]),
      ),
      _Amenities(items: dto == null ? _Amenities.mockItems : [for (final a in dto.amenities) (_Amenities.iconFor(a), a)]),
      if (dto != null && dto.isPartner)
        VenueBookingSection(venueId: dto.id, resetToken: _reset, onSelection: (x) => setState(() => _bsel = x))
      else if (dto != null)
        RallyCard(
          key: const Key('venue_not_partner'),
          child: RallyStateView(
            icon: Symbols.call_rounded,
            title: l.bookingNotPartnerTitle,
            message: dto.phone == null ? l.bookingNotPartnerBody : '${l.bookingNotPartnerBody} · ${dto.phone}',
          ),
        )
      else
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(title: l.venuePickSlot, icon: Symbols.calendar_month_rounded, trailing: Text(l.venueCellIs30Min, style: AppText.small)),
        ExploreDateStrip(days: SlotGrid.days, freeCounts: _free, selected: _day, onSelect: _pickDay),
        const SizedBox(height: 10),
        ExploreSlotTimeline(slotGrid: _slots, grid: _grid, sel: _sel, day: _day, onTap: _tapCell),
        const SizedBox(height: 10),
        const ExploreSlotLegend(),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Symbols.info_rounded, size: 15, color: AppColors.muted)),
          const SizedBox(width: 6),
          Expanded(child: Text(l.venueNoCourtFee, style: AppText.small.copyWith(height: 1.4))),
        ]),
      ]),
      if (_isHome)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(title: l.venueSessionsHere, icon: Symbols.bolt_rounded, linkLabel: l.commonAll, onLink: () => context.canPop() ? context.pop() : context.go('/explore')),
          _VenueSessionCard(session: session),
        ]),
      if (dto != null) _LiveVenueSessions(venueId: dto.id),
      if (_mock) _Reviews(venue: v, reviews: reviews) else VenueReviewSection(venueId: dto!.id),
    ];

    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.venueKicker(district.replaceAll('Quận ', 'Q')),
        title: v.name,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/explore'),
        actions: [
          Builder(builder: (_) {
            final saved = dto == null ? _saved : (_savedLive ?? dto.bookmarked);
            return IconButton(
              key: const Key('venue_bookmark'),
              tooltip: saved ? l.venueUnsave : l.venueSave,
              onPressed: () {
                if (dto != null) return unawaited(_toggleBookmark(dto));
                setState(() => _saved = !_saved);
                showRallyToast(context, _saved ? l.venueSavedToast(v.name.replaceFirst('Sân Cầu Lông ', 'Sân ')) : l.venueUnsavedToast, icon: Symbols.bookmark_rounded);
              },
              icon: Icon(Symbols.bookmark_rounded, size: 22, fill: saved ? 1 : 0, color: saved ? AppColors.court600 : AppColors.ink900)
                  .animate(key: ValueKey(saved))
                  .scaleXY(begin: 1, end: 1.25, duration: 160.ms, curve: Curves.easeOut)
                  .then()
                  .scaleXY(begin: 1.25, end: 1, duration: 260.ms, curve: AppMotion.spring),
            );
          }),
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: l.commonShare,
            onPressed: () => showRallyToast(context, l.venueLinkCopied, icon: Symbols.link_rounded),
          ),
        ],
      ),
      bottomBar: _mock
          ? _BookingBar(label: label, sub: sub, total: total, enabled: s != null, onCreate: () => context.push('/new/session'))
          : dto!.isPartner
          ? LiveBookingBar(selection: _bsel, onHold: () => unawaited(_hold()), onCreateSession: () => _bsel == null ? context.push('/new/session') : unawaited(_hold(forSession: true)))
          : ActionBar(
              children: [
                Expanded(
                  child: RallyButton(
                    key: const Key('venue_create_session'),
                    label: l.venueCreateSessionHere,
                    icon: Symbols.add_circle_rounded,
                    size: ButtonSize.lg,
                    expand: true,
                    onPressed: () => context.push('/new/session'),
                  ),
                ),
              ],
            ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

String _wd(int iso) => const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][(iso - 1).clamp(0, 6)];

/// "Kèo tại sân này" — open sessions at this venue I can see (GET /venues/{id}/open-sessions). Hidden when none.
class _LiveVenueSessions extends ConsumerWidget {
  const _LiveVenueSessions({required this.venueId});
  final String venueId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(venueOpenSessionsProvider(venueId)).value ?? const <OpenSessionDto>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    return Column(key: const Key('venue_open_sessions'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(title: l.venueSessionsHere, icon: Symbols.bolt_rounded),
      for (final o in list.take(3))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: RallyCard(
            onTap: () => context.push('/sessions/${o.session.id}'),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (o.session.clubName != null) Flexible(child: RallyChip(label: o.session.clubName!, tone: ChipTone.court)),
                    if (!o.fitsMyElo) ...[const SizedBox(width: 6), RallyChip(label: l.bookingEloMismatch, tone: ChipTone.neutral)],
                  ]),
                  const SizedBox(height: 6),
                  Text(o.session.title, style: AppText.h3),
                  Text('${fmtWeekdayShort(o.session.start)} ${fmtDate(o.session.start)} · ${fmtTimeRange(o.session.start, o.session.end)}', style: AppText.small),
                ]),
              ),
              RallyChip(label: l.exploreSlotsLeft(o.session.slotsLeft), tone: o.session.slotsLeft > 0 ? ChipTone.coral : ChipTone.neutral),
            ]),
          ),
        ),
    ]);
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.kicker, required this.price, required this.hours, this.peak = false});
  final String kicker, hours;
  final int price;
  final bool peak;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: peak ? AppColors.gold100 : AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kicker, style: AppText.micro.copyWith(color: peak ? AppColors.gold600 : AppColors.muted)),
          Text.rich(TextSpan(children: [
            TextSpan(text: fmtMoney(price), style: AppText.num(18, height: 24 / 18)),
            TextSpan(text: '/h', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
          ])),
          Text(hours, style: AppText.small.copyWith(fontSize: 11, color: peak ? AppColors.gold600 : AppColors.muted, fontWeight: peak ? FontWeight.w600 : FontWeight.w400)),
        ]),
      );
}

class _Amenities extends StatelessWidget {
  const _Amenities({required this.items});
  final List<(IconData, String)> items;

  static IconData iconFor(String a) {
    final x = a.toLowerCase();
    if (x.contains('xe') || x.contains('park')) return Symbols.local_parking_rounded;
    if (x.contains('đèn') || x.contains('light')) return Symbols.light_mode_rounded;
    if (x.contains('thảm') || x.contains('mat')) return Symbols.grid_on_rounded;
    if (x.contains('vợt') || x.contains('string')) return Symbols.handyman_rounded;
    if (x.contains('tắm') || x.contains('shower')) return Symbols.shower_rounded;
    if (x.contains('lạnh') || x.contains('air')) return Symbols.ac_unit_rounded;
    if (x.contains('nước') || x.contains('căng tin') || x.contains('cafe')) return Symbols.local_cafe_rounded;
    if (x.contains('wifi')) return Symbols.wifi_rounded;
    return Symbols.check_circle_rounded;
  }

  static const mockItems = <(IconData, String)>[
    (Symbols.grid_on_rounded, 'Thảm PVC 4,5 mm'),
    (Symbols.light_mode_rounded, 'Đèn LED chống lóa'),
    (Symbols.local_parking_rounded, 'Đỗ ô tô & xe máy'),
    (Symbols.handyman_rounded, 'Căng vợt lấy liền'),
    (Symbols.shower_rounded, 'Tắm nóng lạnh'),
    (Symbols.local_cafe_rounded, 'Căng tin, nước'),
  ];
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          title: context.l10n.venueAmenities,
          icon: Symbols.verified_rounded,
          trailing: Text(context.l10n.venueAmenitiesCount(items.length), style: AppText.small),
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.3,
          children: [
            for (final (i, a) in items.indexed)
              RallyCard(
                padding: const EdgeInsets.all(10),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(a.$1, color: AppColors.court600),
                  const SizedBox(height: 4),
                  Text(a.$2, textAlign: TextAlign.center, style: AppText.smallStrong.copyWith(height: 1.3)),
                ]),
              ).animate(delay: 200.ms + AppMotion.stagger * i).fadeIn(duration: 400.ms).scaleXY(begin: .9, end: 1, duration: 500.ms, curve: AppMotion.spring),
          ],
        ),
      ]);
}

class _VenueSessionCard extends StatelessWidget {
  const _VenueSessionCard({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    return RallyCard(
      onTap: () => context.go('/sessions/${session.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          RallyChip(label: context.l10n.exploreTonightChip, tone: ChipTone.stripe),
          const SizedBox(width: 6),
          const RallyChip(label: 'Smashers Q7', tone: ChipTone.court),
          const Spacer(),
          RallyChip(label: context.l10n.exploreSlotsLeft(session.capacity - n), tone: ChipTone.coral),
        ]),
        const SizedBox(height: 8),
        Text(session.title, style: AppText.h3),
        Text('${fmtTimeRange(session.start, session.end)} · ${session.courts} · Elo 1.250 – 1.650', style: AppText.small),
        const SizedBox(height: 12),
        Row(children: [
          const AvatarStack(avatars: [
            RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
            RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
            RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
            RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
            RallyAvatar(initials: '+3', tint: 3, size: AvatarSize.sm),
          ]),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RallyProgressBar(value: n / session.capacity, height: 6),
              const SizedBox(height: 4),
              Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
                TextSpan(text: '$n/${session.capacity}', style: AppText.smallStrong.copyWith(fontSize: 11)),
                TextSpan(text: context.l10n.venuePeopleSuffix),
              ])),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(16)),
            Text(context.l10n.venuePerPerson, style: AppText.small.copyWith(fontSize: 10.5)),
          ]),
        ]),
      ]),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.value, this.size = 14});
  final double value;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i ? Symbols.star_rounded : (value >= i - .5 ? Symbols.star_half_rounded : Symbols.star_rounded),
            size: size,
            fill: value >= i - .5 ? 1 : 0,
            color: AppColors.gold500,
          ),
      ]);
}

class _Reviews extends StatelessWidget {
  const _Reviews({required this.venue, required this.reviews});
  final VenueSummary venue;
  final List<VenueReview> reviews;
  @override
  Widget build(BuildContext context) {
    final total = ratingBreakdown.fold<int>(0, (a, b) => a + b.$2);
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          title: context.l10n.venueReviews,
          icon: Symbols.reviews_rounded,
          trailing: GestureDetector(
            onTap: () => showRallyToast(context, context.l10n.venueReviewCheckinOnly, icon: Symbols.rate_review_rounded),
            child: Text(context.l10n.venueWriteReview, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
          ),
        ),
        Row(children: [
          Column(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: venue.rating),
              duration: AppMotion.count,
              curve: Curves.easeOutQuart,
              builder: (_, x, _) => Text(fmtRating(x), style: AppText.num(44, height: 1)),
            ),
            const SizedBox(height: 4),
            _Stars(value: venue.rating),
            const SizedBox(height: 4),
            Text(context.l10n.venueReviewCount(venue.reviews), style: AppText.small.copyWith(fontSize: 11)),
          ]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(children: [
              for (final (star, n) in ratingBreakdown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 14, child: Text('$star', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600))),
                    const SizedBox(width: 8),
                    Expanded(child: RallyProgressBar(value: n / total, color: AppColors.gold500, height: 6)),
                    const SizedBox(width: 8),
                    SizedBox(width: 28, child: Text('$n', textAlign: TextAlign.right, style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted))),
                  ]),
                ),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: reviewTags.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => RallyChip(label: reviewTags[i], large: true),
          ),
        ),
        const SizedBox(height: 8),
        for (final (i, r) in reviews.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RallyAvatar(initials: r.initials, tint: r.tint, size: AvatarSize.sm),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(r.name, style: AppText.label),
                    const SizedBox(width: 6),
                    RallyChip(label: r.tier, tone: r.goldTier ? ChipTone.gold : ChipTone.neutral),
                    const Spacer(),
                    Text(r.when, style: AppText.small.copyWith(fontSize: 11)),
                  ]),
                  const SizedBox(height: 2),
                  _Stars(value: r.stars.toDouble(), size: 13),
                  const SizedBox(height: 6),
                  Text(r.text, style: AppText.body.copyWith(fontSize: 13, height: 1.45)),
                  const SizedBox(height: 4),
                  Text(context.l10n.venueReviewerCheckins(r.checkins), style: AppText.small.copyWith(fontSize: 11)),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 4),
        RallyButton(
          label: context.l10n.venueSeeAllReviews(venue.reviews),
          variant: ButtonVariant.outline,
          size: ButtonSize.sm,
          expand: true,
          onPressed: () => showRallyToast(context, context.l10n.venueReviewListSoon(venue.reviews), icon: Symbols.reviews_rounded),
        ),
      ]),
    );
  }
}

/// Sticky bottom: selection summary card with an animated (count-tweened + bumped) total, and the CTA.
class _BookingBar extends StatelessWidget {
  const _BookingBar({required this.label, required this.sub, required this.total, required this.enabled, required this.onCreate});
  final String label, sub;
  final int total;
  final bool enabled;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)], stops: const [0, .8, 1]),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.soft), boxShadow: AppShadows.lift),
            child: Row(children: [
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
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                _AnimatedTotal(value: total),
                Text(context.l10n.venueEstimated, style: AppText.small.copyWith(fontSize: 10.5)),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          RallyButton(label: context.l10n.venueCreateSessionHere, icon: Symbols.add_circle_rounded, size: ButtonSize.lg, expand: true, onPressed: enabled ? onCreate : null),
        ]),
      );
}

class _AnimatedTotal extends StatefulWidget {
  const _AnimatedTotal({required this.value});
  final int value;
  @override
  State<_AnimatedTotal> createState() => _AnimatedTotalState();
}

class _AnimatedTotalState extends State<_AnimatedTotal> with TickerProviderStateMixin {
  late final AnimationController _count = AnimationController(vsync: this, duration: AppMotion.slow);
  late final AnimationController _bump = AnimationController(vsync: this, duration: AppMotion.base);
  double _from = 0, _to = 0;

  double get _shown => _from + (_to - _from) * Curves.easeOutCubic.transform(_count.value);

  @override
  void initState() {
    super.initState();
    _to = widget.value.toDouble();
    _from = _to;
    _count.value = 1;
  }

  @override
  void didUpdateWidget(_AnimatedTotal old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _from = _shown;
      _to = widget.value.toDouble();
      _count.forward(from: 0);
      _bump.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _count.dispose();
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_count, _bump]),
        builder: (_, _) {
          final b = _bump.value;
          final scale = 1 + .12 * (b < .5 ? AppMotion.spring.transform(b * 2) : 1 - Curves.easeOut.transform((b - .5) * 2));
          return Transform.scale(
            scale: _bump.isAnimating ? scale : 1,
            alignment: Alignment.centerRight,
            child: Text(fmtMoney(_shown), style: AppText.num(18, height: 24 / 18)),
          );
        },
      );
}
