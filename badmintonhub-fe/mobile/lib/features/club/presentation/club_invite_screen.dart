// Mời vào CLB — mirrors prototype/pages/club/club-invite.html: QR thật (qr_flutter) + logo + tia quét,
// mã 6 ký tự lật, sao chép link, chia sẻ, cài đặt mã và sheet "Tạo mã mới".
// Signed in: GET /clubs/{id}/invite · POST /invites/{id}:regenerate · PATCH /invites/{id} · PATCH /clubs/{id} (If-Match).
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart';
import '../data/club_mock.dart';
import '../data/club_models.dart';
import '../data/club_providers.dart';
import 'widgets/club_async.dart';
import 'widgets/club_controls.dart';
import 'widgets/club_monogram.dart';

(IconData, String, String) _modeInfo(AppLocalizations l, JoinMode m) => switch (m) {
      JoinMode.open => (Symbols.lock_open_rounded, l.clubInviteModeOpenTitle, l.clubInviteModeOpenDesc),
      JoinMode.approve => (Symbols.how_to_reg_rounded, l.clubInviteModeApproveTitle, l.clubInviteModeApproveDesc),
      JoinMode.invite => (Symbols.qr_code_2_rounded, l.clubInviteModeInviteTitle, l.clubInviteModeInviteDesc),
    };

class ClubInviteScreen extends ConsumerStatefulWidget {
  const ClubInviteScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ClubInviteScreen> createState() => _ClubInviteScreenState();
}

class _ClubInviteScreenState extends ConsumerState<ClubInviteScreen> {
  final _rand = math.Random.secure();
  ClubInviteData? _src;
  ClubInviteData? _data;
  late ClubInviteInfo _info;
  bool _isNew = false;
  bool _ready = false;
  late String _code;
  late JoinMode _mode;
  late int _uses;
  int _expDays = 7;
  int _max = 0;
  bool _listed = true;
  int _regen = 0;
  int _copyPop = 0;
  bool _linkCopied = false;
  bool _regenBusy = false;

  bool get _live => ref.read(clubLiveModeProvider) == true;

  String get _link => _live && _data != null ? _data!.link : 'https://smashclub.app/c/$_code';

  String _randomCode() => List.generate(6, (_) => clubCodeAlphabet[_rand.nextInt(clubCodeAlphabet.length)]).join();

  /// Copies the provider snapshot (server or preview) into the editable local state.
  void _sync(ClubInviteData d) {
    _src = d;
    _data = d;
    _info = d.info;
    Object? extra;
    try {
      extra = GoRouterState.of(context).extra;
    } catch (_) {}
    final map = extra is Map ? extra : null;
    if (map != null && map['new'] == true) {
      _isNew = true;
      if (!_live) {
        final pal = MonoPalettes.swatches[(map['palette'] as int? ?? 0).clamp(0, MonoPalettes.swatches.length - 1)];
        final mode = JoinMode.values.firstWhere((m) => m.name == map['mode'], orElse: () => JoinMode.approve);
        _info = ClubInviteInfo(
          id: widget.id,
          name: map['name'] as String? ?? context.l10n.clubCreateDefaultName,
          mono: map['mono'] as String? ?? 'CLB',
          palette: pal,
          code: _randomCode(),
          mode: mode,
          uses: 0,
          pending: 0,
          pendingWho: context.l10n.clubInviteNoOneYet,
        );
      }
    }
    _code = _info.code;
    _mode = _info.mode;
    _uses = _info.uses;
    _listed = d.club?.listed ?? _mode != JoinMode.invite;
    _max = d.maxUses ?? 0;
    final exp = d.expiresAt;
    final left = exp?.difference(_live ? DateTime.now() : Canon.today);
    _expDays = exp == null ? 0 : (left!.inHours <= 24 ? 1 : (left.inDays <= 7 ? 7 : 30));
    _ready = true;
  }

  void _copy(String text) => Clipboard.setData(ClipboardData(text: text));

