// QR scanner — mirrors prototype/pages/invite/scan.html (dark, full screen; allowed by DESIGN-SYSTEM §2.3).
// No camera package yet: simulated camera backdrop + "Camera sẽ có ở bản app thật". Simulated scans,
// 6-char manual code (32-char alphabet). 8QXK2M → /s/8QXK2M; Q7SMSH / PMH6AM / TDCLUB → /c/<code>.
// Scans accept only https://smashclub.app/s|c/<code> (BR-10-19); manual codes are checked with GET /invites/{code}
// (CANON demo codes resolve locally when signed out).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/ui/ui.dart';
import '../../sessions/data/api_error.dart';
import '../../sessions/data/session_api.dart' show signedInProvider;
import '../data/invite_api.dart';
import '../data/invite_mock.dart';
import 'widgets/invite_code_field.dart';
import 'widgets/scan_viewfinder.dart';
import 'package:badminton_hub/l10n/l10n.dart';

enum _Status { opening, simulated, detecting, locked }

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  final _timers = <Timer>[];
  _Status _status = _Status.opening;
  CodeFieldState _codeState = CodeFieldState.idle;
  String? _msg; // null → l10n.scanCodeHint
  Color? _msgColor;
  InviteTarget? _locked;
  String? _simLink;
  int _simKey = 0;
  int _shake = 0;
  bool _torch = false;
  bool _frameErr = false;

  @override
  void initState() {
    super.initState();
    _later(900, () => setState(() => _status = _Status.simulated));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _later(int ms, VoidCallback fn) => _timers.add(Timer(Duration(milliseconds: ms), () {
        if (mounted) fn();
      }));

  void _close() => context.canPop() ? context.pop() : context.go('/home');

  /// Signed in: never resolve a scan to the CANON demo targets, and hide the demo scan buttons (their codes only
  /// exist in the prototype). The manual code field and real scans keep working.
  bool get _signedIn => ref.read(signedInProvider);

  // ── Scan results ──
  void _handle(String text) {
    final link = parseInviteLink(text);
    final InviteTarget? target = link == null
        ? null
        : ((_signedIn ? null : InviteMock.targets[link.code]) ??
            InviteTarget(
              code: link.code,
              kind: link.kind,
              name: link.kind == InviteKind.session ? context.l10n.scanGenericSession : context.l10n.scanGenericClub,
              sub: context.l10n.scanGenericSub(link.code),
            ));
    if (target == null) {
      showRallyToast(context, context.l10n.scanNotSmashClub, icon: Symbols.qr_code_2_rounded);
      HapticFeedback.heavyImpact();
      setState(() => _frameErr = true);
      _later(700, () => setState(() => _frameErr = false));
      return;
    }
    _lock(target);
  }

  void _lock(InviteTarget t) {
    if (_locked != null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _locked = t;
      _status = _Status.locked;
    });
    _later(1500, () => context.pushReplacement(t.path));
  }

  void _simulate(bool session) {
    if (_locked != null) return;
    final link = session ? InviteMock.sessionLink : InviteMock.clubLink;
    setState(() {
      _simLink = link;
      _simKey++;
      _status = _Status.detecting;
    });
    _later(850, () => _handle(link));
  }

  // ── Manual code ──
  void _onCode(String v) {
    setState(() {
      _codeState = CodeFieldState.idle;
      if (!(_msgColor == AppColors.gold400 && v.isEmpty)) {
        _msg = context.l10n.scanCodeLength(v.length);
        _msgColor = null;
      }
    });
    if (v.length == 6) _lookup(v);
  }

  void _rejected() {
    setState(() {
      _msg = context.l10n.scanCodeRejected;
      _msgColor = AppColors.gold400;
      _shake++;
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _lookup(String c) async {
    InviteTarget? hit;
    setState(() {
      _msg = context.l10n.scanCodeChecking;
      _msgColor = null;
    });
    try {
      hit = await ref.read(inviteResolverProvider)(c);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _msg = e.message;
        _msgColor = const Color(0xFFFF8A80);
      });
      showRallyToast(context, e.message, icon: Symbols.error_rounded);
      return;
    }
    if (!mounted || _code.text.length != 6) return;
    if (hit != null) {
      setState(() {
        _codeState = CodeFieldState.ok;
        _msg = context.l10n.scanCodeFound;
        _msgColor = AppColors.lime400;
      });
      _focus.unfocus();
      _lock(hit);
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _codeState = CodeFieldState.error;
      _shake++;
      _msg = context.l10n.scanCodeNotFound(c);
      _msgColor = const Color(0xFFFF8A80);
    });
    showRallyToast(context, context.l10n.scanCodeInvalidToast(c), icon: Symbols.error_rounded);
    _later(1100, () {
      _code.clear();
      setState(() {
        _codeState = CodeFieldState.idle;
        _msg = context.l10n.scanCodeRetry;
        _msgColor = null;
      });
    });
  }

  void _toggleTorch() {
    setState(() => _torch = !_torch);
    showRallyToast(context, _torch ? context.l10n.scanTorchOnToast : context.l10n.scanTorchOffToast, icon: _torch ? Symbols.flashlight_on_rounded : Symbols.flashlight_off_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          Positioned.fill(child: FakeCameraBackdrop(bright: _torch)),
          Column(children: [
            // Top bar
            Padding(
              padding: EdgeInsets.fromLTRB(14, pad.top + 12, 14, 6),
              child: Row(children: [
                _RoundButton(icon: Symbols.close_rounded, tooltip: context.l10n.commonClose, onPressed: _close),
                Expanded(
                  child: Column(children: [
                    Text(context.l10n.scanTitle, style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 20 / 16)),
                    Text(context.l10n.scanSubtitle, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .6))),
                  ]),
                ),
                _RoundButton(
                  icon: _torch ? Symbols.flashlight_on_rounded : Symbols.flashlight_off_rounded,
                  tooltip: context.l10n.scanTorch,
                  active: _torch,
                  onPressed: _toggleTorch,
                ),
              ]),
            ),
            // Viewfinder
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final double maxFs = math.max(0.0, math.min(c.maxHeight - 24, c.maxWidth - 24));
                final double fs = (_locked != null ? 196.0 : 236.0).clamp(math.min(120.0, maxFs), maxFs);
                return Stack(fit: StackFit.expand, children: [
                  ScanFrame(
                    size: fs,
                    locked: _locked != null,
                    error: _frameErr,
                    child: _simLink == null || fs < 150
                        ? null
                        : Container(
                            key: ValueKey(_simKey),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                            child: QrImageView(data: _simLink!, size: (fs - 86).clamp(80.0, 150.0).toDouble(), padding: EdgeInsets.zero, backgroundColor: Colors.white),
                          )
                            .animate()
                            .fadeIn(duration: 700.ms, curve: AppMotion.easeOut)
                            .scaleXY(begin: .5, end: 1, duration: 700.ms, curve: AppMotion.easeOut)
                            .rotate(begin: -12 / 360, end: -3 / 360, duration: 700.ms, curve: AppMotion.easeOut)
                            .blurXY(begin: 6, end: 0, duration: 700.ms),
                  ),
                  if (!keyboard)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 6,
                      child: AnimatedOpacity(
                        duration: AppMotion.fast,
                        opacity: _locked != null ? 0 : 1,
                        child: _StatusHint(status: _status),
                      ),
                    ),
                  if (_locked != null)
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: 8,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: _ResultCard(target: _locked!)
                              .animate(delay: 350.ms)
                              .fadeIn(duration: 500.ms)
                              .slideY(begin: .6, end: 0, duration: 500.ms, curve: AppMotion.spring),
                        ),
                      ),
                    ),
                ]);
              }),
            ),
            // Bottom panel
            Padding(
              padding: EdgeInsets.fromLTRB(10, 0, 10, (keyboard ? 0 : pad.bottom) + 10),
              child: _panel(),
            ).animate(delay: 150.ms).fadeIn(duration: 500.ms).slideY(begin: .25, end: 0, duration: 700.ms, curve: AppMotion.spring),
          ]),
        ]),
      ),
    );
  }

  Widget _panel() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.ink900.withValues(alpha: .86),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withValues(alpha: .1)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (!ref.watch(signedInProvider)) ...[
          Text(context.l10n.scanSimHeader, style: AppText.micro.copyWith(color: Colors.white.withValues(alpha: .5), letterSpacing: .84)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _SimButton(
                icon: Symbols.sports_tennis_rounded,
                bg: AppColors.lime400,
                fg: AppColors.ink900,
                title: context.l10n.scanSimSession,
                code: '8QXK2M',
                onTap: () => _simulate(true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SimButton(
                icon: Symbols.groups_rounded,
                bg: AppColors.court600,
                fg: Colors.white,
                title: context.l10n.scanSimClub('Smashers Q7'),
                code: 'Q7SMSH',
                onTap: () => _simulate(false),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          ],
          Row(children: [
            Text(context.l10n.scanOrEnterCode, style: AppText.label.copyWith(fontSize: 12.5, color: Colors.white)),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: AppMotion.fast,
                style: AppText.small.copyWith(fontSize: 11, color: _msgColor ?? Colors.white.withValues(alpha: .5)),
                textAlign: TextAlign.right,
                child: Text(_msg ?? context.l10n.scanCodeHint, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Animate(
            key: ValueKey(_shake),
            autoPlay: _shake > 0,
            effects: [ShakeEffect(hz: 10, offset: const Offset(4, 0), rotation: 0, duration: 500.ms)],
            child: InviteCodeField(
              controller: _code,
              focusNode: _focus,
              splitAfterThree: true,
              state: _codeState,
              onChanged: _onCode,
              onRejected: _rejected,
            ),
          ),
          const SizedBox(height: 12),
          RallyButton(
            label: context.l10n.scanPickFromGallery,
            icon: Symbols.photo_library_rounded,
            variant: ButtonVariant.glass,
            expand: true,
            onPressed: () => showRallyToast(context, context.l10n.scanPickFromGalleryToast, icon: Symbols.photo_library_rounded),
          ),
        ]),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onPressed, this.active = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          toggled: tooltip == context.l10n.scanTorch ? active : null,
          child: GestureDetector(
            onTap: onPressed,
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? AppColors.lime400 : Colors.black.withValues(alpha: .42),
                border: Border.all(color: active ? AppColors.lime400 : Colors.white.withValues(alpha: .14)),
                boxShadow: active ? [BoxShadow(color: AppColors.lime400.withValues(alpha: .55), blurRadius: 24)] : null,
              ),
              child: Icon(icon, size: 22, fill: active ? 1 : 0, color: active ? AppColors.ink900 : Colors.white),
            ),
          ),
        ),
      );
}

