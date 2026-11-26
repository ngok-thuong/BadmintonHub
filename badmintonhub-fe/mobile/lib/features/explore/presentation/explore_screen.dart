// Tab Khám phá — mirrors prototype/pages/explore/explore.html.
// Segment Sân (stylised map + pin-synced carousel) / Kèo mở (open sessions matching my Elo).
import '../../notifications/presentation/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../sessions/data/session_models.dart';
import '../../sessions/data/sessions_providers.dart';
import '../../sessions/presentation/widgets/async_states.dart';
import '../data/explore_mock.dart';
import '../data/venue_api.dart';
import 'widgets/explore_map.dart';
import 'widgets/explore_segmented.dart';
import 'widgets/explore_venue_card.dart';
import '../../../l10n/l10n.dart';
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../../sessions/presentation/widgets/me_avatar.dart';

enum _ExSeg { venues, open }

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  _ExSeg _seg = _ExSeg.venues;
  int _active = 0;
  int? _panTo;
  bool _programmatic = false;
  final _page = PageController(viewportFraction: .925);
  final Set<int> _venueChips = {0};
  int _openChip = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(900.ms, () {
      if (mounted) setState(() => _panTo = _active);
    });
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _setActive(int i) {
    if (i == _active && _panTo == i) return;
    setState(() {
      _active = i;
      _panTo = i;
    });
  }

  Future<void> _onPin(int i) async {
    _setActive(i);
    _programmatic = true;
    await _page.animateToPage(i, duration: AppMotion.slow, curve: AppMotion.easeOut);
    _programmatic = false;
  }

  void _openFilters() {
    var radius = 10.0;
    var slot = 0;
    final amen = <int>{};
    showRallySheet<void>(
      context,
      title: context.l10n.exploreFilterTitle,
      subtitle: context.l10n.exploreFilterSubtitle,
      child: StatefulBuilder(
        builder: (ctx, setS) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(context.l10n.exploreFilterRadius, style: AppText.label),
            const Spacer(),
            Text('${radius.round()} km', style: AppText.num(14, color: AppColors.court600)),
          ]),
          Slider(value: radius, min: 1, max: 20, divisions: 19, activeColor: AppColors.court600, onChanged: (v) => setS(() => radius = v)),
          const SizedBox(height: 8),
          Text(context.l10n.exploreFilterTimeSlot, style: AppText.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, l) in [context.l10n.exploreSlotTonight, context.l10n.exploreSlotTomorrowMorning, context.l10n.exploreSlotWeekend].indexed) RallyChoiceChip(label: l, selected: slot == i, onTap: () => setS(() => slot = i)),
          ]),
          const SizedBox(height: 16),
          Text(context.l10n.exploreFilterAmenities, style: AppText.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, l) in [
              context.l10n.exploreAmenityParking,
              context.l10n.exploreAmenityAircon,
              context.l10n.exploreAmenityStringing,
              context.l10n.exploreAmenityHotShower,
            ].indexed)
              RallyChoiceChip(label: l, selected: amen.contains(i), onTap: () => setS(() => amen.contains(i) ? amen.remove(i) : amen.add(i))),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: RallyButton(label: context.l10n.exploreFilterClear, variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: RallyButton(
                label: context.l10n.commonApply,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showRallyToast(context, context.l10n.exploreFilterApplied(4), icon: Symbols.tune_rounded);
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  /// API session → the open-session card model.
  OpenSession _openOf(SessionDto s) {
    final l = context.l10n;
    return OpenSession(
      id: s.id,
      dateLabel: '${fmtWeekday(s.start)} ${fmtDate(s.start)}',
      format: s.rankedDefault ? l.sessionDetailRanked : l.sessionUnranked,
      distance: '',
      title: s.title,
      meta: [fmtTimeRange(s.start, s.end), s.venue?.shortName, s.clubName].whereType<String>().where((x) => x.isNotEmpty).join(' · '),
      avatars: const [],
      more: s.registeredCount,
      filled: s.registeredCount,
      capacity: s.capacity,
      eloRange: s.hasElo ? 'Elo ${s.eloMin != null ? fmtElo(s.eloMin!) : '…'} – ${s.eloMax != null ? fmtElo(s.eloMax!) : '…'}' : l.sessionGuestsAnyElo,
      fee: s.feeEstimate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final venuesAsync = ref.watch(exploreVenuesProvider);
    final cards = venuesAsync.value ?? const <VenueCardData>[];
    final session = ref.watch(tonightSessionProvider);
    final me = ref.watch(meProvider);
    final open = ref.watch(openSessionsProvider);
    final liveOpen = ref.watch(openSessionsLiveProvider);

    final searchRow = Row(children: [
      Expanded(
        child: GestureDetector(
          onTap: () => context.push('/search'),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.button), border: Border.all(color: AppColors.line, width: 1.5)),
            child: Row(children: [
              const Icon(Symbols.search_rounded, color: AppColors.muted),
              const SizedBox(width: 10),
              Text(context.l10n.exploreSearchHint, style: AppText.body.copyWith(color: AppColors.ink400)),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 50,
        height: 50,
        child: Material(
          color: AppColors.ink900,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: _openFilters,
            child: Tooltip(message: context.l10n.exploreFilterTooltip, child: const Icon(Symbols.tune_rounded, color: Colors.white)),
          ),
        ),
      ),
    ]);

    final Widget panel;
    if (_seg == _ExSeg.venues) {
      panel = venuesAsync.hasValue
          ? _venuesPanel(cards, session, liveOpen.value)
          : venuesAsync.hasError
              ? SessionsError(error: venuesAsync.error!, onRetry: () => ref.invalidate(exploreVenuesProvider))
              : const SessionsLoading(cards: 2);
    } else {
      panel = liveOpen.isLoading && !liveOpen.hasValue
          ? const SessionsLoading(cards: 2, hero: false)
          : liveOpen.hasError && !liveOpen.hasValue
              ? SessionsError(error: liveOpen.error!, onRetry: () => ref.invalidate(openSessionsLiveProvider))
              : _openPanel(session, me, open, liveOpen.value);
    }

    return RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.exploreKicker,
        title: context.l10n.exploreTitle,
        actions: [
          const NotificationBell(),
          const MeAvatarButton(),
        ],
      ),
      gap: 20,
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          searchRow,
          const SizedBox(height: 12),
          ExploreSegmented<_ExSeg>(
            segments: {
              _ExSeg.venues: ExploreSegment(context.l10n.exploreSegVenues, Symbols.location_on_rounded),
              _ExSeg.open: ExploreSegment(context.l10n.exploreSegOpen, Symbols.sports_tennis_rounded, badge: liveOpen.value == null ? '3' : (liveOpen.value!.isEmpty ? null : '${liveOpen.value!.length}')),
            },
            value: _seg,
            onChanged: (v) => setState(() => _seg = v),
          ),
        ]),
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.easeOut,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(a), child: child),
          ),
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          child: KeyedSubtree(key: ValueKey(_seg), child: panel),
        ),
      ],
    );
  }

  Widget _stagger(List<Widget> items, {double gap = 16}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          items[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .06, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
        ],
      ]);

  // ───────────────────────── Panel: Sân ─────────────────────────
  Widget _venuesPanel(List<VenueCardData> cards, SessionSummary session, List<SessionDto>? liveOpen) {
    final venues = [for (final c in cards) c.venue];
    final pins = [
      for (final c in cards)
        MapPinData(
          x: c.extra.mapX,
          y: c.extra.mapY,
          label: fmtMoney(c.venue.pricePeak),
          full: c.extra.freeTonight == 0,
          semantic: c.venue.name,
        ),
    ];
    final l = context.l10n;
    if (cards.isEmpty) {
      return RallyCard(child: RallyStateView(icon: Symbols.stadium_rounded, title: l.exploreNoVenuesTitle, message: l.exploreNoVenuesBody));
    }
    if (_active >= cards.length) _active = 0;
    final chips = <(IconData, String)>[
      (Symbols.near_me_rounded, l.exploreChipNearMe),
      (Symbols.event_available_rounded, l.exploreChipFreeTonight),
      (Symbols.payments_rounded, l.exploreChipUnder100k),
      (Symbols.local_parking_rounded, l.exploreAmenityParking),
      (Symbols.star_rounded, l.exploreChipRating45),
    ];
    return _stagger([
      SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: chips.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => RallyChoiceChip(
            label: chips[i].$2,
            icon: chips[i].$1,
            selected: _venueChips.contains(i),
            onTap: () => setState(() => _venueChips.contains(i) ? _venueChips.remove(i) : _venueChips.add(i)),
          ),
        ),
      ),
      ExploreMap(pins: pins, active: _active, panTo: _panTo, me: mapMe, onPinTap: _onPin, badge: l.exploreMapBadge(venues.length)),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(title: l.exploreNearest, icon: Symbols.stadium_rounded, trailing: Text(l.exploreNearestHint, style: AppText.small)),
        SizedBox(
          height: 262, // card content is ~258px with the bundled fonts
          child: PageView.builder(
            controller: _page,
            padEnds: false,
            clipBehavior: Clip.none,
            itemCount: venues.length,
            onPageChanged: (i) {
              if (!_programmatic) _setActive(i);
            },
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 12, 12),
              child: ExploreVenueCard(
                venue: venues[i],
                extra: cards[i].extra,
                active: i == _active,
                onTap: () => context.push('/venues/${venues[i].id}'),
              ),
            ),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < venues.length; i++)
            AnimatedContainer(
              duration: AppMotion.base,
              curve: AppMotion.spring,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _active ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == _active ? AppColors.court600 : AppColors.ink300, borderRadius: BorderRadius.circular(99)),
            ),
        ]),
      ]),
      if (liveOpen == null) RallyCard(
        child: Row(children: [
          const IconTile(icon: Symbols.sell_rounded, bg: AppColors.lime100, fg: AppColors.limeText, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.exploreFixedCourtPromoTitle, style: AppText.h3),
              Text(l.exploreFixedCourtPromoBody('Smashers Q7', 'Tân Phong'), style: AppText.small),
            ]),
          ),
        ]),
      ),
      if (liveOpen != null && liveOpen.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(title: l.exploreLookingForPlayers, icon: Symbols.bolt_rounded, linkLabel: l.exploreSeeSessions(liveOpen.length), onLink: () => setState(() => _seg = _ExSeg.open)),
          _OpenSessionCard(o: _openOf(liveOpen.first)),
        ]),
      if (liveOpen == null) Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(title: l.exploreLookingForPlayers, icon: Symbols.bolt_rounded, linkLabel: l.exploreSeeSessions(3), onLink: () => setState(() => _seg = _ExSeg.open)),
        RallyCard(
          onTap: () => context.go('/sessions/${session.id}'),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(14)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(fmtWeekdayShort(session.start), style: AppText.micro.copyWith(color: AppColors.lime400, fontSize: 10, height: 1, letterSpacing: 0)),
                Text(fmtTime(session.start), maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: AppText.num(18, color: Colors.white, height: 1)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(session.title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('Tân Phong · ${session.courts} · Elo 1.250 – 1.650', style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              RallyChip(label: l.exploreSlotsLeft(session.capacity - session.registered.length), tone: ChipTone.coral),
              const SizedBox(height: 4),
              Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(13, height: 18 / 13).copyWith(letterSpacing: -.03 * 13)),
            ]),
          ]),
        ),
      ]),
    ]);
  }

  // ───────────────────────── Panel: Kèo mở ─────────────────────────
  Widget _openPanel(SessionSummary s, Player me, List<OpenSession> open, List<SessionDto>? liveOpen) {
    final l = context.l10n;
    final live = liveOpen != null;
    final chips = [l.exploreChipMatchMyElo, l.exploreSlotTonight, l.exploreSlotWeekend, l.exploreChipMensDoubles, l.exploreChipMixedDoubles];
    final n = s.registered.length;
    final myRating = live ? ref.watch(myProfileProvider).value?.rating : null;
    return _stagger([
      SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: chips.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => RallyChoiceChip(label: chips[i], icon: i == 0 ? Symbols.verified_rounded : null, selected: _openChip == i, onTap: () => setState(() => _openChip = i)),
        ),
      ),
      // Signed in: my real Elo (GET /me); no card until I have a rating. Preview: CANON Tuấn Kiệt.
      if (!live || myRating != null)
        RallyCard(
          key: const Key('explore_my_elo'),
          tone: CardTone.soft,
          color: AppColors.court50,
          child: Row(children: [
            RallyAvatar(initials: live ? ref.watch(meInitialsProvider) : 'TK', me: true, size: AvatarSize.sm),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(style: AppText.small.copyWith(color: AppColors.ink700), children: [
                TextSpan(text: l.exploreYourElo),
                TextSpan(text: fmtElo(live ? myRating!.elo : me.elo!), style: AppText.num(12, color: AppColors.ink900)),
                TextSpan(text: live ? l.exploreYourEloLive(myRating!.tierName) : l.exploreYourEloNote(me.tier)),
              ])),
            ),
          ]),
        ),
      if (!live) RallyHeroCard(
        onTap: () => context.go('/sessions/${s.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            RallyChip(label: l.exploreTonightChip, tone: ChipTone.stripe, leading: const LiveDot(color: AppColors.ink900, size: 6)),
            const SizedBox(width: 8),
            const RallyChip(label: 'CLB Smashers Q7', tone: ChipTone.glass),
            const Spacer(),
            Text('1,2 km', style: AppText.num(12, color: Colors.white60)),
          ]),
          const SizedBox(height: 12),
          Text(s.title, style: AppText.h2.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          _heroLine(Symbols.schedule_rounded, '${fmtTimeRange(s.start, s.end)} · ${fmtWeekday(s.start)} ${fmtDate(s.start)}'),
          _heroLine(Symbols.location_on_rounded, '${s.venue} · ${s.courts} · Q7'),
          _heroLine(Symbols.military_tech_rounded, l.exploreEloShuttle('Elo 1.250 – 1.650', s.shuttle)),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(children: [
              Row(children: [
                const AvatarStack(onDark: true, avatars: [
                  RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                  RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                  RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                  RallyAvatar(initials: '+4', tint: 3, size: AvatarSize.sm),
                ]),
                const Spacer(),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(fmtMoney(s.feePerPerson(s.capacity)), style: AppText.num(20, color: AppColors.lime400)),
                  Text(l.explorePerPersonSettleAfter, style: AppText.small.copyWith(color: Colors.white60, fontSize: 11)),
                ]),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: RallyProgressBar(value: n / s.capacity, color: AppColors.lime400, track: Colors.white.withValues(alpha: .12))),
                const SizedBox(width: 8),
                Text('$n/${s.capacity}', style: AppText.num(12, color: Colors.white)),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          RallyButton(label: l.exploreHoldLastSlot, icon: Symbols.how_to_reg_rounded, variant: ButtonVariant.lime, expand: true, onPressed: () => context.go('/sessions/${s.id}')),
        ]),
      ),
      if (live) ...[for (final x in liveOpen) _OpenSessionCard(o: _openOf(x))] else ...[for (final o in open) _OpenSessionCard(o: o)],
      GestureDetector(
        onTap: () => context.push('/new/session'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.line, width: 2)),
          child: Row(children: [
            const IconTile(icon: Symbols.add_circle_rounded, bg: AppColors.court100, fg: AppColors.court600),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.exploreNoMatchTitle, style: AppText.bodyStrong),
                Text(l.exploreNoMatchBody, style: AppText.small),
              ]),
            ),
            const Icon(Symbols.chevron_right_rounded, color: AppColors.muted),
          ]),
        ),
      ),
    ], gap: 12);
  }

  Widget _heroLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.lime400),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .75), fontSize: 13))),
        ]),
      );
}

