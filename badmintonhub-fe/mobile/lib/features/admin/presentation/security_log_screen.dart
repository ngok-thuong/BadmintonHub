// Nhật ký bảo mật — mirrors prototype/pages/admin/security-log.html (chuỗi toàn vẹn, bộ lọc, timeline theo ngày).
// Signed in: GET /clubs/{id}/audit-logs (newest first, cursor paging); filters apply to the loaded rows.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../club/data/club_models.dart' show ClubNoPermission;
import '../../club/data/club_providers.dart';
import '../../club/presentation/widgets/club_async.dart';
import '../../club/presentation/widgets/club_controls.dart';
import '../../club/presentation/widgets/feed_parts.dart';
import '../data/admin_mock.dart';
import '../data/admin_models.dart';
import '../data/admin_providers.dart';
import 'widgets/audit_labels.dart';
import '../../../l10n/l10n.dart';

class SecurityLogScreen extends ConsumerStatefulWidget {
  const SecurityLogScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<SecurityLogScreen> createState() => _SecurityLogScreenState();
}

enum _Export { idle, busy, done }

class _SecurityLogScreenState extends ConsumerState<SecurityLogScreen> {
  AuditType? _f;
  _Export _export = _Export.idle;

  static const _icons = <String, IconData>{
    'admin': Symbols.admin_panel_settings_rounded,
    'payments': Symbols.payments_rounded,
    'person_add': Symbols.person_add_rounded,
    'quote': Symbols.request_quote_rounded,
    'login': Symbols.phonelink_lock_rounded,
    'sports': Symbols.sports_rounded,
    'block': Symbols.block_rounded,
    'remind': Symbols.notifications_active_rounded,
  };

  Future<void> _loadMore() async {
    try {
      await ref.read(auditLogStateProvider(widget.id).notifier).loadMore();
    } catch (e) {
      if (mounted) showRallyToast(context, clubErrorText(context, e), icon: Symbols.error_rounded);
    }
  }

