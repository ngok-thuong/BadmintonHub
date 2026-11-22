import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'search_data.dart';
import 'package:badminton_hub/l10n/l10n.dart';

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
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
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
                    const Icon(Symbols.search_rounded, size: 24, color: AppColors.court600),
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
                          hintText: context.l10n.searchHint,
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
                            child: const Icon(Symbols.close_rounded, size: 15, color: AppColors.muted),
                          ),
                        ),
                      ),
                    ),
                    Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 2), color: AppColors.line),
                    Tooltip(
                      message: context.l10n.searchScanQrTooltip,
                      child: PressScale(
                        onTap: onScan,
                        scale: .9,
                        child: const SizedBox(width: 36, height: 36, child: Icon(Symbols.qr_code_scanner_rounded, size: 18, color: AppColors.court600)),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onCancel,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Text(context.l10n.commonCancel, style: AppText.label.copyWith(fontSize: 14, color: AppColors.court600)),
                ),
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
  Color get _iconColor => switch (type) {
        SearchType.all => AppColors.lime400,
        SearchType.session => AppColors.coral500,
        _ => AppColors.court600,
      };

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink700;
    return PressScale(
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
          Icon(type.icon, size: 14, color: _iconColor),
          const SizedBox(width: 4),
          Text(type.chip(context.l10n), style: AppText.label.copyWith(fontSize: 12.5, color: fg)),
          const SizedBox(width: 4),
          AnimatedContainer(
            duration: AppMotion.fast,
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: selected ? AppColors.lime400 : AppColors.ink100, borderRadius: BorderRadius.circular(99)),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text('$count', key: ValueKey(count), style: AppText.num(11, color: selected ? AppColors.ink900 : AppColors.muted, height: 1)),
            ),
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
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Icon(group.icon, size: 18, color: AppColors.court600),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(TextSpan(style: AppText.section.copyWith(fontSize: 15), children: [
                TextSpan(text: '${group.title(context.l10n)} '),
                TextSpan(text: '(${items.length})', style: AppText.num(15, color: AppColors.muted)),
              ])),
            ),
            GestureDetector(
              onTap: onLink,
              child: Row(children: [
                Text(group.linkLabel(context.l10n), style: AppText.smallStrong.copyWith(color: AppColors.court600, fontSize: 12.5)),
                const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.court600),
              ]),
            ),
          ]),
        ),
        RallyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (var i = 0; i < items.length; i++)
              InkWell(
                onTap: () => onTap(items[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.ink100))),
                  child: switch (items[i].type) {
                    SearchType.venue => _venue(items[i], context.l10n),
                    SearchType.session => _session(items[i], context.l10n),
                    SearchType.player => _player(items[i], context.l10n),
                    _ => _club(items[i], context.l10n),
                  },
                ),
              ),
          ]),
        ),
      ]);

  static final _name = AppText.bodyStrong.copyWith(fontSize: 14.5, height: 20 / 14.5, fontWeight: FontWeight.w800);

  Widget _mini(String label, {Color bg = AppColors.ink100, Color fg = AppColors.ink700, Widget? leading, Widget? trailing}) => Container(
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) ...[leading, const SizedBox(width: 4)],
          Text(label, style: AppText.smallStrong.copyWith(fontSize: 10, height: 1, color: fg)),
          ?trailing,
        ]),
      );

  Widget _pillButton(String label, {bool primary = false}) => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: primary ? AppColors.court600 : AppColors.ink100, borderRadius: BorderRadius.circular(99), boxShadow: primary ? AppShadows.court : null),
        child: Text(label, style: AppText.button.copyWith(fontSize: 13, color: primary ? Colors.white : AppColors.ink900)),
      );

  Widget _venue(SearchHit d, AppLocalizations l) => Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.court600, AppColors.ink900]),
          ),
          child: Stack(children: [
            const Center(child: Icon(Symbols.stadium_rounded, size: 24, fill: 1, color: AppColors.lime400)),
            Positioned(right: 4, bottom: 4, child: Text(l.searchCourtsBadge(d.courts), style: AppText.num(9, color: Colors.white.withValues(alpha: .9), height: 1))),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (d.free) _mini(l.searchFreeTonight, bg: AppColors.lime100, fg: AppColors.limeText, leading: Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.lime600, shape: BoxShape.circle))),
              const Spacer(),
              _mini('${d.rating} (${d.reviews})', leading: const Icon(Symbols.star_rounded, fill: 1, size: 12, color: AppColors.gold500)),
            ]),
            const SizedBox(height: 4),
            HighlightText(d.name, query, style: _name),
            Text.rich(
              TextSpan(children: [
                ...highlightSpans(d.sub, query),
                const TextSpan(text: ' · '),
                TextSpan(text: d.km, style: AppText.num(12, color: AppColors.ink900)),
              ]),
              style: AppText.small,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(l.searchPriceFrom, style: AppText.small.copyWith(fontSize: 10.5)),
          Text(fmtMoney(d.price), style: AppText.num(13, color: AppColors.court600).copyWith(letterSpacing: -.03 * 13)),
          Text(l.searchPerHour, style: AppText.small.copyWith(fontSize: 10.5)),
        ]),
      ]);

  Widget _session(SearchHit d, AppLocalizations l) => Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: AppColors.lime100, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Symbols.sports_tennis_rounded, size: 24, fill: 1, color: AppColors.limeText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _mini(
                l.searchSlotsLeft(d.left),
                bg: d.left == 1 ? AppColors.coral100 : AppColors.lime100,
                fg: d.left == 1 ? AppColors.coral600 : AppColors.limeText,
                leading: Icon(Symbols.bolt_rounded, size: 12, color: d.left == 1 ? AppColors.coral600 : AppColors.limeText),
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(d.when, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 4),
            HighlightText(d.name, query, style: _name),
            HighlightText(d.sub, query, style: AppText.small),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: RallyProgressBar(value: d.registered / d.capacity, height: 6)),
              const SizedBox(width: 8),
              Text('${d.registered}/${d.capacity}', style: AppText.num(11)),
              const SizedBox(width: 8),
              Text('· ${d.extra}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(fontSize: 11)),
            ]),
          ]),
        ),
        const SizedBox(width: 12),
        const Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.ink300),
      ]);

  Widget _player(SearchHit d, AppLocalizations l) => Row(children: [
        SizedBox(
          width: 46,
          height: 46,
          child: FittedBox(child: RallyAvatar(initials: d.ab, tint: d.tint, me: d.me, online: d.online, size: AvatarSize.lg)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: HighlightText(d.name, query, style: _name)),
              const SizedBox(width: 6),
              _tierPill(d.tier),
            ]),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: 'Elo ${d.elo}', style: AppText.num(12, color: AppColors.ink900)),
                const TextSpan(text: ' · '),
                ...highlightSpans(d.sub, query),
              ]),
              style: AppText.small,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ]),
        ),
        const SizedBox(width: 12),
        _pillButton(d.me ? l.searchYours : l.searchProfile),
      ]);

  Widget _club(SearchHit d, AppLocalizations l) => Row(children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: d.mine ? AppColors.lime400 : AppColors.ink900, borderRadius: BorderRadius.circular(14)),
          child: Text(d.ab, style: AppText.num(13, color: d.mine ? AppColors.ink900 : AppColors.lime400)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            HighlightText(d.name, query, style: _name),
            HighlightText(d.sub, query, style: AppText.small),
            const SizedBox(height: 4),
            _mini(
              d.tag,
              bg: d.mine ? AppColors.court100 : (d.tag == 'Mở' ? AppColors.lime100 : AppColors.ink100),
              fg: d.mine ? AppColors.court700 : (d.tag == 'Mở' ? AppColors.limeText : AppColors.ink700),
              trailing: d.code.isNotEmpty && !d.mine ? Text(' · ${d.code}', style: AppText.num(10, height: 1, color: AppColors.ink700)) : null,
            ),
          ]),
        ),
        const SizedBox(width: 12),
        _pillButton(d.mine ? l.searchEnterClub : l.searchView, primary: d.mine),
      ]);

  Widget _tierPill(String tier) {
    final (bg, fg) = tier.startsWith('Bạch')
        ? (AppColors.court100, AppColors.court700)
        : tier.startsWith('Vàng')
            ? (AppColors.gold100, AppColors.goldText)
            : (AppColors.ink100, AppColors.ink600);
    return _mini(tier, bg: bg, fg: fg);
  }
}

/// Recent-search pill (`.rec`): tap to re-run, × to remove (shrinks out).
class RecentChip extends StatelessWidget {
  const RecentChip({super.key, required this.label, required this.removing, required this.onTap, required this.onRemove});
  final String label;
  final bool removing;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: removing ? .6 : 1,
        duration: const Duration(milliseconds: 300),
        curve: AppMotion.spring,
        child: AnimatedOpacity(
          opacity: removing ? 0 : 1,
          duration: const Duration(milliseconds: 300),
          child: Container(
            height: 34,
            padding: const EdgeInsets.only(left: 12, right: 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), boxShadow: const [BoxShadow(color: Color(0x0D0B1026), blurRadius: 2, offset: Offset(0, 1))]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Symbols.schedule_rounded, size: 15, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Text(label, style: AppText.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 6),
              Semantics(
                label: context.l10n.searchRemoveRecent(label),
                button: true,
                child: GestureDetector(
                  onTap: onRemove,
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox(width: 22, height: 22, child: Icon(Symbols.close_rounded, size: 15, color: AppColors.ink400)),
                ),
              ),
            ]),
          ),
        ),
      );
}
