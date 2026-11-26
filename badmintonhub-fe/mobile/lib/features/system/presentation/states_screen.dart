// State templates — mirrors prototype/pages/system/states.html.
// Offline · 404 · 500 · empty, plus a skeleton → content demo with "Tải lại".
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../matches/presentation/widgets/score_shortcut_action.dart' show openScoreShortcut;
import '../data/offline_mock.dart';
import 'widgets/offline_widgets.dart';
import 'package:badminton_hub/l10n/l10n.dart';

class StatesScreen extends ConsumerWidget {
  const StatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingChangesProvider).length;
    final session = ref.watch(tonightSessionProvider);
    final sections = <Widget>[
      Text(context.l10n.statesIntro, style: AppText.small),
      // Offline
      _StateCard(
        strip: const _OfflineStrip(),
        disc: const HaloDisc(
          bg: AppColors.coral100,
          fg: AppColors.coral600,
          child: SizedBox(width: 40, height: 40, child: CustomPaint(painter: StateGlyphPainter(StateGlyph.offline, color: AppColors.coral600))),
        ),
        chip: RallyChip(label: context.l10n.offlineChipDisconnected, tone: ChipTone.coral),
        title: context.l10n.offlineHeadingOffline,
        desc: context.l10n.statesOfflineDesc,
        extra: Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const LiveDot(color: AppColors.gold600, size: 5),
            Text('$pending', style: AppText.num(11.5, color: AppColors.goldText)),
            Text(context.l10n.offlinePendingSuffix, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.goldText)),
          ]),
        ),
        actions: [
          RallyButton(label: context.l10n.commonRetry, icon: Symbols.refresh_rounded, size: ButtonSize.sm, expand: true, onPressed: () => context.push('/offline')),
          RallyButton(label: context.l10n.statesScoreOffline, icon: Symbols.scoreboard_rounded, size: ButtonSize.sm, variant: ButtonVariant.ghost, expand: true, onPressed: () => openScoreShortcut(context, ref)),
        ],
      ),
      // 404
      _StateCard(
        disc: const HaloDisc(bg: AppColors.court100, fg: AppColors.court600, child: SizedBox(width: 42, height: 42, child: CustomPaint(painter: StateGlyphPainter(StateGlyph.notFound, color: AppColors.court600)))),
        chip: _NumChip(label: context.l10n.statesNotFoundChip, bg: AppColors.court100, fg: AppColors.court700),
        title: context.l10n.statesNotFoundTitle,
        desc: context.l10n.statesNotFoundDesc,
        actions: [RallyButton(label: context.l10n.offlineGoHome, icon: Symbols.home_rounded, size: ButtonSize.sm, expand: true, onPressed: () => context.go('/home'))],
      ),
      // 500
      _StateCard(
        disc: const HaloDisc(bg: AppColors.coral100, fg: AppColors.coral600, child: SizedBox(width: 40, height: 40, child: CustomPaint(painter: StateGlyphPainter(StateGlyph.server, color: AppColors.coral600)))),
        chip: _NumChip(label: context.l10n.statesServerChip, bg: AppColors.coral100, fg: AppColors.coral600),
        title: context.l10n.offlineErrorTitle,
        desc: context.l10n.statesServerDesc,
        extra: CopyCodeButton(code: OfflineMock.errorCode, prefix: context.l10n.offlineErrorCode),
        actions: [
          RallyButton(
            label: context.l10n.commonRetry,
            icon: Symbols.refresh_rounded,
            size: ButtonSize.sm,
            expand: true,
            onPressed: () => showRallyToast(context, context.l10n.offlineServerBusyToast, icon: Symbols.hourglass_top_rounded),
          ),
          RallyButton(
            label: context.l10n.offlineReportError,
            icon: Symbols.flag_rounded,
            size: ButtonSize.sm,
            variant: ButtonVariant.ghost,
            expand: true,
            onPressed: () => showRallyToast(context, context.l10n.statesReportedToast(OfflineMock.errorCode), icon: Symbols.flag_rounded),
          ),
        ],
      ),
      // Empty
      _StateCard(
        disc: const HaloDisc(bg: AppColors.lime100, fg: AppColors.limeText, child: SizedBox(width: 42, height: 42, child: CustomPaint(painter: StateGlyphPainter(StateGlyph.empty, color: AppColors.limeText)))),
        chip: RallyChip(label: context.l10n.statesEmptyChip, tone: ChipTone.limeSoft),
        title: context.l10n.statesEmptyTitle,
        desc: context.l10n.statesEmptyDesc,
        actions: [
          RallyButton(label: context.l10n.statesCreateSession, icon: Symbols.add_rounded, size: ButtonSize.sm, variant: ButtonVariant.lime, expand: true, onPressed: () => context.push('/new/session')),
          RallyButton(label: context.l10n.statesFindOpenGames, icon: Symbols.search_rounded, size: ButtonSize.sm, variant: ButtonVariant.ghost, expand: true, onPressed: () => context.go('/explore')),
        ],
      ),
      _SkeletonDemo(session: session),
    ];
    return RallyPage(
      appBar: RallyAppBar(kicker: context.l10n.statesKicker, title: context.l10n.statesTitle, showBack: true),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _OfflineStrip extends StatelessWidget {
  const _OfflineStrip();
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        color: AppColors.coral100,
        child: Row(children: [
          const LiveDot(color: AppColors.coral600, size: 6),
          const SizedBox(width: 4),
          Expanded(
            child: Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11.5, color: AppColors.coral600), children: [
              TextSpan(text: context.l10n.offlineBannerOffline, style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: context.l10n.statesOfflineStripData, style: TextStyle(color: AppColors.coral600.withValues(alpha: .8))),
            ])),
          ),
          const Icon(Symbols.wifi_off_rounded, size: 14, color: AppColors.coral600),
        ]),
      );
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.disc, required this.chip, required this.title, required this.desc, required this.actions, this.strip, this.extra});
  final Widget disc;
  final Widget chip;
  final String title;
  final String desc;
  final List<Widget> actions;
  final Widget? strip;
  final Widget? extra;
  @override
  Widget build(BuildContext context) => RallyCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Column(children: [
            ?strip,
            Padding(
              padding: EdgeInsets.fromLTRB(16, strip == null ? 16 : 14, 16, 16),
              child: Column(children: [
                disc,
                const SizedBox(height: 6),
                chip,
                const SizedBox(height: 6),
                Text(title, style: AppText.h3.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 290),
                  child: Text(desc, style: AppText.small.copyWith(fontSize: 12.5, height: 18 / 12.5), textAlign: TextAlign.center),
                ),
                if (extra != null) ...[const SizedBox(height: 12), extra!],
                const SizedBox(height: 16),
                Row(children: [
                  for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: actions[i])],
                ]),
              ]),
            ),
          ]),
        ),
      );
}

