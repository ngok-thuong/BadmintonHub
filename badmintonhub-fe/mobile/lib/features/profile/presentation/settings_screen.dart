// Cài đặt — mirrors prototype/pages/profile/settings.html (route /me/settings).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/profile_mock.dart';
import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_models.dart';
import '../../auth/biometric/biometric_toggle.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/presentation/widgets/auth_errors.dart';
import '../../../l10n/l10n.dart';
import 'widgets/account_sheets.dart';
import 'widgets/rich_segmented.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _noti = [true, true, false];
  bool _discover = true;
  String? _remind; // null → default (2 giờ)
  String? _eloVis; // null → default (Thành viên CLB)
  String _theme = 'light';

  void _toast(String m, IconData i) => showRallyToast(context, m, icon: i);

  Widget _group(String title, List<Widget> rows, {Widget? trailing, Color? color}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: AppText.micro.copyWith(fontSize: 11, height: 14 / 11, fontWeight: FontWeight.w800, letterSpacing: .88, color: color ?? AppColors.muted),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
      RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [for (var i = 0; i < rows.length; i++) i == 0 ? _noDivider(rows[i]) : rows[i]]),
      ),
    ],
  );

  Widget _noDivider(Widget w) => w is SettingRow
      ? SettingRow(
          key: w.key,
          tileSize: w.tileSize,
          icon: w.icon,
          bg: w.bg,
          fg: w.fg,
          title: w.title,
          subtitle: w.subtitle,
          trailing: w.trailing,
          onTap: w.onTap,
          titleColor: w.titleColor,
          divider: false,
        )
      : w;

  // `.s-val`: 13px w600 muted (ink-900 for Ngôn ngữ / tiền tệ), gap 2
  Widget _val(String text, {bool chip = false, Color color = AppColors.muted, bool num = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      chip
          ? RallyChip(label: text, tone: ChipTone.court)
          : Text(
              text,
              style: num
                  ? AppText.num(13, color: color, weight: FontWeight.w600)
                  : AppText.small.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: color),
            ),
      const SizedBox(width: 2),
      const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
    ],
  );

  Future<void> _options(String title, String subtitle, List<(String, IconData?, Color?, Color?, String?)> opts, String current, ValueChanged<String> onPick) =>
      showRallySheet<void>(
        context,
        title: title,
        subtitle: subtitle,
        child: Builder(
          builder: (ctx) => Column(
            children: [
              for (final o in opts) ...[
                RallyCard(
                  tone: CardTone.flat,
                  color: o.$1 == current ? AppColors.court50 : null,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    onPick(o.$1);
                    _toast(context.l10n.settingsSaved(o.$1), Symbols.check_circle_rounded);
                    Future.delayed(const Duration(milliseconds: 220), () {
                      if (ctx.mounted) Navigator.pop(ctx);
                    });
                  },
                  child: Row(
                    children: [
                      if (o.$2 != null) ...[IconTile(icon: o.$2!, bg: o.$3!, fg: o.$4!, size: 36), const SizedBox(width: 12)],
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                            children: [
                              TextSpan(text: o.$1),
                              if (o.$5 != null)
                                TextSpan(
                                  text: ' · ${o.$5}',
                                  style: AppText.small.copyWith(fontWeight: FontWeight.w500),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Icon(
                        o.$1 == current ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                        color: o.$1 == current ? AppColors.court600 : AppColors.ink300,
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

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final l = context.l10n;
    final remind = _remind ?? l.settingsRemind2h;
    final eloVis = _eloVis ?? l.settingsEloVisMembers;
    final notiMeta = [
      (Symbols.sports_tennis_rounded, AppColors.court100, AppColors.court600, l.settingsNotiSessions, l.settingsNotiSessionsSub),
      (Symbols.account_balance_wallet_rounded, AppColors.gold100, AppColors.goldText, l.settingsNotiFund, l.settingsNotiFundSub),
      (Symbols.forum_rounded, AppColors.court100, AppColors.court600, l.settingsNotiFeed, l.settingsNotiFeedSub),
    ];
    final sections = <Widget>[
      _accountCard(me),
      _group(
        l.commonNotifications,
        trailing: Text(l.settingsNotiEnabledCount(_noti.where((e) => e).length), style: AppText.num(11, color: AppColors.court600)),
        [
          for (var i = 0; i < 3; i++)
            SettingRow(
              tileSize: 36,
              icon: notiMeta[i].$1,
              bg: notiMeta[i].$2,
              fg: notiMeta[i].$3,
              title: notiMeta[i].$4,
              subtitle: notiMeta[i].$5,
              onTap: () => _setNoti(i, !_noti[i]),
              trailing: RallyToggle(value: _noti[i], onChanged: (v) => _setNoti(i, v)),
            ),
          SettingRow(
            tileSize: 36,
            icon: Symbols.alarm_rounded,
            bg: AppColors.court100,
            fg: AppColors.court600,
            title: l.settingsRemindTitle,
            trailing: _val(remind, chip: true),
            onTap: () => _options(
              l.settingsRemindTitle,
              l.settingsRemindSub,
              [
                (l.settingsRemind30m, null, null, null, null),
                (l.settingsRemind1h, null, null, null, null),
                (l.settingsRemind2h, null, null, null, null),
                (l.settingsRemind4h, null, null, null, l.settingsRemind4hNote),
              ],
              remind,
              (v) => setState(() => _remind = v),
            ),
          ),
        ],
      ),
      _group(l.settingsPrivacy, [
        SettingRow(
          tileSize: 36,
          icon: Symbols.workspace_premium_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsEloVisTitle,
          trailing: _val(eloVis),
          onTap: () => _options(
            l.settingsEloVisTitle,
            l.settingsEloVisSub,
            [
              (l.settingsEloVisEveryone, Symbols.public_rounded, AppColors.court100, AppColors.court600, null),
              (l.settingsEloVisMembers, Symbols.groups_rounded, AppColors.lime100, AppColors.limeText, null),
              (l.settingsEloVisOnlyMe, Symbols.lock_rounded, AppColors.ink100, AppColors.ink700, null),
            ],
            eloVis,
            (v) => setState(() => _eloVis = v),
          ),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.person_search_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsDiscoverTitle,
          subtitle: l.settingsDiscoverSub,
          onTap: () => _setDiscover(!_discover),
          trailing: RallyToggle(value: _discover, onChanged: _setDiscover),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.group_add_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsAllowInvite,
          trailing: _val(l.settingsEloVisEveryone),
          onTap: () => _toast(l.settingsAllowInviteToast, Symbols.group_add_rounded),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.block_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsBlockList,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RallyChip(label: l.settingsBlockedCount),
              const SizedBox(width: 2),
              const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
            ],
          ),
          onTap: () => _toast(l.settingsNoBlocked, Symbols.block_rounded),
        ),
      ]),
      _group(l.settingsApp, [
        SettingRow(
          tileSize: 36,
          icon: Symbols.language_rounded,
          bg: AppColors.lime100,
          fg: AppColors.limeText,
          title: l.profileLanguage,
          trailing: _val(l.settingsLanguageValue, color: AppColors.ink900),
          onTap: () => _toast(l.accountEnglishLater, Symbols.translate_rounded),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.ink100)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const IconTile(icon: Symbols.contrast_rounded, bg: AppColors.court100, fg: AppColors.court600, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.settingsTheme, style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
                        Text(l.settingsThemeSub, style: AppText.small),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              RichSegmented<String>(
                items: [
                  SegItem('light', l.settingsThemeLight, icon: Symbols.light_mode_rounded),
                  SegItem('system', l.settingsThemeSystem, icon: Symbols.brightness_auto_rounded),
                  SegItem('dark', l.settingsThemeDark, icon: Symbols.dark_mode_rounded, disabled: true, trailing: _soonChip()),
                ],
                value: _theme,
                onChanged: (v) {
                  if (v == _theme) return;
                  setState(() => _theme = v);
                  _toast(v == 'system' ? l.settingsThemeSystemToast : l.settingsThemeLightToast, Symbols.contrast_rounded);
                },
              ),
            ],
          ),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.payments_rounded,
          bg: AppColors.court100,
          fg: AppColors.court600,
          title: l.settingsCurrency,
          trailing: _val('VND (₫)', color: AppColors.ink900, num: true),
          onTap: () => _toast(l.settingsCurrencyToast, Symbols.payments_rounded),
        ),
      ]),
      _group(l.settingsSupport, [
        for (final s in [
          (Symbols.help_center_rounded, l.settingsHelpCenter, l.settingsHelpCenterToast),
          (Symbols.bug_report_rounded, l.settingsFeedback, l.settingsFeedbackToast),
          (Symbols.description_rounded, l.settingsTerms, l.settingsTermsToast),
          (Symbols.shield_rounded, l.settingsPrivacyPolicy, l.settingsPrivacyPolicyToast),
        ])
          SettingRow(tileSize: 36, icon: s.$1, bg: AppColors.ink100, fg: AppColors.ink700, title: s.$2, onTap: () => _toast(s.$3, s.$1)),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.ink100)),
          ),
          child: Row(
            children: [
              Expanded(child: Text(l.settingsAppVersion, style: AppText.small)),
              Text(
                l.settingsAppVersionValue,
                style: AppText.num(12, color: AppColors.muted, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ]),
      if (ref.watch(authControllerProvider.select((s) => s.status)) == AuthStatus.signedIn) _group(l.settingsSecurity, [const BiometricToggleRow()]),
      _group(l.settingsAccount, color: AppColors.coral600, [
        SettingRow(
          key: const Key('settings_sign_in_methods'),
          tileSize: 36,
          icon: Symbols.passkey_rounded,
          bg: AppColors.court100,
          fg: AppColors.court600,
          title: l.settingsSignInMethods,
          subtitle: l.settingsSignInMethodsSub,
          onTap: () => context.push('/me/settings/sign-in-methods'),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.logout_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.profileLogout,
          onTap: () => showLogoutSheet(context, subtitle: l.settingsLogoutSubtitle, ink: true),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.devices_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsLogoutAll,
          subtitle: l.settingsLogoutAllSub,
          onTap: () => showLogoutAllSheet(context),
        ),
        SettingRow(
          tileSize: 36,
          icon: Symbols.delete_forever_rounded,
          bg: AppColors.coral100,
          fg: AppColors.coral600,
          title: l.settingsDeleteAccount,
          titleColor: AppColors.coral600,
          subtitle: l.settingsDeleteAccountSub,
          trailing: const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.coral200),
          onTap: () => _deleteSheet(me),
        ),
      ]),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'SmashClub',
        title: l.profileSettings,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/me'),
        actions: [
          RallyIconButton(
            icon: Symbols.help_outline_rounded,
            tooltip: l.settingsHelpTooltip,
            onPressed: () => _toast(l.settingsHelpCenterToast, Symbols.help_rounded),
          ),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i]
              .animate(delay: AppMotion.stagger * i)
              .fadeIn(duration: 500.ms, curve: AppMotion.easeOut)
              .slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _soonChip() => Container(
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(99)),
    child: Text(context.l10n.settingsSoon, style: AppText.smallStrong.copyWith(fontSize: 9.5, height: 1, color: AppColors.goldText)),
  );

  void _setNoti(int i, bool v) {
    setState(() => _noti[i] = v);
    _toast(v ? context.l10n.profileNotiOn : context.l10n.profileNotiOff, v ? Symbols.notifications_active_rounded : Symbols.notifications_off_rounded);
  }

  void _setDiscover(bool v) {
    setState(() => _discover = v);
    _toast(v ? context.l10n.settingsDiscoverOn : context.l10n.settingsDiscoverOff, v ? Symbols.visibility_rounded : Symbols.visibility_off_rounded);
  }

  // `.card.court-lines` + `active:scale-[.99]`
  Widget _accountCard(Player me) => PressScale(
    scale: .99,
    onTap: () => context.push('/me/edit'),
    child: Container(
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card), boxShadow: AppShadows.card),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: CustomPaint(
          painter: const _GridLinesPainter(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(16)),
                      child: Text(
                        me.initials,
                        style: AppText.num(18, color: AppColors.lime400, weight: FontWeight.w800),
                      ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.court600,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Symbols.sports_tennis_rounded, size: 13, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              me.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.h3.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 6),
                          RallyChip(
                            label: me.tier,
                            tone: ChipTone.gold,
                            leading: const Icon(Symbols.military_tech_rounded, fill: 1, size: 14, color: AppColors.goldText),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          style: AppText.small,
                          children: [
                            TextSpan(
                              text: ProfileMock.phoneMasked,
                              style: AppText.num(12, color: AppColors.ink700, weight: FontWeight.w600),
                            ),
                            const TextSpan(text: ' · Google'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(99)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.profileEdit, style: AppText.smallStrong.copyWith(fontSize: 13, color: AppColors.court700)),
                      const SizedBox(width: 4),
                      const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court700),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  void _deleteSheet(Player me) => showRallySheet<void>(
    context,
    title: context.l10n.settingsDeleteTitle(me.name),
    subtitle: context.l10n.settingsDeleteIrreversible,
    child: _DeleteAccount(clubs: [Canon.smashers, Canon.phuMyHung]),
  );
}

class _DeleteAccount extends ConsumerStatefulWidget {
  const _DeleteAccount({required this.clubs});
  final List<ClubSummary> clubs;
  @override
  ConsumerState<_DeleteAccount> createState() => _DeleteAccountState();
}

/// Signed in → real flow (F02 UC-02-08): step-up OTP to the account's phone (or verified email when there
/// is no phone, F01 UC-01-08), then DELETE /me.
/// Signed out (prototype preview by URL) → the original mock behaviour.
class _DeleteAccountState extends ConsumerState<_DeleteAccount> {
  final _c = TextEditingController();
  final _otp = TextEditingController();
  bool _ok = false;
  bool _busy = false;
  StepUpChallenge? _stepUp;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    _otp.dispose();
    super.dispose();
  }

  bool get _signedIn => ref.read(authControllerProvider).status == AuthStatus.signedIn;

  void _leave(String msg) {
    final router = GoRouter.of(context);
    final messengerCtx = Navigator.of(context, rootNavigator: true).context;
    Navigator.pop(context);
    showRallyToast(messengerCtx, msg, icon: Symbols.delete_forever_rounded);
    Future.delayed(const Duration(milliseconds: 700), () => router.go('/splash'));
  }

  Future<void> _delete() async {
    if (!_signedIn) return _leave(context.l10n.settingsDeletedToast);
    final ctrl = ref.read(authControllerProvider.notifier);
    final user = ref.read(authControllerProvider).user;
    final hasChannel = user?.phoneMasked != null || (user?.email != null && user!.emailVerified);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (hasChannel && _stepUp == null) {
        final ch = await ctrl.startDeletionStepUp();
        if (mounted) setState(() => _stepUp = ch);
        return;
      }
      await ctrl.deleteAccount(confirm: _c.text.trim(), stepUp: _stepUp, otp: _stepUp == null ? null : _otp.text.trim());
      if (mounted) _leave(context.l10n.settingsDeletedToast);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, toApiException(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (!_signedIn)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.notification_important_rounded, size: 18, color: AppColors.gold600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: AppText.body.copyWith(fontSize: 12.5),
                        children: [
                          TextSpan(text: context.l10n.settingsDeleteAdminPrefix),
                          TextSpan(
                            text: context.l10n.settingsDeleteAdminClubs(widget.clubs.length),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: context.l10n.settingsDeleteAdminSuffix),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final c in widget.clubs) ...[
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/clubs/${c.id}/members/TK/access');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: c.primary ? AppColors.lime400 : AppColors.ink900, borderRadius: BorderRadius.circular(12)),
                            child: Text(c.monogram, style: AppText.num(11, color: c.primary ? AppColors.ink900 : AppColors.lime400)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: AppText.label),
                                Text(context.l10n.settingsClubRoleMembers(c.myRole.label, c.members), style: AppText.small.copyWith(fontSize: 11.5)),
                              ],
                            ),
                          ),
                          Text(context.l10n.settingsTransfer, style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                          const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      const SizedBox(height: 12),
      for (final l in [
        (Symbols.close_rounded, AppColors.coral500, context.l10n.settingsDeleteEffect1),
        (Symbols.close_rounded, AppColors.coral500, context.l10n.settingsDeleteEffect2),
        (Symbols.info_rounded, AppColors.ink400, context.l10n.settingsDeleteEffect3),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(l.$1, size: 15, color: l.$2),
              const SizedBox(width: 8),
              Expanded(child: Text(l.$3, style: AppText.small.copyWith(fontSize: 12.5))),
            ],
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: AppText.label,
                children: [
                  TextSpan(text: context.l10n.settingsDeleteTypePrefix),
                  TextSpan(
                    text: context.l10n.settingsDeleteConfirmWord,
                    style: AppText.label.copyWith(color: AppColors.coral600),
                  ),
                  TextSpan(text: context.l10n.settingsDeleteTypeSuffix),
                ],
              ),
            ),
          ),
          Text(context.l10n.settingsRequired, style: AppText.small),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        controller: _c,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        style: AppText.bodyStrong.copyWith(letterSpacing: 2),
        decoration: InputDecoration(
          hintText: context.l10n.settingsDeleteConfirmWord,
          suffixIcon: _ok ? const Icon(Symbols.check_circle_rounded, fill: 1, color: AppColors.coral500) : null,
        ),
        onChanged: (v) => setState(() => _ok = v.trim().toUpperCase() == 'XOÁ'),
      ),
      if (_stepUp != null) ...[
        const SizedBox(height: 12),
        Text(context.l10n.settingsDeleteOtpPrompt(_stepUp!.destination), style: AppText.label),
        const SizedBox(height: 6),
        TextField(
          key: const Key('delete_otp'),
          controller: _otp,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          style: AppText.num(18, weight: FontWeight.w600).copyWith(letterSpacing: 6),
          decoration: InputDecoration(
            hintText: '••••••',
            counterText: '',
            helperText: _stepUp!.debugCode == null ? null : context.l10n.settingsDeleteDemoCode(_stepUp!.debugCode!),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(
          _error!,
          key: const Key('delete_error'),
          style: AppText.smallStrong.copyWith(color: AppColors.coral600),
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: context.l10n.settingsDeleteForever,
              icon: Symbols.delete_rounded,
              variant: ButtonVariant.danger,
              onPressed: _ok && !_busy && (_stepUp == null || _otp.text.trim().length == 6) ? _delete : null,
            ),
          ),
        ],
      ),
    ],
  );
}

/// `.court-lines::after`: 1px ink 5% grid every 56px at 70% opacity.
class _GridLinesPainter extends CustomPainter {
  const _GridLinesPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x0B0B1026);
    for (double x = 0; x < size.width; x += 56) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), p);
    }
    for (double y = 0; y < size.height; y += 56) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
