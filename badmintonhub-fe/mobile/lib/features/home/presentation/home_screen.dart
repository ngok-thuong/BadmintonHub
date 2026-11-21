// Reference screen for the Flutter port — mirrors prototype/pages/home/home.html.
// Pattern to copy: ConsumerWidget + providers (no direct API/mock imports in widgets), RallyPage, shared Rally widgets,
// staggered entrance via flutter_animate, Vietnamese copy, numbers via AppText.num / fmt*.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import 'widgets/home_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final session = ref.watch(tonightSessionProvider);
    final clubs = ref.watch(myClubsProvider);
    final sections = <Widget>[
      _EloCard(me: me),
      _TonightHero(session: session),
      _FundPill(onTopup: () => context.push('/clubs/smashers-q7/fund/topup'), onOpen: () => context.go('/clubs/smashers-q7/fund')),
      const _QuickActions(),
      const _FormCard(),
      _MyClubs(clubs: clubs),
      const _LastMatch(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: '${fmtWeekday(Canon.today)} · ${fmtDate(Canon.today)}',
        title: 'Chào buổi tối, Kiệt',
        actions: [
          RallyIconButton(icon: Symbols.qr_code_scanner_rounded, tooltip: 'Quét QR', onPressed: () => context.push('/scan')),
          RallyIconButton(icon: Symbols.notifications_rounded, tooltip: 'Thông báo', badge: true, onPressed: () => context.go('/notifications')),
          GestureDetector(
            onTap: () => context.go('/me'),
            child: const Padding(
              padding: EdgeInsets.all(5),
              child: RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
            ),
          ),
        ],
      ),
      children: [
        // .reveal on every direct child of .app-main: on-screen ones stagger 60ms, later ones reveal when scrolled in.
        for (var i = 0; i < sections.length; i++) RevealOnVisible(delay: AppMotion.stagger * (i < 4 ? i : 0), child: sections[i]),
      ],
    );
  }
}

