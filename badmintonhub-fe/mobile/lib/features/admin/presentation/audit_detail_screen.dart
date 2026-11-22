// Chi tiết bản ghi audit — mirrors prototype/pages/admin/audit-detail.html (CANON #AUD-88219).
// Diff trước/sau, xác thực & thiết bị, chuỗi hash phối cảnh 3D, "Xác minh toàn vẹn" kiểm tra từng khối.
// Signed in: GET /clubs/{id}/audit-logs/{aid} (row + chain neighbours) · POST …/audit-logs/verify {to_seq}.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../club/presentation/widgets/club_async.dart';
import '../../club/presentation/widgets/club_controls.dart';
import '../../club/data/club_models.dart' show initialsOf, tintOf;
import '../data/admin_mock.dart';
import '../data/admin_models.dart';
import '../data/admin_providers.dart';
import 'widgets/admin_hash_chain.dart';
import 'widgets/audit_labels.dart';
import '../../../l10n/l10n.dart';

class AuditDetailScreen extends ConsumerStatefulWidget {
  const AuditDetailScreen({super.key, required this.id, required this.aid});
  final String id;
  final String aid;
  @override
  ConsumerState<AuditDetailScreen> createState() => _AuditDetailScreenState();
}

enum _V { idle, busy, done }

class _AuditDetailScreenState extends ConsumerState<AuditDetailScreen> {
  late List<BlockCheck> _checks;
  _V _v = _V.idle;
  String? _msg; // null → auditChainHint (resolved in build)
  final _timers = <Timer>[];
  final _chainKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checks = List.filled(ref.read(hashChainProvider).where((b) => !b.pendingNext).length, BlockCheck.idle);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _at(int ms, VoidCallback f) => _timers.add(
    Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(f);
    }),
  );

  /// Live: prev / this / next (or a pending slot) from the detail response.
  List<HashBlock> _liveChain(AuditDetail d) => [
    if (d.previous != null) HashBlock(d.previous!.id, d.previous!.hash, context.l10n.auditBlockPrev),
    HashBlock('#${d.entry.seq}', d.entry.hashShort ?? '—', context.l10n.auditBlockThis, current: true),
    d.next != null ? HashBlock(d.next!.id, d.next!.hash, context.l10n.auditBlockNext) : HashBlock('#${d.entry.seq + 1}', context.l10n.auditBlockPending, context.l10n.auditBlockNext, pendingNext: true),
  ];

  void _verify() {
    if (_v == _V.busy) return;
    final d = _detail;
    final blocks = (d == null ? ref.read(hashChainProvider) : _liveChain(d)).where((b) => !b.pendingNext).toList();
    // Live: the server re-hashes the chain up to this row while the blocks animate.
    final check = d == null ? null : ref.read(adminActionsProvider).verify(widget.id, toSeq: d.entry.seq);
    setState(() {
      _v = _V.busy;
      _checks = List.filled(blocks.length, BlockCheck.idle);
    });
    final ctx = _chainKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .4, duration: 500.ms, curve: AppMotion.easeOut);
    for (var i = 0; i < blocks.length; i++) {
      _at(400 + i * 750, () {
        _checks[i] = BlockCheck.checking;
        _msg = context.l10n.auditRehashing(blocks[i].id);
      });
      _at(400 + i * 750 + 600, () {
        HapticFeedback.selectionClick();
        _checks[i] = BlockCheck.ok;
      });
    }
    if (check != null) {
      Future.wait([check, Future<void>.delayed(Duration(milliseconds: 400 + blocks.length * 750 + 300))]).then((r) {
        if (!mounted) return;
        final res = r.first as AuditVerifyResult;
        setState(() {
          if (res.valid) {
            _v = _V.done;
            _msg = '';
          } else {
            _v = _V.idle;
            _checks = List.filled(blocks.length, BlockCheck.idle);
            _msg = context.l10n.auditChainBroken(res.brokenAtSeq ?? 0);
          }
        });
        showRallyToast(
          context,
          res.valid ? context.l10n.auditChainIntactToast(res.checked, res.checked) : context.l10n.auditChainBroken(res.brokenAtSeq ?? 0),
          icon: res.valid ? Symbols.verified_rounded : Symbols.gpp_bad_rounded,
        );
      }, onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _v = _V.idle;
          _checks = List.filled(blocks.length, BlockCheck.idle);
          _msg = null;
        });
        showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);
      });
      return;
    }
    _at(400 + blocks.length * 750 + 300, () {
      _v = _V.done;
      _msg = '';
      showRallyToast(context, context.l10n.auditChainIntactToast(blocks.length, blocks.length), icon: Symbols.verified_rounded);
    });
  }

  AuditDetail? _detail;


  @override
  Widget build(BuildContext context) {
    final async = ref.watch(auditDetailProvider((widget.id, widget.aid)));
    if (!async.hasValue) {
      return Scaffold(
        appBar: RallyAppBar(kicker: context.l10n.securityLogTitle, title: context.l10n.securityLogTitle, showBack: true, onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/audit')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (async.hasError)
              ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(auditDetailProvider((widget.id, widget.aid))))
            else
              const ClubSkeleton(cards: 2),
          ],
        ),
      );
    }
    final d = _detail = async.value;
    final chain = d == null ? ref.watch(hashChainProvider) : _liveChain(d);
    final total = chain.where((b) => !b.pendingNext).length;
    if (_checks.length != total) _checks = List.filled(total, BlockCheck.idle);
    final code = d?.entry.code ?? 'AUD-88219';
    final sections = <Widget>[
      if (d == null) ...[_summary(), _diff(), _auth()] else ...[_summaryLive(d), _diffLive(d), _authLive(d)],
      _chainCard(chain, total, hash: d == null ? '9f2c…a71e' : (d.entry.hashShort ?? '—'), prevHash: d == null ? '4be0…19c2' : _short(d.prevHash), code: code),
      RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.privacy_tip_rounded, color: AppColors.court600),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700),
                  children: [
                    TextSpan(text: context.l10n.adminPrivacyNoteDevicePrefix),
                    TextSpan(
                      text: context.l10n.adminPrivacyNoGps,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: context.l10n.adminPrivacyNoteMembersSuffix),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ];
    return Scaffold(
      appBar: RallyAppBar(
        kicker: context.l10n.securityLogTitle,
        title: context.l10n.auditRecordTitle(code),
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/audit'),
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: context.l10n.commonShare,
            onPressed: () => showRallyToast(context, context.l10n.auditLinkCopied(code), icon: Symbols.link_rounded),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          // `.btn.flex-1` never shrinks below its content (nowrap) → natural width, the ink CTA takes the rest.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 116),
            child: RallyButton(
              label: context.l10n.auditDownloadPdf,
              icon: Symbols.picture_as_pdf_rounded,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, context.l10n.auditPdfGenerating(code), icon: Symbols.picture_as_pdf_rounded),
            ),
          ),
          Expanded(
            flex: 2,
            // `.btn.btn-ink` with a lime `verified` icon → spinning `progress_activity` → filled lime `check_circle`.
            child: Semantics(
              button: true,
              child: PressScale(
                scale: .965,
                onTap: _v == _V.busy ? null : _verify,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.button)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.fast,
                        child: switch (_v) {
                          _V.idle => const Icon(Symbols.verified_rounded, key: ValueKey('i'), size: 24, color: AppColors.lime400),
                          _V.busy => const Icon(Symbols.progress_activity_rounded, key: ValueKey('b'), size: 24, color: Colors.white).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms),
                          _V.done => const Icon(Symbols.check_circle_rounded, key: ValueKey('d'), size: 24, fill: 1, color: AppColors.lime400),
                        },
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          switch (_v) {
                            _V.idle => context.l10n.auditVerify,
                            _V.busy => context.l10n.auditVerifying,
                            _V.done => context.l10n.auditVerified,
                          },
                          overflow: TextOverflow.ellipsis,
                          style: AppText.button.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < sections.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
              child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .05, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
            ),
        ],
      ),
    );
  }

  Widget _person(String ini, int tint, String name, String role) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
    child: Row(
      children: [
        RallyAvatar(initials: ini, tint: tint, size: AvatarSize.sm),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(role, style: AppText.small.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _summary() => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ClubChip(label: context.l10n.auditTypeLimitChange, icon: Symbols.admin_panel_settings_rounded, tone: ChipTone.ink),
            ClubChip(
              label: context.l10n.auditImmutable,
              tone: ChipTone.limeSoft,
              leading: const Icon(Symbols.lock_rounded, size: 14, fill: 1, color: AppColors.limeText),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Nâng hạn mức duyệt chi của Lan Ngọc', style: AppText.h2),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Symbols.schedule_rounded, size: 14, color: AppColors.court600),
            const SizedBox(width: 4),
            Text(
              '10:24:18',
              style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
            ),
            Flexible(
              child: Text(' · ${fmtWeekday(Canon.today)}, ${fmtDateFull(Canon.today)} (GMT+7)', style: AppText.small, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _person('MH', 0, 'Minh Hoàng', context.l10n.adminRoleChairman)),
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(color: AppColors.court100, shape: BoxShape.circle),
              child: const Icon(Symbols.arrow_forward_rounded, size: 18, color: AppColors.court600),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).moveX(begin: -2, end: 2, duration: 900.ms, curve: Curves.easeInOut),
            Expanded(child: _person('LN', 4, 'Lan Ngọc', context.l10n.adminRoleTreasurer)),
          ],
        ),
      ],
    ),
  );

  Widget _diff() {
    Widget col({required bool after}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: after ? AppColors.lime100 : AppColors.coral100,
        borderRadius: BorderRadius.circular(16),
        border: after ? Border.all(color: AppColors.lime500, width: 1.5) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(after ? Symbols.add_circle_rounded : Symbols.remove_circle_rounded, size: 14, color: after ? const Color(0xFF3F5600) : const Color(0xFFB42318)),
              const SizedBox(width: 4),
              Text(after ? context.l10n.auditAfter : context.l10n.auditBefore, style: AppText.micro.copyWith(color: after ? const Color(0xFF3F5600) : const Color(0xFFB42318), letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 4),
          after
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1000000, end: 2000000),
                  duration: 1400.ms,
                  curve: Curves.easeOutQuart,
                  builder: (_, v, _) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(fmtMoney(v), style: AppText.num(22, color: const Color(0xFF3F5600))),
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '1.000.000 ₫',
                    style: AppText.num(22, color: const Color(0xFFB42318)).copyWith(decoration: TextDecoration.lineThrough, decorationThickness: 2, decorationColor: const Color(0x8CE0392D)),
                  ),
                ),
          const SizedBox(height: 2),
          Text(
            after ? context.l10n.auditAppliedAt('10:24') : context.l10n.auditLimitPerItem,
            style: AppText.small.copyWith(fontSize: 11, color: (after ? const Color(0xFF3F5600) : const Color(0xFFB42318)).withValues(alpha: .75)),
          ),
        ],
      ),
    );
    Widget code(String sign, String text, Color bg, Color fg) => Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            child: Text(
              sign,
              style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12),
            ),
          ),
        ],
      ),
    );
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: context.l10n.auditBeforeAfter,
            icon: Symbols.difference_rounded,
            trailing: const ClubChip(label: '+1.000.000 ₫', tone: ChipTone.limeSoft),
          ),
          Row(
            children: [
              Expanded(child: col(after: false)),
              const SizedBox(width: 8),
              Expanded(child: col(after: true)),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: context.l10n.auditChangeDetails,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: [
                  code('', 'member: lan_ngoc · role: thu_quy', AppColors.ink50, AppColors.muted),
                  code('−', 'approval_limit: 1.000.000', AppColors.coral100, const Color(0xFFB42318)),
                  code('+', 'approval_limit: 2.000.000', AppColors.lime100, const Color(0xFF3F5600)),
                  code('', 'co_sign_from: 2.000.000 (không đổi)', AppColors.ink50, AppColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lan Ngọc tự duyệt được khoản dưới 2.000.000 ₫. Khoản từ 2.000.000 ₫ vẫn cần thêm Chủ nhiệm duyệt.',
            style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700),
          ),
        ],
      ),
    );
  }

  Widget _auth() {
    Widget row(Widget icon, String k, Widget v, Widget trail, {bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k, style: AppText.small),
                v,
              ],
            ),
          ),
          trail,
        ],
      ),
    );
    final strong = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700);
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          row(
            const IconTile(icon: Symbols.face_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
            context.l10n.auditAuthMethod,
            Text('FaceID + OTP qua Zalo', style: strong),
            ClubChip(
              label: context.l10n.auditValid,
              tone: ChipTone.limeSoft,
              leading: const Icon(Symbols.check_circle_rounded, size: 14, fill: 1, color: AppColors.limeText),
            ),
            divider: false,
          ),
          row(
            const IconTile(icon: Symbols.phone_iphone_rounded, bg: AppColors.court100, fg: AppColors.court600),
            context.l10n.auditDevice,
            Text('iPhone 15 · SmashClub iOS', style: strong),
            ClubChip(label: context.l10n.auditTrusted),
          ),
          row(const IconTile(icon: Symbols.lan_rounded, bg: AppColors.ink100, fg: AppColors.ink700), context.l10n.auditIpAddress, Text('113.161.xx.xx', style: AppText.num(14)), Text(context.l10n.auditMasked, style: AppText.small)),
        ],
      ),
    );
  }

  Widget _chainCard(List<HashBlock> chain, int total, {required String hash, required String prevHash, required String code}) {
    final chip = switch (_v) {
      _V.idle => ClubChip(key: const ValueKey('i'), label: context.l10n.auditNotChecked, icon: Symbols.hourglass_empty_rounded, tone: ChipTone.glass),
      _V.busy => ClubChip(key: const ValueKey('b'), label: context.l10n.auditChecking, icon: Symbols.progress_activity_rounded, tone: ChipTone.glass),
      _V.done => ClubChip(key: const ValueKey('d'), label: context.l10n.auditIntact, icon: Symbols.verified_rounded, tone: ChipTone.lime),
    };
    Widget kv(String k, Widget v) => Row(
      children: [
        Expanded(
          child: Text(k, style: AppText.small.copyWith(color: Colors.white60)),
        ),
        v,
      ],
    );
    return KeyedSubtree(
      key: _chainKey,
      child: RallyHeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.auditHashChain, style: AppText.micro.copyWith(color: AppColors.lime400)),
                      Text(context.l10n.auditLinkedToPrevious, style: AppText.h3.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: AppMotion.base,
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: chip,
                ),
              ],
            ),
            AdminHashChain(blocks: chain, states: _checks),
            GlassPanel(
              child: Column(
                children: [
                  kv(
                    context.l10n.auditRecordHash,
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _detail?.hash ?? hash));
                        showRallyToast(context, context.l10n.auditHashCopied(hash), icon: Symbols.content_copy_rounded);
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(hash, style: AppText.num(12, color: AppColors.lime400)),
                          const SizedBox(width: 4),
                          const Icon(Symbols.content_copy_rounded, size: 14, color: AppColors.lime400),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  kv(context.l10n.auditPrevHash, Text(prevHash, style: AppText.num(12, color: Colors.white))),
                  const SizedBox(height: 8),
                  kv(context.l10n.auditAlgorithm, Text('SHA-256', style: AppText.num(12, color: Colors.white))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _v == _V.done
                  ? Text.rich(
                      key: const ValueKey('ok'),
                      TextSpan(
                        style: AppText.small.copyWith(color: Colors.white60),
                        children: [
                          TextSpan(
                            text: context.l10n.auditBlocksMatch(total, total),
                            style: AppText.smallStrong.copyWith(color: AppColors.lime400),
                          ),
                          TextSpan(text: context.l10n.auditNeverModified(code)),
                        ],
                      ),
                    )
                  : Text(
                      _msg ?? context.l10n.auditChainHint,
                      key: ValueKey(_msg ?? context.l10n.auditChainHint),
                      style: AppText.small.copyWith(color: Colors.white60),
                    ),
            ),
          ],
        ),
      ),
    );
  }
  // ── Live sections (API row) ──

  static String _short(String? h) => h == null || h.length < 10 ? (h ?? '—') : '${h.substring(0, 4)}…${h.substring(h.length - 4)}';

  String _targetLabel(String? type) => switch (type) {
    'club_member' => context.l10n.commonMembers,
    'club' => context.l10n.auditTargetClub,
    'invite' => context.l10n.auditActionInvite,
    'join_request' => context.l10n.auditActionRequestApprove,
    _ => type ?? '—',
  };

  Widget _summaryLive(AuditDetail d) {
    final e = d.entry;
    final l = context.l10n;
    final label = auditActionLabel(l, e.action);
    final actor = e.actorName ?? l.auditSystem;
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ClubChip(label: label, icon: Symbols.admin_panel_settings_rounded, tone: ChipTone.ink),
              ClubChip(label: l.auditImmutable, tone: ChipTone.limeSoft, leading: const Icon(Symbols.lock_rounded, size: 14, fill: 1, color: AppColors.limeText)),
            ],
          ),
          const SizedBox(height: 10),
          Text(l.auditEventTitle(actor, label.toLowerCase()), style: AppText.h2),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Symbols.schedule_rounded, size: 14, color: AppColors.court600),
              const SizedBox(width: 4),
              Text(DateFormat('HH:mm:ss').format(e.createdAt), style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted)),
              Flexible(child: Text(' · ${fmtWeekday(e.createdAt)}, ${fmtDateFull(e.createdAt)}', style: AppText.small, overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _person(initialsOf(actor), tintOf(actor), actor, l.auditActor)),
              Container(
                width: 32,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: const BoxDecoration(color: AppColors.court100, shape: BoxShape.circle),
                child: const Icon(Symbols.arrow_forward_rounded, size: 18, color: AppColors.court600),
              ),
              Expanded(child: _person('#', 3, _targetLabel(e.targetType), l.auditTarget)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _diffLive(AuditDetail d) {
    final l = context.l10n;
    final e = d.entry;
    final ch = auditChange(e);
    final before = e.before ?? const <String, dynamic>{};
    final after = e.after ?? const <String, dynamic>{};
    Widget col({required bool isAfter, required String value}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isAfter ? AppColors.lime100 : AppColors.coral100,
        borderRadius: BorderRadius.circular(16),
        border: isAfter ? Border.all(color: AppColors.lime500, width: 1.5) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isAfter ? l.auditAfter : l.auditBefore, style: AppText.micro.copyWith(color: isAfter ? const Color(0xFF3F5600) : const Color(0xFFB42318), letterSpacing: 1)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppText.num(20, color: isAfter ? const Color(0xFF3F5600) : const Color(0xFFB42318)).copyWith(decoration: isAfter ? null : TextDecoration.lineThrough),
            ),
          ),
        ],
      ),
    );
    Widget code(String sign, String text, Color bg, Color fg) => Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 14, child: Text(sign, style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12))),
          Expanded(child: Text(text, style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12))),
        ],
      ),
    );
    final keys = {...before.keys, ...after.keys}.where((k) => k != 'reason').toList();
    final reason = after['reason'];
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l.auditBeforeAfter, icon: Symbols.difference_rounded),
          if (ch != null)
            Row(
              children: [
                Expanded(child: col(isAfter: false, value: auditValue(l, ch.$1, ch.$2))),
                const SizedBox(width: 8),
                Expanded(child: col(isAfter: true, value: auditValue(l, ch.$1, ch.$3))),
              ],
            ),
          if (keys.isNotEmpty) ...[
            const SizedBox(height: 12),
            Semantics(
              label: l.auditChangeDetails,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    for (final k in keys)
                      if ('${before[k]}' == '${after[k]}')
                        code('', '$k: ${auditValue(l, k, after[k])}', AppColors.ink50, AppColors.muted)
                      else ...[
                        if (before.containsKey(k)) code('−', '$k: ${auditValue(l, k, before[k])}', AppColors.coral100, const Color(0xFFB42318)),
                        if (after.containsKey(k)) code('+', '$k: ${auditValue(l, k, after[k])}', AppColors.lime100, const Color(0xFF3F5600)),
                      ],
                  ],
                ),
              ),
            ),
          ],
          if (reason is String && reason.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(l.auditReason(reason), style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700)),
          ],
          if (ch == null && keys.isEmpty) Text(l.auditNoDiff, style: AppText.small),
        ],
      ),
    );
  }

  Widget _authLive(AuditDetail d) {
    final l = context.l10n;
    final e = d.entry;
    Widget row(Widget icon, String k, Widget v, Widget trail, {bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: AppText.small), v])),
          trail,
        ],
      ),
    );
    final strong = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700);
    final otp = e.authMethod == 'otp';
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          row(
            const IconTile(icon: Symbols.sms_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
            l.auditAuthMethod,
            Text(otp ? l.auditAuthOtp : l.auditAuthSession, style: strong),
            otp
                ? ClubChip(label: l.auditValid, tone: ChipTone.limeSoft, leading: const Icon(Symbols.check_circle_rounded, size: 14, fill: 1, color: AppColors.limeText))
                : const SizedBox.shrink(),
            divider: false,
          ),
          row(const IconTile(icon: Symbols.phone_iphone_rounded, bg: AppColors.court100, fg: AppColors.court600), l.auditDevice, Text(e.device ?? '—', style: strong), const SizedBox.shrink()),
          row(
            const IconTile(icon: Symbols.lan_rounded, bg: AppColors.ink100, fg: AppColors.ink700),
            l.auditIpAddress,
            Text(e.ipMasked ?? '—', style: AppText.num(14)),
            Text(l.auditMasked, style: AppText.small),
          ),
        ],
      ),
    );
  }

}
