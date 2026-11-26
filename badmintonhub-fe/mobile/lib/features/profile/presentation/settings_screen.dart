// Cài đặt — mirrors prototype/pages/profile/settings.html (route /me/settings). F02 UC-02-05 / UC-02-06.
// Data: GET /me (account card) and GET /me/settings; every switch / choice is an optimistic PATCH /me/settings that
// rolls back (with a toast) when the server refuses. Signed out → the CANON preview, nothing is sent.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../club/data/club_providers.dart' show clubLiveModeProvider;
import '../../club/presentation/widgets/club_async.dart';
import '../data/player_models.dart';
import '../data/profile_mock.dart';
import '../data/profile_providers.dart';
import '../data/settings_models.dart';
import '../data/settings_providers.dart';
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

/// One choice of an options sheet: API value, label, optional icon tile and note.
typedef _Opt = (String value, String label, IconData? icon, Color? bg, Color? fg, String? note);

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  void _toast(String m, IconData i) => showRallyToast(context, m, icon: i);

  bool get _live => ref.read(clubLiveModeProvider) == true;

  /// Optimistic PATCH /me/settings; [ok] toasts at once, a refusal rolls back and says why.
  Future<void> _patch(Map<String, dynamic> body, {String? ok, IconData icon = Symbols.check_circle_rounded}) async {
    final l = context.l10n;
    if (ok != null) _toast(ok, icon);
    try {
      await ref.read(mySettingsProvider.notifier).patch(body);
    } catch (e) {
      if (mounted) _toast(l.settingsSaveFailed(toApiException(e).message), Symbols.error_rounded);
    }
  }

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

  /// Radio sheet; [onPick] gets the chosen API value (not called when it is already the current one).
  Future<void> _options(String title, String subtitle, List<_Opt> opts, String current, ValueChanged<_Opt> onPick) => showRallySheet<void>(
    context,
    title: title,
    subtitle: subtitle,
    child: Builder(
      builder: (ctx) => Column(
        children: [
          for (final o in opts) ...[
            RallyCard(
              key: Key('settings_opt_${o.$1}'),
              tone: CardTone.flat,
              color: o.$1 == current ? AppColors.court50 : null,
              padding: const EdgeInsets.all(14),
              onTap: () {
                if (o.$1 != current) onPick(o);
                Future.delayed(const Duration(milliseconds: 220), () {
                  if (ctx.mounted) Navigator.pop(ctx);
                });
              },
              child: Row(
                children: [
                  if (o.$3 != null) ...[IconTile(icon: o.$3!, bg: o.$4!, fg: o.$5!, size: 36), const SizedBox(width: 12)],
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                        children: [
                          TextSpan(text: o.$2),
                          if (o.$6 != null)
                            TextSpan(
                              text: ' · ${o.$6}',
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

  String _remindLabel(int m) {
    final l = context.l10n;
    return switch (m) {
      30 => l.settingsRemind30m,
      60 => l.settingsRemind1h,
      240 => l.settingsRemind4h,
      _ => l.settingsRemind2h,
    };
  }

  List<_Opt> _eloOpts() {
    final l = context.l10n;
    return [
      ('public', l.settingsEloVisEveryone, Symbols.public_rounded, AppColors.court100, AppColors.court600, null),
      ('club_members', l.settingsEloVisMembers, Symbols.groups_rounded, AppColors.lime100, AppColors.limeText, null),
      ('private', l.settingsEloVisOnlyMe, Symbols.lock_rounded, AppColors.ink100, AppColors.ink700, null),
    ];
  }

  List<_Opt> _inviteOpts() {
    final l = context.l10n;
    return [
      ('anyone', l.settingsEloVisEveryone, Symbols.public_rounded, AppColors.court100, AppColors.court600, null),
      ('club_members', l.settingsInviteMembers, Symbols.groups_rounded, AppColors.lime100, AppColors.limeText, null),
      ('nobody', l.settingsInviteNobody, Symbols.block_rounded, AppColors.ink100, AppColors.ink700, null),
    ];
  }

  static String _label(List<_Opt> opts, String v) => (opts.where((o) => o.$1 == v).firstOrNull ?? opts.first).$2;

  /// "Giờ yên lặng": start, then end (24h); one PATCH with both.
  Future<void> _pickQuiet(QuietHours q) async {
    final l = context.l10n;
    TimeOfDay parse(String s) {
      final p = s.split(':');
      return TimeOfDay(hour: int.tryParse(p.first) ?? 22, minute: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
    }

    String hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    Widget h24(BuildContext c, Widget? child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!);
    final start = await showTimePicker(context: context, initialTime: parse(q.start), helpText: l.settingsQuietStart, builder: h24);
    if (start == null || !mounted) return;
    final end = await showTimePicker(context: context, initialTime: parse(q.end), helpText: l.settingsQuietEnd, builder: h24);
    if (end == null || !mounted) return;
    await _patch(
      {
        'notify': {
          'quiet_hours': {'enabled': true, 'start': hhmm(start), 'end': hhmm(end)},
        },
      },
      ok: l.settingsQuietHoursRange(hhmm(start), hhmm(end)),
      icon: Symbols.bedtime_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final live = ref.watch(clubLiveModeProvider) == true;
    final profile = ref.watch(myProfileProvider);
    final me = profile.value;
    final settingsAsync = ref.watch(mySettingsProvider);
    final s = settingsAsync.value;
    final sections = <Widget>[
      if (me != null)
        _accountCard(me, live)
      else if (profile.hasError)
        ClubErrorView(key: const Key('settings_profile_error'), error: profile.error!, onRetry: () => ref.invalidate(myProfileProvider))
      else
        const ClubSkeleton(key: Key('settings_profile_loading'), hero: false, cards: 1),
      if (s != null) ...[
        _notifications(s),
        _privacy(s, live),
        _app(s),
      ] else if (settingsAsync.hasError)
        ClubErrorView(key: const Key('settings_error'), error: settingsAsync.error!, onRetry: () => ref.invalidate(mySettingsProvider))
      else
        const ClubSkeleton(key: Key('settings_loading'), hero: false, cards: 3),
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
          onTap: () => showLogoutSheet(context, subtitle: live ? l.settingsLogoutSubtitleLive : l.settingsLogoutSubtitle, ink: true),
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
          onTap: () => _deleteSheet(me?.name ?? ''),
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

  /// Push groups (BR-02-17), reminder lead time (BR-02-19) and quiet hours (F11 BR-11-06).
  Widget _notifications(UserSettings s) {
    final l = context.l10n;
    final n = s.notify;
    final q = n.quietHours;
    final groups = [
      (Symbols.sports_tennis_rounded, AppColors.court100, AppColors.court600, l.settingsNotiSessions, l.settingsNotiSessionsSub, n.sessionsGroup, const ['session', 'match']),
      (Symbols.account_balance_wallet_rounded, AppColors.gold100, AppColors.goldText, l.settingsNotiFund, l.settingsNotiFundSub, n.fund, const ['fund']),
      (Symbols.forum_rounded, AppColors.court100, AppColors.court600, l.settingsNotiFeed, l.settingsNotiFeedSub, n.social, const ['social']),
    ];
    void setGroup(List<String> keys, bool v) => _patch(
      {
        'notify': {for (final k in keys) k: v},
      },
      ok: v ? l.profileNotiOn : l.profileNotiOff,
      icon: v ? Symbols.notifications_active_rounded : Symbols.notifications_off_rounded,
    );
    void setQuiet(bool v) => _patch(
      {
        'notify': {
          'quiet_hours': {'enabled': v},
        },
      },
      ok: v ? l.settingsQuietOnToast : l.settingsQuietOffToast,
      icon: Symbols.bedtime_rounded,
    );
    return _group(
      l.commonNotifications,
      trailing: Text(l.settingsNotiEnabledCount(n.enabledGroups), key: const Key('settings_noti_count'), style: AppText.num(11, color: AppColors.court600)),
      [
        for (final g in groups)
          SettingRow(
            key: Key('settings_noti_${g.$7.first}'),
            tileSize: 36,
            icon: g.$1,
            bg: g.$2,
            fg: g.$3,
            title: g.$4,
            subtitle: g.$5,
            onTap: () => setGroup(g.$7, !g.$6),
            trailing: RallyToggle(value: g.$6, onChanged: (v) => setGroup(g.$7, v)),
          ),
        SettingRow(
          key: const Key('settings_remind'),
          tileSize: 36,
          icon: Symbols.alarm_rounded,
          bg: AppColors.court100,
          fg: AppColors.court600,
          title: l.settingsRemindTitle,
          trailing: _val(_remindLabel(n.remindBeforeMin), chip: true),
          onTap: () => _options(
            l.settingsRemindTitle,
            l.settingsRemindSub,
            [for (final m in remindChoices) ('$m', _remindLabel(m), null, null, null, m == 240 ? l.settingsRemind4hNote : null)],
            '${n.remindBeforeMin}',
            (o) => _patch(
              {
                'notify': {'remind_before_min': int.parse(o.$1)},
              },
              ok: l.settingsSaved(o.$2),
            ),
          ),
        ),
        SettingRow(
          key: const Key('settings_quiet'),
          tileSize: 36,
          icon: Symbols.bedtime_rounded,
          bg: AppColors.ink100,
          fg: AppColors.ink700,
          title: l.settingsQuietHours,
          subtitle: q.enabled ? l.settingsQuietHoursRange(q.start, q.end) : l.settingsQuietHoursOff,
          onTap: () => _pickQuiet(q),
          trailing: RallyToggle(value: q.enabled, onChanged: setQuiet),
        ),
      ],
    );
  }

  /// UC-02-06: Elo visibility (BR-02-15), search (BR-02-13), invitations (BR-02-14), phone (BR-02-16).
  Widget _privacy(UserSettings s, bool live) {
    final l = context.l10n;
    final elo = _eloOpts(), invite = _inviteOpts();
    void setSearchable(bool v) => _patch(
      {'searchable': v},
      ok: v ? l.settingsDiscoverOn : l.settingsDiscoverOff,
      icon: v ? Symbols.visibility_rounded : Symbols.visibility_off_rounded,
    );
    void setPhone(bool v) => _patch({'phone_visible_to_club': v}, ok: l.settingsSaved(v ? l.profileEditShowPhoneOnLive : l.profileEditShowPhoneOffLive), icon: Symbols.call_rounded);
    return _group(l.settingsPrivacy, [
      SettingRow(
        key: const Key('settings_elo_visibility'),
        tileSize: 36,
        icon: Symbols.workspace_premium_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        title: l.settingsEloVisTitle,
        trailing: _val(_label(elo, s.eloVisibility)),
        onTap: () => _options(l.settingsEloVisTitle, l.settingsEloVisSub, elo, s.eloVisibility, (o) => _patch({'elo_visibility': o.$1}, ok: l.settingsSaved(o.$2))),
      ),
      SettingRow(
        key: const Key('settings_searchable'),
        tileSize: 36,
        icon: Symbols.person_search_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        title: l.settingsDiscoverTitle,
        subtitle: l.settingsDiscoverSub,
        onTap: () => setSearchable(!s.searchable),
        trailing: RallyToggle(value: s.searchable, onChanged: setSearchable),
      ),
      SettingRow(
        key: const Key('settings_invite_policy'),
        tileSize: 36,
        icon: Symbols.group_add_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        title: l.settingsAllowInvite,
        trailing: _val(_label(invite, s.invitePolicy)),
        onTap: () => _options(l.settingsAllowInvite, l.settingsInviteSub, invite, s.invitePolicy, (o) => _patch({'invite_policy': o.$1}, ok: l.settingsSaved(o.$2))),
      ),
      SettingRow(
        key: const Key('settings_phone_visible'),
        tileSize: 36,
        icon: Symbols.call_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        title: l.profileEditShowPhone,
        subtitle: s.phoneVisibleToClub ? l.profileEditShowPhoneOnLive : l.profileEditShowPhoneOffLive,
        onTap: () => setPhone(!s.phoneVisibleToClub),
        trailing: RallyToggle(value: s.phoneVisibleToClub, onChanged: setPhone),
      ),
      // No block API yet (UC-02-07, P1): signed in, the row says "Sắp có" instead of a made-up "0 người".
      SettingRow(
        key: const Key('settings_block_list'),
        tileSize: 36,
        icon: Symbols.block_rounded,
        bg: AppColors.ink100,
        fg: AppColors.ink700,
        title: l.settingsBlockList,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            live ? _soonChip() : RallyChip(label: l.settingsBlockedCount),
            const SizedBox(width: 2),
            const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
          ],
        ),
        onTap: () => _toast(live ? l.settingsBlockListSoonToast : l.settingsNoBlocked, Symbols.block_rounded),
      ),
    ]);
  }

  Widget _app(UserSettings s) {
    final l = context.l10n;
    return _group(l.settingsApp, [
      SettingRow(
        key: const Key('settings_language'),
        tileSize: 36,
        icon: Symbols.language_rounded,
        bg: AppColors.lime100,
        fg: AppColors.limeText,
        title: l.profileLanguage,
        // Only `vi` exists in the MVP; English answers "sắp có" from the sheet.
        trailing: _val(l.settingsLanguageValue, color: AppColors.ink900),
        onTap: () => showLanguageSheet(context, l.settingsLanguageValue),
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
              key: const Key('settings_theme'),
              items: [
                SegItem('light', l.settingsThemeLight, icon: Symbols.light_mode_rounded),
                SegItem('system', l.settingsThemeSystem, icon: Symbols.brightness_auto_rounded),
                SegItem('dark', l.settingsThemeDark, icon: Symbols.dark_mode_rounded, disabled: true, trailing: _soonChip()),
              ],
              value: s.theme,
              onChanged: (v) {
                if (v == s.theme) return;
                _patch({'theme': v}, ok: v == 'system' ? l.settingsThemeSystemToast : l.settingsThemeLightToast, icon: Symbols.contrast_rounded);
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
    ]);
  }

  Widget _soonChip() => Container(
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(99)),
    child: Text(context.l10n.settingsSoon, style: AppText.smallStrong.copyWith(fontSize: 9.5, height: 1, color: AppColors.goldText)),
  );

  /// Account line: masked phone (or my email) and the linked social providers. Preview: the CANON sample.
  String _contactLine(MyProfile me, bool live) {
    if (!live) return ProfileMock.phoneMasked;
    final d = me.details;
    return d.phoneMasked ?? d.email ?? context.l10n.settingsNoContact;
  }

  String _providersLine(bool live) {
    if (!live) return ' · Google';
    final p = ref.watch(authControllerProvider.select((s) => s.user?.providers)) ?? const [];
    return [if (p.contains('google')) 'Google', if (p.contains('facebook')) 'Facebook'].map((e) => ' · $e').join();
  }

  // `.card.court-lines` + `active:scale-[.99]`
  Widget _accountCard(MyProfile me, bool live) => PressScale(
    scale: .99,
    onTap: () => context.push('/me/edit'),
    child: Container(
      key: const Key('settings_account'),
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
                          if (me.rating != null && me.rating!.tierName.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            RallyChip(
                              label: me.rating!.tierName,
                              tone: ChipTone.gold,
                              leading: const Icon(Symbols.military_tech_rounded, fill: 1, size: 14, color: AppColors.goldText),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          style: AppText.small,
                          children: [
                            TextSpan(
                              text: _contactLine(me, live),
                              style: AppText.num(12, color: AppColors.ink700, weight: FontWeight.w600),
                            ),
                            TextSpan(text: _providersLine(live)),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

  void _deleteSheet(String name) => showRallySheet<void>(
    context,
    title: context.l10n.settingsDeleteTitle(name),
    subtitle: context.l10n.settingsDeleteIrreversible,
    // The admin-role warning is preview only: signed in, DELETE /me answers ROLE_TRANSFER_REQUIRED itself.
    child: _DeleteAccount(clubs: _live ? const [] : const [Canon.smashers, Canon.phuMyHung]),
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
