// Reference screen for the Flutter port — mirrors prototype/pages/home/home.html.
// Pattern to copy: ConsumerWidget + providers (no direct API/mock imports in widgets), RallyPage, shared Rally widgets,
// staggered entrance via flutter_animate, Vietnamese copy, numbers via AppText.num / fmt*.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';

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
          GestureDetector(onTap: () => context.go('/me'), child: const Padding(padding: EdgeInsets.all(5), child: RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm))),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }
}

class _EloCard extends StatelessWidget {
  const _EloCard({required this.me});
  final Player me;
  @override
  Widget build(BuildContext context) => RallyCard(
        child: Row(children: [
          const RallyAvatar(initials: 'TK', me: true, size: AvatarSize.lg, online: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                RallyChip(label: me.tier, icon: Symbols.workspace_premium_rounded, tone: ChipTone.gold),
                const SizedBox(width: 8),
                Flexible(child: Text('Ban chuyên môn · Smashers Q7', style: AppText.small, overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                CountUpText(value: me.elo!, style: AppText.num(26)),
                const SizedBox(width: 4),
                Text('Elo', style: AppText.smallStrong.copyWith(color: AppColors.muted)),
                const Spacer(),
                const RallyChip(label: '+18 hôm qua', icon: Symbols.trending_up_rounded, tone: ChipTone.limeSoft),
              ]),
              const SizedBox(height: 8),
              const RallyProgressBar(value: .79),
              const SizedBox(height: 4),
              Text.rich(TextSpan(style: AppText.small, children: [
                const TextSpan(text: 'Còn '),
                TextSpan(text: '14 Elo', style: AppText.smallStrong),
                const TextSpan(text: ' nữa lên Vàng I'),
              ])),
            ]),
          ),
        ]),
      );
}

class _TonightHero extends StatelessWidget {
  const _TonightHero({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context) {
    final n = session.registered.length;
    return RallyHeroCard(
      onTap: () => context.go('/sessions/${session.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const RallyChip(label: 'TỐI NAY', tone: ChipTone.stripe, leading: LiveDot(color: AppColors.ink900, size: 6)),
          const SizedBox(width: 8),
          RallyChip(label: 'Còn ${session.capacity - n} slot', icon: Symbols.schedule_rounded, tone: ChipTone.glass),
          const Spacer(),
          const Icon(Symbols.sports_tennis_rounded, color: AppColors.lime400, size: 30)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -3, end: 3, duration: 2500.ms, curve: Curves.easeInOut)
              .rotate(begin: -.02, end: .02, duration: 2500.ms),
        ]),
        const SizedBox(height: 12),
        Text(session.title, style: AppText.h2.copyWith(color: Colors.white)),
        const SizedBox(height: 8),
        _line(Symbols.location_on_rounded, '${session.venue} · ${session.courts} · Q7'),
        const SizedBox(height: 4),
        _line(Symbols.alarm_rounded, '${fmtTimeRange(session.start, session.end)} · ${session.shuttle}'),
        const SizedBox(height: 16),
        GlassPanel(
          child: Column(children: [
            Row(children: [
              AvatarStack(
                onDark: true,
                avatars: const [
                  RallyAvatar(initials: 'MH', tint: 0, size: AvatarSize.sm),
                  RallyAvatar(initials: 'HN', tint: 1, size: AvatarSize.sm),
                  RallyAvatar(initials: 'BP', tint: 2, size: AvatarSize.sm),
                  RallyAvatar(initials: 'TK', me: true, size: AvatarSize.sm),
                  RallyAvatar(initials: '+3', tint: 3, size: AvatarSize.sm),
                ],
              ),
              const Spacer(),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(fmtMoney(session.feePerPerson(session.capacity)), style: AppText.num(20, color: AppColors.lime400)),
                Text('mỗi người · quỹ bù 150k', style: AppText.small.copyWith(color: Colors.white60, fontSize: 11)),
              ]),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: RallyProgressBar(value: n / session.capacity, color: AppColors.lime400, track: Colors.white.withValues(alpha: .12))),
              const SizedBox(width: 8),
              Text('$n/${session.capacity}', style: AppText.num(12, color: Colors.white)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: RallyButton(label: 'Chi tiết & điểm danh', icon: Symbols.how_to_reg_rounded, variant: ButtonVariant.lime, onPressed: () => context.go('/sessions/${session.id}'))),
          const SizedBox(width: 8),
          RallyButton(label: '', icon: Symbols.ios_share_rounded, variant: ButtonVariant.glass, onPressed: () => context.push('/sessions/${session.id}/invite')),
        ]),
      ]),
    );
  }

  Widget _line(IconData icon, String text) => Row(children: [
        Icon(icon, size: 18, color: AppColors.lime400),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .75), fontSize: 13))),
      ]);
}

