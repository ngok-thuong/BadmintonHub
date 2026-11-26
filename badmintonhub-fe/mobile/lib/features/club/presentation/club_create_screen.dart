// Tạo CLB mới — mirrors prototype/pages/club/club-create.html (stepper 3 bước, xem trước trực tiếp).
// Signed in: POST /clubs (Idempotency-Key) → "Mời vào CLB" of the new club.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/areas.dart';
import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart';
import '../../explore/data/venue_api.dart' show exploreVenuesProvider;
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../data/club_api.dart' show newIdempotencyKey;
import '../data/club_mock.dart';
import '../data/club_models.dart';
import '../data/club_providers.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_monogram.dart';
import 'widgets/club_motion.dart';

String _stepLabel(AppLocalizations l, int i) => [l.clubCreateStepInfo, l.clubCreateStepVenue, l.clubCreateStepJoin][i];
/// `area_code` values (lib/core/areas.dart), shown with [areaName].
const _areas = ['hcm_q7', 'hcm_q1', 'hcm_q3', 'hcm_q10', 'hcm_phu_nhuan', 'hcm_tan_binh', 'hcm_binh_thanh', 'hcm_thu_duc'];
const _times = ['06:00', '08:00', '12:00', '17:30', '19:30', '20:30'];
const _fees = [0, 100000, 150000, 200000];

const _vnFrom = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _vnTo = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

String _deaccent(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final lower = ch.toLowerCase();
    final i = _vnFrom.indexOf(lower);
    if (i < 0) {
      b.write(ch);
    } else {
      b.write(ch == lower ? _vnTo[i] : _vnTo[i].toUpperCase());
    }
  }
  return b.toString();
}

/// Auto monogram from the club name (prototype `initials`).
String clubInitials(String name) {
  final w = _deaccent(name).replaceFirst(RegExp(r'^(CLB|Hoi|Cau Long)\s+', caseSensitive: false), '').split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  final s = w.length >= 2 ? w.take(3).map((x) => x[0]).join() : (w.isEmpty ? '' : w[0].substring(0, w[0].length.clamp(0, 3)));
  return s.isEmpty ? 'CLB' : s.toUpperCase();
}

class ClubCreateScreen extends ConsumerStatefulWidget {
  const ClubCreateScreen({super.key});
  @override
  ConsumerState<ClubCreateScreen> createState() => _ClubCreateScreenState();
}

class _ClubCreateScreenState extends ConsumerState<ClubCreateScreen> {
  int _step = 1;
  int _dir = 1;
  final _name = TextEditingController();
  final _mono = TextEditingController();
  final _desc = TextEditingController();
  final _fee = TextEditingController(text: fmtMoney(150000));
  final _q1 = TextEditingController(text: 'Bạn thường chơi được những buổi nào?');
  final _q2 = TextEditingController();
  bool _monoTouched = false;
  int _swatch = 0;
  int _monoPop = 0;
  String _area = _areas.first;
  int _venue = 0;
  final _days = <String>{'T3', 'T5'};
  String _time = '19:30';
  RangeValues _elo = const RangeValues(1250, 1650);
  bool _eloAny = false;
  JoinMode _mode = JoinMode.approve;
  bool _qOn = false;
  int _feeValue = 150000;
  bool _creating = false;

  /// Reused while retrying the same draft after a network error; renewed when the server rejected it.
  String _idemKey = newIdempotencyKey();
  int _shakeName = 0;
  int _shakeDays = 0;

  @override
  void dispose() {
    for (final c in [_name, _mono, _desc, _fee, _q1, _q2]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _monoText => _mono.text.trim().isEmpty ? 'CLB' : _mono.text.trim().toUpperCase();
  MonoPalette get _palette => MonoPalettes.swatches[_swatch];

  void _go(int n) {
    if (n == _step) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _dir = n > _step ? 1 : -1;
      _step = n;
    });
  }