class _SkeletonDemo extends StatefulWidget {
  const _SkeletonDemo({required this.session});
  final SessionSummary session;
  @override
  State<_SkeletonDemo> createState() => _SkeletonDemoState();
}

class _SkeletonDemoState extends State<_SkeletonDemo> {
  bool _loaded = false;
  Timer? _t;

  // Like the prototype: the skeleton stays until "Tải lại" is pressed, then real content swaps in after 2.6s.
  void _cycle() {
    _t?.cancel();
    setState(() => _loaded = false);
    _t = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RallyCard(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              const LiveDot(color: AppColors.court600, size: 6),
              const SizedBox(width: 4),
              Expanded(child: Text(context.l10n.statesSkeletonHeader, style: AppText.label.copyWith(fontWeight: FontWeight.w800, letterSpacing: .65))),
              RallyButton(label: context.l10n.statesReload, icon: Symbols.replay_rounded, size: ButtonSize.sm, variant: ButtonVariant.ghost, onPressed: _cycle),
            ]),
          ),
          AnimatedSwitcher(
            duration: 420.ms,
            switchInCurve: AppMotion.easeOut,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(a), child: child),
            ),
            child: _loaded ? _Loaded(key: const ValueKey('loaded'), session: widget.session) : const _Skeleton(key: ValueKey('skel')),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
              TextSpan(text: context.l10n.statesSkeletonHintPrefix),
              TextSpan(text: '.skeleton', style: AppText.num(11, weight: FontWeight.w500)),
              TextSpan(text: context.l10n.statesSkeletonHintSuffix),
            ]),
            textAlign: TextAlign.center,
          ),
        ]),
      );
}

BoxDecoration get _flat => BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.line));

class _Skeleton extends StatelessWidget {
  const _Skeleton({super.key});
  @override
  Widget build(BuildContext context) {
    Widget mini(double a, double b) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Skeleton(width: 32, height: 32),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: a, height: 12), const SizedBox(height: 4), Skeleton(width: b, height: 12)]),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _flat,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [Skeleton(width: 48, height: 20), SizedBox(width: 8), Skeleton(width: 96, height: 20), Spacer(), Skeleton(width: 64, height: 20, radius: 99)]),
        const SizedBox(height: 12),
        const FractionallySizedBox(widthFactor: .75, child: Skeleton(height: 20)),
        const SizedBox(height: 6),
        const FractionallySizedBox(widthFactor: .5, child: Skeleton(height: 14)),
        const SizedBox(height: 12),
        Row(children: [mini(48, 64), const SizedBox(width: 8), mini(40, 56)]),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < 4; i++)
            Transform.translate(
              offset: Offset(-8.0 * i, 0),
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: const Skeleton(width: 28, height: 28, radius: 99),
              ),
            ),
          const Spacer(),
          const Skeleton(width: 96, height: 32),
        ]),
      ]),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({super.key, required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    Widget mini(IconData icon, Color bg, Color fg, String k, Widget v) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              IconTile(icon: icon, bg: bg, fg: fg, size: 32),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k, style: AppText.small.copyWith(fontSize: 11, height: 1.1)),
                  v,
                ]),
              ),
            ]),
          ),
        );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: () => context.push('/sessions/${session.id}'),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: _flat,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              RallyChip(label: context.l10n.statesToday, tone: ChipTone.court),
              const SizedBox(width: 8),
              Expanded(child: Text(fmtTimeRange(session.start, session.end), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted))),
              RallyChip(label: context.l10n.statesSlotsLeft(session.capacity - n), tone: ChipTone.limeSoft),
            ]),
            const SizedBox(height: 8),
            Text(session.title, style: AppText.h3),
            Text(Canon.smashers.name, style: AppText.small),
            const SizedBox(height: 10),
            Row(children: [
              mini(Symbols.location_on_rounded, AppColors.court100, AppColors.court600, context.l10n.statesCourt, Text('Tân Phong 3 & 4', style: AppText.smallStrong, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              mini(Symbols.payments_rounded, AppColors.gold100, AppColors.goldText, context.l10n.statesPerPerson, Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(12))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              const AvatarStack(avatars: [
                RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
              ]),
              const Spacer(),
              Text(context.l10n.statesRegistered(n, session.capacity), style: AppText.num(12)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// `.chip.num` — chip set in Space Grotesk (error-code chips).
class _NumChip extends StatelessWidget {
  const _NumChip({required this.label, required this.bg, required this.fg});
  final String label;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label, style: AppText.num(11.5, color: fg).copyWith(letterSpacing: 0)),
      );
}
