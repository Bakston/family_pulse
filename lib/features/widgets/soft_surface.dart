import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';

/// Приподнятая неоморфная поверхность (карточки, панели, сетки).
class SoftSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final bool activeAccent;
  final Color? borderColor;
  final String role;
  final String gender;

  /// Для больших списков можно уменьшить силу теней.
  final double shadowStrength;

  const SoftSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.radius = 20,
    this.onTap,
    this.activeAccent = false,
    this.borderColor,
    this.role = 'parent',
    this.gender = 'boy',
    this.shadowStrength = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    final shadows = activeAccent
        ? soft.accentGlowShadows()
        : soft.outsetShadows(
            blur: 12,
            offset: 4.5,
            strength: (shadowStrength * 0.95).clamp(0.2, 1.25),
          );

    final effectiveBorder = borderColor ??
        (activeAccent
            ? soft.accentGlow
            : soft.shadowDark.withValues(alpha: soft.isDark ? 0.42 : 0.16));

    Widget box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: activeAccent ? soft.accent : soft.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: effectiveBorder,
          width: activeAccent || borderColor != null ? 1.5 : 1.0,
        ),
        boxShadow: shadows,
      ),
      child: child,
    );

    if (onTap == null) return box;

    return _PressScaleWrapper(
      onTap: onTap!,
      child: box,
    );
  }
}

/// Имитация «вдавленного» (inset) контейнера для полей ввода, табов и панелей.
class SoftInsetBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final String role;
  final String gender;
  final bool showInsetShadow;

  const SoftInsetBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.margin,
    this.radius = 18,
    this.role = 'parent',
    this.gender = 'boy',
    this.showInsetShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    final content = Padding(
      padding: padding,
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: soft.isDark
            ? soft.panelSurface
            : soft.panelSurface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: soft.shadowDark.withValues(alpha: soft.isDark ? 0.52 : 0.20),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: showInsetShadow
            ? CustomPaint(
                foregroundPainter: _InsetShadowPainter(
                  darkColor: soft.shadowDark
                      .withValues(alpha: soft.isDark ? 0.38 : 0.18),
                  lightColor: soft.shadowLight
                      .withValues(alpha: soft.isDark ? 0.10 : 0.24),
                  radius: radius,
                ),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Тактильная кнопка / капсула с продавливанием и поддержкой гендерного акцента.
class SoftButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool filled;
  final double radius;
  final EdgeInsetsGeometry padding;
  final String role;
  final String gender;

  const SoftButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.filled = false,
    this.radius = 999,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.role = 'parent',
    this.gender = 'boy',
  });

  @override
  State<SoftButton> createState() => _SoftButtonState();
}

class _SoftButtonState extends State<SoftButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.role,
      gender: widget.gender,
    );
    final enabled = widget.onPressed != null;

    final Color bg = widget.filled
        ? soft.accent.withValues(alpha: enabled ? 1.0 : 0.45)
        : (_pressed ? soft.panelSurface : soft.surfaceElevated);
    final Color fg = widget.filled ? soft.onAccent : soft.textPrimary;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed && enabled ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(
              color: widget.filled
                  ? soft.accentGlow.withValues(alpha: 0.75)
                  : soft.shadowDark.withValues(alpha: soft.isDark ? 0.48 : 0.18),
            ),
            boxShadow: _pressed || !enabled
                ? null
                : soft.outsetShadows(blur: 10, offset: 3.5, strength: 0.8),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
              child: IconTheme.merge(
                data: IconThemeData(color: fg, size: 18),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Карточка с пунктирной рамкой (например, «Добавить ребёнка»).
class SoftDashedCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final String role;
  final String gender;

  const SoftDashedCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
    this.role = 'parent',
    this.gender = 'boy',
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final dashColor =
        soft.textSecondary.withValues(alpha: soft.isDark ? 0.55 : 0.42);

    final body = CustomPaint(
      painter: _DashedRRectPainter(
        color: dashColor,
        radius: radius,
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: soft.surface.withValues(alpha: soft.isDark ? 0.65 : 0.72),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );

    if (onTap == null) return body;
    return _PressScaleWrapper(onTap: onTap!, child: body);
  }
}

/// Кольцо/ореол статуса вокруг аватара члена семьи.
class SoftAvatarRing extends StatelessWidget {
  final Widget child;
  final double size;
  final bool online;
  final String role;
  final String gender;

  const SoftAvatarRing({
    super.key,
    required this.child,
    this.size = 48,
    this.online = false,
    this.role = 'parent',
    this.gender = 'boy',
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final ringColor = online ? soft.accent : soft.border;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: soft.surface,
            border: Border.all(color: ringColor, width: 1.8),
            boxShadow: online
                ? [
                    BoxShadow(
                      color: soft.accentGlow.withValues(alpha: 0.35),
                      blurRadius: 9,
                    ),
                  ]
                : soft.outsetShadows(blur: 8, offset: 3, strength: 0.65),
          ),
          child: ClipOval(child: child),
        ),
        if (online)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppTheme.successColor,
                shape: BoxShape.circle,
                border: Border.all(color: soft.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _PressScaleWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _PressScaleWrapper({
    required this.child,
    required this.onTap,
  });

  @override
  State<_PressScaleWrapper> createState() => _PressScaleWrapperState();
}

class _PressScaleWrapperState extends State<_PressScaleWrapper> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class _InsetShadowPainter extends CustomPainter {
  final Color darkColor;
  final Color lightColor;
  final double radius;

  const _InsetShadowPainter({
    required this.darkColor,
    required this.lightColor,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    final topPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [darkColor, Colors.transparent],
        stops: const [0.0, 0.16],
      ).createShader(rect);

    final bottomPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [lightColor, Colors.transparent],
        stops: const [0.0, 0.10],
      ).createShader(rect);

    canvas.drawRRect(rrect, topPaint);
    canvas.drawRRect(rrect, bottomPaint);
  }

  @override
  bool shouldRepaint(covariant _InsetShadowPainter oldDelegate) {
    return oldDelegate.darkColor != darkColor ||
        oldDelegate.lightColor != lightColor ||
        oldDelegate.radius != radius;
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    const dashLength = 6.0;
    const gapLength = 5.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}