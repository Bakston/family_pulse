import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';

enum SoftActionButtonVariant {
  secondary,
  primary,
}

/// Единая кнопка приложения для шторок, карточек и форм.
class SoftActionButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final SoftActionButtonVariant variant;
  final double radius;
  final EdgeInsetsGeometry padding;
  final String role;
  final String gender;
  final bool fullWidth;

  const SoftActionButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.variant = SoftActionButtonVariant.secondary,
    this.radius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    this.role = 'parent',
    this.gender = 'boy',
    this.fullWidth = true,
  });

  @override
  State<SoftActionButton> createState() => _SoftActionButtonState();
}

class _SoftActionButtonState extends State<SoftActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.role,
      gender: widget.gender,
    );
    final enabled = widget.onPressed != null;
    final isPrimary = widget.variant == SoftActionButtonVariant.primary;

    final Color background = isPrimary
        ? soft.accent.withValues(alpha: enabled ? 1.0 : 0.45)
        : (_pressed ? soft.panelSurface : soft.surfaceElevated);
    final Color foreground = isPrimary ? soft.onAccent : soft.textPrimary;

    final List<BoxShadow>? shadows = (!_pressed && enabled)
        ? (isPrimary
            ? soft.accentGlowShadows()
            : soft.outsetShadows(blur: 12, offset: 5, strength: 0.95))
        : null;

    final Widget button = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed && enabled ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 95),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          padding: widget.padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(
              color: isPrimary
                  ? soft.accentGlow.withValues(alpha: 0.85)
                  : soft.shadowDark.withValues(
                      alpha: soft.isDark ? 0.5 : 0.25,
                    ),
              width: 1.1,
            ),
            boxShadow: shadows,
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: foreground,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: foreground, size: 19),
              child: widget.child,
            ),
          ),
        ),
      ),
    );

    if (!widget.fullWidth) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}