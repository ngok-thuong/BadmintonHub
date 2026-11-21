import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// `.diff-line`: field · old (struck coral) · → new (lime text).
class AdminDiffLine extends StatelessWidget {
  const AdminDiffLine({super.key, required this.field, required this.before, required this.after});
  final String field;
  final String before;
  final String after;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(color: AppColors.ink50, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            field,
            style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink700),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            before,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.coral600,
              decoration: TextDecoration.lineThrough,
              decorationThickness: 1.5,
              decorationColor: AppColors.coral600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '→ $after',
            textAlign: TextAlign.right,
            style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.limeText),
          ),
        ),
      ],
    ),
  ).animate().fadeIn(duration: 400.ms, curve: AppMotion.easeOut).slideY(begin: .2, end: 0);
}
