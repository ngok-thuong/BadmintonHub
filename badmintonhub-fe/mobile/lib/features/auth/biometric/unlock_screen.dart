// Lock screen (F01 UC-01-09, route /unlock): a stored session whose user turned on biometric unlock.
// Dark top half like the login screen (DESIGN-SYSTEM §2.3), light sheet below. Prompts once on open; the
// stored tokens are never used without a successful unlock. Email OTP / other methods are always offered.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../onboarding/presentation/widgets/splash_backdrop.dart' show EllipseGlowPainter;
import '../data/auth_providers.dart';
import '../presentation/widgets/auth_error_banner.dart';
import 'biometric_auth_service.dart';
import 'biometric_capability.dart';
import 'biometric_providers.dart';
import 'biometric_ui.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});
  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  BiometricStatus? _status;
  bool _busy = false;
  bool _blocked = false; // lockout: only Email OTP from here
  String? _message;

  @override
  void initState() {
    super.initState();
    // Session restore may still be running when the screen opens: prompt once it reports `locked`.
    _sub = ref.listenManual(authControllerProvider, (_, next) {
      if (next.status == AuthStatus.locked && !_started) _start();
    }, fireImmediately: true);
  }

  ProviderSubscription<AuthState>? _sub;
  bool _started = false;

  @override
  void dispose() {
    _sub?.close();
    super.dispose();
  }

  Future<void> _start() async {
    _started = true;
    final st = await ref.read(biometricServiceProvider).status().catchError((_) => BiometricStatus.unsupported);
    if (!mounted) return;
    setState(() => _status = st);
    if (st.available) await _unlock(); // auto-prompt once
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final r = await ref.read(authControllerProvider.notifier).unlockWithBiometric(unlockTexts(context));
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r.outcome) {
      case UnlockOutcome.success:
        HapticFeedback.lightImpact();
        context.go(AuthController.landingFor(r.auth!));
      case UnlockOutcome.expired:
        showRallyToast(context, context.l10n.bioSessionExpired, icon: Symbols.lock_clock_rounded);
        context.go('/login');
      case UnlockOutcome.temporaryLockout || UnlockOutcome.permanentLockout:
        setState(() {
          _blocked = true;
          _message = unlockMessage(context, r.outcome);
        });
      case UnlockOutcome.unavailable:
        setState(() {
          _status = const BiometricStatus(BiometricAvailability.notEnrolled);
          _message = unlockMessage(context, r.outcome);
        });
      default:
        setState(() => _message = unlockMessage(context, r.outcome));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final user = ref.watch(authControllerProvider).user;
    final name = user?.displayName ?? '';
    final st = _status;
    final canBio = st != null && st.available && !_blocked;
    final label = st == null ? '' : biometricLabel(context, st.kind);
    final mq = MediaQuery.of(context);
    final heroH = (mq.size.height * .44).clamp(300.0, 460.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: SingleChildScrollView(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: heroH,
                child: _Hero(initials: _initials(name), kind: st?.kind, active: canBio, busy: _busy, onTap: canBio ? _unlock : null),
              ),
              Padding(
                padding: EdgeInsets.only(top: heroH - 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: mq.size.height - heroH + 28),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(20, 26, 20, mq.padding.bottom + 24),
                    decoration: const BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.bioLockKicker, style: AppText.micro.copyWith(letterSpacing: .84)),
                        const SizedBox(height: 4),
                        Text(l.bioLockTitle, style: AppText.h1.copyWith(fontSize: 23, height: 28 / 23)),
                        const SizedBox(height: 6),
                        Text(
                          st == null || st.available ? l.bioLockBody(name, label) : l.bioLockBodyNoBio(name),
                          style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
                        ),
                        if (_message != null) ...[const SizedBox(height: 14), AuthErrorBanner(_message!)],
                        const SizedBox(height: 20),
                        if (canBio) ...[
                          RallyButton(
                            key: const Key('unlock_biometric'),
                            label: l.bioUnlockWith(label),
                            icon: biometricIcon(st.kind),
                            size: ButtonSize.lg,
                            expand: true,
                            loading: _busy,
                            onPressed: _busy ? null : _unlock,
                          ),
                          const SizedBox(height: 10),
                        ],
                        RallyButton(
                          key: const Key('unlock_email_otp'),
                          label: l.bioUseEmailOtp,
                          icon: Symbols.mail_rounded,
                          size: ButtonSize.lg,
                          expand: true,
                          variant: canBio ? ButtonVariant.ghost : ButtonVariant.primary,
                          onPressed: _busy ? null : () => context.push('/login'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final s = parts.length == 1 ? parts.first.substring(0, 1) : '${parts.first[0]}${parts.last[0]}';
    return s.toUpperCase();
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.initials, required this.kind, required this.active, required this.busy, this.onTap});
  final String initials;
  final BiometricKind? kind;
  final bool active;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(decoration: BoxDecoration(color: AppColors.ink950)),
          CustomPaint(
            painter: EllipseGlowPainter(center: const Offset(.2, 0), radii: const Size(360, 260), color: AppColors.court600.withValues(alpha: .55)),
          ),
          CustomPaint(
            painter: EllipseGlowPainter(center: const Offset(1, .45), radii: const Size(300, 220), color: AppColors.lime400.withValues(alpha: .16)),
          ),
          Padding(
            padding: EdgeInsets.only(top: top + 24, bottom: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    initials,
                    style: AppText.num(22, color: AppColors.lime400, weight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  button: onTap != null,
                  label: kind == null ? null : biometricLabel(context, kind!),
                  child: GestureDetector(
                    onTap: onTap,
                    child: AnimatedOpacity(
                      duration: AppMotion.fast,
                      opacity: active ? 1 : .35,
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .08),
                          border: Border.all(color: AppColors.lime400.withValues(alpha: busy ? 1 : .5), width: 2),
                        ),
                        child: Icon(kind == null ? Symbols.lock_rounded : biometricIcon(kind!), size: 48, color: AppColors.lime400),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