class _EloCard extends StatelessWidget {
  const _EloCard({required this.me});
  final Player me;
  @override
  Widget build(BuildContext context) => RallyCard(
        child: Row(
          children: [
            const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.lg, online: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // chip-gold with a filled (ms-fill) badge icon
                      _Chip(label: me.tier, icon: Symbols.workspace_premium_rounded, bg: AppColors.gold100, fg: AppColors.goldText, fill: true),
                      const SizedBox(width: 8),
                      Flexible(child: Text('Ban chuyên môn · Smashers Q7', style: AppText.small)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUpText(value: me.elo!, style: AppText.num(26, height: 32 / 26)),
                      const SizedBox(width: 4),
                      Text('Elo', style: AppText.smallStrong.copyWith(color: AppColors.muted)),
                      const Spacer(),
                      const RallyChip(label: '+18 hôm qua', icon: Symbols.trending_up_rounded, tone: ChipTone.limeSoft),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const SizedBox(width: double.infinity, child: RallyProgressBar(value: .79)),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: AppText.small,
                      children: [
                        const TextSpan(text: 'Còn '),
                        TextSpan(text: '14 Elo', style: AppText.smallStrong),
                        const TextSpan(text: ' nữa lên Vàng I'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TonightHero extends StatelessWidget {
  const _TonightHero({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    return RallyTilt(
      maxDeg: 5,
      child: RallyHeroCard(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // data-shuttle3d data-variant="mini" · absolute -right-6 -top-8 w-40 h-40 (relative to the card's padding box)
            const Positioned(
              right: -24 - 18,
              top: -32 - 18,
              width: 160,
              height: 160,
              child: IgnorePointer(child: Shuttle3D(variant: ShuttleVariant.mini)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const RallyChip(
                      label: 'TỐI NAY',
                      tone: ChipTone.stripe,
                      leading: PingDot(),
                    ),
                    const SizedBox(width: 8),
                    LiveCountdown(startHour: session.start.hour, startMinute: session.start.minute, endHour: session.end.hour, endMinute: session.end.minute),
                  ],
                ),
                const SizedBox(height: 12),
                FractionallySizedBox(
                  widthFactor: .78,
                  child: Text(session.title, style: AppText.h2.copyWith(color: Colors.white)),
                ),
                const SizedBox(height: 8),
                _line(Symbols.location_on_rounded, '${session.venue} · ${session.courts} · Q7'),
                const SizedBox(height: 4),
                _line(Symbols.alarm_rounded, '${fmtTimeRange(session.start, session.end)} · ${session.shuttle}'),
                const SizedBox(height: 16),
                GlassPanel(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const InkRingStack(
                            children: [
                              RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                              RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                              RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                              RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
                              RallyAvatar(initials: '+3', tint: 3, size: AvatarSize.sm),
                              DashedAddAvatar(),
                            ],
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                fmtMoney(session.feePerPerson(session.capacity)),
                                style: AppText.num(20, color: AppColors.lime400, height: 24 / 20).copyWith(letterSpacing: -.6),
                              ),
                              Text('mỗi người · quỹ bù 150k', style: AppText.small.copyWith(color: Colors.white60, fontSize: 11, height: 1.5)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: RallyProgressBar(value: n / session.capacity, color: AppColors.lime400, track: Colors.white.withValues(alpha: .12)),
                          ),
                          const SizedBox(width: 8),
                          Text('$n/${session.capacity}', style: AppText.num(12, color: Colors.white)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: RallyButton(
                        label: 'Chi tiết & điểm danh',
                        icon: Symbols.how_to_reg_rounded,
                        variant: ButtonVariant.lime,
                        onPressed: () => context.go('/sessions/${session.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: Symbols.ios_share_rounded,
                      tooltip: 'Chia sẻ',
                      onTap: () => showRallyToast(context, 'Đã sao chép link mời vào buổi', icon: Symbols.link_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.lime400),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .75), fontSize: 13, height: 1.5)),
          ),
        ],
      );
}

class _FundPill extends StatelessWidget {
  const _FundPill({required this.onTopup, required this.onOpen});
  final VoidCallback onTopup;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: onOpen,
        child: Row(
          children: [
            const IconTile(icon: Symbols.account_balance_wallet_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Quỹ CLB Smashers Q7', style: AppText.small),
                  CountWhenVisible(value: Canon.fundTotal, format: fmtMoney, style: _money(19)),
                  Text('Khả dụng ${fmtInt(Canon.fundAvailable)} · tạm giữ ${fmtInt(Canon.fundHeld)}', style: AppText.small.copyWith(fontSize: 11, height: 1.5)),
                ],
              ),
            ),
            RallyButton(label: 'Nạp', icon: Symbols.qr_code_2_rounded, size: ButtonSize.sm, onPressed: onTopup),
          ],
        ),
      );
}

/// `.money` — Space Grotesk 700, tabular, −0.03em.
TextStyle _money(double size, {Color color = AppColors.text, double? height}) =>
    AppText.num(size, color: color, height: height ?? 24 / size).copyWith(letterSpacing: -.03 * size);

class _QuickActions extends StatelessWidget {
  const _QuickActions();
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, Color, String)>[
      (Symbols.add_circle_rounded, 'Tạo buổi', AppColors.ink900, AppColors.lime400, '/new/session'),
      (Symbols.scoreboard_rounded, 'Ghi điểm', AppColors.lime100, AppColors.limeText, '/matches/tonight-1/live'),
      (Symbols.map_rounded, 'Tìm sân', AppColors.court100, AppColors.court600, '/explore'),
      (Symbols.payments_rounded, 'Nạp quỹ', AppColors.gold100, AppColors.goldText, '/clubs/smashers-q7/fund/topup'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Hành động nhanh'),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                // data-reveal-children: each tile reveals with its own 60ms step; active:scale-95.
                child: RevealOnVisible(
                  delay: AppMotion.stagger * i,
                  child: PressScale(
                    scale: .95,
                    onTap: () => items[i].$5 == '/explore' ? context.go(items[i].$5) : context.push(items[i].$5),
                    child: RallyCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          IconTile(icon: items[i].$1, bg: items[i].$3, fg: items[i].$4),
                          const SizedBox(height: 8),
                          Text(
                            items[i].$2,
                            style: AppText.label.copyWith(fontSize: 12, height: 16 / 12),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _FormStat extends StatelessWidget {
  const _FormStat({required this.value, required this.label, this.format, this.color = AppColors.text, this.fire = false});
  final int value;
  final String label;
  final String Function(double)? format;
  final Color color;
  final bool fire;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
        child: Column(
          children: [
            SizedBox(
              height: 32,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (fire) ...[const Icon(Symbols.local_fire_department_rounded, size: 22, color: AppColors.coral500, fill: 1), const SizedBox(width: 2)],
                  CountWhenVisible(
                    value: value,
                    format: format,
                    style: AppText.num(26, color: color, height: 32 / 26),
                  ),
                ],
              ),
            ),
            Text(
              label,
              style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
}

class _FormCard extends StatelessWidget {
  const _FormCard();
  @override
  Widget build(BuildContext context) => RallyCard(
        child: Column(
          children: [
            SectionHeader(
                title: 'Phong độ tháng 11', icon: Symbols.insights_rounded, linkLabel: 'BXH', onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
            Row(
              children: [
                Expanded(
                  child: _FormStat(value: 69, label: 'Tỷ lệ thắng', color: AppColors.court600, format: (v) => '${v.round()}%'),
                ),
                const SizedBox(width: 8),
                const Expanded(child: _FormStat(value: 4, label: 'Chuỗi thắng', fire: true)),
                const SizedBox(width: 8),
                const Expanded(child: _FormStat(value: 16, label: 'Trận')),
              ],
            ),
            const SizedBox(height: 12),
            const EloSparkline(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '20/10 · 1.338',
                  style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.5),
                ),
                Text(
                  'Hôm nay · 1.420',
                  style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.5),
                ),
              ],
            ),
          ],
        ),
      );
}

class _MyClubs extends StatelessWidget {
  const _MyClubs({required this.clubs});
  final List<ClubSummary> clubs;

  Widget _clubCard(BuildContext context, ClubSummary c) => SizedBox(
        width: 264,
        child: RallyTilt(
          maxDeg: 6,
          borderRadius: AppRadius.card,
          child: RallyCard(
            onTap: () => c.primary ? context.go('/clubs/${c.id}') : showRallyToast(context, '${c.name} — chuyển CLB ở bản sau'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text('Chủ nhiệm: ${c.chairman}', style: AppText.small),
                        ],
                      ),
                    ),
                    c.primary ? const RallyChip(label: 'CLB chính', tone: ChipTone.court) : const RallyChip(label: 'Cuối tuần'),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Quỹ', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
                            Text(
                              fmtMoney(c.fund),
                              style: _money(15, color: c.primary ? AppColors.court600 : AppColors.text, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Lịch', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.5)),
                          Text(c.schedule, style: AppText.label.copyWith(height: 1.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Symbols.person_rounded, size: 18, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text('${c.members} thành viên', style: AppText.small),
                    const Spacer(),
                    Text('Vào CLB ›', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Prototype shows the primary club + Hội Cầu Lông IT SG (CANON), then the "join" tile.
    final shown = [clubs.firstWhere((c) => c.primary, orElse: () => clubs.first), clubs.firstWhere((c) => c.id == 'it-sg', orElse: () => clubs.last)];
    final bleed = MediaQuery.sizeOf(context).width.clamp(0, AppSpace.maxAppWidth).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'CLB của tôi', icon: Symbols.groups_3_rounded, linkLabel: 'Tất cả (${clubs.length})', onLink: () => context.go('/clubs')),
        SizedBox(
          height: 182,
          child: OverflowBox(
            // -mx-4 px-4: the strip bleeds to the screen edges.
            minWidth: bleed,
            maxWidth: bleed,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: ScrollController(initialScrollOffset: 16), // snap-start aligns the first card to the scrollport edge
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              // Fixed strip height (= card content height): RallyTilt uses LayoutBuilder, so no IntrinsicHeight here.
              child: SizedBox(
                height: 174,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final c in shown) ...[_clubCard(context, c), const SizedBox(width: 12)],
                    PressScale(
                      scale: .97,
                      onTap: () => context.push('/discover/clubs'),
                      child: CustomPaint(
                        painter: const _DashedRRectPainter(),
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const IconTile(icon: Symbols.group_add_rounded, bg: Colors.white, fg: AppColors.court600),
                              const SizedBox(height: 8),
                              Text(
                                'Gia nhập\nCLB mới',
                                style: AppText.label.copyWith(height: 16 / 13),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `border-2 border-dashed border-line rounded-card`.
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius((Offset.zero & size).deflate(1), const Radius.circular(AppRadius.card));
    final paint = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LastMatch extends StatelessWidget {
  const _LastMatch();
  @override
  Widget build(BuildContext context) {
    final games = AppText.small;
    final b = AppText.smallStrong.copyWith(fontFamily: AppText.num(12).fontFamily);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Trận gần nhất',
          icon: Symbols.history_rounded,
          trailing: Text('Hôm qua · 20:45', style: AppText.small),
        ),
        RallyCard(
          onTap: () => context.go('/clubs/smashers-q7/leaderboard'),
          child: Column(
            children: [
              Row(
                children: [
                  const RallyChip(label: 'Đôi nam · Xếp hạng', tone: ChipTone.court),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Sân Thần Sơn', style: AppText.small, overflow: TextOverflow.ellipsis),
                  ),
                  const RallyChip(label: '+18 Elo', icon: Symbols.arrow_upward_rounded, tone: ChipTone.lime),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(color: AppColors.court600, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 4),
                              Text('Tuấn Kiệt', style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text('Minh Quân', style: AppText.small),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 12, top: 2),
                            child: Text('THẮNG', style: AppText.micro.copyWith(color: AppColors.court600)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        style: AppText.num(30, height: 32 / 30),
                        children: [
                          const TextSpan(text: '2'),
                          TextSpan(
                            text: ' – ',
                            style: AppText.num(30, height: 32 / 30, color: AppColors.muted),
                          ),
                          const TextSpan(text: '1'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Văn Đức', style: AppText.label.copyWith(color: AppColors.muted)),
                          Text('Hải Nam', style: AppText.small),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('THUA', style: AppText.micro.copyWith(color: AppColors.ink400)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final (g, s, c) in const [('G1', '21–18', AppColors.ink900), ('G2', '19–21', AppColors.ink900), ('G3', '21–15', AppColors.court600)])
                      Text.rich(
                        TextSpan(
                          style: games.copyWith(fontFamily: b.fontFamily),
                          children: [
                            TextSpan(text: '$g '),
                            TextSpan(
                              text: s,
                              style: b.copyWith(color: c),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// `.chip` with an optionally filled icon (RallyChip renders outline icons only).
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.icon, required this.bg, required this.fg, this.fill = false});
  final String label;
  final IconData icon;
  final Color bg, fg;
  final bool fill;
  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: fg, fill: fill ? 1 : 0),
          const SizedBox(width: 4),
          Text(label, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: fg)),
        ]),
      );
}