  void _toast(Object e) => showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);

  Future<void> _askRegen() async {
    final ok = await showRallySheet<bool>(
      context,
      title: context.l10n.clubInviteRegenTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: AppColors.coral100, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Symbols.autorenew_rounded, size: 30, color: AppColors.coral600),
            ),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.muted),
              children: [
                TextSpan(text: context.l10n.clubInviteRegenOldCode),
                TextSpan(text: _code, style: AppText.num(13.5)),
                TextSpan(text: context.l10n.clubInviteRegenWill),
                TextSpan(text: context.l10n.clubInviteRegenStopNow, style: AppText.bodyStrong.copyWith(fontSize: 13.5, color: AppColors.coral600)),
                TextSpan(text: context.l10n.clubInviteRegenTail),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.history_rounded, size: 18, color: AppColors.court600),
                const SizedBox(width: 10),
                Expanded(child: Text(context.l10n.clubInviteRegenNote, style: AppText.body.copyWith(fontSize: 12.5, color: AppColors.ink700))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Builder(
            builder: (ctx) => Row(
              children: [
                Expanded(
                  child: RallyButton(label: context.l10n.commonCancel, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => Navigator.of(ctx).pop(false)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 15,
                  child: RallyButton(
                    label: context.l10n.clubInviteRegenConfirm,
                    icon: Symbols.autorenew_rounded,
                    variant: ButtonVariant.danger,
                    size: ButtonSize.lg,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final old = _code;
    String n;
    if (_live && _data?.inviteId != null) {
      setState(() => _regenBusy = true);
      try {
        final next = await ref.read(clubActionsProvider).regenerateInvite(_data!);
        _data = next;
        n = next.info.code;
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _regenBusy = false);
        return _toast(e);
      }
    } else {
      n = _randomCode();
      while (n == old) {
        n = _randomCode();
      }
      await Future<void>.delayed(300.ms);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _regenBusy = false;
      _code = n;
      _uses = 0;
      _regen++;
    });
    showRallyToast(context, context.l10n.clubInviteRegenToast(_code, old), icon: Symbols.autorenew_rounded);
  }

  /// PATCH /clubs/{id} (If-Match = the version we read); false → caller reverts its optimistic change.
  Future<bool> _patchClub(Map<String, dynamic> body) async {
    final club = _data?.club;
    if (!_live || club == null) return true;
    try {
      final next = await ref.read(clubActionsProvider).patchClub(club, body);
      _data = _data!.copyWith(club: next);
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      _toast(e);
      if (e.code == 'VERSION_CONFLICT') ref.invalidate(clubInviteProvider(widget.id));
      return false;
    }
  }

  /// PATCH /invites/{id} for expiry / max uses.
  Future<bool> _patchInvite(Map<String, dynamic> body) async {
    final d = _data;
    if (!_live || d?.inviteId == null) return true;
    try {
      _data = await ref.read(clubActionsProvider).patchInvite(d!, body);
      return true;
    } on ApiException catch (e) {
      if (mounted) _toast(e);
      return false;
    }
  }

  Future<void> _setMode(JoinMode m) async {
    if (m == _mode) return;
    final (prevMode, prevListed) = (_mode, _listed);
    setState(() {
      final wasInvite = _mode == JoinMode.invite;
      _mode = m;
      if (m == JoinMode.invite) _listed = false;
      if (wasInvite && m != JoinMode.invite) _listed = true;
    });
    if (!await _patchClub({'join_mode': apiJoinModeOf(m), 'listed': _listed})) {
      if (mounted) {
        setState(() {
          _mode = prevMode;
          _listed = prevListed;
        });
      }
      return;
    }
    if (mounted) showRallyToast(context, context.l10n.clubInviteModeChanged(m.label), icon: _modeInfo(context.l10n, m).$1);
  }

  Future<void> _setListed(bool v) async {
    setState(() => _listed = v);
    if (!await _patchClub({'listed': v})) {
      if (mounted) setState(() => _listed = !v);
      return;
    }
    if (mounted) {
      showRallyToast(context, v ? context.l10n.clubInviteListedOnToast : context.l10n.clubInviteListedOffToast, icon: v ? Symbols.visibility_rounded : Symbols.visibility_off_rounded);
    }
  }

  Future<void> _setExpiry(int days) async {
    final prev = _expDays;
    setState(() => _expDays = days);
    final ok = await _patchInvite({
      'expires_in': switch (days) {
        1 => '24h',
        7 => '7d',
        30 => '30d',
        _ => 'never',
      },
    });
    if (!ok && mounted) setState(() => _expDays = prev);
  }

  Future<void> _setMax(int n) async {
    final prev = _max;
    setState(() => _max = n);
    final ok = await _patchInvite({'max_uses': n == 0 ? null : n});
    if (!ok && mounted) setState(() => _max = prev);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(clubInviteProvider(widget.id));
    final d = async.value;
    if (d != null && !identical(d, _src)) _sync(d);
    if (!_ready) {
      return Scaffold(
        appBar: RallyAppBar(title: context.l10n.clubInviteTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/clubs')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          if (async.hasError) ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(clubInviteProvider(widget.id))) else const ClubSkeleton(cards: 2),
        ]),
      );
    }
    final mi = _modeInfo(context.l10n, _mode);
    // Live: the server's expiry (updated by PATCH); preview: relative to CANON's "today".
    final exp = _live ? _data?.expiresAt : (_expDays == 0 ? null : Canon.today.add(Duration(days: _expDays)));
    final sections = <Widget>[
      if (_isNew) _banner(),
      _hero(mi),
      _share(),
      _stats(exp),
      _settings(mi),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Symbols.shield_lock_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(context.l10n.clubInvitePrivacyNote, style: AppText.small.copyWith(fontSize: 11.5))),
        ]),
      ),
    ];
    return IconTheme.merge(
      // Material Symbols at wght 500 like the prototype's `.ms` (core icons default to 400).
      data: const IconThemeData(weight: 500),
      child: Scaffold(
      appBar: RallyAppBar(
        kicker: _info.name,
        title: context.l10n.clubInviteTitle,
        showBack: true,
        onBack: () => _isNew ? context.go('/clubs') : (context.canPop() ? context.pop() : context.go('/clubs')),
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: context.l10n.commonShare,
            onPressed: () {
              _copy(_link);
              showRallyToast(context, context.l10n.clubInviteShareLinkCopied, icon: Symbols.link_rounded);
            },
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(children: [
        Expanded(child: RallyButton(label: context.l10n.clubInviteSaveImage, icon: Symbols.download_rounded, variant: ButtonVariant.ghost, size: ButtonSize.lg, onPressed: () => showRallyToast(context, context.l10n.clubInviteImageSaved, icon: Symbols.download_rounded))),
        Expanded(child: RallyButton(label: context.l10n.clubInvitePrintPoster, icon: Symbols.print_rounded, variant: ButtonVariant.ink, size: ButtonSize.lg, onPressed: () => showRallyToast(context, context.l10n.clubInvitePrintingPoster, icon: Symbols.print_rounded))),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
            child: Reveal(index: i, child: sections[i]),
          ),
      ]),
    ),
    );
  }

  Widget _banner() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.lime100, AppColors.court100]), borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          const IconTile(icon: Symbols.celebration_rounded, bg: AppColors.ink900, fg: AppColors.lime400, size: 48, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.clubInviteCreatedTitle, style: AppText.h3),
              Text(context.l10n.clubInviteCreatedBody, style: AppText.small.copyWith(color: AppColors.ink600)),
            ]),
          ),
        ]),
      ).animate(delay: 200.ms).slideY(begin: -.3, end: 0, duration: 800.ms, curve: AppMotion.spring).scaleXY(begin: .94, end: 1).fadeIn();

  Widget _hero((IconData, String, String) mi) => RallyHeroCard(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(children: [
          Row(children: [
            ClubMonogram(text: _info.mono, palette: _info.palette, size: 48, onDark: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_info.name, style: AppText.h3.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                AnimatedSwitcher(
                  duration: AppMotion.fast,
                  child: Row(key: ValueKey(_mode), children: [
                    Icon(mi.$1, size: 15, color: Colors.white60),
                    const SizedBox(width: 4),
                    Flexible(child: Text(mi.$2, style: AppText.small.copyWith(height: 1.5, color: Colors.white60))),
                  ]),
                ),
              ]),
            ),
            RallyButton(label: context.l10n.clubInviteNewCode, icon: Symbols.autorenew_rounded, variant: ButtonVariant.glass, size: ButtonSize.sm, loading: _regenBusy, onPressed: _regenBusy ? null : _askRegen),
          ]),
          _QrStage(data: _link, regen: _regen),
          const SizedBox(height: 8),
          Text(context.l10n.clubInviteScanHint, textAlign: TextAlign.center, style: AppText.small.copyWith(fontSize: 11.5, color: Colors.white.withValues(alpha: .55))),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: context.l10n.clubInviteCopyCodeLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _copy(_code);
                HapticFeedback.selectionClick();
                setState(() => _copyPop++);
                showRallyToast(context, context.l10n.clubInviteCodeCopied(_code), icon: Symbols.content_copy_rounded);
              },
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < _code.length; k++) ...[
                    if (k > 0) const SizedBox(width: 6),
                    _CodeChar(ch: _code[k], index: k, flipKey: _regen, popKey: _copyPop),
                  ],
                ]),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Symbols.content_copy_rounded, size: 14, color: Colors.white60),
                  const SizedBox(width: 4),
                  Text(context.l10n.clubInviteTapToCopy, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white60)),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          GlassPanel(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(children: [
              const Icon(Symbols.link_rounded, size: 18, color: AppColors.lime400),
              const SizedBox(width: 8),
              Expanded(child: Text(_link.replaceFirst('https://', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.num(13, weight: FontWeight.w500, color: Colors.white.withValues(alpha: .85)))),
              GestureDetector(
                onTap: () {
                  _copy(_link);
                  setState(() => _linkCopied = true);
                  showRallyToast(context, context.l10n.clubInviteLinkCopied, icon: Symbols.link_rounded);
                  Future.delayed(1800.ms, () {
                    if (mounted) setState(() => _linkCopied = false);
                  });
                },
                child: AnimatedContainer(
                  duration: AppMotion.fast,
                  constraints: const BoxConstraints(minWidth: 104),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: _linkCopied ? AppColors.lime400 : Colors.white, borderRadius: BorderRadius.circular(AppRadius.buttonSm)),
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: 350.ms,
                      switchInCurve: AppMotion.spring,
                      transitionBuilder: (c, a) => SlideTransition(
                        position: Tween(begin: Offset(0, c.key == const ValueKey(true) ? 1.2 : -1.2), end: Offset.zero).animate(a),
                        child: FadeTransition(opacity: a, child: c),
                      ),
                      child: Row(
                        key: ValueKey(_linkCopied),
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_linkCopied ? Symbols.check_rounded : Symbols.content_copy_rounded, size: 17, color: AppColors.ink900),
                          const SizedBox(width: 6),
                          Text(_linkCopied ? context.l10n.clubInviteCopied : context.l10n.commonCopy, style: AppText.button.copyWith(fontSize: 13, color: AppColors.ink900)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      );

  Widget _share() {
    Widget tile(Widget icon, Color bg, String label, VoidCallback onTap, {Gradient? gradient}) => Expanded(
          child: Semantics(
            button: true,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(children: [
                Container(width: 50, height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: gradient == null ? bg : null, gradient: gradient, borderRadius: BorderRadius.circular(16)), child: icon),
                const SizedBox(height: 6),
                Text(label, style: AppText.smallStrong.copyWith(fontSize: 11.5)),
              ]),
            ),
          ),
        );
    return RallyCard(
      child: Row(children: [
        tile(Text('Zalo', style: AppText.label.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF0068FF))), AppColors.court100, 'Zalo',
            () => showRallyToast(context, context.l10n.clubInviteOpeningApp('Zalo'), icon: Symbols.send_rounded)),
        tile(const Icon(Symbols.chat_rounded, fill: 1, color: Color(0xFF5B3FD1)), AppColors.ink100, 'Messenger', () => showRallyToast(context, context.l10n.clubInviteOpeningApp('Messenger'), icon: Symbols.send_rounded),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFEDE7FF), AppColors.coral100])),
        tile(const Icon(Symbols.ios_share_rounded, color: AppColors.ink900), AppColors.ink100, context.l10n.commonOther, () {
          _copy(_link);
          showRallyToast(context, context.l10n.clubInviteShareLinkCopied, icon: Symbols.link_rounded);
        }),
        tile(const Icon(Symbols.group_rounded, color: AppColors.limeText), AppColors.lime100, context.l10n.commonMembers, () => context.go('/clubs/${widget.id}/members')),
      ]),
    );
  }

  Widget _stats(DateTime? exp) {
    Widget card(IconData ic, String k, Widget v, Widget sub, {VoidCallback? onTap}) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(12),
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(ic, size: 14, color: AppColors.muted),
                const SizedBox(width: 4),
                Flexible(child: Text(k, style: AppText.small.copyWith(fontSize: 11, height: 1.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 2),
              SizedBox(height: 30, child: Align(alignment: Alignment.centerLeft, child: v)),
              sub,
            ]),
          ),
        );
    final pendingTap = (_live || _info.id == Canon.smashers.id) && !_isNew
        ? () => context.go('/clubs/${widget.id}/members')
        : () => showRallyToast(context, _info.pending > 0 ? context.l10n.clubInvitePendingToast(_info.pending, _info.name) : context.l10n.clubInviteNoRequests, icon: Symbols.how_to_reg_rounded);
    return Row(children: [
      card(
        Symbols.qr_code_scanner_rounded,
        context.l10n.clubInviteStatUsed,
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('$_uses', style: AppText.num(24)).animate(key: ValueKey('u$_uses')).scaleXY(begin: 1.3, end: 1, duration: 350.ms, curve: AppMotion.spring),
          Text(context.l10n.clubInviteStatTimesSuffix, style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
        ]),
        Text(_max == 0 ? context.l10n.clubInviteUnlimitedLower : context.l10n.clubInviteMaxUses(_max), style: AppText.small.copyWith(fontSize: 10.5)),
      ),
      const SizedBox(width: 10),
      card(
        Symbols.event_busy_rounded,
        context.l10n.clubInviteStatExpires,
        Text(exp == null ? context.l10n.clubInviteExpiryNone : fmtDateFull(exp), style: AppText.num(16)).animate(key: ValueKey('e$_expDays')).scaleXY(begin: 1.2, end: 1, duration: 350.ms, curve: AppMotion.spring),
        Text(_expDays == 0 ? context.l10n.clubInviteNoExpiryLower : (_expDays == 1 ? context.l10n.clubInvite24hLeft : context.l10n.clubInviteDaysLeft(_expDays)), style: AppText.small.copyWith(fontSize: 10.5)),
      ),
      const SizedBox(width: 10),
      card(
        Symbols.how_to_reg_rounded,
        context.l10n.commonPendingApproval,
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('${_info.pending}', style: AppText.num(24, color: AppColors.court600)),
          Flexible(child: Text(context.l10n.clubInviteStatRequestsSuffix, style: AppText.small.copyWith(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
        ]),
        Text(_info.pendingWho.isNotEmpty ? _info.pendingWho : (_info.pending > 0 ? context.l10n.clubInviteViewRequests(_info.pending) : context.l10n.clubInviteNoOneYet), style: AppText.smallStrong.copyWith(fontSize: 10.5, color: AppColors.court600), maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: pendingTap,
      ),
    ]);
  }

  Widget _settings((IconData, String, String) mi) {
    Widget grid<T>(List<(T, String)> items, T value, ValueChanged<T> onTap, List<int> flex) => Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              flex: flex[i],
              child: RallyChoiceChip(label: items[i].$2, selected: items[i].$1 == value, onTap: () => onTap(items[i].$1), height: 40, large: false, maxLines: 2, num: RegExp(r'^\d+$').hasMatch(items[i].$2)),
            ),
          ],
        ]);
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.l10n.clubInviteSettingsTitle, icon: Symbols.tune_rounded),
        Text(context.l10n.clubCreateJoinModeLabel, style: AppText.label.copyWith(fontSize: 13.5)),
        const SizedBox(height: 8),
        ClubSegmented<JoinMode>(
          segments: {JoinMode.open: context.l10n.commonOpen, JoinMode.approve: context.l10n.commonApprove, JoinMode.invite: context.l10n.clubCreateModeInvite},
          icons: const {JoinMode.open: Symbols.lock_open_rounded, JoinMode.approve: Symbols.how_to_reg_rounded, JoinMode.invite: Symbols.qr_code_2_rounded},
          value: _mode,
          onChanged: _setMode,
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(duration: AppMotion.fast, child: Text(mi.$3, key: ValueKey(_mode), style: AppText.small)),
        const SizedBox(height: 16),
        Text(context.l10n.clubInviteExpiryLabel, style: AppText.label.copyWith(fontSize: 13.5)),
        const SizedBox(height: 8),
        grid<int>([(1, context.l10n.clubInvite24h), (7, context.l10n.clubInviteDays(7)), (30, context.l10n.clubInviteDays(30)), (0, context.l10n.clubInviteNoExpiry)], _expDays, _setExpiry, const [10, 10, 10, 14]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text(context.l10n.clubInviteMaxUsesLabel, style: AppText.label.copyWith(fontSize: 13.5))),
          Text(context.l10n.clubInviteMaxUsesHint, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        grid<int>([(0, context.l10n.clubCreateEloUnlimited), (10, '10'), (25, '25'), (50, '50')], _max, _setMax, const [17, 10, 10, 10]),
        const SizedBox(height: 16),
        AnimatedOpacity(
          duration: AppMotion.fast,
          opacity: _mode == JoinMode.invite ? .55 : 1,
          child: Row(children: [
            const IconTile(icon: Symbols.travel_explore_rounded, bg: AppColors.court100, fg: AppColors.court600),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.l10n.clubCreateVisibleInSearch, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                Text(_mode == JoinMode.invite ? context.l10n.clubInviteListedOffInviteOnly : context.l10n.clubInviteListedDesc, style: AppText.small),
              ]),
            ),
            RallyToggle(
              value: _listed,
              onChanged: _mode == JoinMode.invite ? null : _setListed,
            ),
          ]),
        ),
      ]),
    );
  }
}