class _OpenSessionCard extends StatelessWidget {
  const _OpenSessionCard({required this.o});
  final OpenSession o;
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: () => context.go('/sessions/${o.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            RallyChip(label: o.dateLabel, tone: ChipTone.court),
            const SizedBox(width: 6),
            RallyChip(label: o.format),
            const Spacer(),
            Text(o.distance, style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w600)),
          ]),
          const SizedBox(height: 8),
          Text(o.title, style: AppText.h3),
          Text(o.meta, style: AppText.small),
          const SizedBox(height: 12),
          Row(children: [
            AvatarStack(avatars: [
              for (final (i, a) in o.avatars.indexed) RallyAvatar(initials: a, tint: i + 1, size: AvatarSize.sm),
              RallyAvatar(initials: '+${o.more}', tint: 3, size: AvatarSize.sm),
            ]),
            const SizedBox(width: 4),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                RallyProgressBar(value: o.filled / o.capacity, height: 6),
                const SizedBox(height: 4),
                Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
                  TextSpan(text: '${o.filled}/${o.capacity}', style: AppText.smallStrong.copyWith(fontSize: 11)),
                  TextSpan(text: ' · ${o.eloRange}'),
                ])),
              ]),
            ),
            const SizedBox(width: 10),
            Text(fmtMoney(o.fee), style: AppText.num(15)),
          ]),
        ]),
      );
}