  Future<void> _next() async {
    if (_step == 1 && _name.text.trim().length < 3) {
      setState(() => _shakeName++);
      HapticFeedback.heavyImpact();
      showRallyToast(context, context.l10n.clubCreateNameTooShort, icon: Symbols.error_rounded);
      return;
    }
    if (_step == 2 && _days.isEmpty) {
      setState(() => _shakeDays++);
      HapticFeedback.heavyImpact();
      showRallyToast(context, context.l10n.clubCreateDaysRequired, icon: Symbols.error_rounded);
      return;
    }
    if (_step < 3) return _go(_step + 1);
    setState(() => _creating = true);
    final name = _name.text.trim();
    // Preview (signed out) lands on the CANON club; signed in always uses the id the server returned.
    var clubId = Canon.smashers.id;
    String? code;
    if (ref.read(clubLiveModeProvider) == true) {
      try {
        final r = await ref.read(clubActionsProvider).createClub(_draft(), idempotencyKey: _idemKey);
        clubId = r.club.id;
        code = r.inviteCode;
      } on ApiException catch (e) {
        if (e.status != null) _idemKey = newIdempotencyKey();
        if (!mounted) return;
        setState(() => _creating = false);
        HapticFeedback.heavyImpact();
        showRallyToast(context, e.message, icon: Symbols.error_rounded);
        return;
      }
    } else {
      await Future<void>.delayed(650.ms);
    }
    if (!mounted) return;
    showClubConfetti(context, count: 120);
    showRallyToast(context, context.l10n.clubCreateCreatedToast(name), icon: Symbols.celebration_rounded);
    await Future<void>.delayed(1500.ms);
    if (!mounted) return;
    setState(() => _creating = false);
    context.push('/clubs/$clubId/invite', extra: {'new': true, 'name': name, 'mono': _monoText, 'palette': _swatch, 'mode': _mode.name, 'code': ?code});
  }

  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

  /// POST /clubs body from the three steps.
  ClubDraft _draft() {
    final venues = _venues();
    final venueId = venues.isEmpty ? null : venues[_venue.clamp(0, venues.length - 1)].id;
    final questions = !_qOn ? const <String>[] : [_q1.text.trim(), _q2.text.trim()].where((q) => q.isNotEmpty).toList();
    return ClubDraft(
      name: _name.text.trim(),
      monogram: _monoText,
      color: hexOfPalette(_palette),
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      areaCode: _area,
      homeVenueId: venueId != null && _uuid.hasMatch(venueId) ? venueId : null,
      joinMode: _mode,
      listed: _mode != JoinMode.invite,
      monthlyDues: _feeValue,
      eloMin: _eloAny ? null : _elo.start.round(),
      eloMax: _eloAny ? null : _elo.end.round(),
      joinQuestions: _mode == JoinMode.approve ? questions : const [],
      schedules: [for (final d in _orderedDays) (ClubDayPills.week.indexOf(d) + 1, _time)],
    );
  }

  List<String> get _orderedDays => ClubDayPills.week.where(_days.contains).toList();

  bool get _live => ref.read(clubLiveModeProvider) == true;

  /// Home-venue options nearest first: GET /venues when signed in (empty while loading / on error), CANON otherwise.
  List<VenueSummary> _venues() {
    if (!_live) return [...ref.read(venuesProvider)]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return [for (final c in ref.read(exploreVenuesProvider).value ?? const []) c.venue];
  }

  /// My Elo for the range hint (profile when signed in; null hides the hint).
  int? get _myElo => _live ? ref.watch(myProfileProvider).value?.rating?.elo : Canon.me.elo;