/// QR stage: halo, lime corners, white QR card with brand logo + scanning beam; bloom + burst on regenerate.
class _QrStage extends StatelessWidget {
  const _QrStage({required this.data, required this.regen});
  final String data;
  final int regen;
  static const _qr = 208.0;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x590B1026), blurRadius: 40, spreadRadius: -18, offset: Offset(0, 18))]),
      child: SizedBox(
        width: _qr,
        height: _qr,
        child: Stack(alignment: Alignment.center, children: [
          Semantics(
            label: context.l10n.clubInviteQrSemantics,
            child: QrImageView(
              data: data,
              size: _qr,
              padding: EdgeInsets.zero,
              errorCorrectionLevel: QrErrorCorrectLevel.H,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.ink900),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.ink900),
            ),
          ),
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(_qr * .22 * .24 + 5), border: Border.all(color: Colors.white, width: 5)),
            child: BrandMark(size: _qr * .22),
          ),
          if (!reduced)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: const LinearGradient(colors: [Color(0x00D4FF3A), AppColors.lime400, Color(0x00D4FF3A)]),
                  boxShadow: const [BoxShadow(color: Color(0xA6D4FF3A), blurRadius: 14, spreadRadius: 3)],
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 0, end: _qr - 3, duration: 1300.ms, curve: const Cubic(.45, 0, .55, 1)),
            ),
        ]),
      ),
    );
    // `.qr-stage`: padding 18/0/6 → 260px; halo centred on the stage, corners + QR card sit 6px lower.
    return SizedBox(
      height: 260,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Container(
          width: 270,
          height: 270,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [AppColors.lime400.withValues(alpha: .22), AppColors.lime400.withValues(alpha: 0)], stops: const [0, .65])),
        ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.08, duration: 2.seconds, curve: Curves.easeInOut).fade(begin: 1, end: .7),
        Transform.translate(offset: const Offset(0, 6), child: const SizedBox(width: 262, height: 262, child: CustomPaint(painter: _CornersPainter()))),
        if (regen > 0 && !reduced)
          Container(
            key: ValueKey('burst$regen'),
            width: 230,
            height: 230,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(40), border: Border.all(color: AppColors.lime400, width: 3)),
          ).animate().scaleXY(begin: .6, end: 1.5, duration: 900.ms, curve: AppMotion.easeOut).fadeOut(duration: 900.ms),
        Transform.translate(
          offset: const Offset(0, 6),
          child: card.animate(key: ValueKey('qr$regen')).scaleXY(begin: regen == 0 || reduced ? 1 : .5, end: 1, duration: 800.ms, curve: AppMotion.spring),
        ),
      ]),
    );
  }
}

