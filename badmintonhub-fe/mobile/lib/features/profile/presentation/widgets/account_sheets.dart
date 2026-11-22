import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/data/auth_providers.dart';

/// Logout confirmation sheet (centered: 56px icon tile, title, subtitle, Ở lại / Đăng xuất) → toast → `/login`.
Future<void> showLogoutSheet(BuildContext context, {String? subtitle, bool ink = false}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  builder: (ctx) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconTile(icon: Symbols.logout_rounded, bg: ink ? AppColors.ink100 : AppColors.coral100, fg: ink ? AppColors.ink700 : AppColors.coral600, size: 56),
        const SizedBox(height: 12),
        Text(
          context.l10n.accountLogoutTitle,
          textAlign: TextAlign.center,
          style: AppText.h2.copyWith(fontSize: 19, height: 24 / 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(subtitle ?? context.l10n.accountLogoutSubtitle, textAlign: TextAlign.center, style: AppText.small),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: RallyButton(label: context.l10n.accountStay, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: context.l10n.profileLogout,
                variant: ink ? ButtonVariant.ink : ButtonVariant.danger,
                onPressed: () async {
                  final auth = ProviderScope.containerOf(context).read(authControllerProvider.notifier);
                  Navigator.pop(ctx);
                  await auth.signOut(); // revokes the session server-side + wipes stored tokens
                  if (!context.mounted) return;
                  showRallyToast(context, context.l10n.accountLoggedOut, icon: Symbols.logout_rounded);
                  await Future<void>.delayed(const Duration(milliseconds: 700));
                  if (context.mounted) context.go('/login');
                },
              ),
            ),
          ],
        ),
      ],
    ),
  ),
);

/// UC-01-06 (c): "Đăng xuất khỏi tất cả thiết bị?" → POST /auth/logout-all → `/login`.
Future<void> showLogoutAllSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const IconTile(icon: Symbols.devices_rounded, bg: AppColors.coral100, fg: AppColors.coral600, size: 56),
          const SizedBox(height: 12),
          Text(
            context.l10n.accountLogoutAllTitle,
            textAlign: TextAlign.center,
            style: AppText.h2.copyWith(fontSize: 19, height: 24 / 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          FutureBuilder(
            future: ref.read(authControllerProvider.notifier).sessions(),
            builder: (_, snap) => Text(
              snap.hasData ? context.l10n.accountLogoutAllDevices(snap.data!.length) : context.l10n.accountLogoutAllGeneric,
              textAlign: TextAlign.center,
              style: AppText.small,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: RallyButton(label: context.l10n.accountStay, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RallyButton(
                  label: context.l10n.accountLogoutAllButton,
                  variant: ButtonVariant.danger,
                  onPressed: () async {
                    final auth = ref.read(authControllerProvider.notifier);
                    Navigator.pop(ctx);
                    try {
                      await auth.signOutEverywhere();
                    } catch (_) {
                      await auth.signOut();
                    }
                    if (!context.mounted) return;
                    showRallyToast(context, context.l10n.accountLoggedOutAll, icon: Symbols.logout_rounded);
                    await Future<void>.delayed(const Duration(milliseconds: 700));
                    if (context.mounted) context.go('/login');
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// Language picker sheet. Returns the chosen language label.
Future<String?> showLanguageSheet(BuildContext context, String current) => showRallySheet<String>(
  context,
  title: context.l10n.profileLanguage,
  subtitle: context.l10n.accountLanguageSubtitle,
  child: Builder(
    builder: (ctx) => Column(
      children: [
        for (final (flag, name) in const [('🇻🇳', 'Tiếng Việt'), ('🇬🇧', 'English')]) ...[
          RallyCard(
            tone: CardTone.flat,
            padding: const EdgeInsets.all(14),
            onTap: () {
              Navigator.pop(ctx, name);
              showRallyToast(
                context,
                name == 'English' ? context.l10n.accountEnglishLater : context.l10n.accountVietnameseChosen,
                icon: Symbols.translate_rounded,
              );
            },
            child: Row(
              children: [
                Text(flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(name, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                ),
                Icon(
                  name == current ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                  fill: name == current ? 1 : 0,
                  color: name == current ? AppColors.court600 : AppColors.ink300,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
  ),
);

/// Row used in settings-style lists: icon tile + title/subtitle + trailing.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.titleColor,
    this.tileSize = 40,
  });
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
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          IconTile(icon: icon, bg: bg, fg: fg, size: tileSize),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: titleColor),
                ),
                if (subtitle != null) Text(subtitle!, style: AppText.small, maxLines: tileSize < 40 ? 1 : 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ] else if (onTap != null)
            const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
        ],
      ),
    ),
  );
}
