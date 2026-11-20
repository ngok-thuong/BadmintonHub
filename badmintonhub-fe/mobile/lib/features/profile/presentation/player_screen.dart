// Hồ sơ người chơi — mirrors prototype/pages/profile/player.html (route /players/:id).
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/players_mock.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key, required this.id});
  final String id;

  static IconData _icon(String k) => switch (k) {
        'fire' => Symbols.local_fire_department_rounded,
        'premium' => Symbols.workspace_premium_rounded,
        'calendar' => Symbols.calendar_month_rounded,
        'shield' => Symbols.shield_rounded,
        'groups' => Symbols.groups_rounded,
        'video' => Symbols.videocam_rounded,
        'whistle' => Symbols.sports_rounded,
        'wallet' => Symbols.account_balance_wallet_rounded,
        'handshake' => Symbols.handshake_rounded,
        'qr' => Symbols.qr_code_scanner_rounded,
        _ => Symbols.favorite_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Canon.byId(id);
    final me = ref.watch(meProvider);
    final d = ref.watch(playerDetailProvider(p.id)) ?? ref.watch(playerDetailProvider('HN'))!;
    if (p.isMe || p.elo == null) {
      return RallyPage(
        appBar: const RallyAppBar(kicker: 'Hồ sơ', title: 'Người chơi', showBack: true),
        children: [
          RallyStateView(
            icon: p.isMe ? Symbols.person_rounded : Symbols.hourglass_top_rounded,
            title: p.isMe ? 'Đây là hồ sơ của bạn' : '${p.name} đang chờ duyệt',
            message: p.isMe ? 'Xem Elo, thống kê và huy hiệu của bạn ở tab Cá nhân.' : 'Hồ sơ thi đấu sẽ hiện sau khi được duyệt vào CLB và chơi trận xếp hạng đầu tiên.',
            primaryLabel: p.isMe ? 'Mở tab Cá nhân' : 'Về danh sách thành viên',
            onPrimary: () => context.go(p.isMe ? '/me' : '/clubs/smashers-q7/members'),
          ),
        ],
      );
    }
    final elo = p.elo!;
    final ti = tierIndex(elo);
    final band = tierBands[ti];
    final next = ti + 1 < tierBands.length ? tierBands[ti + 1] : null;
    final pct = (elo - band.$2) / (band.$3 + 1 - band.$2);
    final pMe = eloWinProbability(me.elo!, elo);
    final sections = <Widget>[
      _hero(context, p, d, band.$1, next, pct),
      _stats(d),
      _h2h(me, p, d, pMe),
      _chart(d),
      _recent(context, d),
      _badges(d),
      Center(
        child: TextButton.icon(
          onPressed: () => _more(context, p),
          icon: const Icon(Symbols.flag_rounded, size: 18, color: AppColors.muted),
          label: Text('Báo cáo hoặc chặn người chơi này', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
        ),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Hồ sơ',
        title: 'Người chơi',
        showBack: true,
        actions: [
          RallyIconButton(icon: Symbols.ios_share_rounded, tooltip: 'Chia sẻ', onPressed: () => showRallyToast(context, 'Đã sao chép liên kết hồ sơ', icon: Symbols.link_rounded)),
          RallyIconButton(icon: Symbols.more_horiz_rounded, tooltip: 'Tuỳ chọn khác', onPressed: () => _more(context, p)),
        ],
      ),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _hero(BuildContext context, Player p, PlayerDetail d, String tier, (String, int, int)? next, double pct) => RallyHeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1400),
                curve: AppMotion.easeOut,
                builder: (_, v, child) => CustomPaint(painter: _Ring(v), child: child),
                child: Center(child: RallyAvatar(initials: p.initials, me: true, size: AvatarSize.lg)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(p.name, style: AppText.h2.copyWith(color: Colors.white), overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 6),
                  const Icon(Symbols.verified_rounded, fill: 1, size: 18, color: AppColors.court400),
                ]),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  RallyChip(label: tier, icon: Symbols.military_tech_rounded, tone: ChipTone.glass),
                  RallyChip(label: '#${d.rank} CLB', tone: ChipTone.lime),
                ]),
                const SizedBox(height: 6),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  CountUpText(value: p.elo!, style: AppText.num(30, color: Colors.white, height: 32 / 30)),
                  const SizedBox(width: 4),
                  Text('Elo', style: AppText.smallStrong.copyWith(color: Colors.white60)),
                ]),
                Text(
                  next == null ? 'Hạng cao nhất' : '${fmtPercent(pct)} đường lên ${next.$1} (${fmtElo(next.$2)})',
                  style: AppText.small.copyWith(color: Colors.white.withValues(alpha: .65)),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Symbols.location_on_rounded, size: 18, color: AppColors.lime400),
            const SizedBox(width: 6),
            Expanded(child: Text('${Canon.smashers.name} · ${p.role.label} · ${d.area}', style: AppText.small.copyWith(fontSize: 12.5, color: Colors.white.withValues(alpha: .75)))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final t in d.tags) RallyChip(label: t, tone: ChipTone.glass)]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: RallyButton(label: 'Mời vào kèo', icon: Symbols.bolt_rounded, variant: ButtonVariant.lime, onPressed: () => context.push('/sessions/tonight/invite'))),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: 'Nhắn tin',
                icon: Symbols.chat_bubble_rounded,
                variant: ButtonVariant.glass,
                onPressed: () => showRallyToast(context, 'Tin nhắn với ${p.name} sẽ có ở bản sau', icon: Symbols.chat_bubble_rounded),
              ),
            ),
          ]),
        ]),
      );

  Widget _stats(PlayerDetail d) {
    final rate = d.wins / d.matches;
    Widget tile(String label, Widget value, Widget foot) => Expanded(
          child: RallyCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)), value, foot]),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tile('Trận 2026', CountUpText(value: d.matches, style: AppText.num(24, height: 32 / 24)), Text('${d.wins} thắng · ${d.matches - d.wins} thua', style: AppText.small.copyWith(fontSize: 10.5))),
        const SizedBox(width: 10),
        tile('Tỉ lệ thắng', Text(fmtPercent(rate), style: AppText.num(24, height: 32 / 24, color: AppColors.court600)), Padding(padding: const EdgeInsets.only(top: 6), child: RallyProgressBar(value: rate, height: 6))),
        const SizedBox(width: 10),
        tile('Elo cao nhất', Text(fmtElo(d.peak), style: AppText.num(24, height: 32 / 24)), Text(tierBands[tierIndex(d.peak)].$1, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.gold600))),
      ]),
    );
  }

  Widget _h2h(Player me, Player p, PlayerDetail d, double pMe) {
    final meP = (pMe * 100).round();
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'Đối đầu với bạn', icon: Symbols.swords_rounded, trailing: RallyChip(label: '${d.h2hMe + d.h2hThem} lần chạm trán')),
        RallyCard(
          tone: CardTone.soft,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            RallyAvatar(initials: me.initials, me: true, size: AvatarSize.sm),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: AppText.label),
                Text('${fmtElo(me.elo!)} · bạn', style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: AppShadows.card),
              child: Text.rich(TextSpan(style: AppText.num(20), children: [
                TextSpan(text: '${d.h2hMe}'),
                TextSpan(text: ' : ', style: AppText.num(20, color: AppColors.muted)),
                TextSpan(text: '${d.h2hThem}', style: AppText.num(20, color: AppColors.court600)),
              ])),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(p.name, style: AppText.label, textAlign: TextAlign.right),
                Text(fmtElo(p.elo!), style: AppText.num(10.5, color: AppColors.muted, weight: FontWeight.w500)),
              ]),
            ),
            const SizedBox(width: 8),
            RallyAvatar(initials: p.initials, tint: p.tint, size: AvatarSize.sm),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('Bạn $meP%', style: AppText.num(11.5))),
          Text('${p.name} ${100 - meP}%', style: AppText.num(11.5, color: AppColors.court600)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 10,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pMe),
              duration: const Duration(milliseconds: 1100),
              curve: AppMotion.easeOut,
              builder: (_, v, _) => Row(children: [
                Expanded(flex: (v * 1000).round().clamp(1, 999), child: Container(color: AppColors.ink900)),
                const SizedBox(width: 2),
                Expanded(flex: 1000 - (v * 1000).round().clamp(1, 999), child: Container(color: AppColors.court600)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text.rich(TextSpan(style: AppText.small.copyWith(fontSize: 11), children: [
          const TextSpan(text: 'Xác suất thắng trận đơn theo Elo: '),
          TextSpan(text: '1 / (1 + 10^((${fmtElo(p.elo!)} − ${fmtElo(me.elo!)})/400)) ≈ $meP%', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
        ])),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Symbols.history_rounded, size: 18, color: AppColors.court600),
          const SizedBox(width: 8),
          Expanded(child: Text(d.last, style: AppText.small)),
        ]),
      ]),
    );
  }

  Widget _chart(PlayerDetail d) {
    final s = d.series;
    final delta = s.last - s.first;
    return RallyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Symbols.show_chart_rounded, size: 20, color: AppColors.court600),
                const SizedBox(width: 6),
                Text('Biến động Elo · 90 ngày', style: AppText.section.copyWith(fontSize: 15)),
              ]),
              const SizedBox(height: 2),
              Text('Từ ${fmtElo(s.first)} ${delta >= 0 ? 'lên' : 'xuống'} ${fmtElo(s.last)} · đỉnh ${fmtElo(d.peak)}', style: AppText.small),
            ]),
          ),
          RallyChip(label: '${fmtSigned(delta)} Elo', tone: delta >= 0 ? ChipTone.limeSoft : ChipTone.coral),
        ]),
        const SizedBox(height: 10),
        Semantics(
          label: 'Biểu đồ Elo 90 ngày',
          child: SizedBox(
            height: 144,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1800),
              curve: AppMotion.easeOut,
              builder: (_, t, _) => CustomPaint(painter: _SeriesPainter(s, t)),
            ),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final l in ['21/08', 'Tháng 10', 'Hôm nay']) Text(l, style: AppText.small.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }

  Widget _recent(BuildContext context, PlayerDetail d) => RallyCard(
        child: Column(children: [
          SectionHeader(title: 'Trận gần đây', icon: Symbols.scoreboard_rounded, linkLabel: 'BXH', onLink: () => context.go('/clubs/smashers-q7/leaderboard')),
          for (final (i, m) in d.recent.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: m.win ? AppColors.lime100 : AppColors.coral100, borderRadius: BorderRadius.circular(10)),
                  child: Text(m.win ? 'T' : 'B', style: AppText.num(14, color: m.win ? AppColors.limeText : AppColors.coral600)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${m.win ? 'Thắng' : 'Thua'} ${m.score} · Đôi nam', style: AppText.label)),
                      Text('${fmtSigned(m.delta)} Elo', style: AppText.num(12, color: m.delta > 0 ? AppColors.limeText : AppColors.coral600)),
                    ]),
                    Text(m.who, style: AppText.small.copyWith(color: AppColors.ink700)),
                    Text('${m.sets} · ${m.venue} · ${m.date}', style: AppText.num(11, color: AppColors.muted, weight: FontWeight.w500)),
                  ]),
                ),
              ]),
            ),
        ]),
      );

  Widget _badges(PlayerDetail d) => RallyCard(
        child: Column(children: [
          SectionHeader(title: 'Huy hiệu', icon: Symbols.military_tech_rounded, trailing: Text('${d.badges.length} huy hiệu', style: AppText.small)),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 96,
            children: [
              for (final b in d.badges)
                Column(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: Color(b.bg), borderRadius: BorderRadius.circular(16)),
                    child: Icon(_icon(b.icon), fill: 1, color: Color(b.fg)),
                  ),
                  const SizedBox(height: 4),
                  Text(b.title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.text)),
                  Text(b.sub, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 10)),
                ]),
            ],
          ),
        ]),
      );

  void _more(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: p.name,
        subtitle: 'Tuỳ chọn với người chơi này',
        child: Builder(
          builder: (ctx) {
            Widget opt(IconData ic, Color c, String t, String? s, VoidCallback onTap, {Color? tc}) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RallyCard(
                    tone: CardTone.flat,
                    padding: const EdgeInsets.all(14),
                    onTap: onTap,
                    child: Row(children: [
                      Icon(ic, color: c),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: tc)),
                          if (s != null) Text(s, style: AppText.small),
                        ]),
                      ),
                    ]),
                  ),
                );
            return Column(children: [
              opt(Symbols.link_rounded, AppColors.court600, 'Sao chép liên kết hồ sơ', null, () {
                Navigator.pop(ctx);
                showRallyToast(context, 'Đã sao chép liên kết hồ sơ', icon: Symbols.link_rounded);
              }),
              opt(Symbols.block_rounded, AppColors.ink700, 'Chặn', 'Không thấy nhau trong tìm kiếm & kèo', () {
                Navigator.pop(ctx);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _block(context, p);
                });
              }),
              opt(Symbols.flag_rounded, AppColors.coral500, 'Báo cáo', 'Gửi ban quản trị CLB và SmashClub', () {
                Navigator.pop(ctx);
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (context.mounted) _report(context, p);
                });
              }, tc: AppColors.coral600),
            ]);
          },
        ),
      );

  void _block(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: 'Chặn ${p.name}?',
        subtitle: 'Hai bạn vẫn ở chung CLB, nhưng sẽ không được ghép cặp chung và không thấy tin nhắn của nhau.',
        child: Builder(
          builder: (ctx) => Row(children: [
            Expanded(child: RallyButton(label: 'Huỷ', variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(ctx))),
            const SizedBox(width: 8),
            Expanded(
              child: RallyButton(
                label: 'Chặn',
                variant: ButtonVariant.ink,
                onPressed: () {
                  Navigator.pop(ctx);
                  showRallyToast(context, 'Đã chặn ${p.name}', icon: Symbols.block_rounded);
                },
              ),
            ),
          ]),
        ),
      );

  void _report(BuildContext context, Player p) => showRallySheet<void>(
        context,
        title: 'Báo cáo ${p.name}',
        subtitle: 'Chọn lý do. Báo cáo được giữ kín danh tính.',
        child: _ReportForm(onSent: () => showRallyToast(context, 'Đã gửi báo cáo. Cảm ơn bạn!', icon: Symbols.flag_rounded)),
      );
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.onSent});
  final VoidCallback onSent;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _sel = <String>{};
  @override
  Widget build(BuildContext context) => Column(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in reportReasons) RallyChoiceChip(label: r, selected: _sel.contains(r), onTap: () => setState(() => _sel.contains(r) ? _sel.remove(r) : _sel.add(r))),
        ]),
        const SizedBox(height: 12),
        const TextField(minLines: 3, maxLines: 4, decoration: InputDecoration(hintText: 'Mô tả thêm (không bắt buộc)')),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: RallyButton(label: 'Huỷ', variant: ButtonVariant.ghost, onPressed: () => Navigator.pop(context))),
          const SizedBox(width: 8),
          Expanded(
            child: RallyButton(
              label: 'Gửi báo cáo',
              icon: Symbols.send_rounded,
              variant: ButtonVariant.danger,
              onPressed: _sel.isEmpty
                  ? null
                  : () {
                      Navigator.pop(context);
                      widget.onSent();
                    },
            ),
          ),
        ]),
      ]);
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = Colors.white.withValues(alpha: .1));
    if (v > 0) canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi * 2 * v, false, p..color = AppColors.lime400);
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}

class _SeriesPainter extends CustomPainter {
  _SeriesPainter(this.s, this.t);
  final List<int> s;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final lo = s.reduce(math.min) - 10, hi = s.reduce(math.max) + 10;
    final sy = size.height / 130;
    final grid = Paint()..color = AppColors.ink100;
    for (final y in [25.0, 65, 105]) {
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y * sy), Offset(x + 3, y * sy), grid);
      }
    }
    Offset pt(int i) => Offset(i * size.width / (s.length - 1), (120 - (s[i] - lo) / (hi - lo) * 110) * sy);
    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < s.length; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.court600.withValues(alpha: .24 * t), AppColors.court600.withValues(alpha: 0)]).createShader(Offset.zero & size));
    final m = line.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * t), Paint()
      ..color = AppColors.court600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round);
    if (t > .97) {
      final last = pt(s.length - 1) - const Offset(5, 0);
      canvas.drawCircle(last, 6, Paint()..color = AppColors.ink900);
      canvas.drawCircle(last, 4, Paint()..color = AppColors.lime400);
    }
  }

  @override
  bool shouldRepaint(_SeriesPainter old) => old.t != t;
}
