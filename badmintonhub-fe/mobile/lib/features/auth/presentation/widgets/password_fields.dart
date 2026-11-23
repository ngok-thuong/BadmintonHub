// Password inputs shared by Login, /register/password, /forgot-password and the settings sheet.
// [PasswordField]: same 56px Rally field as the login email box (court focus ring), lock icon, show/hide
// eye (tooltip = label). [NewPasswordFields]: new + confirm, live checklist (≥ 8 ký tự, khớp nhau) and a
// strength hint. Length counts code points (`password_policy.dart`), like the server.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/password_policy.dart';

/// Rally field box (login sheet style): white, line border, court border + 4px glow when focused.
BoxDecoration authFieldDecoration(bool focused, {bool error = false}) => BoxDecoration(
  color: AppColors.surface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: error ? AppColors.coral500 : (focused ? AppColors.court600 : AppColors.line), width: 1.5),
  boxShadow: focused ? [BoxShadow(color: (error ? AppColors.coral500 : AppColors.court600).withValues(alpha: .12), spreadRadius: 4)] : null,
);

/// Micro label above a field ("MẬT KHẨU").
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(text, style: AppText.micro.copyWith(letterSpacing: .84))),
      ?trailing,
    ],
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.fieldKey,
    this.focusNode,
    this.hint,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onChanged,
    this.error = false,
    this.enabled = true,
    this.labelTrailing,
  });

  final TextEditingController controller;
  final String label;

  /// Key of the inner [TextField] (tests enter text there).
  final Key? fieldKey;
  final FocusNode? focusNode;
  final String? hint;
  final List<String> autofillHints;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool error;
  final bool enabled;

  /// Right of the label (unused on login: "Quên mật khẩu?" sits under the field there).
  final Widget? labelTrailing;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  FocusNode? _own;
  bool _visible = false;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final focused = _focus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthFieldLabel(widget.label, trailing: widget.labelTrailing),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: AppMotion.fast,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.only(left: 14, right: 4),
          decoration: authFieldDecoration(focused, error: widget.error),
          child: Row(
            children: [
              Icon(Symbols.lock_rounded, size: 20, color: focused ? AppColors.court600 : AppColors.muted),
              Expanded(
                child: TextField(
                  key: widget.fieldKey,
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  obscureText: !_visible,
                  obscuringCharacter: '•',
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  autofillHints: widget.autofillHints,
                  textInputAction: widget.textInputAction,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  // A little above the server max so "too long" can still be shown instead of silently cutting.
                  inputFormatters: [LengthLimitingTextInputFormatter(passwordMaxLength + 8)],
                  style: AppText.bodyStrong.copyWith(fontSize: 16.5),
                  cursorColor: AppColors.court600,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 17),
                    hintText: widget.hint,
                    hintStyle: AppText.bodyStrong.copyWith(fontSize: 16.5, color: AppColors.ink300),
                  ),
                ),
              ),
              IconButton(
                key: switch (widget.fieldKey) {
                  final ValueKey<String> k => ValueKey('${k.value}_eye'),
                  _ => null,
                },
                tooltip: _visible ? l.passwordHide : l.passwordShow,
                onPressed: () => setState(() => _visible = !_visible),
                icon: Icon(_visible ? Symbols.visibility_off_rounded : Symbols.visibility_rounded, size: 20, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// New password + confirmation with the live checklist and strength hint. The parent owns the
/// controllers (and listens to them to enable its button); [valid] tells whether both rules pass.
class NewPasswordFields extends StatefulWidget {
  const NewPasswordFields({
    super.key,
    required this.password,
    required this.confirm,
    this.onSubmitted,
    this.enabled = true,
    this.label,
    this.keyPrefix = 'new_password',
  });

  final TextEditingController password;
  final TextEditingController confirm;
  final VoidCallback? onSubmitted;
  final bool enabled;

  /// Defaults to "MẬT KHẨU MỚI".
  final String? label;

  /// Field keys: `<prefix>` and `<prefix>_confirm`.
  final String keyPrefix;

  static bool valid(String password, String confirm) => passwordLengthOk(password) && password == confirm;

  @override
  State<NewPasswordFields> createState() => _NewPasswordFieldsState();
}

class _NewPasswordFieldsState extends State<NewPasswordFields> {
  final _confirmFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.password.addListener(_changed);
    widget.confirm.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.password.removeListener(_changed);
    widget.confirm.removeListener(_changed);
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = widget.password.text, c = widget.confirm.text;
    final n = passwordLength(p);
    final tooLong = n > passwordMaxLength;
    final lengthOk = passwordLengthOk(p);
    final matchOk = p.isNotEmpty && p == c;
    final mismatch = c.isNotEmpty && c.length >= p.length && p != c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PasswordField(
          fieldKey: ValueKey(widget.keyPrefix),
          controller: widget.password,
          label: widget.label ?? l.passwordNewLabel,
          hint: l.passwordNewHint,
          enabled: widget.enabled,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
          error: tooLong,
          onSubmitted: (_) => _confirmFocus.requestFocus(),
        ),
        if (p.isNotEmpty) ...[const SizedBox(height: 10), _Strength(password: p)],
        const SizedBox(height: 14),
        PasswordField(
          fieldKey: ValueKey('${widget.keyPrefix}_confirm'),
          controller: widget.confirm,
          focusNode: _confirmFocus,
          label: l.passwordConfirmLabel,
          hint: l.passwordConfirmHint,
          enabled: widget.enabled,
          autofillHints: const [AutofillHints.newPassword],
          error: mismatch,
          onSubmitted: (_) => widget.onSubmitted?.call(),
        ),
        const SizedBox(height: 12),
        if (tooLong)
          _Rule(key: const Key('password_rule_length'), ok: false, text: l.authErrPasswordTooLong)
        else
          _Rule(key: const Key('password_rule_length'), ok: lengthOk, text: l.passwordRuleLength),
        const SizedBox(height: 6),
        _Rule(key: const Key('password_rule_match'), ok: matchOk, text: mismatch ? l.authErrPasswordMismatch : l.passwordRuleMatch, bad: mismatch),
      ],
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({super.key, required this.ok, required this.text, this.bad = false});
  final bool ok;
  final bool bad;
  final String text;
  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.limeText : (bad ? AppColors.coral600 : AppColors.muted);
    return Semantics(
      container: true,
      label: ok ? context.l10n.passwordRuleMet(text) : context.l10n.passwordRuleUnmet(text),
      excludeSemantics: true,
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Icon(
              ok ? Symbols.check_circle_rounded : (bad ? Symbols.cancel_rounded : Symbols.radio_button_unchecked_rounded),
              key: ValueKey((ok, bad)),
              size: 16,
              fill: ok || bad ? 1 : 0,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppText.small.copyWith(color: ok ? AppColors.limeText : (bad ? AppColors.coral600 : AppColors.muted), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Strength extends StatelessWidget {
  const _Strength({required this.password});
  final String password;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = passwordStrength(password);
    final (level, label, color) = switch (s) {
      PasswordStrength.weak => (1, l.passwordStrengthWeak, AppColors.coral600),
      PasswordStrength.fair => (2, l.passwordStrengthFair, AppColors.goldText),
      PasswordStrength.strong => (3, l.passwordStrengthStrong, AppColors.limeText),
    };
    return Column(
      key: const Key('password_strength'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 3; i++) ...[
              if (i > 1) const SizedBox(width: 4),
              Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.base,
                  curve: AppMotion.easeOut,
                  height: 4,
                  decoration: BoxDecoration(color: i <= level ? color : AppColors.line, borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            style: AppText.small,
            children: [
              TextSpan(text: l.passwordStrengthLabel),
              TextSpan(
                text: label,
                style: AppText.smallStrong.copyWith(color: color),
              ),
              if (s != PasswordStrength.strong) TextSpan(text: ' · ${l.passwordStrengthTip}'),
            ],
          ),
        ),
      ],
    );
  }
}
