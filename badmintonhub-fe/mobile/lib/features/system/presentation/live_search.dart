// Search when signed in. Venues come from `GET /venues?q=` (the only catalogue with a search API); global
// search over players, clubs and sessions (F11) has no endpoint yet, so that part says "sắp ra mắt" and
// points at the QR scanner / club directory instead. Never shows the CANON sample index.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../../core/mock/canon.dart' show VenueSummary; // the venue view model, not sample data
import '../../explore/data/venue_api.dart';
import '../../explore/presentation/widgets/explore_venue_card.dart' show fmtKm, fmtRating;
import '../../sessions/presentation/widgets/async_states.dart';
import 'widgets/search_data.dart';
import 'widgets/search_widgets.dart';

/// Debounce between keystrokes and the venue request.
final searchDebounceProvider = Provider<Duration>((ref) => const Duration(milliseconds: 300));

SearchHit venueHit(VenueSummary v) => SearchHit(
  type: SearchType.venue,
  name: v.name,
  sub: v.address,
  km: fmtKm(v.distanceKm),
  courts: v.courts,
  price: v.pricePeak,
  rating: fmtRating(v.rating),
  reviews: v.reviews,
  route: '/venues/${v.id}',
);

class LiveSearchScreen extends ConsumerStatefulWidget {
  const LiveSearchScreen({super.key});

  @override
  ConsumerState<LiveSearchScreen> createState() => _LiveSearchScreenState();
}

class _LiveSearchScreenState extends ConsumerState<LiveSearchScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onText);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onText() {
    final q = _ctrl.text.trim();
    _debounce?.cancel();
    if (q.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _debounce = Timer(ref.read(searchDebounceProvider), () {
      if (mounted && q != _query) setState(() => _query = q);
    });
  }

  void _submit(String v) {
    _debounce?.cancel();
    setState(() => _query = v.trim());
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final q = _query;
    final children = <Widget>[if (q.isNotEmpty) _venues(q), _soon(l)];
    return RallyPage(
      appBar: SearchHeader(
        controller: _ctrl,
        focusNode: _focus,
        onSubmitted: _submit,
        onCancel: () => context.canPop() ? context.pop() : context.go('/home'),
        onScan: () => context.push('/scan'),
      ),
      children: children,
    );
  }

  Widget _venues(String q) {
    final l = context.l10n;
    final async = ref.watch(venueSearchProvider(q));
    final list = async.value;
    if (list == null) {
      if (async.hasError) return SessionsError(error: async.error!, onRetry: () => ref.invalidate(venueSearchProvider(q)));
      return const SessionsLoading(cards: 1, hero: false);
    }
    if (list.isEmpty) {
      return RallyCard(
        key: const Key('search_live_empty'),
        child: RallyStateView(icon: Symbols.search_off_rounded, title: l.searchNoResults(q), message: l.searchLiveNoVenue),
      );
    }
    return SearchResultGroup(
      key: const Key('search_live_venues'),
      group: searchGroups.first,
      items: [for (final v in list) venueHit(v)],
      query: q,
      onTap: (h) {
        final r = h.route;
        if (r != null) context.push(r);
      },
      onLink: () => context.go('/explore'),
    );
  }

  /// Players / clubs / sessions: no search API yet (F11 global search).
  Widget _soon(AppLocalizations l) => RallyCard(
    key: const Key('search_live_soon'),
    tone: CardTone.soft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const IconTile(icon: Symbols.construction_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.searchLiveSoonTitle, style: AppText.h3),
                  Text(l.searchLiveSoonBody, style: AppText.small.copyWith(height: 1.45)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: RallyButton(
                label: l.searchLinkFindClub,
                icon: Symbols.diversity_3_rounded,
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: () => context.push('/discover/clubs'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: l.searchScanQr,
                icon: Symbols.qr_code_scanner_rounded,
                variant: ButtonVariant.ink,
                size: ButtonSize.sm,
                onPressed: () => context.push('/scan'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
