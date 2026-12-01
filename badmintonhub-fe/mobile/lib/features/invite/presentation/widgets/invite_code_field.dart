// 6-character invite code input for dark surfaces (Scan panel, Join-club hero).
// Hidden TextField over six display cells: auto-uppercase, keeps only the 32-char invite alphabet
// (no O, I, 0, 1), reports rejected characters via [onRejected]. Parent owns controller/focus and wraps
// with a shake when the code is wrong.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../data/invite_mock.dart';
import 'package:badminton_hub/l10n/l10n.dart';

enum CodeFieldState { idle, ok, error }

class InviteCodeField extends StatefulWidget {
  const InviteCodeField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.onChanged,
    this.onRejected,
    this.state = CodeFieldState.idle,
    this.limeText = false,
    this.splitAfterThree = false,
    this.cellHeight = 52,
    this.placeholder,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onRejected;
  final CodeFieldState state;
  final bool limeText;
  final bool splitAfterThree;
  final double cellHeight;
  final String? placeholder;

  @override
  State<InviteCodeField> createState() => _InviteCodeFieldState();
}

class _InviteCodeFieldState extends State<InviteCodeField> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_rebuild);
    widget.controller.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.controller.text;
    final focused = widget.focusNode.hasFocus;
    final cur = v.length.clamp(0, 5);
    final cells = <Widget>[];
    for (var i = 0; i < 6; i++) {
      if (i > 0) cells.add(SizedBox(width: widget.splitAfterThree && i == 3 ? 12 : 6));
      final ch = i < v.length ? v[i] : '';
      final isCur = focused && i == cur && (v.length < 6 || i == 5) && widget.state == CodeFieldState.idle;
      final (bg, border, fg) = switch (widget.state) {
        CodeFieldState.ok => (AppColors.lime400.withValues(alpha: .16), AppColors.lime400, AppColors.lime400),
        CodeFieldState.error => (AppColors.coral500.withValues(alpha: .14), AppColors.coral500, const Color(0xFFFFB4AD)),
        CodeFieldState.idle => (
            isCur ? AppColors.lime400.withValues(alpha: .08) : Colors.white.withValues(alpha: ch.isEmpty ? .07 : .12),
            isCur ? AppColors.lime400 : Colors.white.withValues(alpha: .12),
            widget.limeText ? AppColors.lime400 : Colors.white,
          ),
      };
      cells.add(Expanded(
        child: AnimatedContainer(
          duration: AppMotion.fast,
          height: widget.cellHeight,
          alignment: Alignment.center,
          transform: Matrix4.translationValues(0, isCur ? -2 : 0, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.5),
            boxShadow: isCur ? [BoxShadow(color: AppColors.lime400.withValues(alpha: .18), spreadRadius: 3)] : null,
          ),
          child: ch.isNotEmpty
              ? Text(ch, key: ValueKey('$i$ch'), style: AppText.num(widget.cellHeight > 50 ? 24 : 20, color: fg))
                  .animate()
                  .scaleXY(begin: .82, end: 1, duration: 300.ms, curve: AppMotion.spring)
              : isCur
                  ? Container(width: 2, height: 24, color: AppColors.lime400)
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .fadeOut(duration: 500.ms, curve: const Threshold(.5))
                  : (widget.placeholder != null ? Text(widget.placeholder!, style: AppText.num(20, color: Colors.white.withValues(alpha: .22))) : null),
        ),
      ));
    }
    return Semantics(
      label: context.l10n.inviteCodeFieldLabel,
      child: Stack(children: [
        // The cells only draw the characters; screen readers (and Flutter web a11y) use the text field below.
        ExcludeSemantics(child: Row(children: cells)),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              autocorrect: false,
              enableSuggestions: false,
              enableInteractiveSelection: false,
              showCursor: false,
              textCapitalization: TextCapitalization.characters,
              keyboardType: TextInputType.visiblePassword,
              autofillHints: const [AutofillHints.oneTimeCode],
              maxLength: 6,
              inputFormatters: [_InviteFormatter(onRejected: widget.onRejected)],
              onChanged: widget.onChanged,
              style: const TextStyle(color: Colors.transparent, fontSize: 16),
              decoration: const InputDecoration(border: InputBorder.none, counterText: '', isCollapsed: true, filled: false),
            ),
          ),
        ),
      ]),
    );
  }
}

class _InviteFormatter extends TextInputFormatter {
  _InviteFormatter({this.onRejected});
  final VoidCallback? onRejected;
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.toUpperCase();
    final clean = raw.split('').where(InviteMock.alphabet.contains).take(6).join();
    final rejected = raw.split('').where((c) => RegExp(r'[A-Z0-9]').hasMatch(c) && !InviteMock.alphabet.contains(c)).isNotEmpty;
    if (rejected && onRejected != null) WidgetsBinding.instance.addPostFrameCallback((_) => onRejected!());
    return TextEditingValue(text: clean, selection: TextSelection.collapsed(offset: clean.length));
  }
}
