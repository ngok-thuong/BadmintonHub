import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'search_data.dart';

/// Sticky search header (`.s-head`): pill box with search icon, input, clear, QR shortcut + "Huỷ".
class SearchHeader extends StatelessWidget implements PreferredSizeWidget {
  const SearchHeader({super.key, required this.controller, required this.focusNode, required this.onSubmitted, required this.onCancel, required this.onScan});
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onCancel;
  final VoidCallback onScan;

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.paper.withValues(alpha: .94),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(children: [
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.only(left: 14, right: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: const [BoxShadow(color: Color(0x120B1026), blurRadius: 12, offset: Offset(0, 2))],
                  ),
                  child: Row(children: [
                    const Icon(Symbols.search_rounded, size: 22, color: AppColors.ink400),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        autofocus: false,
                        textInputAction: TextInputAction.search,
                        onSubmitted: onSubmitted,
                        style: AppText.bodyStrong.copyWith(fontSize: 15),
                        cursorColor: AppColors.court600,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          hintText: 'Sân, người chơi, CLB, kèo…',
                          hintStyle: AppText.body.copyWith(fontSize: 15, color: AppColors.ink400, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (_, v, _) => AnimatedScale(
                        scale: v.text.isEmpty ? 0 : 1,
                        duration: AppMotion.fast,
                        curve: AppMotion.spring,
                        child: GestureDetector(
                          onTap: () {
                            controller.clear();
                            focusNode.requestFocus();
                          },
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(color: AppColors.ink100, shape: BoxShape.circle),
                            child: const Icon(Symbols.close_rounded, size: 16, color: AppColors.muted),
                          ),
                        ),
                      ),
                    ),
                    Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 6), color: AppColors.line),
                    IconButton(
                      tooltip: 'Quét mã QR',
                      onPressed: onScan,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Symbols.qr_code_scanner_rounded, size: 22, color: AppColors.ink900),
                    ),
                  ]),
                ),
              ),
              TextButton(
                onPressed: onCancel,
                child: Text('Huỷ', style: AppText.label.copyWith(fontSize: 14, color: AppColors.court600)),
              ),
            ]),
          ),
        ),
      );
}

/// Result-type filter chip with live count.
class SearchTypeChip extends StatelessWidget {
  const SearchTypeChip({super.key, required this.type, required this.count, required this.selected, required this.onTap});
  final SearchType type;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink700;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.easeOut,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink900 : Colors.white,
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [BoxShadow(color: Color(0x0D0B1026), blurRadius: 2, offset: Offset(0, 1))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(type.icon, size: 16, color: fg),
          const SizedBox(width: 5),
          Text(type.chip, style: AppText.label.copyWith(fontSize: 12.5, color: fg)),
          const SizedBox(width: 5),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text('$count', key: ValueKey(count), style: AppText.num(12, color: selected ? AppColors.lime400 : (count == 0 ? AppColors.ink400 : AppColors.court600))),
          ),
        ]),
      ),
    );
  }
}

