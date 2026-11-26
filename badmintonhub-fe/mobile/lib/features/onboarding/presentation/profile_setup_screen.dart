// Profile setup (J0 step 2/3) — mirrors prototype/pages/onboarding/profile-setup.html.
// Self-rated level → starting Elo (count-up) + tier chip; formats, hand, areas, free time slots.
// "Tiếp tục" → PUT /me/onboarding/profile (creates the season rating) → /onboarding/club.
// "Bỏ qua" → same call without a level: server uses 1.200 and reminds later (BR-01-18).
// "Họ và tên" is shown only when the account has no name yet (phone sign-up, or a provider that shared no name, BR-01-16).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart' show tierOf;
import '../../../core/ui/ui.dart';
import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart';
import '../../club/data/club_providers.dart' show clubLiveModeProvider;
import '../data/onboarding_api.dart';
import '../data/onboarding_mock.dart';
import '../../../l10n/l10n.dart';
import 'widgets/onboarding_widgets.dart';

enum _Hand { right, left }

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  int? _level = OnboardingMock.defaultLevel;
  final _name = TextEditingController();
  bool _saving = false;
  String? _error;
  String? _nameError;
  int _pop = 0; // bumps on every level tap → `.pop` on the tapped card
  final _formats = {...OnboardingMock.defaultFormats};
  final _areas = {...OnboardingMock.defaultAreas};
  final _slots = {...OnboardingMock.defaultSlots};
  _Hand _hand = _Hand.right;

  void _toggle(Set<String> set, String v) => setState(() => set.contains(v) ? set.remove(v) : set.add(v));

  @override
  void initState() {
    super.initState();
    // The prototype's picks (Đôi nam, Quận 7, Buổi tối …) are the sample player's; a real account starts empty.
    if (ref.read(clubLiveModeProvider) == true) {
      _formats.clear();
      _areas.clear();
      _slots.clear();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _needsName => !(ref.read(authControllerProvider).user?.hasName ?? false);

  Future<void> _save({required bool skip}) async {
    if (_saving) return;
    final name = _name.text.trim();
    if (_needsName && name.length < 2) {
      setState(() => _nameError = context.l10n.profileSetupNameError);
      return;
    }
    final levels = ref.read(skillLevelsProvider);
    final slots = ref.read(timeSlotsProvider);
    final level = skip ? null : _level;
    setState(() {
      _saving = true;
      _error = null;
      _nameError = null;
    });
    try {
      final saved = await ref
          .read(onboardingRepositoryProvider)
          .submitProfile(
            OnboardingProfile(
              fullName: _needsName ? name : null,
              selfAssessedRating: level == null ? null : levels[level].elo,
              events: skip ? const [] : [for (final f in _formats) OnboardingMock.formats[f]!],
              handedness: skip ? null : _hand.name,
              areas: skip ? const [] : [for (final a in _areas) OnboardingMock.areas[a]!].take(OnboardingMock.maxAreas).toList(),
              timeSlots: skip
                  ? const []
                  : [
                      for (final t in slots)
                        if (_slots.contains(t.title)) t.code,
                    ],
            ),
          );
      await ref.read(authControllerProvider.notifier).markOnboarded(fullName: saved.fullName);
      if (!mounted) return;
      context.go('/onboarding/club');
    } catch (e) {
      final err = toApiException(e);
      if (!mounted) return;
      if (err.code == 'ALREADY_ONBOARDED') {
        await ref.read(authControllerProvider.notifier).markOnboarded();
        if (mounted) context.go('/home');
        return;
      }
      setState(() {
        if (err.details['field'] == 'full_name' || err.code == 'DISPLAY_NAME_NOT_ALLOWED') {
          _nameError = err.message;
        } else {
          _error = err.message;
        }
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final levels = ref.watch(skillLevelsProvider);
    final slots = ref.watch(timeSlotsProvider);
    final level = _level;
    final elo = level == null ? null : levels[level].elo;
    final needsName = _needsName;
    final sections = <Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const OnboardingSteps(step: 2),
          const SizedBox(height: 16),
          Text(context.l10n.profileSetupHeading, style: AppText.h1),
          const SizedBox(height: 6),
          Text(
            context.l10n.profileSetupIntro,
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
        ],
      ),
      if (needsName)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(
                  style: AppText.section,
                  children: [
                    TextSpan(text: context.l10n.profileSetupFullName),
                    const TextSpan(
                      text: '*',
                      style: TextStyle(color: AppColors.court600),
                    ),
                  ],
                ),
              ),
            ),
            TextField(
              key: const Key('onboarding_full_name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 50,
              autofillHints: const [AutofillHints.name],
              onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
              decoration: InputDecoration(hintText: context.l10n.profileSetupNameHint, counterText: '', errorText: _nameError),
            ),
          ],
        ),
      // Level
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // `.section-head` with the court-blue required asterisk.
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppText.section,
                      children: [
                        TextSpan(text: context.l10n.profileSetupLevelTitle),
                        const TextSpan(
                          text: '*',
                          style: TextStyle(color: AppColors.court600),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(context.l10n.profileSetupPickOne, style: AppText.micro.copyWith(letterSpacing: .84)),
              ],
            ),
          ),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var col = 0; col < 2; col++) ...[
                    if (col > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _LevelCard(
                        level: levels[row * 2 + col],
                        active: _level == row * 2 + col,
                        pop: _level == row * 2 + col ? _pop : 0,
                        onTap: () => setState(() {
                          _level = row * 2 + col;
                          _pop++;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          RallyCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const IconTile(icon: Symbols.bolt_rounded, bg: AppColors.gold100, fg: AppColors.goldText, filled: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.profileSetupStartElo, style: AppText.small),
                      // `flex items-baseline gap-2`: number + tier chip always on one line (scale down rather than wrap).
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            if (elo == null)
                              Text(
                                context.l10n.profileSetupPickLevel,
                                style: AppText.num(22, height: 28 / 22, color: AppColors.muted),
                              )
                            else ...[
                              TweenAnimationBuilder<double>(
                                tween: Tween(end: elo.toDouble()),
                                duration: 600.ms,
                                curve: Curves.easeOutQuart,
                                builder: (_, v, _) => Text(fmtElo(v), style: AppText.num(22, height: 28 / 22)),
                              ),
                              RallyChip(
                                key: ValueKey(elo),
                                label: tierOf(elo),
                                icon: Symbols.workspace_premium_rounded,
                                tone: _tierTone(elo),
                              ).animate().scaleXY(begin: .8, end: 1, duration: 400.ms, curve: AppMotion.spring),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text.rich(
                    TextSpan(
                      style: AppText.small.copyWith(fontSize: 11.5),
                      children: [
                        TextSpan(text: context.l10n.profileSetupEloAdjustPrefix),
                        TextSpan(text: context.l10n.profileSetupEloAdjustMatches, style: AppText.smallStrong.copyWith(fontSize: 11.5)),
                        TextSpan(text: context.l10n.profileSetupEloAdjustSuffix),
                      ],
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      // Formats
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: context.l10n.profileSetupFormats,
            trailing: Text(context.l10n.profileSetupMultiSelect, style: AppText.small),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final f in OnboardingMock.formats.keys) _SelectChip(label: f, selected: _formats.contains(f), onTap: () => _toggle(_formats, f))],
          ),
        ],
      ),
      // Hand
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: context.l10n.profileSetupHand,
            trailing: Text(context.l10n.profileSetupHandHint, style: AppText.small),
          ),
          _HandSegmented(value: _hand, onChanged: (h) => setState(() => _hand = h)),
        ],
      ),
      // Areas
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: context.l10n.profileSetupAreas,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.near_me_rounded, size: 14, color: AppColors.court600),
                const SizedBox(width: 2),
                Text('TP.HCM', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in OnboardingMock.areas.keys) _SelectChip(label: a, selected: _areas.contains(a), onTap: () => _toggle(_areas, a)),
              _SelectChip(
                label: context.l10n.profileSetupOtherArea,
                selected: false,
                outline: true,
                onTap: () => showRallyToast(context, context.l10n.commonComingSoon(context.l10n.profileSetupDistrictList), icon: Symbols.info_rounded),
              ),
            ],
          ),
        ],
      ),
      // Time slots
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: context.l10n.profileSetupSlots,
            trailing: Text(context.l10n.profileSetupSlotsHint, style: AppText.small),
          ),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Row(
              children: [
                for (var col = 0; col < 2; col++) ...[
                  if (col > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _SlotTile(
                      slot: slots[row * 2 + col],
                      selected: _slots.contains(slots[row * 2 + col].title),
                      onTap: () => _toggle(_slots, slots[row * 2 + col].title),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    ];

    return RallyPage(
      appBar: RallyAppBar(kicker: context.l10n.profileSetupKicker, title: context.l10n.profileSetupTitle, showBack: true),
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              label: context.l10n.commonSkip,
              variant: ButtonVariant.ghost,
              size: ButtonSize.lg,
              expand: true,
              onPressed: _saving ? null : () => _save(skip: true),
            ),
          ),
          Expanded(
            flex: 2,
            child: RallyButton(
              label: context.l10n.commonContinue,
              trailingIcon: Symbols.arrow_forward_rounded,
              size: ButtonSize.lg,
              expand: true,
              onPressed: _saving || _level == null ? null : () => _save(skip: false),
            ),
          ),
        ],
      ),
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              key: const Key('onboarding_error'),
              style: AppText.smallStrong.copyWith(color: AppColors.coral600),
            ),
          ),
        for (var i = 0; i < sections.length; i++)
          sections[i]
              .animate(delay: AppMotion.stagger * i)
              .fadeIn(duration: 500.ms, curve: AppMotion.easeOut)
              .slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  ChipTone _tierTone(int elo) => elo < 1100
      ? ChipTone.neutral
      : elo < 1300
      ? ChipTone.court
      : elo < 1500
      ? ChipTone.gold
      : ChipTone.limeSoft;
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level, required this.active, required this.onTap, this.pop = 0});
  final SkillLevel level;
  final bool active;
  final int pop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    final muted = active ? Colors.white.withValues(alpha: .7) : AppColors.muted;
    final card = Semantics(
      selected: active,
      button: true,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.easeOut,
        constraints: const BoxConstraints(minHeight: 124),
        decoration: BoxDecoration(
          color: active ? AppColors.ink900 : AppColors.surface,
          borderRadius: radius,
          boxShadow: active ? const [BoxShadow(color: Color(0xB30B1026), blurRadius: 36, spreadRadius: -16, offset: Offset(0, 18))] : AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  duration: AppMotion.base,
                  opacity: active ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(1, -1),
                        radius: 1.1,
                        colors: [AppColors.court600.withValues(alpha: .6), Colors.transparent],
                        stops: const [0, .65],
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedContainer(
                              duration: AppMotion.base,
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: active ? Colors.white.withValues(alpha: .1) : AppColors.ink100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(level.icon, size: 20, fill: active ? 1 : 0, color: active ? AppColors.lime400 : AppColors.muted),
                            ),
                            const Spacer(),
                            AnimatedPadding(
                              duration: AppMotion.base,
                              curve: AppMotion.spring,
                              padding: EdgeInsets.only(right: active ? 26 : 0),
                              child: Text(fmtElo(level.elo), style: AppText.num(13, color: active ? AppColors.lime400 : AppColors.muted)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(level.title, style: AppText.h3.copyWith(color: active ? Colors.white : AppColors.text)),
                            const SizedBox(height: 2),
                            Text(level.desc, style: AppText.small.copyWith(color: muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: AnimatedScale(
                  scale: active ? 1 : 0,
                  duration: 350.ms,
                  curve: AppMotion.spring,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(color: AppColors.lime400, shape: BoxShape.circle),
                    child: const Icon(Symbols.check_rounded, size: 15, weight: 800, color: AppColors.ink900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // `.level:active { scale(.97) }` + `.pop` (scale 1 → 1.18 → 1, 450ms spring) on the tapped card.
    return PressScale(
      scale: .97,
      onTap: onTap,
      child: Animate(
        key: ValueKey(pop),
        autoPlay: pop > 0,
        effects: [
          CustomEffect(
            duration: 450.ms,
            builder: (_, v, child) =>
                Transform.scale(scale: 1 + .18 * (v < .4 ? AppMotion.spring.transform(v / .4) : 1 - AppMotion.spring.transform((v - .4) / .6)), child: child),
          ),
        ],
        child: card,
      ),
    );
  }
}

/// `.chip-select.chip-lg` from the onboarding prototype: white outline → court-blue with check when selected.
class _SelectChip extends StatelessWidget {
  const _SelectChip({required this.label, required this.selected, required this.onTap, this.outline = false});
  final String label;
  final bool selected;
  final bool outline;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.easeOut,
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.court600 : (outline ? Colors.transparent : AppColors.surface),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: selected ? AppColors.court600 : AppColors.line, width: 1.5),
          boxShadow: selected
              ? [BoxShadow(color: AppColors.court600.withValues(alpha: .7), blurRadius: 14, spreadRadius: -6, offset: const Offset(0, 6))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (outline) ...[const Icon(Symbols.add_rounded, size: 16, color: AppColors.muted), const SizedBox(width: 4)],
            AnimatedSize(
              duration: AppMotion.fast,
              curve: AppMotion.spring,
              child: selected
                  ? const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Symbols.check_rounded, size: 16, color: Colors.white),
                    )
                  : const SizedBox.shrink(),
            ),
            Text(label, style: AppText.label.copyWith(color: selected ? Colors.white : (outline ? AppColors.muted : AppColors.ink700))),
          ],
        ),
      ),
    ),
  );
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, required this.selected, required this.onTap});
  final TimeSlot slot;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink900 : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.soft),
          boxShadow: const [BoxShadow(color: Color(0x0D0B1026), blurRadius: 2, offset: Offset(0, 1))],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: AppMotion.fast,
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: selected ? AppColors.lime400 : AppColors.ink100, shape: BoxShape.circle),
              child: Icon(slot.icon, size: 18, color: selected ? AppColors.ink900 : AppColors.muted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(slot.title, style: AppText.label.copyWith(color: selected ? Colors.white : AppColors.text)),
                  Text(
                    slot.sub,
                    style: AppText.num(11.5, weight: FontWeight.w500, color: selected ? AppColors.lime400 : AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// `.seg` with `!h-11` buttons (52px total) and leading icons, as in the prototype's "Tay thuận" control.
class _HandSegmented extends StatelessWidget {
  const _HandSegmented({required this.value, required this.onChanged});
  final _Hand value;
  final ValueChanged<_Hand> onChanged;
  static const _items = [(_Hand.right, Symbols.pan_tool_rounded), (_Hand.left, Symbols.front_hand_rounded)];
  static String _label(AppLocalizations l, _Hand h) => h == _Hand.right ? l.profileSetupHandRight : l.profileSetupHandLeft;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = (c.maxWidth - 8) / _items.length;
      final idx = _items.indexWhere((e) => e.$1 == value);
      return Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 450),
              curve: AppMotion.spring,
              left: idx * w,
              top: 0,
              bottom: 0,
              width: w,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
                ),
              ),
            ),
            Row(
              children: [
                for (final (k, icon) in _items)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: k == value,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(k),
                        child: TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: k == value ? AppColors.ink900 : AppColors.muted),
                          duration: const Duration(milliseconds: 250),
                          builder: (context, col, _) => Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 5,
                            children: [
                              Icon(icon, size: 18, color: col),
                              Text(_label(context.l10n, k), style: AppText.label.copyWith(color: col)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