class _CornersPainter extends CustomPainter {
  const _CornersPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.lime400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const l = 30.0, r = 12.0;
    final w = size.width, h = size.height;
    for (final (o, sx, sy) in [(Offset.zero, 1.0, 1.0), (Offset(w, 0), -1.0, 1.0), (Offset(0, h), 1.0, -1.0), (Offset(w, h), -1.0, -1.0)]) {
      final path = Path()
        ..moveTo(o.dx, o.dy + sy * l)
        ..lineTo(o.dx, o.dy + sy * r)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + sx * r, o.dy)
        ..lineTo(o.dx + sx * l, o.dy);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// One invite-code character with a 3D flip-in (re-plays when [flipKey] changes) and a pop on copy.
class _CodeChar extends StatelessWidget {
  const _CodeChar({required this.ch, required this.index, required this.flipKey, required this.popKey});
  final String ch;
  final int index;
  final int flipKey;
  final int popKey;
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withValues(alpha: .12))),
        child: Text(ch, style: AppText.num(26, color: AppColors.lime400)),
      )
          .animate(key: ValueKey('f$flipKey-$index$ch'), delay: (60 * index).ms)
          .custom(
            duration: 550.ms,
            curve: AppMotion.easeOut,
            builder: (_, v, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .004)
                ..rotateX((1 - v) * -1.75),
              child: Opacity(opacity: v.clamp(0, 1), child: child),
            ),
          )
          .animate(key: ValueKey('p$popKey'))
          .scaleXY(begin: popKey == 0 ? 1 : 1.18, end: 1, duration: 350.ms, curve: AppMotion.spring);
}
