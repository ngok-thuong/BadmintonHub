import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'platform.dart';
import 'tokens.dart';
import 'typography.dart';

enum ButtonVariant { primary, ink, lime, ghost, outline, glass, danger, dangerSoft }

/// xs = page-level `h-8` (32px), sm = `.btn-sm` 36, md = `.btn` 48, lg = `.btn-lg` 56.
enum ButtonSize { xs, sm, md, lg }

/// `.btn` family. iOS: press = scale + dim, no ripple. Android: ripple + haptic tick.
class RallyButton extends StatefulWidget {
  const RallyButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.expand = false,
    this.loading = false,
    this.iconColor,
    this.iconFill = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool expand;
  final bool loading;

  /// Icon colour override (e.g. a coral icon on a ghost button). Defaults to the label colour.
  final Color? iconColor;

  /// `ms-fill` icons.
  final bool iconFill;

  @override
  State<RallyButton> createState() => _RallyButtonState();
}

class _RallyButtonState extends State<RallyButton> {
  bool _down = false;
  bool _hover = false;

  // `:hover` backgrounds from app.css (.btn-primary:hover #0F3FCC, .btn-ghost:hover #E4E7F0); others darken slightly.
  Color _hoverBg(Color bg) => switch (widget.variant) {
        ButtonVariant.primary => const Color(0xFF0F3FCC),
        ButtonVariant.ghost => const Color(0xFFE4E7F0),
        ButtonVariant.outline => AppColors.ink100.withValues(alpha: .6),
        _ => Color.lerp(bg, AppColors.ink900, .06)!,
      };

  (Color bg, Color fg, List<BoxShadow>? shadow, BoxBorder? border) get _style => switch (widget.variant) {
        ButtonVariant.primary => (AppColors.court600, Colors.white, AppShadows.court, null),
        ButtonVariant.ink => (AppColors.ink900, Colors.white, null, null),
        ButtonVariant.lime => (AppColors.lime400, AppColors.ink900, AppShadows.lime, null),
        ButtonVariant.ghost => (AppColors.ink100, AppColors.ink900, null, null),
        ButtonVariant.outline => (Colors.transparent, AppColors.ink900, null, Border.all(color: AppColors.line, width: 1.5)),
        ButtonVariant.glass => (Colors.white.withValues(alpha: .1), Colors.white, null, Border.all(color: Colors.white.withValues(alpha: .14))),
        ButtonVariant.danger => (AppColors.coral500, Colors.white, null, null),
        ButtonVariant.dangerSoft => (AppColors.coral100, AppColors.coral600, null, null),
      };

  @override
  Widget build(BuildContext context) {
    final ios = isIOS(context);
    final (bg, fg, shadow, border) = _style;
    final (h, r, fs, pad) = switch (widget.size) {
      ButtonSize.xs => (32.0, 10.0, 12.5, 10.0),
      ButtonSize.sm => (36.0, AppRadius.buttonSm, 13.0, 12.0),
      ButtonSize.md => (48.0, AppRadius.button, 14.5, 18.0),
      ButtonSize.lg => (56.0, AppRadius.buttonLg, 15.5, 20.0),
    };
    final disabled = widget.onPressed == null || widget.loading;
    final iconOnly = widget.label.isEmpty;
    final ic = widget.iconColor ?? fg;
    final gap = widget.size == ButtonSize.md || widget.size == ButtonSize.lg ? 8.0 : 6.0;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
        else if (widget.icon != null)
          Icon(widget.icon, size: fs + 5, color: ic, fill: widget.iconFill ? 1 : 0),
        if ((widget.icon != null || widget.loading) && !iconOnly) SizedBox(width: gap),
        if (!iconOnly) Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.button.copyWith(fontSize: fs, color: fg))),
        if (widget.trailingIcon != null) ...[const SizedBox(width: 6), Icon(widget.trailingIcon, size: fs + 5, color: ic)],
      ],
    );
    final radius = BorderRadius.circular(r);
    final body = AnimatedScale(
      scale: _down ? (ios ? .97 : .965) : 1,
      duration: AppMotion.fast,
      curve: AppMotion.spring,
      child: AnimatedOpacity(
        opacity: widget.onPressed == null && !widget.loading ? .45 : (_down && ios ? .88 : 1),
        duration: AppMotion.fast,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: h,
          width: iconOnly ? h : null,
          decoration: BoxDecoration(color: _hover && !disabled ? _hoverBg(bg) : bg, borderRadius: radius, boxShadow: disabled ? null : shadow, border: border),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              splashFactory: ios ? NoSplash.splashFactory : InkSparkle.splashFactory,
              highlightColor: ios ? Colors.transparent : null,
              onTap: disabled
                  ? null
                  : () {
                      if (!ios) HapticFeedback.selectionClick();
                      widget.onPressed!();
                    },
              onTapDown: disabled ? null : (_) => setState(() => _down = true),
              onTapCancel: () => setState(() => _down = false),
              onTapUp: (_) => setState(() => _down = false),
              onHover: (v) => setState(() => _hover = v),
              child: Padding(padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : pad), child: content),
            ),
          ),
        ),
      ),
    );
    return widget.expand ? SizedBox(width: double.infinity, child: body) : body;
  }
}

/// 42px round icon button used in headers.
class RallyIconButton extends StatelessWidget {
  const RallyIconButton({super.key, required this.icon, this.onPressed, this.tooltip, this.badge = false, this.color});
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool badge;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 42,
        height: 42,
        child: Stack(alignment: Alignment.center, children: [
          IconButton(onPressed: onPressed, tooltip: tooltip, icon: Icon(icon, size: 22, color: color), splashRadius: 21),
          if (badge)
            Positioned(
              top: 9,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: AppColors.coral500, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 2)),
              ),
            ),
        ]),
      );
}
