import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

/// Logout confirmation sheet (centered: 56px icon tile, title, subtitle, Ở lại / Đăng xuất) → toast → `/login`.
Future<void> showLogoutSheet(BuildContext context, {String subtitle = 'Lịch đăng ký buổi tối nay của bạn vẫn được giữ.', bool ink = false}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(icon: Symbols.logout_rounded, bg: ink ? AppColors.ink100 : AppColors.coral100, fg: ink ? AppColors.ink700 : AppColors.coral600, size: 56),
          const SizedBox(height: 12),
          Text('Đăng xuất khỏi SmashClub?', textAlign: TextAlign.center, style: AppText.h2.copyWith(fontSize: 19, height: 24 / 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: AppText.small),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: RallyButton(label: 'Ở lại', variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx))),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: 'Đăng xuất',
                variant: ink ? ButtonVariant.ink : ButtonVariant.danger,
                onPressed: () async {
                  Navigator.pop(ctx);
                  showRallyToast(context, 'Đã đăng xuất', icon: Symbols.logout_rounded);
                  await Future<void>.delayed(const Duration(milliseconds: 700));
                  if (context.mounted) context.go('/login');
                },
              ),
            ),
          ]),
        ]),
      ),
    );

/// Language picker sheet. Returns the chosen language label.
Future<String?> showLanguageSheet(BuildContext context, String current) => showRallySheet<String>(
      context,
      title: 'Ngôn ngữ',
      subtitle: 'Áp dụng cho toàn bộ app',
      child: Builder(
        builder: (ctx) => Column(children: [
          for (final (flag, name) in const [('🇻🇳', 'Tiếng Việt'), ('🇬🇧', 'English')]) ...[
            RallyCard(
              tone: CardTone.flat,
              padding: const EdgeInsets.all(14),
              onTap: () {
                Navigator.pop(ctx, name);
                showRallyToast(context, name == 'English' ? 'Bản tiếng Anh sẽ có ở bản sau' : 'Đã chọn Tiếng Việt', icon: Symbols.translate_rounded);
              },
              child: Row(children: [
                Text(flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700))),
                Icon(name == current ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, fill: name == current ? 1 : 0, color: name == current ? AppColors.court600 : AppColors.ink300),
              ]),
            ),
            const SizedBox(height: 8),
          ],
        ]),
      ),
    );

/// Row used in settings-style lists: icon tile + title/subtitle + trailing.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.icon, required this.bg, required this.fg, required this.title, this.subtitle, this.trailing, this.onTap, this.divider = true, this.titleColor, this.tileSize = 40});
  final IconData icon;
  final Color bg, fg;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final Color? titleColor;
  /// 40 = `.row-icon` (Cá nhân), 36 = `.s-ic` (Cài đặt).
  final double tileSize;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
          child: Row(children: [
            IconTile(icon: icon, bg: bg, fg: fg, size: tileSize),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: titleColor)),
                if (subtitle != null) Text(subtitle!, style: AppText.small, maxLines: tileSize < 40 ? 1 : 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!] else if (onTap != null) const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
          ]),
        ),
      );
}

/// `.toggle` (46×28, court-blue when on): platform switch (Switch.adaptive) fitted into the prototype's box,
/// without Material's 48px tap-target padding.
class RallyToggle extends StatelessWidget {
  const RallyToggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 46,
        height: 28,
        child: FittedBox(
          child: Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: AppColors.court600, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ),
      );
}
