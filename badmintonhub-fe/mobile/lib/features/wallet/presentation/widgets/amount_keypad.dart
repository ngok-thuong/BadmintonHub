import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';

/// Numeric keypad sheet body (`#keypad`). Calls [onChanged] on every key.
class AmountKeypad extends StatefulWidget {
  const AmountKeypad({super.key, required this.initial, required this.onChanged});
  final int initial;
  final ValueChanged<int> onChanged;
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
    final dual = _v >= Canon.dualApprovalThreshold;
    final hint = dual ? 'Cần 2 người duyệt' : (_v > 0 ? '1 người duyệt · Lan Ngọc' : '');
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '000', '0', 'del'];
    return Column(children: [
      Align(alignment: Alignment.centerRight, child: Text('Khả dụng ${fmtMoney(Canon.fundAvailable)}', style: AppText.small)),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(fmtInt(_v), style: AppText.num(38, height: 42 / 38)),
        Container(width: 2, height: 32, margin: const EdgeInsets.only(left: 2), color: AppColors.court600)
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .fadeOut(duration: 550.ms),
        const SizedBox(width: 4),
        Text('₫', style: AppText.num(22, color: AppColors.muted)),
      ]),
      SizedBox(height: 18, child: Text(hint, style: AppText.smallStrong.copyWith(color: dual ? AppColors.gold600 : AppColors.muted))),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.2,
        children: [
          for (final k in keys)
            Material(
              color: AppColors.ink100,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _key(k),
                child: Center(
                  child: k == 'del'
                      ? const Icon(Symbols.backspace_rounded, semanticLabel: 'Xoá')
                      : Text(k, style: AppText.num(k == '000' ? 17 : 22)),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      RallyButton(label: 'Xong', variant: ButtonVariant.ink, size: ButtonSize.lg, expand: true, onPressed: () => Navigator.pop(context)),
    ]);
  }
}