class _StatusHint extends StatelessWidget {
  const _StatusHint({required this.status});
  final _Status status;
  @override
  Widget build(BuildContext context) {
    final warn = status == _Status.simulated;
    final spinner = const Icon(Symbols.progress_activity_rounded, size: 18, color: Colors.white).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms);
    final (Widget icon, String text) = switch (status) {
      _Status.opening => (spinner, context.l10n.scanStatusOpening),
      _Status.simulated => (const Icon(Symbols.videocam_off_rounded, size: 18, color: Color(0xFFFFE08A)), context.l10n.scanStatusSimulated),
      _Status.detecting => (spinner, context.l10n.scanStatusDetecting),
      _Status.locked => (const Icon(Symbols.check_circle_rounded, fill: 1, size: 18, color: AppColors.lime400), context.l10n.scanStatusLocked),
    };
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AnimatedSwitcher(
        duration: AppMotion.fast,
        child: Container(
          key: ValueKey(status),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: warn ? AppColors.gold400.withValues(alpha: .16) : Colors.black.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: warn ? AppColors.gold400.withValues(alpha: .3) : Colors.white.withValues(alpha: .12)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            icon,
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: AppText.label.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: warn ? const Color(0xFFFFE08A) : Colors.white))),
          ]),
        ),
      ),
      if (status == _Status.simulated) ...[
        const SizedBox(height: 8),
        Text(context.l10n.scanSimulatedHint, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .6))).animate().fadeIn(),
      ],
    ]);
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.target});
  final InviteTarget target;
  @override
  Widget build(BuildContext context) {
    final session = target.kind == InviteKind.session;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
      ),
      child: Row(children: [
        IconTile(
          icon: session ? Symbols.sports_tennis_rounded : Symbols.groups_rounded,
          bg: session ? AppColors.lime400 : AppColors.court600,
          fg: session ? AppColors.ink900 : Colors.white,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(style: AppText.micro.copyWith(color: AppColors.lime400, letterSpacing: .84), children: [
              TextSpan(text: session ? context.l10n.scanResultSession : context.l10n.scanResultClub),
              TextSpan(text: target.code, style: AppText.num(10.5, color: AppColors.lime400)),
            ])),
            Text(target.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            Text(target.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .6))),
          ]),
        ),
        const SizedBox(width: 8),
        Icon(Symbols.progress_activity_rounded, color: Colors.white.withValues(alpha: .7)).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms),
      ]),
    );
  }
}

class _SimButton extends StatelessWidget {
  const _SimButton({required this.icon, required this.bg, required this.fg, required this.title, required this.code, required this.onTap});
  final IconData icon;
  final Color bg, fg;
  final String title, code;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: .07),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.white.withValues(alpha: .1))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              IconTile(icon: icon, bg: bg, fg: fg, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.smallStrong.copyWith(fontSize: 12.5, color: Colors.white)),
                  Text(code, style: AppText.num(11, weight: FontWeight.w500, height: 20 / 11, color: Colors.white.withValues(alpha: .55))),
                ]),
              ),
            ]),
          ),
        ),
      );
}
