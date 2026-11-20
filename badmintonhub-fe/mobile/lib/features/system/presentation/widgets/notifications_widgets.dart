import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'notifications_data.dart';

/// `.nf` card: icon tile with unread dot, kicker + time, title/body, optional extra + footer actions.
/// Unread cards get a 3px left accent (court · lime when urgent · coral when warn).
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.item,
    required this.unread,
    this.kicker,
    this.extra,
    this.footer,
    this.trailing,
    this.background = AppColors.surface,
    this.onTap,
    this.showTitle = true,
  });
  final NotifItem item;
  final bool unread;
  final Widget? kicker;
  final Widget? extra;
  final Widget? footer;
  final Widget? trailing;
  final Color background;
  final VoidCallback? onTap;
  final bool showTitle;

  Color get _accent => switch (item.accent) {
        NotifAccent.urgent => AppColors.lime500,
        NotifAccent.warn => AppColors.coral500,
        NotifAccent.normal => AppColors.court600,
      };

  @override
  Widget build(BuildContext context) {
    final bold = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800);
    final radius = BorderRadius.circular(AppRadius.card);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(color: background, borderRadius: radius, boxShadow: AppShadows.card),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Stack(children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: AnimatedOpacity(opacity: unread ? 1 : 0, duration: AppMotion.slow, child: Container(width: 3, color: _accent)),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: Stack(clipBehavior: Clip.none, children: [
                        IconTile(icon: item.icon, bg: item.iconBg, fg: item.iconFg, size: 44, filled: true),
                        Positioned(
                          top: -3,
                          right: -3,
                          child: AnimatedScale(
                            scale: unread ? 1 : .2,
                            duration: AppMotion.slow,
                            curve: AppMotion.easeOut,
                            child: AnimatedOpacity(
                              opacity: unread ? 1 : 0,
                              duration: AppMotion.slow,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  color: item.accent == NotifAccent.urgent ? AppColors.lime500 : AppColors.court600,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2.5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: kicker ?? Text(item.kicker, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.micro.copyWith(color: item.iconFg == AppColors.lime400 ? AppColors.court600 : item.iconFg, letterSpacing: .4)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(item.time, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 4),
                        if (showTitle) Text.rich(TextSpan(children: richSpans(item.title, bold)), style: AppText.bodyStrong.copyWith(height: 1.35)),
                        if (item.body != null) ...[
                          const SizedBox(height: 2),
                          Text.rich(TextSpan(children: richSpans(item.body!, AppText.smallStrong.copyWith(fontSize: 12.5))), style: AppText.small.copyWith(fontSize: 12.5, height: 1.4)),
                        ],
                        if (extra != null) ...[const SizedBox(height: 8), extra!],
                      ]),
                    ),
                    if (trailing != null) ...[const SizedBox(width: 4), trailing!],
                  ]),
                  if (footer != null)
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.only(top: 12),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                      child: AnimatedSwitcher(
                        duration: AppMotion.base,
                        switchInCurve: AppMotion.easeOut,
                        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: c)),
                        child: footer!,
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Filter segment with unread count bubbles (`.seg` + `.cnt`).
class NotificationsSegment extends StatelessWidget {
  const NotificationsSegment({super.key, required this.value, required this.counts, required this.onChanged});
  final NotifCat value;
  final Map<NotifCat, int> counts;
  final ValueChanged<NotifCat> onChanged;

  @override
  Widget build(BuildContext context) {
    const keys = NotifCat.values;
    final idx = keys.indexOf(value);
    return LayoutBuilder(builder: (context, c) {
      // "Buổi & trận" needs more room than the others.
      const flex = [9, 12, 7, 7];
      final unit = (c.maxWidth - 8) / flex.reduce((a, b) => a + b);
      final left = unit * flex.take(idx).fold<int>(0, (a, b) => a + b);
      return Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFE9ECF3), borderRadius: BorderRadius.circular(14)),
        child: Stack(children: [
          AnimatedPositioned(
            duration: AppMotion.base,
            curve: AppMotion.spring,
            left: left,
            top: 0,
            bottom: 0,
            width: unit * flex[idx],
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [BoxShadow(color: Color(0x2E0B1026), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2))],
              ),
            ),
          ),
          Row(children: [
            for (var i = 0; i < keys.length; i++)
              Expanded(
                flex: flex[i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(keys[i]),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: Text(keys[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(fontSize: 12.5, color: keys[i] == value ? AppColors.ink900 : AppColors.muted)),
                    ),
                    AnimatedScale(
                      scale: (counts[keys[i]] ?? 0) > 0 ? 1 : 0,
                      duration: AppMotion.fast,
                      curve: AppMotion.spring,
                      child: Container(
                        margin: const EdgeInsets.only(left: 4),
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: AppColors.court600, borderRadius: BorderRadius.circular(99)),
                        child: Text('${counts[keys[i]] ?? 0}', style: AppText.num(10.5, color: Colors.white, height: 1)),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ]),
      );
    });
  }
}
