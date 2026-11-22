import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/l10n.dart';
import 'platform.dart';
import 'tokens.dart';
import 'typography.dart';

/// Toast: iOS = banner at the top (below the Dynamic Island); Android = snackbar at the bottom (§4.2).
void showRallyToast(BuildContext context, String message, {IconData icon = Symbols.check_circle_rounded}) {
  final ios = isIOS(context);
  final content = Row(children: [
    Icon(icon, color: AppColors.lime400, fill: 1, size: 22),
    const SizedBox(width: 10),
    Expanded(child: Text(message, style: AppText.bodyStrong.copyWith(color: Colors.white))),
  ]);
  if (!ios) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: content, duration: const Duration(milliseconds: 2400)));
    return;
  }
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Positioned(
      top: MediaQuery.paddingOf(ctx).top + 8,
      left: 16,
      right: 16,
      child: _TopBanner(child: content, onDone: () => entry.remove()),
    ),
  );
  overlay.insert(entry);
}

class _TopBanner extends StatefulWidget {
  const _TopBanner({required this.child, required this.onDone});
  final Widget child;
  final VoidCallback onDone;
  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..forward();
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SlideTransition(
        position: Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: AppMotion.spring)),
        child: Material(
          color: AppColors.ink900,
          elevation: 8,
          shadowColor: AppColors.ink900.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(16),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: widget.child),
        ),
      );
}

/// Bottom sheet with platform handle and 28px top radius.
/// [centerTitle] centres title + subtitle (confirm sheets); [titleTrailing] sits right of the title (e.g. a chip).
Future<T?> showRallySheet<T>(BuildContext context, {required String title, String? subtitle, required Widget child, bool centerTitle = false, Widget? titleTrailing}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: centerTitle ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        if (titleTrailing == null)
          Text(title, style: AppText.h2, textAlign: centerTitle ? TextAlign.center : TextAlign.start)
        else
          Row(children: [Expanded(child: Text(title, style: AppText.h2)), titleTrailing]),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle, style: AppText.small.copyWith(fontSize: 13), textAlign: centerTitle ? TextAlign.center : TextAlign.start),
        ],
        const SizedBox(height: 14),
        Flexible(child: SingleChildScrollView(child: child)),
      ]),
    ),
  );
}

/// Placeholder action for features not in this build.
void comingSoon(BuildContext context, [String? what]) =>
    showRallyToast(context, context.l10n.commonComingSoon(what ?? context.l10n.commonFeature), icon: Symbols.construction_rounded);
