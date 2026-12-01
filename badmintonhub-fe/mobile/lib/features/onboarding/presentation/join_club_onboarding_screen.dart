// Join a club (J0 step 3/3) — mirrors prototype/pages/onboarding/join-club.html.
// Hero card: 6-char invite code (auto-opens /c/<code>) + open scanner; suggested clubs; create club;
// "Hoàn tất" → POST /me/onboarding:complete {club_choice} (funnel only, never blocks) → confetti → /home.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../invite/presentation/widgets/invite_code_field.dart';
import '../../../l10n/l10n.dart';
import '../data/onboarding_api.dart';
import '../data/onboarding_mock.dart';
import 'widgets/onboarding_widgets.dart';

class JoinClubOnboardingScreen extends ConsumerStatefulWidget {
  const JoinClubOnboardingScreen({super.key});

  @override
  ConsumerState<JoinClubOnboardingScreen> createState() => _JoinClubOnboardingScreenState();
}

class _JoinClubOnboardingScreenState extends ConsumerState<JoinClubOnboardingScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  int _shake = 0;
  bool _opening = false;

  /// What the user tried last on this step (`code|suggestion|create|skip`), sent for the funnel.
  String _choice = 'skip';

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() {});
    if (v.length == 6) Future.delayed(380.ms, _open);
  }

  void _rejected() {
    HapticFeedback.heavyImpact();
    setState(() => _shake++);
    showRallyToast(context, context.l10n.joinClubOnboardingInvalidCode, icon: Symbols.error_rounded);
  }

  void _open() {
    if (!mounted || _opening || _code.text.length != 6) return;
    _opening = true;
    _choice = 'code';
    _focus.unfocus();
    context.push('/c/${_code.text}').whenComplete(() => _opening = false);
  }

  void _finish(String msg, IconData icon, int delayMs, {bool skip = false}) {
    ref.read(onboardingRepositoryProvider).complete(skip ? 'skip' : _choice).ignore();
    showConfetti(context);
    showRallyToast(context, msg, icon: icon);
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) {
    final clubs = ref.watch(suggestedClubsProvider);
    final full = _code.text.length == 6;
    final sections = <Widget>[
      // Progress
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const OnboardingSteps(step: 3),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(context.l10n.joinClubOnboardingLastStep, style: AppText.smallStrong.copyWith(fontSize: 11, color: AppColors.court600)),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 67, end: 100),
                duration: 900.ms,
                curve: Curves.easeOutQuart,
                builder: (_, v, _) => Text('${v.round()}%', style: AppText.num(11, color: AppColors.muted)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(context.l10n.joinClubOnboardingHeading, style: AppText.h1),
          const SizedBox(height: 6),
          Text(
            context.l10n.joinClubOnboardingIntro,
            style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
          ),
        ],
      ),
      // Invite code / QR (the one dark hero of this screen)
      RallyHeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Symbols.qr_code_scanner_rounded, color: AppColors.lime400),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(context.l10n.joinClubOnboardingScanTitle, style: AppText.h3.copyWith(color: Colors.white)),
                          const RallyChip(label: 'NHANH', tone: ChipTone.lime),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(context.l10n.joinClubOnboardingScanBody, style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Animate(
              key: ValueKey(_shake),
              autoPlay: _shake > 0,
              effects: [ShakeEffect(hz: 10, offset: const Offset(4, 0), rotation: 0, duration: 500.ms)],
              child: InviteCodeField(
                controller: _code,
                focusNode: _focus,
                limeText: true,
                cellHeight: 50,
                placeholder: '•',
                onChanged: _onChanged,
                onRejected: _rejected,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Symbols.info_rounded, size: 14, color: Colors.white.withValues(alpha: .5)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .5)),
                      children: [
                        TextSpan(text: context.l10n.joinClubOnboardingExamplePrefix),
                        TextSpan(
                          text: 'Q7SMSH',
                          style: AppText.num(11.5, color: Colors.white.withValues(alpha: .8)),
                        ),
                        TextSpan(text: context.l10n.joinClubOnboardingExampleSuffix),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: RallyButton(
                    label: context.l10n.joinClubOnboardingOpenCamera,
                    icon: Symbols.photo_camera_rounded,
                    variant: ButtonVariant.lime,
                    expand: true,
                    onPressed: () => context.push('/scan'),
                  ),
                ),
                const SizedBox(width: 8),
                Animate(
                  key: ValueKey(full),
                  autoPlay: full,
                  effects: [ScaleEffect(begin: const Offset(.9, .9), end: const Offset(1, 1), duration: 400.ms, curve: AppMotion.spring)],
                  child: RallyButton(label: context.l10n.commonConfirm, variant: ButtonVariant.glass, onPressed: full ? _open : null),
                ),
              ],
            ),
          ],
        ),
      ),
      // Suggestions
      RallyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const IconTile(icon: Symbols.near_me_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.joinClubOnboardingSuggested, style: AppText.section.copyWith(fontSize: 15)),
                        Text(context.l10n.joinClubOnboardingSuggestedSub, style: AppText.small.copyWith(fontSize: 11.5)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      _choice = 'suggestion';
                      context.push('/discover/clubs');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(context.l10n.commonAll, style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
                    ),
                  ),
                ],
              ),
            ),
            if (clubs.isEmpty)
              RallyCard(
                key: const Key('join_club_discover'),
                tone: CardTone.flat,
                color: AppColors.paper,
                padding: const EdgeInsets.all(10),
                onTap: () {
                  _choice = 'suggestion';
                  context.push('/discover/clubs');
                },
                child: Row(
                  children: [
                    const IconTile(icon: Symbols.travel_explore_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.joinClubOnboardingDiscover, style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
                          Text(context.l10n.joinClubOnboardingDiscoverSub, style: AppText.small),
                        ],
                      ),
                    ),
                    const Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.muted),
                  ],
                ),
              ),
            for (var i = 0; i < clubs.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _ClubRow(
                club: clubs[i],
                onTap: () {
                  _choice = 'suggestion';
                  context.push(clubs[i].route);
                },
              ),
            ],
          ],
        ),
      ),
      // Create club
      RallyCard(
        onTap: () {
          _choice = 'create';
          context.push('/new/club');
        },
        child: Row(
          children: [
            const IconTile(icon: Symbols.group_add_rounded, bg: AppColors.lime100, fg: AppColors.limeText, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.joinClubOnboardingCreateTitle, style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
                  Text(context.l10n.joinClubOnboardingCreateBody, style: AppText.small),
                ],
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
              child: const Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.muted),
            ),
          ],
        ),
      ),
    ];

    return RallyPage(
      appBar: RallyAppBar(kicker: context.l10n.joinClubOnboardingKicker, title: context.l10n.joinClubOnboardingTitle, showBack: true),
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RallyButton(
                  label: context.l10n.joinClubOnboardingFinish,
                  trailingIcon: Symbols.arrow_forward_rounded,
                  size: ButtonSize.lg,
                  expand: true,
                  onPressed: () => _finish(context.l10n.joinClubOnboardingFinishToast, Symbols.celebration_rounded, 1500),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => _finish(context.l10n.joinClubOnboardingLaterToast, Symbols.schedule_rounded, 1100, skip: true),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted, minimumSize: const Size(44, 36)),
                  child: Text(
                    context.l10n.joinClubOnboardingLater,
                    style: AppText.label.copyWith(color: AppColors.muted, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i]
              .animate(delay: AppMotion.stagger * i)
              .fadeIn(duration: 500.ms, curve: AppMotion.easeOut)
              .slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _ClubRow extends StatelessWidget {
  const _ClubRow({required this.club, required this.onTap});
  final SuggestedClub club;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.paper,
    borderRadius: BorderRadius.circular(AppRadius.soft),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.soft),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: club.color, borderRadius: BorderRadius.circular(14)),
              child: Text(
                club.monogram,
                style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(club.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(fontSize: 13.5)),
                      ),
                      if (club.verified) ...[const SizedBox(width: 4), const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: AppColors.court600)],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          club.schedule.isEmpty ? '${club.members} TV' : '${club.members} TV · ${club.schedule}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.small.copyWith(fontSize: 11.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (club.open)
                        Container(
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                          child: Text(context.l10n.joinClubOnboardingOpenBadge, style: AppText.smallStrong.copyWith(fontSize: 10, color: AppColors.limeText)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RallyButton(label: 'Xem', size: ButtonSize.sm, onPressed: onTap),
          ],
        ),
      ),
    ),
  );
}
