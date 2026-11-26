// Step-up re-auth (F04 UC-04-05) against the API: POST /me/step-up {purpose} → OTP by SMS, or by email for
// accounts without a phone (`channel:"email"`, F01 UC-01-08) → POST …:complete
// → single-use `X-Step-Up-Token`. [runWithStepUp] wraps any sensitive call: it tries without a token and, on
// 403 STEP_UP_REQUIRED, asks for the code and retries once with the fresh token.
// STEP_UP_CHANNEL_REQUIRED (no email nor phone to send to) points to settings → "Phương thức đăng nhập".
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/data/auth_models.dart';
import '../../../auth/presentation/widgets/auth_errors.dart';
import '../../data/club_api.dart';
import 'club_motion.dart';

/// Route of the screen that adds an email / phone to receive step-up codes.
const signInMethodsRoute = '/me/settings/sign-in-methods';

/// Returns null when the user dismissed the sheet; rethrows every other [ApiException].
/// [purpose] is the fallback when the 403 does not name one.
Future<T?> runWithStepUp<T>(
  BuildContext context, {
  required Future<T> Function(String? stepUpToken) action,
  String? clubId,
  String? subtitle,
  Widget? summary,
  String? purpose,
}) async {
  try {
    return await action(null);
  } on ApiException catch (e) {
    if (e.code != 'STEP_UP_REQUIRED' || !context.mounted) rethrow;
    final token = await showStepUpOtpSheet(
      context,
      purpose: e.details['purpose'] as String? ?? purpose ?? '',
      clubId: clubId,
      subtitle: subtitle,
      summary: summary,
    );
    if (token == null) return null;
    return action(token);
  }
}

/// Bottom sheet asking for the 6-digit code; pops the step-up token (or null).
Future<String?> showStepUpOtpSheet(BuildContext context, {required String purpose, String? clubId, String? subtitle, Widget? summary}) =>
    showRallySheet<String>(
      context,
      title: context.l10n.stepUpOtpTitle,
      subtitle: subtitle ?? context.l10n.stepUpOtpSubtitle,
      child: StepUpOtpPanel(purpose: purpose, clubId: clubId, summary: summary),
    );

class StepUpOtpPanel extends ConsumerStatefulWidget {
  const StepUpOtpPanel({super.key, required this.purpose, this.clubId, this.summary});
  final String purpose;
  final String? clubId;
  final Widget? summary;
  @override
  ConsumerState<StepUpOtpPanel> createState() => _StepUpOtpPanelState();
}

class _StepUpOtpPanelState extends ConsumerState<StepUpOtpPanel> {
  final _otp = TextEditingController();
  final _focus = FocusNode();
  StepUpChallenge? _ch;
  String? _error;
  bool _needsChannel = false;
  bool _busy = true;
  int _left = 0;
  int _shake = 0;
  Timer? _timer;

  ClubRepository get _repo => ref.read(clubRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    unawaited(_start());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
      _needsChannel = false;
    });
    try {
      final ch = await _repo.startStepUp(widget.purpose, clubId: widget.clubId);
      if (!mounted) return;
      setState(() {
        _ch = ch;
        _left = ch.resendAfterS;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _left <= 0) return t.cancel();
        setState(() => _left--);
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorText(context, e);
          _needsChannel = e.code == 'STEP_UP_CHANNEL_REQUIRED';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _focusField();
  }

  /// The field is disabled while `_busy`, and a disabled field cannot take focus: ask only after the frame that
  /// re-enables it, otherwise the keyboard never opens by itself.
  void _focusField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _ch != null && !_busy) _focus.requestFocus();
    });
  }

  /// Leaves the sheet for settings → "Phương thức đăng nhập" (unless that is where we already are).
  void _addMethod() {
    final router = GoRouter.maybeOf(context);
    Navigator.of(context).pop();
    if (router == null) return;
    if (router.routerDelegate.currentConfiguration.uri.path != signInMethodsRoute) router.push(signInMethodsRoute);
  }

  Future<void> _onChanged(String v) async {
    setState(() => _error = null);
    if (v.length < 6 || _ch == null || _busy) return;
    _focus.unfocus();
    setState(() => _busy = true);
    try {
      final token = await _repo.completeStepUp(_ch!.challengeId, v);
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(token);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _error = authErrorText(context, e);
        _shake++;
        _otp.clear();
        _busy = false;
      });
      _focusField();
    }
  }

  void _fillDemo() {
    final code = _ch?.debugCode;
    if (code == null || _busy) return;
    _otp.text = code;
    _onChanged(code);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ch = _ch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(18)),
            child: const Icon(Symbols.shield_lock_rounded, fill: 1, size: 28, color: AppColors.lime400),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          ch == null ? (_error == null ? l.stepUpSending : '') : (ch.isEmail ? l.stepUpOtpSentToEmail(ch.destination) : l.stepUpOtpSentTo(ch.maskedPhone)),
          key: const Key('step-up-sent-to'),
          textAlign: TextAlign.center,
          style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        ClubShake(
          trigger: _shake,
          child: Stack(
            children: [
              // The boxes only draw the digits; screen readers use the text field below.
              ExcludeSemantics(child: CodeBoxes(value: _otp.text, error: _error != null && ch != null)),
              Positioned.fill(
                // Invisible but still in the semantics tree (T-6): TalkBack / VoiceOver find, focus and type into it.
                child: Opacity(
                  opacity: 0,
                  alwaysIncludeSemantics: true,
                  child: TextField(
                    key: const ValueKey('step-up-otp'),
                    controller: _otp,
                    focusNode: _focus,
                    maxLength: 6,
                    autofocus: false,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    showCursor: false,
                    enabled: ch != null && !_busy,
                    decoration: InputDecoration(counterText: '', border: InputBorder.none, filled: false, labelText: l.stepUpCodeFieldLabel),
                    onChanged: _onChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_busy && ch != null)
          Center(child: Text(l.stepUpVerifying, style: AppText.small))
        else if (_error != null)
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600),
          )
        else if (ch != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ch.isEmail ? Symbols.mail_rounded : Symbols.sms_rounded, size: 14, color: AppColors.muted),
              const SizedBox(width: 4),
              _left > 0
                  ? Text(l.stepUpResendIn(_left), style: AppText.small)
                  : GestureDetector(
                      onTap: _start,
                      child: Text(l.stepUpResend, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                    ),
            ],
          ),
        if (ch?.debugCode != null) ...[
          const SizedBox(height: 10),
          Center(
            child: GestureDetector(
              onTap: _fillDemo,
              child: RallyChip(label: l.stepUpDemoCode(ch!.debugCode!), tone: ChipTone.limeSoft, icon: Symbols.bolt_rounded),
            ),
          ),
        ],
        if (ch == null && _error != null && !_busy) ...[
          const SizedBox(height: 12),
          if (_needsChannel)
            RallyButton(
              key: const Key('step-up-add-method'),
              label: l.stepUpAddMethod,
              icon: Symbols.add_link_rounded,
              variant: ButtonVariant.outline,
              onPressed: _addMethod,
            )
          else
            RallyButton(label: l.commonRetry, icon: Symbols.refresh_rounded, variant: ButtonVariant.outline, onPressed: _start),
        ],
        if (widget.summary != null) ...[const SizedBox(height: 16), widget.summary!],
        const SizedBox(height: 12),
        RallyButton(label: l.stepUpLater, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