class _FundPill extends StatelessWidget {
  const _FundPill({required this.onTopup, required this.onOpen});
  final VoidCallback onTopup;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => RallyCard(
        onTap: onOpen,
        child: Row(children: [
          const IconTile(icon: Symbols.account_balance_wallet_rounded, bg: AppColors.court100, fg: AppColors.court600, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quỹ CLB Smashers Q7', style: AppText.small),
              CountUpText(value: Canon.fundTotal, money: true, style: AppText.num(19)),
              Text('Khả dụng ${fmtInt(Canon.fundAvailable)} · tạm giữ ${fmtInt(Canon.fundHeld)}', style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ),
          RallyButton(label: 'Nạp', icon: Symbols.qr_code_2_rounded, size: ButtonSize.sm, onPressed: onTopup),
        ]),
      );
}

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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader(title: 'Hành động nhanh'),
      Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: RallyCard(
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: () => items[i].$5 == '/explore' ? context.go(items[i].$5) : context.push(items[i].$5),
              child: Column(children: [
                IconTile(icon: items[i].$1, bg: items[i].$3, fg: items[i].$4),
                const SizedBox(height: 8),
                Text(items[i].$2, style: AppText.label.copyWith(fontSize: 12)),
              ]),
            ),
          ),
        ],
      ]),
    ]);
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard();
  @override
  Widget build(BuildContext context) => RallyCard(
        child: Column(children: [
          SectionHeader(title: 'Phong độ tháng 11', icon: Symbols.insights_rounded, linkLabel: 'BXH', onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
          const Row(children: [
            Expanded(child: StatTile(value: '69%', label: 'Tỷ lệ thắng', color: AppColors.court600)),
            SizedBox(width: 8),
            Expanded(child: StatTile(value: '4', label: 'Chuỗi thắng', icon: Symbols.local_fire_department_rounded)),
            SizedBox(width: 8),
            Expanded(child: StatTile(value: '16', label: 'Trận')),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: 1600.ms,
              curve: AppMotion.easeOut,
              builder: (_, t, _) => CustomPaint(painter: _SparklinePainter(t)),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('20/10 · 1.338', style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
            Text('Hôm nay · 1.420', style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
          ]),
        ]),
      );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.t);
  final double t;
  static const pts = [50.0, 46, 52, 40, 42, 34, 38, 26, 30, 18, 12];
  @override
  void paint(Canvas canvas, Size size) {
    final dx = size.width / (pts.length - 1);
    Offset p(int i) => Offset(i * dx, pts[i] / 64 * size.height);
    final line = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < pts.length; i++) {
      line.lineTo(p(i).dx, p(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court600.withValues(alpha: .22 * t), Colors.transparent]).createShader(Offset.zero & size),
    );
    final metric = line.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..color = AppColors.court600
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (t > .98) {
      canvas.drawCircle(p(pts.length - 1), 5, Paint()..color = AppColors.ink900);
      canvas.drawCircle(p(pts.length - 1), 3.5, Paint()..color = AppColors.lime400);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => old.t != t;
}

class _MyClubs extends StatelessWidget {
  const _MyClubs({required this.clubs});
  final List<ClubSummary> clubs;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'CLB của tôi', icon: Symbols.groups_3_rounded, linkLabel: 'Tất cả (${clubs.length})', onLink: () => context.go('/clubs')),
        SizedBox(
          height: 168,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              for (final c in clubs.take(2)) ...[
                SizedBox(
                  width: 264,
                  child: RallyCard(
                    onTap: () => c.id == Canon.smashers.id ? context.go('/clubs/${c.id}') : comingSoon(context, 'Chuyển CLB'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('Chủ nhiệm: ${c.chairman}', style: AppText.small),
                          ]),
                        ),
                        if (c.primary) const RallyChip(label: 'CLB chính', tone: ChipTone.court),
                      ]),
                      const SizedBox(height: 10),
                      RallyCard(
                        tone: CardTone.soft,
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Quỹ', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                              Text(fmtMoney(c.fund), style: AppText.num(15, color: c.primary ? AppColors.court600 : AppColors.text)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text('Lịch', style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                            Text(c.schedule, style: AppText.label),
                          ]),
                        ]),
                      ),
                      const Spacer(),
                      Row(children: [
                        const Icon(Symbols.person_rounded, size: 16, color: AppColors.muted),
                        Text(' ${c.members} thành viên', style: AppText.small),
                        const Spacer(),
                        Text('Vào CLB ›', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              GestureDetector(
                onTap: () => context.push('/discover/clubs'),
                child: Container(
                  width: 140,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.card), border: Border.all(color: AppColors.line, width: 2)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const IconTile(icon: Symbols.group_add_rounded, bg: Colors.white, fg: AppColors.court600),
                    const SizedBox(height: 8),
                    Text('Gia nhập\nCLB mới', style: AppText.label, textAlign: TextAlign.center),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ]);
}

class _LastMatch extends StatelessWidget {
  const _LastMatch();
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'Trận gần nhất', icon: Symbols.history_rounded, trailing: Text('Hôm qua · 20:45', style: AppText.small)),
        RallyCard(
          onTap: () => context.go('/clubs/smashers-q7/leaderboard'),
          child: Column(children: [
            Row(children: [
              const RallyChip(label: 'Đôi nam · Xếp hạng', tone: ChipTone.court),
              const SizedBox(width: 8),
              Expanded(child: Text('Sân Thần Sơn', style: AppText.small, overflow: TextOverflow.ellipsis)),
              const RallyChip(label: '+18 Elo', icon: Symbols.arrow_upward_rounded, tone: ChipTone.lime),
            ]),
            const SizedBox(height: 12),
            RallyCard(
              tone: CardTone.soft,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tuấn Kiệt', style: AppText.label),
                    Text('Minh Quân', style: AppText.small),
                    Text('THẮNG', style: AppText.micro.copyWith(color: AppColors.court600)),
                  ]),
                ),
                Text('2 – 1', style: AppText.num(30)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('Văn Đức', style: AppText.label.copyWith(color: AppColors.muted)),
                    Text('Hải Nam', style: AppText.small),
                    Text('THUA', style: AppText.micro),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (final g in ['G1 21–18', 'G2 19–21', 'G3 21–15']) Text(g, style: AppText.num(12, weight: FontWeight.w600, color: AppColors.muted)),
            ]),
          ]),
        ),
      ]);
}
