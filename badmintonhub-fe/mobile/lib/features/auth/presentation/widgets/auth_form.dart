// Shared bits of the email login / register screens. Visual language copied from the phone field on login_screen.dart.
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// Light page with back button + title; keeps keyboard from covering the form.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.children});
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: RallyAppBar(title: title, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/login')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: AppText.body.copyWith(fontSize: 13.5, height: 20 / 13.5, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.onChanged,
    this.errorText,
    this.fieldKey,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final Key? fieldKey;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  final _focus = FocusNode();
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    final hasError = widget.errorText != null;
    final borderColor = hasError ? AppColors.coral600 : (focused ? AppColors.court600 : AppColors.line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label.toUpperCase(), style: AppText.micro.copyWith(letterSpacing: .84)),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: AppMotion.fast,
          height: 56,
          padding: const EdgeInsets.only(left: 16, right: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: focused ? [BoxShadow(color: (hasError ? AppColors.coral600 : AppColors.court600).withValues(alpha: .12), spreadRadius: 4)] : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: widget.fieldKey,
                  controller: widget.controller,
                  focusNode: _focus,
                  obscureText: _hidden,
                  keyboardType: widget.keyboardType,
                  autofillHints: widget.autofillHints,
                  textInputAction: widget.textInputAction,
                  autocorrect: false,
                  enableSuggestions: !widget.obscure,
                  onChanged: widget.onChanged,
                  onSubmitted: (_) => widget.onSubmitted?.call(),
                  inputFormatters: widget.keyboardType == TextInputType.emailAddress ? [FilteringTextInputFormatter.deny(RegExp(r'\s'))] : null,
                  style: AppText.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink900),
                  cursorColor: AppColors.court600,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    hintText: widget.hint,
                    hintStyle: AppText.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink300),
                  ),
                ),
              ),
              if (widget.obscure)
                IconButton(
                  tooltip: _hidden ? context.l10n.authShowPassword : context.l10n.authHidePassword,
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(_hidden ? Symbols.visibility_rounded : Symbols.visibility_off_rounded, size: 20, color: AppColors.muted),
                ),
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Symbols.error_rounded, size: 14, color: AppColors.coral600),
              const SizedBox(width: 4),
              Expanded(
                child: Text(widget.errorText!, style: AppText.small.copyWith(color: AppColors.coral600)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Inline banner for server-side errors (wrong password, email taken, offline...).
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(12)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Symbols.error_rounded, size: 18, color: AppColors.coral600),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            key: const Key('auth_error'),
            style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
String? validateEmail(AppLocalizations l, String v) => _emailRe.hasMatch(v.trim()) ? null : l.authEmailInvalid;
String? validatePassword(AppLocalizations l, String v) => v.length >= 8 ? null : l.authPasswordMin;
