// `.seg` with icon + count badge per segment (prototype explore: "📍 Sân" / "🏸 Kèo mở [3]").
// Same track/thumb/spring as core RallySegmented, which only takes plain labels.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';

class ExploreSegment {
  const ExploreSegment(this.label, this.icon, {this.badge});
  final String label;
  final IconData icon;
  final String? badge;
}

class ExploreSegmented<T> extends StatelessWidget {
  const ExploreSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });
  final Map<T, ExploreSegment> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final keys = segments.keys.toList();
    final idx = keys.indexOf(value).clamp(0, keys.length - 1);
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 8) / keys.length;
        return Container(
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFE9ECF3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 450),
                curve: AppMotion.spring,
                left: idx * w,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2E0B1026),
                        blurRadius: 8,
                        spreadRadius: -2,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    for (final k in keys)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: k == value,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onChanged(k),
                            child: TweenAnimationBuilder<Color?>(
                              tween: ColorTween(
                                end: k == value
                                    ? AppColors.ink900
                                    : AppColors.muted,
                              ),
                              duration: const Duration(milliseconds: 250),
                              builder: (_, color, _) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    segments[k]!.icon,
                                    size: 18,
                                    color: color,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    segments[k]!.label,
                                    style: AppText.label.copyWith(color: color),
                                  ),
                                  if (segments[k]!.badge != null) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      height: 18,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.lime400,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        segments[k]!.badge!,
                                        style: AppText.smallStrong.copyWith(
                                          fontSize: 10.5,
                                          height: 1,
                                          color: AppColors.ink900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