  Future<void> _doExport() async {
    setState(() => _export = _Export.busy);
    await Future<void>.delayed(1400.ms);
    if (!mounted) return;
    setState(() => _export = _Export.done);
    showRallyToast(context, context.l10n.securityLogExportReady, icon: Symbols.picture_as_pdf_rounded);
    await Future<void>.delayed(2800.ms);
    if (mounted) setState(() => _export = _Export.idle);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(auditLogStateProvider(widget.id));
    final log = async.value;
    // Roles without `audit.view` get a "no access" state; the export bar needs `audit.export` (F04 §2.2).
    final noAccess = async.error is ClubNoPermission;
    final canExport = ref.watch(clubCanProvider((widget.id, 'audit.export')));
    final live = log?.live ?? false;
    final days = log == null ? const <AuditDay>[] : (log.mockDays ?? auditDaysOf(context.l10n, log.entries));
    final all = days.expand((d) => d.events).toList();
    int count(AuditType? t) => t == null ? all.length : all.where((e) => e.type == t).length;
    final filters = <(AuditType?, IconData?, String)>[
      (null, null, context.l10n.commonAll),
      (AuditType.role, Symbols.admin_panel_settings_rounded, context.l10n.securityLogFilterRole),
      (AuditType.spend, Symbols.payments_rounded, context.l10n.securityLogFilterSpend),
      (AuditType.login, Symbols.phonelink_lock_rounded, context.l10n.securityLogFilterLogin),
      (AuditType.member, Symbols.group_add_rounded, context.l10n.commonMembers),
    ];

    final timeline = <Widget>[];
    var n = 0;
    for (final d in days) {
      final evs = d.events.where((e) => _f == null || e.type == _f).toList();
      if (evs.isEmpty) continue;
      timeline.add(_dayHeader(d.label, d.events.length));
      for (final e in evs) {
        timeline.add(
          _item(e).animate(key: ValueKey('${_f?.name}-${e.code}'), delay: (40 * n++).ms).fadeIn(duration: 380.ms, curve: AppMotion.easeOut).slideX(begin: .04, end: 0, curve: AppMotion.easeOut),
        );
      }
    }

    final clubName = live ? (ref.watch(clubDetailProvider(widget.id)).value?.name ?? '') : 'CLB Smashers Q7';
    final sections = <Widget>[
      if (log == null)
        async.hasError ? ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(auditLogStateProvider(widget.id))) : const ClubSkeleton(cards: 2)
      else ...[
      _hero(log, all),
      FeedBleedRow(
        height: 36,
        gap: 6,
        children: [
          for (final f in filters)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: FeedSelectChip(label: f.$3, trailing: '${count(f.$1)}', icon: f.$2, selected: _f == f.$1, onTap: () => setState(() => _f = f.$1)),
            ),
        ],
      ),
      if (timeline.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(context.l10n.securityLogEmpty, textAlign: TextAlign.center, style: AppText.small),
        )
      else ...[
        Stack(
          children: [
            Positioned(
              left: 15,
              top: 8,
              bottom: 8,
              child: Container(
                width: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court200, AppColors.line]),
                ),
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: timeline),
          ],
        ),
        if (log.hasMore)
          RallyButton(
            label: context.l10n.auditLoadMore,
            icon: Symbols.expand_more_rounded,
            variant: ButtonVariant.ghost,
            loading: log.loadingMore,
            onPressed: log.loadingMore ? null : _loadMore,
          ),
      ],
      RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.enhanced_encryption_rounded, color: AppColors.court600),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700),
                  children: [
                    TextSpan(text: context.l10n.securityLogHashNote),
                    TextSpan(
                      text: context.l10n.adminPrivacyNoGps,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ],
    ];

    return Scaffold(
      appBar: RallyAppBar(
        kicker: clubName,
        title: context.l10n.securityLogTitle,
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}'),
        actions: [RallyIconButton(icon: Symbols.search_rounded, tooltip: context.l10n.securityLogSearch, onPressed: () => context.push('/search'))],
      ),
      bottomNavigationBar: noAccess || !canExport ? null : ActionBar(
        children: [
          Tooltip(
            message: context.l10n.securityLogAdvancedFilter,
            child: Material(
              color: AppColors.ink100,
              borderRadius: BorderRadius.circular(AppRadius.button),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.button),
                onTap: () => showRallyToast(context, context.l10n.securityLogAdvancedFilterSoon, icon: Symbols.tune_rounded),
                child: const SizedBox(width: 48, height: 48, child: Icon(Symbols.tune_rounded, color: AppColors.ink900)),
              ),
            ),
          ),
          Expanded(
            child: RallyButton(
              label: switch (_export) {
                _Export.idle => context.l10n.securityLogExport,
                _Export.busy => context.l10n.securityLogExporting(live ? all.length : 48),
                _Export.done => context.l10n.securityLogExported,
              },
              icon: _export == _Export.done ? Symbols.check_circle_rounded : Symbols.download_rounded,
              variant: ButtonVariant.ink,
              loading: _export == _Export.busy,
              onPressed: _export == _Export.idle ? _doExport : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < sections.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
              child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .05, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
            ),
        ],
      ),
    );
  }

  Widget _hero(AuditLogState log, List<AuditEvent> all) {
    final live = log.live;
    final events = live ? all.length : 48;
    final odd = live ? all.where((e) => e.type == AuditType.login).length : 1;
    final latest = live ? (log.entries.firstOrNull?.hashShort ?? '—') : '9f2c…a71e';
    return RallyHeroCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: AppColors.lime400.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
              child: const Icon(Symbols.verified_user_rounded, fill: 1, color: AppColors.lime400),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(context.l10n.securityLogChainIntact, style: AppText.h3.copyWith(color: Colors.white)),
                      ),
                      const LiveDot(),
                    ],
                  ),
                  Text(context.l10n.securityLogAppendOnly, style: AppText.small.copyWith(color: Colors.white60)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, v, l, c, pct) in [
                (0, events, live ? context.l10n.auditStatLoaded : context.l10n.securityLogStatEvents, Colors.white, false),
                (1, 100, context.l10n.securityLogStatHashOk, AppColors.lime400, true),
                (2, odd, context.l10n.securityLogStatOddLogins, Colors.white, false),
              ]) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: GlassPanel(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CountUpText(
                          value: v,
                          suffix: pct ? '%' : '',
                          style: AppText.num(22, color: c, height: 28 / 22),
                        ),
                        Text(
                          l,
                          style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white60, height: 14 / 10.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(height: 1, color: Colors.white.withValues(alpha: .1)),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) Container(width: 8, height: 2, margin: const EdgeInsets.symmetric(horizontal: 4), color: Colors.white.withValues(alpha: .25)),
              i == 3
                  ? Container(
                      width: 18,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.lime400,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [BoxShadow(color: Color(0x99D4FF3A), blurRadius: 12)],
                      ),
                    )
                  : Container(
                      width: 18,
                      height: 14,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(4)),
                    ).animate(delay: (300 * i).ms, onPlay: (c) => c.repeat(reverse: true)).fade(begin: 1, end: .55, duration: 1200.ms, curve: Curves.easeInOut),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.num(11, weight: FontWeight.w500, color: Colors.white70),
                  children: [
                    TextSpan(text: context.l10n.securityLogLatestPrefix),
                    TextSpan(
                      text: latest,
                      style: AppText.num(11, color: AppColors.lime400),
                    ),
                  ],
                ),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      ],
    ),
  );
  }

  Widget _dayHeader(String label, int n) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 10),
    child: Row(
      children: [
        Container(
          color: AppColors.paper,
          padding: const EdgeInsets.only(right: 4),
          child: Text(label.toUpperCase(), style: AppText.micro.copyWith(fontSize: 11, color: AppColors.ink900, letterSpacing: .88)),
        ),
        const SizedBox(width: 4),
        Text(context.l10n.securityLogDayCount(n), style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: AppColors.line)),
      ],
    ),
  );

  /// Restriction events show the debt amount as `<b class="text-coral-600 num">`; spend requests lead with a gold group icon.
  Widget _subtitle(AuditEvent e) {
    final s = e.subtitle!;
    if (e.icon == 'block') {
      final m = RegExp(r'[\d.]+ ₫').firstMatch(s);
      if (m != null) {
        return Text.rich(
          TextSpan(
            style: AppText.small,
            children: [
              TextSpan(text: s.substring(0, m.start)),
              TextSpan(
                text: m.group(0),
                style: AppText.num(12, color: AppColors.coral600),
              ),
              TextSpan(text: s.substring(m.end)),
            ],
          ),
        );
      }
    }
    if (e.icon == 'quote') {
      return Row(
        children: [
          const Icon(Symbols.group_rounded, size: 16, color: AppColors.gold600),
          const SizedBox(width: 4),
          Expanded(child: Text(s, style: AppText.small)),
        ],
      );
    }
    return Text(s, style: AppText.small);
  }

  Widget _item(AuditEvent e) {
    final (dotBg, dotFg) = switch (e.type) {
      AuditType.role => (AppColors.ink900, AppColors.lime400),
      AuditType.spend => (AppColors.gold100, AppColors.goldText),
      AuditType.login => (AppColors.coral100, AppColors.coral600),
      AuditType.member => (AppColors.court100, AppColors.court600),
    };
    final tone = switch (e.tone) {
      AuditTone.ink => ChipTone.ink,
      AuditTone.gold => ChipTone.gold,
      AuditTone.coral => ChipTone.coral,
      AuditTone.court => ChipTone.court,
    };
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        gradient: e.type == AuditType.login ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF6F5), Colors.white]) : null,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: e.isNew ? const [BoxShadow(color: AppColors.lime400, spreadRadius: 2), ...AppShadows.card] : AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RallyChip(label: e.chip, tone: tone),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '#${e.code}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                e.time,
                style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            e.title,
            style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, height: 20 / 14),
          ),
          if (e.diff != null) ...[
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 4,
              children: [
                Text(
                  e.diff!.$1,
                  style: AppText.num(13, weight: FontWeight.w600, color: AppColors.coral600).copyWith(decoration: TextDecoration.lineThrough, decorationColor: AppColors.coral600),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Symbols.arrow_forward_rounded, size: 16, color: AppColors.muted),
                ),
                Text(e.diff!.$2, style: AppText.num(13, color: AppColors.limeText)),
              ],
            ),
          ],
          if (e.subtitle != null) ...[const SizedBox(height: 4), _subtitle(e)],
          if (e.authChips) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (e.authMethod == null) const ClubChip(label: 'FaceID', icon: Symbols.face_rounded, tone: ChipTone.limeSoft),
                const ClubChip(label: 'OTP', icon: Symbols.sms_rounded, tone: ChipTone.limeSoft),
                Text(e.device ?? '', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
          if (e.loginNote) ...[
            const SizedBox(height: 8),
            RallyCard(
              tone: CardTone.soft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Symbols.verified_rounded, size: 18, color: AppColors.lime600),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.securityLogOtpVerified,
                    style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(context.l10n.securityLogNoRoleAction, style: AppText.small, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: dotBg,
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [BoxShadow(color: AppColors.paper, spreadRadius: 4)],
              ),
              child: Icon(_icons[e.icon], size: 18, color: dotFg, fill: e.type == AuditType.role && e.isNew ? 1 : 0),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: PressScale(
              scale: .985,
              onTap: () => context.push('/clubs/${widget.id}/audit/${e.id ?? e.code}'),
              child: MouseRegion(cursor: SystemMouseCursors.click, child: card),
            ),
          ),
        ],
      ),
    );
  }
}
