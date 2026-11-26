// Mirrors prototype/pages/system/search.html: pill search box (clear · QR) + Huỷ, live filtering with
// diacritic-insensitive matching and highlighted matches, result-type chips with counts, grouped results,
// recent searches (tap to re-run, × to remove, Xoá all) and an empty state.
// Signed in: live_search.dart (venues from the API; the other result types say "sắp ra mắt").
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import 'live_search.dart';
import 'widgets/search_data.dart';
import 'widgets/search_widgets.dart';
import 'package:badminton_hub/l10n/l10n.dart';

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(signedInProvider) ? const LiveSearchScreen() : const _PreviewSearch();
}

/// The CANON preview (signed out).
class _PreviewSearch extends StatefulWidget {
  const _PreviewSearch();

  @override
  State<_PreviewSearch> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_PreviewSearch> {
  final _ctrl = TextEditingController(text: 'tân');
  final _focus = FocusNode();
  SearchType _type = SearchType.all;
  final _recent = [...searchRecentDefault];
  final _removing = <String>{};

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _q => _ctrl.text.trim();

  void _addRecent(String v) {
    _recent
      ..removeWhere((r) => r.toLowerCase() == v.toLowerCase())
      ..insert(0, v);
    if (_recent.length > 6) _recent.removeRange(6, _recent.length);
  }

  void _openHit(SearchHit h) {
    if (_q.isNotEmpty) setState(() => _addRecent(_q));
    final r = h.route;
    if (r == null) return;
    if (r == '/me' || r == '/clubs') {
      context.go(r);
    } else {
      context.push(r);
    }
  }

  Future<void> _removeRecent(String r) async {
    setState(() => _removing.add(r));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() {
      _removing.remove(r);
      _recent.remove(r);
    });
  }

  Future<void> _clearRecent() async {
    final items = [..._recent];
    for (var i = 0; i < items.length; i++) {
      Future.delayed(Duration(milliseconds: 50 * i), () {
        if (mounted) setState(() => _removing.add(items[i]));
      });
    }
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    setState(() {
      _recent.clear();
      _removing.clear();
    });
    showRallyToast(context, context.l10n.searchHistoryCleared, icon: Symbols.history_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final hits = q.isEmpty ? const <SearchHit>[] : searchIndex.where((h) => searchMatches(h, q)).toList();
    final counts = {for (final t in SearchType.values) t: t == SearchType.all ? hits.length : hits.where((h) => h.type == t).length};
    final shown = [
      for (final g in searchGroups)
        if (_type == SearchType.all || g.type == _type)
          if (hits.any((h) => h.type == g.type)) (g, hits.where((h) => h.type == g.type).toList()),
    ];
    final children = <Widget>[
      for (final (g, items) in shown)
        KeyedSubtree(
          key: ValueKey('g-${g.type.name}'),
          child: SearchResultGroup(group: g, items: items, query: q, onTap: _openHit, onLink: () => g.tab ? context.go(g.route) : context.push(g.route)),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: .04, end: 0, duration: 300.ms, curve: AppMotion.easeOut),
      if (q.isNotEmpty && shown.isEmpty) _empty(q),
      _recentSection(),
    ];
    return RallyPage(
      appBar: SearchHeader(
        controller: _ctrl,
        focusNode: _focus,
        onSubmitted: (v) {
          if (v.trim().isNotEmpty) setState(() => _addRecent(v.trim()));
          _focus.unfocus();
        },
        onCancel: () => context.canPop() ? context.pop() : context.go('/home'),
        onScan: () => context.push('/scan'),
      ),
      top: AnimatedSize(
        duration: AppMotion.base,
        curve: AppMotion.easeOut,
        alignment: Alignment.topCenter,
        child: q.isEmpty
            ? const SizedBox(width: double.infinity)
            : SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  children: [
                    for (final t in SearchType.values) ...[
                      SearchTypeChip(type: t, count: counts[t] ?? 0, selected: _type == t, onTap: () => setState(() => _type = t)),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
      ),
      children: children,
    );
  }

  Widget _empty(String q) => RallyCard(
        child: Column(children: [
          const IconTile(icon: Symbols.search_off_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 64),
          const SizedBox(height: 12),
          Text(context.l10n.searchNoResults(q), style: AppText.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: context.l10n.searchNoResultsHintPrefix),
              TextSpan(text: 'Q7SMSH', style: AppText.smallStrong.copyWith(fontSize: 13)),
              TextSpan(text: context.l10n.searchNoResultsHintSuffix),
            ]),
            style: AppText.small.copyWith(fontSize: 13, height: 1.45),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: RallyButton(label: context.l10n.searchExploreVenues, icon: Symbols.map_rounded, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: () => context.go('/explore'))),
            const SizedBox(width: 8),
            Expanded(child: RallyButton(label: context.l10n.searchScanQr, icon: Symbols.qr_code_scanner_rounded, variant: ButtonVariant.ink, size: ButtonSize.sm, onPressed: () => context.push('/scan'))),
          ]),
        ]),
      ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .97, end: 1, duration: 400.ms, curve: AppMotion.spring);

  Widget _recentSection() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            const Icon(Symbols.history_rounded, size: 18, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.searchRecentHeader, style: AppText.micro.copyWith(fontSize: 11, letterSpacing: .88))),
            if (_recent.isNotEmpty) GestureDetector(onTap: _clearRecent, child: Text(context.l10n.commonDelete, style: AppText.smallStrong.copyWith(color: AppColors.muted))),
          ]),
        ),
        if (_recent.isEmpty)
          Text(context.l10n.searchRecentEmpty, style: AppText.small.copyWith(fontSize: 13))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in _recent)
              RecentChip(
                key: ValueKey('r-$r'),
                label: r,
                removing: _removing.contains(r),
                onTap: () {
                  _ctrl.text = r;
                  _ctrl.selection = TextSelection.collapsed(offset: r.length);
                },
                onRemove: () => _removeRecent(r),
              ),
          ]),
      ]);
}
