// Splash (J0 start) — mirrors prototype/pages/onboarding/splash.html.
// Dark stage (allowed by DESIGN-SYSTEM §2.3): perspective court floor, orbit, 3D shuttle (drag / double-tap),
// staggered wordmark, CTAs "Tạo tài khoản" → smash → /register and "Tôi đã có tài khoản" → /login;
// Google/Facebook → real /auth/social.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/data/login_methods.dart';
import '../../auth/data/social_sign_in.dart' show googleConfigured;
import '../../auth/presentation/widgets/google_web_button.dart';
import '../../auth/presentation/widgets/social_buttons.dart';
import '../../club/data/club_providers.dart' show clubLiveModeProvider;
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../../../l10n/l10n.dart';
import 'widgets/onboarding_widgets.dart';
import 'widgets/splash_backdrop.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  final _shuttle = Shuttle3DController();
  bool _leaving = false;

  @override
  void dispose() {
    _shuttle.dispose();
    super.dispose();
  }

  /// Smash the shuttle, then open [path] (`/register` or `/login`).
  void _go(String path) {
    if (_leaving) return;
    _leaving = true;
    final reduced = MediaQuery.disableAnimationsOf(context);
    _shuttle.smash();
    Future.delayed(Duration(milliseconds: reduced ? 0 : 650), () {
      if (!mounted) return;
      _leaving = false;
      context.push(path);
    });
  }

  Future<void> _social(Future<AuthResult?> Function(AuthController c) action) => runSocialSignIn(context, ref, action);

  Widget _fadeUp(Widget child, int delayMs) => child
      .animate(delay: delayMs.ms)
      .fadeIn(duration: 800.ms, curve: AppMotion.easeOut)
      .slideY(begin: .25, end: 0, duration: 800.ms, curve: AppMotion.easeOut);

  @override
  Widget build(BuildContext context) {
    // Signed in (the splash stays reachable): my own Elo, no sample "tonight" session. Signed out: the CANON pills.
    final live = ref.watch(clubLiveModeProvider) == true;
    final elo = live ? ref.watch(myProfileProvider).value?.rating?.elo : ref.watch(meProvider).elo;
    final methods = ref.watch(loginMethodsProvider);
    final session = live ? null : ref.watch(tonightSessionProvider);
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.ink950,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: SplashBackdrop()),
            Column(
              children: [
                // Top bar (below the Dynamic Island / status bar)
                Padding(
                  padding: EdgeInsets.fromLTRB(20, pad.top + 20, 12, 0), // 'Bỏ qua' text ends 20px from the edge
                  child: _fadeUp(
                    Row(
                      children: [
                        const GlassBrandMark(),
                        const Spacer(),
                        TextButton(
                          onPressed: () => context.go('/home'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                            minimumSize: const Size(44, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(context.l10n.commonSkip, style: AppText.label.copyWith(color: Colors.white.withValues(alpha: .7))),
                        ),
                      ],
                    ),
                    100,
                  ),
                ),
                // Shuttle stage
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Shuttle3D(variant: ShuttleVariant.hero, interactive: true, controller: _shuttle),
                      ),
                      if (elo != null)
                        Positioned(
                          left: 16,
                          top: 0,
                          bottom: 0,
                          child: Align(
                            alignment: const Alignment(0, -.64),
                            child: _StatPill(
                              key: const Key('splash_elo'),
                              delayMs: 1200,
                              icon: const Icon(Symbols.bolt_rounded, fill: 1, color: AppColors.lime400, size: 22),
                              title: Text(fmtElo(elo), style: AppText.num(15, color: Colors.white, height: 1.1)),
                              subtitle: context.l10n.splashYourElo,
                            ),
                          ),
                        ),
                      if (session != null)
                        Positioned(
                        right: 16,
                        top: 0,
                        bottom: 0,
                        child: Align(
                          alignment: const Alignment(0, -.08),
                          child: _StatPill(
                            key: const Key('splash_tonight'),
                            delayMs: 1450,
                            icon: const LiveDot(size: 7),
                            title: Text(
                              context.l10n.splashCheckedIn(session.registered.length, session.capacity),
                              style: AppText.smallStrong.copyWith(color: Colors.white),
                            ),
                            subtitle: context.l10n.splashTonightAt(fmtTime(session.start)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 12,
                        child: IgnorePointer(
                          child: _fadeUp(
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Symbols.swipe_rounded, size: 16, color: Colors.white.withValues(alpha: .4)),
                                const SizedBox(width: 4),
                                Text(context.l10n.splashDragHint, style: AppText.small.copyWith(fontSize: 11, color: Colors.white.withValues(alpha: .4))),
                              ],
                            ),
                            2000,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Wordmark + CTAs (above the home indicator)
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, pad.bottom + 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Wordmark(),
                      const SizedBox(height: 12),
                      _fadeUp(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(
                            context.l10n.splashTagline,
                            style: AppText.body.copyWith(fontSize: 15, height: 22 / 15, color: Colors.white.withValues(alpha: .7)),
                          ),
                        ),
                        1000,
                      ),
                      const SizedBox(height: 24),
                      _fadeUp(
                        Column(
                          children: [
                            RallyButton(
                              key: const Key('splash_register'),
                              label: context.l10n.splashCreateAccount,
                              icon: Symbols.person_add_rounded,
                              trailingIcon: Symbols.arrow_forward_rounded,
                              variant: ButtonVariant.lime,
                              size: ButtonSize.lg,
                              expand: true,
                              onPressed: () => _go('/register'),
                            ),
                            const SizedBox(height: 10),
                            RallyButton(
                              key: const Key('splash_login'),
                              label: context.l10n.splashHaveAccount,
                              icon: Symbols.login_rounded,
                              variant: ButtonVariant.glass,
                              size: ButtonSize.md,
                              expand: true,
                              onPressed: () => _go('/login'),
                            ),
                            if (methods.anySocial) ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(child: Divider(color: Colors.white.withValues(alpha: .14), height: 1)),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Text(
                                      context.l10n.splashOrContinue,
                                      style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .5)),
                                    ),
                                  ),
                                  Expanded(child: Divider(color: Colors.white.withValues(alpha: .14), height: 1)),
                                ],
                              ),
                              const SizedBox(height: 12),
                            ],
                            Row(
                              children: [
                                if (methods.google)
                                  Expanded(
                                    // Web: Google's own rendered button (no programmatic dialog there).
                                    child: kIsWeb && googleConfigured
                                        ? GoogleWebButton(dark: true, onIdToken: (t) => _social((c) => c.signInWithGoogleIdToken(t)))
                                        : SocialLoginButton(
                                            provider: SocialProvider.google,
                                            glass: true,
                                            label: 'Google',
                                            onPressed: () => _social((c) => c.signInWithGoogle()),
                                          ),
                                  ),
                                if (methods.google && methods.facebook) const SizedBox(width: 10),
                                if (methods.facebook)
                                  Expanded(
                                    child: SocialLoginButton(
                                      provider: SocialProvider.facebook,
                                      glass: true,
                                      label: 'Facebook',
                                      onPressed: () => _social((c) => c.signInWithFacebook()),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        1250,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({super.key, required this.icon, required this.title, required this.subtitle, required this.delayMs});
  final Widget icon;
  final Widget title;
  final String subtitle;
  final int delayMs;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child:
        GlassPill(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      title,
                      Text(subtitle, style: AppText.small.copyWith(fontSize: 10, color: Colors.white.withValues(alpha: .6))),
                    ],
                  ),
                ],
              ),
            )
            // @keyframes float (6s ease-in-out): translateY(-8px) rotate(2deg) at 50%, starts after the fade-up.
            .animate(delay: (delayMs + 800).ms, onPlay: (c) => c.repeat())
            .custom(
              duration: 6.seconds,
              builder: (_, v, child) {
                final k = Curves.easeInOut.transform(v < .5 ? v * 2 : 2 - v * 2);
                return Transform.translate(
                  offset: Offset(0, -8 * k),
                  child: Transform.rotate(angle: 2 * k * math.pi / 180, child: child),
                );
              },
            )
            .animate(delay: delayMs.ms)
            .fadeIn(duration: 800.ms, curve: AppMotion.easeOut)
            .slideY(begin: .4, end: 0, duration: 800.ms, curve: AppMotion.easeOut),
  );
}

/// "SmashClub" letters flipping up one by one; "Club" in lime.
class _Wordmark extends StatelessWidget {
  const _Wordmark();
  static const _word = 'SmashClub';
  @override
  Widget build(BuildContext context) {
    final style = AppText.display.copyWith(fontSize: 52, height: 1, letterSpacing: -.05 * 52, color: Colors.white);
    return Semantics(
      label: 'SmashClub',
      header: true,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _word.length; i++)
                Text(_word[i], style: i >= 5 ? style.copyWith(color: AppColors.lime400) : style)
                    .animate(delay: (350 + i * 60).ms)
                    .fadeIn(duration: 500.ms)
                    .slideY(begin: .75, end: 0, duration: 800.ms, curve: AppMotion.spring)
                    .flipV(begin: -.25, end: 0, duration: 800.ms, curve: AppMotion.spring, alignment: Alignment.bottomCenter),
            ],
          ),
        ),
      ),
    );
  }
}
