// Tìm CLB — mirrors prototype/pages/club/club-discover.html (tìm kiếm, bộ lọc, ô nhập mã mời, độ khớp Elo).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/club_mock.dart';
import '../data/club_providers.dart' show clubLiveModeProvider;
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_monogram.dart';
import 'widgets/club_motion.dart';

final _filters = <(String, IconData, String Function(AppLocalizations))>[
  ('near', Symbols.near_me_rounded, (l) => l.clubDiscoverFilterNear),
  ('level', Symbols.equalizer_rounded, (l) => l.clubDiscoverFilterLevel),
  ('sang', Symbols.wb_twilight_rounded, (l) => l.clubDiscoverFilterMorning),
  ('toi', Symbols.dark_mode_rounded, (l) => l.clubDiscoverFilterEvening),
  ('cuoituan', Symbols.weekend_rounded, (l) => l.clubDiscoverFilterWeekend),
  ('open', Symbols.lock_open_rounded, (l) => l.clubDiscoverFilterOpen),
];

String _norm(String s) {
  const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

class ClubDiscoverScreen extends ConsumerStatefulWidget {
  const ClubDiscoverScreen({super.key});
  @override
  ConsumerState<ClubDiscoverScreen> createState() => _ClubDiscoverScreenState();
}

class _ClubDiscoverScreenState extends ConsumerState<ClubDiscoverScreen> {
  final _q = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _active = <String>{};
  int _shake = 0;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _codeFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _q.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _onCode(String raw) {
    final up = raw.toUpperCase();
    final clean = up.split('').where(clubCodeAlphabet.contains).take(6).join();
    if (clean.length < up.replaceAll(RegExp(r'\s'), '').length && up.length <= 6) {
      setState(() => _shake++);
      HapticFeedback.heavyImpact();
      showRallyToast(context, context.l10n.clubDiscoverCodeInvalidChars, icon: Symbols.error_rounded);
    }
    if (clean != raw) {
      _code.value = TextEditingValue(text: clean, selection: TextSelection.collapsed(offset: clean.length));
    }
    setState(() => _ok = clean.length == 6);
    if (clean.length == 6) {
      _codeFocus.unfocus();
      showRallyToast(context, context.l10n.clubDiscoverOpeningCode(clean), icon: Symbols.key_rounded);
      Future.delayed(650.ms, () {
        if (!mounted) return;
        context.push('/c/$clean');
        _code.clear();
        setState(() => _ok = false);
      });
    }
  }

  /// Prototype search over the CANON clubs (signed-out preview only).
  List<Widget> _previewSections() {
    final me = ref.watch(meProvider);
    final myElo = me.elo!;
    final all = [...ref.watch(discoverClubsProvider)]..sort((a, b) => b.matchFor(myElo).compareTo(a.matchFor(myElo)));
    final q = _norm(_q.text.trim());
    final list = all.where((c) {
      if (q.isNotEmpty && !_norm('${c.name} ${c.where}').contains(q)) return false;
      return _active.every((k) => switch (k) {
            'near' => c.km <= 6,
            'level' => (c.elo - myElo).abs() <= 80,
            'open' => c.mode == JoinMode.open,
            _ => c.tags.contains(k),
          });
    }).toList();

    final sections = <Widget>[
      Column(children: [
        TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: context.l10n.clubDiscoverSearchHint, prefixIcon: const Icon(Symbols.search_rounded, color: AppColors.muted)),
        ),
        const SizedBox(height: 12),
        // `.chips-row`: full-bleed horizontal strip (margin 0 −16px, padding 2px 16px 4px).
        ClubBleed(
          child: SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => RallyChoiceChip(
              label: _filters[i].$3(context.l10n),
              icon: _filters[i].$2,
              selected: _active.contains(_filters[i].$1),
              onTap: () => setState(() => _active.contains(_filters[i].$1) ? _active.remove(_filters[i].$1) : _active.add(_filters[i].$1)),
            ),
          ),
        ),
        ),
      ]),
      _codeCard(),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.clubDiscoverSuggested, icon: Symbols.recommend_rounded, trailing: Text(context.l10n.clubDiscoverResultCount(list.length), style: AppText.small)),
        Text.rich(TextSpan(style: AppText.small, children: [
          TextSpan(text: context.l10n.clubDiscoverMatchBasis),
          TextSpan(text: fmtElo(myElo), style: AppText.num(12)),
          TextSpan(text: ' · ${me.tier}'),
        ])),
        const SizedBox(height: 12),
        if (list.isEmpty)
          RallyCard(
            tone: CardTone.flat,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(children: [
              const Icon(Symbols.search_off_rounded, size: 40, color: AppColors.ink300),
              const SizedBox(height: 4),
              Text(context.l10n.clubDiscoverEmptyTitle, style: AppText.h3),
              const SizedBox(height: 4),
              Text(context.l10n.clubDiscoverEmptyBody, style: AppText.small, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                RallyButton(label: context.l10n.clubDiscoverClearFilters, variant: ButtonVariant.ghost, size: ButtonSize.sm, onPressed: () => setState(() {
                      _active.clear();
                      _q.clear();
                    })),
                const SizedBox(width: 8),
                RallyButton(label: context.l10n.clubCreateSubmit, icon: Symbols.add_circle_rounded, size: ButtonSize.sm, onPressed: () => context.push('/new/club')),
              ]),
            ]),
          ).animate().fadeIn(duration: 300.ms)
        else
          Column(
            key: ValueKey('${_active.join()}|$q'),
            children: [
              for (var i = 0; i < list.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                  // `.res` (res-in: rise 16px + scale .98, 70ms stagger) with `data-tilt="3"`.
                  child: ClubCardIn(
                    index: i,
                    stagger: 70,
                    duration: 550,
                    rise: 16,
                    tipDeg: 0,
                    scale: .98,
                    child: RallyTilt(maxDeg: 3, borderRadius: AppRadius.card, child: _ResultCard(club: list[i], myElo: myElo, onTap: () => context.push('/c/${list[i].code}'))),
                  ),
                ),
            ],
          ),
      ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Symbols.visibility_off_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(context.l10n.clubDiscoverInviteOnlyNote, style: AppText.small.copyWith(fontSize: 11.5))),
        ]),
      ),
    ];
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    // Signed in: there is no club directory API yet → keep the invite-code entry (real) and say discovery is coming.
    final sections = ref.watch(clubLiveModeProvider) != false
        ? <Widget>[
            _codeCard(),
            ClubComingSoon(
              icon: Symbols.travel_explore_rounded,
              title: context.l10n.clubDiscoverComingSoonTitle,
              message: context.l10n.clubDiscoverComingSoonBody,
              actionLabel: context.l10n.clubCreateSubmit,
              onAction: () => context.push('/new/club'),
            ),
          ]
        : _previewSections();
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: RallyPage(
      appBar: RallyAppBar(
        kicker: context.l10n.navExplore,
        title: context.l10n.clubDiscoverTitle,
        showBack: true,
        actions: [RallyIconButton(icon: Symbols.qr_code_scanner_rounded, tooltip: context.l10n.clubDiscoverScanQr, onPressed: () => context.push('/scan'))],
      ),
      children: [
        for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i]),
      ],
    ),
    );
  }

  Widget _codeCard() {
    final v = _code.text;
    return RallyHeroCard(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          const Icon(Symbols.key_rounded, fill: 1, color: AppColors.lime400, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(context.l10n.clubDiscoverHaveCode, style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
          Text(context.l10n.clubDiscoverCodeLength, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: .55))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: ClubShake(
              trigger: _shake,
              child: Stack(children: [
                Row(children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: _box(i, v)),
                  ],
                ]),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: _code,
                      focusNode: _codeFocus,
                      maxLength: 6,
                      autocorrect: false,
                      enableSuggestions: false,
                      showCursor: false,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(counterText: '', border: InputBorder.none, filled: false),
                      onChanged: _onCode,
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: context.l10n.clubDiscoverScanQr,
            button: true,
            child: ClubPressable(
              onTap: () => context.push('/scan'),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(12), boxShadow: AppShadows.lime),
                child: const Icon(Symbols.qr_code_scanner_rounded, color: AppColors.ink900),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _box(int i, String v) {
    final ch = i < v.length ? v[i] : '';
    final cur = _codeFocus.hasFocus && i == v.length.clamp(0, 5) && v.length < 6;
    return AnimatedContainer(
      duration: Duration(milliseconds: 250 + (_ok ? i * 40 : 0)),
      curve: AppMotion.spring,
      height: 46,
      transform: Matrix4.translationValues(0, _ok ? -3 : 0, 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _ok ? AppColors.lime400 : Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cur ? AppColors.lime400 : (_ok ? Colors.transparent : Colors.white.withValues(alpha: .12)), width: cur ? 2 : 1),
      ),
      child: ch.isEmpty
          ? (cur ? Container(width: 2, height: 22, decoration: BoxDecoration(color: AppColors.lime400, borderRadius: BorderRadius.circular(2))).animate(onPlay: (c) => c.repeat()).custom(duration: 1.seconds, builder: (_, t, child) => Opacity(opacity: t < .5 ? 1 : 0, child: child)) : null) // caret: blink 1s steps(2)
          : Text(ch, key: ValueKey('$i$ch'), style: AppText.num(22, color: _ok ? AppColors.ink900 : AppColors.lime400)).animate().scaleXY(begin: .5, end: 1, duration: 350.ms, curve: AppMotion.spring),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.club, required this.myElo, required this.onTap});
  final DiscoverClub club;
  final int myElo;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final d = club.elo - myElo;
    return ClubPressable(
      scale: .98,
      onTap: onTap,
      child: RallyCard(
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClubMonogram(text: club.mono, palette: club.palette, size: 50),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  club.mode == JoinMode.open
                      ? ClubChip(label: context.l10n.clubDiscoverOpenJoinNow, icon: Symbols.lock_open_rounded, tone: ChipTone.limeSoft)
                      : ClubChip(label: context.l10n.commonApprove, icon: Symbols.how_to_reg_rounded, tone: ChipTone.court),
                  if (club.extra != null) ClubChip(label: club.extra!),
                  if (club.pending) ClubChip(label: context.l10n.clubDiscoverRequestSent, icon: Symbols.hourglass_top_rounded, tone: ChipTone.gold),
                ]),
                const SizedBox(height: 4),
                Text(club.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                ClubMeta([
                  (Symbols.near_me_rounded, '${club.km.toString().replaceAll('.', ',')} km'),
                  (Symbols.groups_rounded, context.l10n.clubDiscoverMembersShort(club.members)),
                  (Symbols.location_on_rounded, club.where),
                ]),
              ]),
            ),
            const SizedBox(width: 12),
            ClubMatchRing(percent: club.matchFor(myElo)),
          ]),
          const SizedBox(height: 12),
          RallyCard(
            tone: CardTone.soft,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.clubDiscoverSchedule, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
                  Text(club.schedule, style: AppText.label.copyWith(height: 1.5)),
                ]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(context.l10n.clubDiscoverAvgElo, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600)),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text(fmtElo(club.elo), style: AppText.num(15, height: 1.5)),
                  const SizedBox(width: 4),
                  Text(d >= 0 ? '+$d' : fmtSigned(d), style: AppText.num(11, weight: FontWeight.w600, color: AppColors.muted)),
                ]),
              ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