/// One result section (`Sân cầu lông (2)` + link) with typed rows.
class SearchResultGroup extends StatelessWidget {
  const SearchResultGroup({super.key, required this.group, required this.items, required this.query, required this.onTap, required this.onLink});
  final SearchGroupInfo group;
  final List<SearchHit> items;
  final String query;
  final ValueChanged<SearchHit> onTap;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          title: '${group.title} (${items.length})',
          icon: group.icon,
          linkLabel: group.linkLabel,
          onLink: onLink,
        ),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(children: [
            for (var i = 0; i < items.length; i++)
              InkWell(
                onTap: () => onTap(items[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
                  child: switch (items[i].type) {
                    SearchType.venue => _venue(items[i]),
                    SearchType.session => _session(items[i]),
                    SearchType.player => _player(items[i]),
                    _ => _club(items[i]),
                  },
                ),
              ),
          ]),
        ),
      ]);

  Widget _thumb({required Widget child, Color? color, Gradient? gradient}) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: color, gradient: gradient, borderRadius: BorderRadius.circular(14)),
        alignment: Alignment.center,
        child: child,
      );

  Widget _venue(SearchHit d) => Row(children: [
        _thumb(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.court600, AppColors.ink900]),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Symbols.stadium_rounded, size: 20, color: AppColors.lime400),
            Text('${d.courts} SÂN', style: AppText.micro.copyWith(color: AppColors.lime400, fontSize: 8.5)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (d.free) ...[
                const RallyChip(label: 'Còn sân tối nay', tone: ChipTone.limeSoft, leading: SizedBox(width: 6, height: 6, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.lime600, shape: BoxShape.circle)))),
                const SizedBox(width: 6),
              ],
              const Icon(Symbols.star_rounded, fill: 1, size: 14, color: AppColors.gold500),
              Text(' ${d.rating} (${d.reviews})', style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.ink700)),
            ]),
            const SizedBox(height: 2),
            HighlightText(d.name, query, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            Row(children: [
              Flexible(child: HighlightText(d.sub, query, style: AppText.small)),
              Text(' · ${d.km}', style: AppText.smallStrong.copyWith(color: AppColors.ink700)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('từ', style: AppText.small.copyWith(fontSize: 10.5)),
          Text(fmtMoney(d.price), style: AppText.num(14)),
          Text('/giờ', style: AppText.small.copyWith(fontSize: 10.5)),
        ]),
      ]);

  Widget _session(SearchHit d) => Row(children: [
        _thumb(color: AppColors.lime100, child: const Icon(Symbols.sports_tennis_rounded, size: 26, color: AppColors.limeText)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              RallyChip(label: 'Còn ${d.left} slot', icon: Symbols.bolt_rounded, tone: d.left == 1 ? ChipTone.coral : ChipTone.court),
              const SizedBox(width: 6),
              Expanded(child: Text(d.when, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 2),
            HighlightText(d.name, query, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            HighlightText(d.sub, query, style: AppText.small),
            const SizedBox(height: 6),
            Row(children: [
              SizedBox(width: 64, child: RallyProgressBar(value: d.registered / d.capacity, height: 6)),
              const SizedBox(width: 6),
              Text('${d.registered}/${d.capacity}', style: AppText.num(11.5)),
              Expanded(child: Text(' · ${d.extra} · ${d.fee}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11.5))),
            ]),
          ]),
        ),
        const Icon(Symbols.chevron_right_rounded, color: AppColors.ink400),
      ]);

  Widget _player(SearchHit d) => Row(children: [
        SizedBox(
          width: 46,
          height: 46,
          child: FittedBox(child: RallyAvatar(initials: d.ab, tint: d.tint, me: d.me, online: d.online, size: AvatarSize.lg)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: HighlightText(d.name, query, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700))),
              const SizedBox(width: 6),
              _tierPill(d.tier),
            ]),
            Row(children: [
              Text('Elo ${d.elo}', style: AppText.num(12, color: AppColors.ink700)),
              Text(' · ', style: AppText.small),
              Flexible(child: HighlightText(d.sub, query, style: AppText.small)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        RallyChip(label: d.me ? 'Của bạn' : 'Hồ sơ', tone: d.me ? ChipTone.ink : ChipTone.neutral),
      ]);

  Widget _club(SearchHit d) => Row(children: [
        _thumb(
          color: d.mine ? AppColors.lime400 : AppColors.ink900,
          child: Text(d.ab, style: AppText.num(d.ab.length > 2 ? 14 : 16, color: d.mine ? AppColors.ink900 : AppColors.lime400)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            HighlightText(d.name, query, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
            HighlightText(d.sub, query, style: AppText.small),
            const SizedBox(height: 4),
            Row(children: [
              RallyChip(label: d.tag, tone: d.mine ? ChipTone.court : ChipTone.neutral),
              if (d.code.isNotEmpty && !d.mine) ...[
                const SizedBox(width: 6),
                HighlightText(d.code, query, style: AppText.num(11.5, color: AppColors.ink600)),
              ],
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Text(d.mine ? 'Vào CLB' : 'Xem', style: AppText.smallStrong.copyWith(color: AppColors.court600)),
      ]);

  Widget _tierPill(String tier) {
    final (bg, fg) = tier.startsWith('Bạch')
        ? (AppColors.court100, AppColors.court700)
        : tier.startsWith('Vàng')
            ? (AppColors.gold100, AppColors.goldText)
            : (AppColors.ink100, AppColors.ink600);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(tier, style: AppText.smallStrong.copyWith(fontSize: 10, color: fg)),
    );
  }
}

/// Recent-search pill: tap to re-run, × to remove (shrinks out).
class RecentChip extends StatelessWidget {
  const RecentChip({super.key, required this.label, required this.removing, required this.onTap, required this.onRemove});
  final String label;
  final bool removing;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: removing ? .6 : 1,
        duration: const Duration(milliseconds: 250),
        curve: AppMotion.easeOut,
        child: AnimatedOpacity(
          opacity: removing ? 0 : 1,
          duration: const Duration(milliseconds: 250),
          child: Container(
            height: 36,
            padding: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), boxShadow: const [BoxShadow(color: Color(0x0D0B1026), blurRadius: 2, offset: Offset(0, 1))]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Symbols.schedule_rounded, size: 16, color: AppColors.ink400),
                    const SizedBox(width: 5),
                    Text(label, style: AppText.label.copyWith(fontSize: 12.5, color: AppColors.ink700)),
                  ]),
                ),
              ),
              Semantics(
                label: 'Xoá mục $label',
                button: true,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 28,
                    height: 28,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: const BoxDecoration(color: AppColors.ink100, shape: BoxShape.circle),
                    child: const Icon(Symbols.close_rounded, size: 14, color: AppColors.muted),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
