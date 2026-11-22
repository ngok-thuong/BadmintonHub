import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/l10n.dart';
import 'platform.dart';
import 'tokens.dart';
import 'typography.dart';

class _Tab {
  const _Tab(this.label, this.icon);
  final String Function(AppLocalizations) label;
  final IconData icon;
}

final _tabs = [
  _Tab((l) => l.navHome, Symbols.home_rounded),
  _Tab((l) => l.navSchedule, Symbols.calendar_month_rounded),
  _Tab((l) => l.navExplore, Symbols.explore_rounded),
  _Tab((l) => l.navClub, Symbols.groups_rounded),
  _Tab((l) => l.navProfile, Symbols.person_rounded),
];

/// Root scaffold for the 5 tabs (StatefulShellRoute). Adaptive bottom navigation:
/// iOS = floating ink pill bar above the home indicator; Android = Material 3 NavigationBar with lime indicator.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  void _go(int i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    return Scaffold(
      extendBody: ios,
      body: navigationShell,
      bottomNavigationBar: ios ? _IosNavBar(index: navigationShell.currentIndex, onTap: _go) : _AndroidNavBar(index: navigationShell.currentIndex, onTap: _go),
    );
  }
}

class _AndroidNavBar extends StatelessWidget {
  const _AndroidNavBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFFF2F4FA),
          indicatorColor: AppColors.lime400,
          surfaceTintColor: Colors.transparent,
          height: 80,
          labelTextStyle: WidgetStateProperty.resolveWith((s) => AppText.small.copyWith(
                fontSize: 12,
                color: AppColors.ink900,
                fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
              )),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: onTap,
            destinations: [
              for (var i = 0; i < _tabs.length; i++)
                NavigationDestination(
                  icon: Badge(isLabelVisible: i == 3, backgroundColor: AppColors.coral500, smallSize: 7, child: Icon(_tabs[i].icon, color: const Color(0xFF4A5170))),
                  selectedIcon: Icon(_tabs[i].icon, fill: 1, color: AppColors.ink900),
                  label: _tabs[i].label(context.l10n),
                ),
            ],
          ),
        ),
      );
}

class _IosNavBar extends StatelessWidget {
  const _IosNavBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [AppColors.paper, AppColors.paper.withValues(alpha: .92), AppColors.paper.withValues(alpha: 0)],
          stops: const [0, .55, 1],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 14, 10, bottom > 0 ? bottom : 8),
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            color: AppColors.ink900,
            borderRadius: BorderRadius.circular(AppRadius.navBar),
            boxShadow: const [BoxShadow(color: Color(0x8C0B1026), blurRadius: 34, spreadRadius: -12, offset: Offset(0, 14))],
          ),
          child: LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 16) / _tabs.length;
            return Stack(children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 550),
                curve: AppMotion.spring,
                left: 8 + index * w,
                top: 7,
                width: w,
                height: 46,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.lime400,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [BoxShadow(color: Color(0x8CD4FF3A), blurRadius: 18, spreadRadius: -4, offset: Offset(0, 6))],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  for (var i = 0; i < _tabs.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(i),
                        child: Stack(alignment: Alignment.center, children: [
                          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(_tabs[i].icon, size: 23, fill: i == index ? 1 : 0, color: i == index ? AppColors.ink900 : Colors.white.withValues(alpha: .62)),
                            const SizedBox(height: 2),
                            Text(_tabs[i].label(context.l10n), style: AppText.small.copyWith(fontSize: 10, fontWeight: FontWeight.w600, color: i == index ? AppColors.ink900 : Colors.white.withValues(alpha: .62))),
                          ]),
                          if (i == 3)
                            Positioned(
                              top: 9,
                              right: w / 2 - 16,
                              child: Container(width: 7, height: 7, decoration: BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle, border: Border.all(color: AppColors.ink900, width: 2))),
                            ),
                        ]),
                      ),
                    ),
                ]),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Standard page: header + padded scroll body with 20px section gaps (`.app-main`) + optional sticky bottom bar.
/// Children animate in with a 60ms stagger (DESIGN-SYSTEM §10).
class RallyPage extends StatelessWidget {
  const RallyPage({super.key, this.appBar, required this.children, this.bottomBar, this.floating, this.padding, this.gap = AppSpace.sectionGap, this.top});
  final PreferredSizeWidget? appBar;
  final List<Widget> children;
  final Widget? bottomBar;
  final Widget? floating;
  final EdgeInsetsGeometry? padding;
  final double gap;

  /// Non-padded widget placed directly under the app bar (e.g. ClubTabBar).
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final inShell = StatefulNavigationShell.maybeOf(context) != null;
    final extraBottom = inShell ? (isIOS(context) ? 100.0 : 24.0) : 24.0;
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floating,
      bottomNavigationBar: bottomBar,
      // Content scrolls *behind* the (gradient-topped) action bar like the prototype's fixed `.action-bar`.
      extendBody: bottomBar != null,
      body: Builder(builder: (context) {
        // With extendBody the bar height arrives as bottom padding; add it to the list's own bottom inset.
        final barInset = bottomBar != null ? MediaQuery.paddingOf(context).bottom : 0.0;
        final base = (padding ?? EdgeInsets.fromLTRB(16, 8, 16, extraBottom)).resolve(Directionality.of(context));
        return Column(children: [
          ?top,
          Expanded(
            // Children (nested GridView/ListView) must not re-apply the safe-area insets the page already handles.
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: ListView.separated(
                padding: base.copyWith(bottom: base.bottom + barInset),
                itemCount: children.length,
                separatorBuilder: (_, _) => SizedBox(height: gap),
                itemBuilder: (_, i) => children[i],
              ),
            ),
          ),
        ]);
      }),
    );
  }
}