  @override
  Widget build(BuildContext context) {
    if (_live) ref.watch(exploreVenuesProvider);
    final venues = _venues();
    final step = switch (_step) { 1 => _step1(), 2 => _step2(venues), _ => _step3(venues) };
    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_step - 1);
      },
      child: IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: Scaffold(
        appBar: RallyAppBar(
          kicker: context.l10n.clubCreateKicker(_step, _stepLabel(context.l10n, _step - 1)),
          title: context.l10n.clubCreateTitle,
          showBack: true,
          onBack: () => _step > 1 ? _go(_step - 1) : (context.canPop() ? context.pop() : context.go('/clubs')),
        ),
        bottomNavigationBar: ActionBar(children: [
          if (_step > 1)
            _SquareButton(icon: Symbols.arrow_back_rounded, tooltip: context.l10n.clubCreatePrevStep, onPressed: _creating ? null : () => _go(_step - 1)),
          Expanded(
            child: RallyButton(
              label: _creating ? context.l10n.clubCreateCreating : (_step == 3 ? context.l10n.clubCreateSubmit : context.l10n.commonContinue),
              icon: _step == 3 ? Symbols.rocket_launch_rounded : null,
              trailingIcon: _step < 3 ? Symbols.arrow_forward_rounded : null,
              variant: _step == 3 ? ButtonVariant.lime : ButtonVariant.primary,
              size: ButtonSize.lg,
              loading: _creating,
              onPressed: _next,
            ),
          ),
        ]),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          _Stepper(step: _step),
          const SizedBox(height: 20),
          ClipRect(
            child: AnimatedSize(
              duration: 480.ms,
              curve: AppMotion.easeOut,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: 520.ms,
                switchInCurve: AppMotion.easeOut,
                switchOutCurve: AppMotion.easeOut,
                layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
                transitionBuilder: (child, a) {
                  final incoming = child.key == ValueKey(_step);
                  final from = Offset((incoming ? .6 : -.4) * _dir, 0);
                  return FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: from, end: Offset.zero).animate(a), child: child));
                },
                child: KeyedSubtree(key: ValueKey(_step), child: step),
              ),
            ),
          ),
        ]),
      ),
    ),
    );
  }

  Widget _stagger(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
            child: items[i].animate(delay: (80 + i * 60).ms).fadeIn(duration: 520.ms, curve: AppMotion.easeOut).moveY(begin: 14, end: 0, duration: 520.ms, curve: AppMotion.easeOut),
          ),
      ]);

  // ── Step 1 ──
  Widget _step1() => _stagger([
        RallyHeroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.clubCreatePreview, style: AppText.micro.copyWith(color: Colors.white.withValues(alpha: .55))),
            const SizedBox(height: 8),
            Row(children: [
              ClubMonogram(text: _monoText, palette: _palette, size: 64, onDark: true)
                  .animate(key: ValueKey(_monoPop))
                  .scaleXY(begin: _monoPop == 0 ? 1 : 1.15, end: 1, duration: 350.ms, curve: AppMotion.spring),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_name.text.trim().isEmpty ? context.l10n.clubCreateNamePlaceholder : _name.text.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.h2.copyWith(color: Colors.white)),
                  Text(_desc.text.trim().isEmpty ? context.l10n.clubCreateDescPlaceholder : _desc.text.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontSize: 12.5, color: Colors.white60)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    ClubChip(label: context.l10n.clubCreateYouOwner, tone: ChipTone.glass, leading: const Icon(Symbols.shield_person_rounded, fill: 1, size: 14, color: AppColors.lime400)),
                    ClubChip(label: context.l10n.clubCreateOneMember, tone: ChipTone.glass),
                  ]),
                ]),
              ),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClubFieldLabel(context.l10n.clubCreateNameLabel, trailing: Text('${_name.text.length}/40', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.muted))),
          ClubShake(
            trigger: _shakeName,
            child: TextField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(hintText: context.l10n.clubCreateNameHint, counterText: ''),
              onChanged: (v) => setState(() {
                if (!_monoTouched) _mono.text = v.trim().isEmpty ? '' : clubInitials(v);
              }),
            ),
          ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClubFieldLabel(context.l10n.clubCreateMonoLabel, hint: context.l10n.clubCreateMonoHint),
          Row(children: [
            SizedBox(
              width: 88,
              child: TextField(
                controller: _mono,
                maxLength: 3,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                style: AppText.num(18),
                decoration: const InputDecoration(hintText: 'CLB', counterText: ''),
                onChanged: (v) => setState(() {
                  _monoTouched = true;
                  _monoPop++;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < MonoPalettes.swatches.length; i++) _Swatch(palette: MonoPalettes.swatches[i], label: MonoPalettes.swatchNames[i], selected: i == _swatch, onTap: () => setState(() {
                      _swatch = i;
                      _monoPop++;
                    })),
              ]),
            ),
          ]),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClubFieldLabel(context.l10n.clubCreateDescLabel, trailing: Text('${_desc.text.length}/160', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.muted))),
          TextField(
            controller: _desc,
            maxLength: 160,
            minLines: 3,
            maxLines: 4,
            decoration: InputDecoration(hintText: context.l10n.clubCreateDescHint, counterText: ''),
            onChanged: (_) => setState(() {}),
          ),
        ]),
      ]);

  // ── Step 2 ──
  Widget _step2(List<VenueSummary> venues) {
    const tints = [(AppColors.court100, AppColors.court600), (AppColors.gold100, AppColors.goldText), (Color(0xFFEDE7FF), Color(0xFF5B3FD1)), (Color(0xFFE0F7F1), Color(0xFF0E8C6B))];
    return _stagger([
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClubFieldLabel(context.l10n.clubCreateAreaLabel),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final a in _areas) RallyChoiceChip(label: areaName(a) ?? a, selected: a == _area, onTap: () => setState(() => _area = a))]),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClubFieldLabel(context.l10n.clubCreateHomeVenueLabel, hint: context.l10n.clubCreateHomeVenueHint),
        for (var i = 0; i < venues.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: ClubOptionCard(
              selected: i == _venue,
              padding: const EdgeInsets.all(12),
              onTap: () => setState(() => _venue = i),
              child: Row(children: [
                IconTile(icon: Symbols.stadium_rounded, bg: tints[i % 4].$1, fg: tints[i % 4].$2),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(venues[i].name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                    Text(context.l10n.clubCreateVenueMeta(venues[i].address, venues[i].courts, venues[i].rating.toString().replaceAll('.', ',')), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${fmtInt(venues[i].priceNormal)} – ${fmtMoney(venues[i].pricePeak)}/h', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.court700)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${venues[i].distanceKm.toString().replaceAll('.', ',')} km', style: AppText.num(13)),
                  const SizedBox(height: 4),
                  ClubRadio(selected: i == _venue),
                ]),
              ]),
            ),
          ),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClubFieldLabel(context.l10n.clubCreateScheduleLabel, hint: _days.isEmpty ? context.l10n.clubCreateScheduleHintEmpty : context.l10n.clubCreateScheduleHint(_days.length, _time)),
        ClubShake(
          trigger: _shakeDays,
          child: Row(children: [
            for (var i = 0; i < ClubDayPills.week.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _GridChip(label: ClubDayPills.week[i], selected: _days.contains(ClubDayPills.week[i]), onTap: () => setState(() => _days.contains(ClubDayPills.week[i]) ? _days.remove(ClubDayPills.week[i]) : _days.add(ClubDayPills.week[i])))),
            ],
          ]),
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (var i = 0; i < _times.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _GridChip(label: _times[i], num: true, selected: _times[i] == _time, onTap: () => setState(() => _time = _times[i]))),
          ],
        ]),
      ]),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(context.l10n.clubCreateEloOpen, style: AppText.label.copyWith(fontSize: 13.5))),
            Text(context.l10n.clubCreateEloUnlimited, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            RallyToggle(small: true, value: _eloAny, onChanged: (v) => setState(() => _eloAny = v)),
          ]),
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: _eloAny ? .35 : 1,
            child: IgnorePointer(
              ignoring: _eloAny,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text('${fmtElo(_elo.start)} – ${fmtElo(_elo.end)}', style: AppText.num(20)),
                  const Spacer(),
                  Text('${tierOf(_elo.start.round())} → ${tierOf(_elo.end.round())}', style: AppText.small),
                ]),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(activeTrackColor: AppColors.court600, inactiveTrackColor: AppColors.line, thumbColor: Colors.white, overlayColor: AppColors.court600.withValues(alpha: .12), trackHeight: 6),
                  child: RangeSlider(
                    values: _elo,
                    min: 1000,
                    max: 1800,
                    divisions: 80,
                    onChanged: (v) {
                      if (v.end - v.start < 50) return;
                      setState(() => _elo = v);
                    },
                  ),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('1.000', style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
                  if (_myElo != null) Text(context.l10n.clubCreateYourElo(fmtElo(_myElo!)), style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
                  Text('1.800', style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }

  // ── Step 3 ──
  Widget _step3(List<VenueSummary> venues) {
    final modes = <(JoinMode, IconData, Color, Color, String, String, bool)>[
      (JoinMode.open, Symbols.lock_open_rounded, AppColors.lime100, AppColors.limeText, context.l10n.commonOpen, context.l10n.clubCreateModeOpenDesc, true),
      (JoinMode.approve, Symbols.how_to_reg_rounded, AppColors.court100, AppColors.court600, context.l10n.commonApprove, context.l10n.clubCreateModeApproveDesc, true),
      (JoinMode.invite, Symbols.qr_code_2_rounded, AppColors.ink900, AppColors.lime400, context.l10n.clubCreateModeInvite, context.l10n.clubCreateModeInviteDesc, false),
    ];
    final qOk = _mode == JoinMode.approve;
    final name = _name.text.trim().isEmpty ? context.l10n.clubCreateDefaultName : _name.text.trim();
    return _stagger([
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClubFieldLabel(context.l10n.clubCreateJoinModeLabel),
        for (var i = 0; i < modes.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: ClubOptionCard(
              selected: _mode == modes[i].$1,
              onTap: () => setState(() {
                _mode = modes[i].$1;
                if (_mode != JoinMode.approve) _qOn = false;
              }),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconTile(icon: modes[i].$2, bg: modes[i].$3, fg: modes[i].$4),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(modes[i].$5, style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
                      if (modes[i].$1 == JoinMode.approve) ...[const SizedBox(width: 6), ClubChip(label: context.l10n.clubCreateRecommended, tone: ChipTone.court)],
                    ]),
                    const SizedBox(height: 2),
                    Text(modes[i].$6, style: AppText.small),
                    const SizedBox(height: 6),
                    modes[i].$7
                        ? ClubChip(label: context.l10n.clubCreateVisibleInSearch, icon: Symbols.visibility_rounded, tone: ChipTone.limeSoft)
                        : ClubChip(label: context.l10n.clubCreateHiddenFromSearch, icon: Symbols.visibility_off_rounded),
                  ]),
                ),
                const SizedBox(width: 8),
                ClubRadio(selected: _mode == modes[i].$1),
              ]),
            ),
          ),
      ]),
      AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: qOk ? 1 : .5,
        child: RallyCard(
          child: Column(children: [
            Row(children: [
              const IconTile(icon: Symbols.quiz_rounded, bg: AppColors.gold100, fg: AppColors.goldText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.clubCreateQuestionsTitle, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  Text(qOk ? context.l10n.clubCreateQuestionsOptional : context.l10n.clubCreateQuestionsApproveOnly, style: AppText.small),
                ]),
              ),
              RallyToggle(value: _qOn, onChanged: qOk ? (v) => setState(() => _qOn = v) : null),
            ]),
            AnimatedSize(
              duration: 450.ms,
              curve: AppMotion.easeOut,
              child: !_qOn
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(children: [
                        TextField(controller: _q1, maxLength: 80, decoration: const InputDecoration(counterText: '')),
                        const SizedBox(height: 8),
                        TextField(controller: _q2, maxLength: 80, decoration: InputDecoration(hintText: context.l10n.clubCreateQuestion2Hint, counterText: '')),
                      ]),
                    ),
            ),
          ]),
        ),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClubFieldLabel(context.l10n.clubCreateFeeLabel, hint: context.l10n.clubCreateFeeHint),
          TextField(
            controller: _fee,
            keyboardType: TextInputType.number,
            style: AppText.num(18),
            decoration: const InputDecoration(prefixIcon: Icon(Symbols.payments_rounded, color: AppColors.muted)),
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            onEditingComplete: _normalizeFee,
            onChanged: (v) => _feeValue = int.tryParse(v.replaceAll(RegExp(r'\D'), '')) ?? 0,
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in _fees)
              RallyChoiceChip(
                label: f == 0 ? context.l10n.clubCreateFeeNone : fmtInt(f),
                selected: f == _feeValue,
                onTap: () => setState(() {
                  _feeValue = f;
                  _fee.text = fmtMoney(f);
                }),
              ),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Symbols.account_balance_rounded, size: 14, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text(context.l10n.clubCreateFeeNote, style: AppText.small.copyWith(fontSize: 11.5))),
          ]),
        ]),
      ),
      RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.clubCreateSummary, style: AppText.micro),
          const SizedBox(height: 8),
          Row(children: [
            ClubMonogram(text: _monoText, palette: _palette, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(context.l10n.clubCreateSummaryLine(venues.isEmpty ? '—' : venues[_venue.clamp(0, venues.length - 1)].name, _orderedDays.join(' · '), _time, _mode.label, fmtMoney(_feeValue)), style: AppText.small),
              ]),
            ),
          ]),
        ]),
      ),
    ]);
  }

  void _normalizeFee() {
    final n = int.tryParse(_fee.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    setState(() {
      _feeValue = n;
      _fee.text = fmtMoney(n);
    });
    FocusScope.of(context).unfocus();
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.step});
  final int step;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return SizedBox(
          child: Stack(children: [
            Positioned(
              top: 15,
              left: w / 6,
              right: w / 6,
              height: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Stack(children: [
                  Container(color: AppColors.line),
                  AnimatedFractionallySizedBox(duration: AppMotion.slow, curve: AppMotion.easeOut, widthFactor: (step - 1) / 2, child: Container(color: AppColors.court600)),
                ]),
              ),
            ),
            Row(children: [
              for (var k = 1; k <= 3; k++)
                Expanded(
                  child: Column(children: [
                    AnimatedScale(
                      scale: k == step ? 1.08 : 1,
                      duration: AppMotion.base,
                      curve: AppMotion.spring,
                      child: AnimatedContainer(
                        duration: AppMotion.base,
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: k == step ? AppColors.court600 : (k < step ? AppColors.ink900 : Colors.white),
                          border: k > step ? Border.all(color: AppColors.line, width: 2) : null,
                          boxShadow: k == step ? [BoxShadow(color: AppColors.court600.withValues(alpha: .15), spreadRadius: 5)] : null,
                        ),
                        child: k < step
                            ? const Icon(Symbols.check_rounded, size: 18, color: AppColors.lime400)
                            : Text('$k', style: AppText.num(13, color: k == step ? Colors.white : AppColors.muted)),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(_stepLabel(context.l10n, k - 1), style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, color: k <= step ? AppColors.ink900 : AppColors.muted)),
                  ]),
                ),
            ]),
          ]),
        );
      });
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.label, required this.selected, required this.onTap});
  final MonoPalette palette;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedScale(
            scale: selected ? 1.08 : 1,
            duration: AppMotion.base,
            curve: AppMotion.spring,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.bg2 == null ? palette.bg : null,
                gradient: palette.bg2 == null ? null : LinearGradient(colors: [palette.bg, palette.bg2!]),
                borderRadius: BorderRadius.circular(13),
                boxShadow: selected ? const [BoxShadow(color: Colors.white, spreadRadius: 3), BoxShadow(color: AppColors.court600, spreadRadius: 5)] : null,
              ),
              child: selected ? Icon(Symbols.check_rounded, size: 20, color: palette.fg) : null,
            ),
          ),
        ),
      );
}

class _GridChip extends StatelessWidget {
  const _GridChip({required this.label, required this.selected, required this.onTap, this.num = false});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool num;
  // `.chip.chip-select.!h-10.!px-0.justify-center` (12.5px for the time grid).
  @override
  Widget build(BuildContext context) => RallyChoiceChip(label: label, selected: selected, onTap: onTap, height: 40, num: num, large: false, fontSize: num ? 12.5 : 11.5);
}

/// 56px square ghost icon button (core RallyButton needs more width than this for an icon-only label).
class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Opacity(
          opacity: onPressed == null ? .45 : 1,
          child: Material(
            color: AppColors.ink100,
            borderRadius: BorderRadius.circular(AppRadius.buttonLg),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.buttonLg),
              onTap: onPressed,
              child: SizedBox(width: 56, height: 56, child: Icon(icon, color: AppColors.ink900)),
            ),
          ),
        ),
      );
}
