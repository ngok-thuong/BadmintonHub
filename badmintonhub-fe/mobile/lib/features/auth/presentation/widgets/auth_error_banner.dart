import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Inline banner for server-side errors on the login sheet (invalid phone, rate limit, offline...).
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
