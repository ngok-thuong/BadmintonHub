import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';

/// Numeric keypad sheet body (`#keypad`). Calls [onChanged] on every key.
/// The expense hints (available balance, who approves) only show when the caller passes them: they are the
/// club's real figures when signed in, the CANON ones in the preview.
class AmountKeypad extends StatefulWidget {
  const AmountKeypad({super.key, required this.initial, required this.onChanged, this.available, this.dualThreshold, this.approverName, this.showDone = true});
  final int initial;
  final ValueChanged<int> onChanged;

  /// "Khả dụng …" above the amount (expense sheets only).
  final int? available;

  /// From this amount on two approvers are needed (BR-08 finance policy).
  final int? dualThreshold;

  /// The single approver named under the amount below [dualThreshold].
  final String? approverName;

  /// The sheet's own "Xong" button; off when the caller has its own confirm button.
  final bool showDone;
  @override
  State<AmountKeypad> createState() => _AmountKeypadState();
}

class _AmountKeypadState extends State<AmountKeypad> {
  late int _v = widget.initial;

  void _key(String k) {
    var s = _v == 0 ? '' : '$_v';
    if (k == 'del') {
      s = s.isEmpty ? s : s.substring(0, s.length - 1);
    } else {
      s = s + k;
      if (s.length > 9) s = s.substring(0, 9);
    }
    HapticFeedback.selectionClick();
    setState(() => _v = int.tryParse(s.isEmpty ? '0' : s) ?? 0);
    widget.onChanged(_v);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.dualThreshold;
    final dual = t != null && _v >= t;
    final who = widget.approverName;
    final hint = dual ? context.l10n.expenseCreateNeedsTwo : (_v > 0 && t != null && who != null ? context.l10n.expenseCreateOneApprover(who) : '');
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '000', '0', 'del'];
    return Column(
      children: [
        if (widget.available != null)
          Align(
            alignment: Alignment.centerRight,
            child: Text(context.l10n.expenseCreateAvailable(fmtMoney(widget.available!)), style: AppText.small),
          ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(fmtInt(_v), style: AppText.num(38, height: 42 / 38)),
            // `.caret`: 2×34 court bar, blink 1s steps(1) — hard on/off, no fade.
            Container(width: 2, height: 34, margin: const EdgeInsets.only(left: 3), color: AppColors.court600)
                .animate(onPlay: (c) => c.repeat())
                .custom(
                  duration: 1000.ms,
                  builder: (_, v, child) => Opacity(opacity: v < .5 ? 1 : 0, child: child),
                ),
            const SizedBox(width: 4),
            Text('₫', style: AppText.num(22, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 16,
          child: Text(
            hint,
            style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: dual ? AppColors.gold600 : AppColors.muted),
          ),
        ),
        const SizedBox(height: 16),
        for (var r = 0; r < 4; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Key(label: keys[r * 3 + c], onTap: () => _key(keys[r * 3 + c])),
                ),
              ],
            ],
          ),
        ],
        if (widget.showDone) ...[
          const SizedBox(height: 12),
          RallyButton(label: context.l10n.commonDone, variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, onPressed: () => Navigator.pop(context)),
        ],
      ],
    );
  }
}

/// `.key`: 54px, radius 14, ink50 → ink200 + scale .94 while pressed (spring back).
class _Key extends StatefulWidget {
  const _Key({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label == 'del' ? context.l10n.commonDelete : widget.label,
    child: GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? .94 : 1,
        duration: AppMotion.fast,
        curve: AppMotion.spring,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: _down ? AppColors.ink200 : AppColors.ink50, borderRadius: BorderRadius.circular(14)),
          child: widget.label == 'del'
              ? const Icon(Symbols.backspace_rounded, color: AppColors.ink900)
              : Text(widget.label, style: AppText.num(widget.label == '000' ? 17 : 22, weight: FontWeight.w600)),
        ),
      ),
    ),
  );
}
