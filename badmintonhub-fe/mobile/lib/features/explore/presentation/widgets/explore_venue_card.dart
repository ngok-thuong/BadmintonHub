import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart';
import '../../../../core/ui/ui.dart';
import '../../data/explore_mock.dart';
import '../../../../l10n/l10n.dart';

String fmtKm(double km) => '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
String fmtRating(double r) => r.toStringAsFixed(1).replaceAll('.', ',');

/// Carousel venue card (`.vcard`). Active = court-blue ring + glow.
class ExploreVenueCard extends StatelessWidget {
  const ExploreVenueCard({super.key, required this.venue, required this.extra, required this.active, required this.onTap});
  final VenueSummary venue;
  final VenueExtra extra;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    final free = extra.freeTonight;
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.easeOut,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        boxShadow: active
            ? [
                const BoxShadow(color: AppColors.court600, spreadRadius: 2),
                BoxShadow(color: AppColors.court600.withValues(alpha: .45), blurRadius: 40, spreadRadius: -16, offset: const Offset(0, 18)),
              ]
            : AppShadows.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Thumb
              Container(
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: extra.gradient),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(children: [
                  const Positioned.fill(child: CustomPaint(painter: _ThumbCourtPainter())),
                  Positioned(
                    left: 8,
                    top: 8,
                    // free < 0: unknown (live catalogue, booking is P1) → no availability chip.
                    child: free > 0
                        ? RallyChip(label: context.l10n.exploreCardFreeTonight(free), tone: ChipTone.lime, leading: const LiveDot(color: AppColors.ink900, size: 5))
                        : free == 0
                            ? RallyChip(label: context.l10n.exploreCardFullTonight, tone: ChipTone.coral)
                            : const SizedBox.shrink(),
                  ),
                  Positioned(right: 8, top: 8, child: RallyChip(label: fmtKm(venue.distanceKm), tone: ChipTone.glass)),
                  if (extra.badge != null)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(AppRadius.pill)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(extra.badgeIcon == 'history' ? Symbols.history_rounded : Symbols.groups_rounded, size: 14, fill: 1, color: AppColors.gold500),
                          const SizedBox(width: 4),
                          Text(extra.badge!, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.ink700)),
                        ]),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(venue.name, style: AppText.h3.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(context.l10n.exploreCardAddressCourts(venue.address, venue.courts), style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Symbols.star_rounded, size: 14, fill: 1, color: AppColors.goldText),
                    const SizedBox(width: 4),
                    Text.rich(TextSpan(style: AppText.smallStrong.copyWith(fontSize: 11.5, color: AppColors.goldText), children: [
                      TextSpan(text: '${fmtRating(venue.rating)} '),
                      TextSpan(text: '(${venue.reviews})', style: TextStyle(fontWeight: FontWeight.w500, color: AppColors.goldText.withValues(alpha: .7))),
                    ])),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _PriceBox(kicker: context.l10n.venuePriceNormal, price: venue.priceNormal)),
                const SizedBox(width: 8),
                Expanded(child: _PriceBox(kicker: context.l10n.venuePricePeakHours(venue.peak.toUpperCase()), price: venue.pricePeak, peak: true)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PriceBox extends StatelessWidget {
  const _PriceBox({required this.kicker, required this.price, this.peak = false});
  final String kicker;
  final int price;
  final bool peak;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: peak ? AppColors.gold100 : AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kicker, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.micro.copyWith(color: peak ? AppColors.gold600 : AppColors.muted)),
          Text.rich(TextSpan(children: [
            TextSpan(text: fmtMoney(price), style: AppText.num(15)),
            TextSpan(text: '/h', style: AppText.small.copyWith(fontWeight: FontWeight.w600)),
          ])),
        ]),
      );
}

/// Faint top-down court drawn on the venue thumb (lime net).
class _ThumbCourtPainter extends CustomPainter {
  const _ThumbCourtPainter();
  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 300×92, xMidYMid slice → scale by width.
    final s = size.width / 300;
    canvas.save();
    canvas.translate(0, (size.height - 92 * s) / 2);
    canvas.scale(s);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: .28);
    canvas.drawRect(const Rect.fromLTWH(40, 10, 220, 72), p);
    for (final l in const <List<double>>[
      [40.0, 18, 260, 18],
      [40.0, 74, 260, 74],
      [112.0, 10, 112, 82],
      [188.0, 10, 188, 82],
      [40.0, 46, 112, 46],
      [188.0, 46, 260, 46],
    ]) {
      canvas.drawLine(Offset(l[0], l[1]), Offset(l[2], l[3]), p);
    }
    canvas.drawLine(
      const Offset(150, 10),
      const Offset(150, 82),
      Paint()
        ..strokeWidth = 2
        ..color = AppColors.lime400.withValues(alpha: .8),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
