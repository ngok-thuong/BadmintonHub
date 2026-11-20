import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'typography.dart';

enum ChipTone { neutral, court, lime, limeSoft, coral, gold, ink, glass, outline, stripe }

/// `.chip` family. `stripe` = rally stripe (LIVE / TỐI NAY only).
class RallyChip extends StatelessWidget {
  const RallyChip({super.key, required this.label, this.icon, this.tone = ChipTone.neutral, this.large = false, this.leading});
  final String label;
  final IconData? icon;
  final ChipTone tone;
  final bool large;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      ChipTone.neutral => (AppColors.ink100, AppColors.ink700),
      ChipTone.court => (AppColors.court100, AppColors.court700),
      ChipTone.lime => (AppColors.lime400, AppColors.ink900),
      ChipTone.limeSoft => (AppColors.lime100, AppColors.limeText),
      ChipTone.coral => (AppColors.coral100, AppColors.coral600),
      ChipTone.gold => (AppColors.gold100, AppColors.goldText),
      ChipTone.ink => (AppColors.ink900, Colors.white),
      ChipTone.glass => (Colors.white.withValues(alpha: .12), Colors.white),
      ChipTone.outline => (Colors.transparent, AppColors.ink700),
      ChipTone.stripe => (AppColors.lime400, AppColors.ink900),
    };
    return Container(
      height: large ? 32 : 24,
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 9),
      decoration: BoxDecoration(
        color: tone == ChipTone.stripe ? null : bg,
        gradient: tone == ChipTone.stripe
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment(-.6, -.6),
                colors: [AppColors.lime400, AppColors.lime400, Color(0xFFC2EE22), Color(0xFFC2EE22)],
                stops: [0, .5, .5, 1],
                tileMode: TileMode.repeated,
              )
            : null,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: tone == ChipTone.outline ? Border.all(color: AppColors.line, width: 1.5) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (leading != null) ...[leading!, const SizedBox(width: 4)],
        if (icon != null) ...[Icon(icon, size: large ? 16 : 14, color: fg), const SizedBox(width: 4)],
        Text(label, style: AppText.smallStrong.copyWith(fontSize: large ? 13 : 11.5, color: fg)),
      ]),
    );
  }
}

/// Selectable chip (`.chip-select`) — single/multi select groups are handled by the parent.
class RallyChoiceChip extends StatelessWidget {
  const RallyChoiceChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink900 : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: selected ? AppColors.ink900 : AppColors.line, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 16, color: selected ? Colors.white : AppColors.ink700), const SizedBox(width: 5)],
            Text(label, style: AppText.label.copyWith(color: selected ? Colors.white : AppColors.ink700)),
          ]),
        ),
      );
}
