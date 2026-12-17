import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../child/screens/child_analytics_screen.dart';

class ChildDeviceStatsCard extends StatefulWidget {
  final bool isOnline;
  final String lastResponseText;
  final String protectionStatus;
  final bool isProtectionActive;
  final String? childId;
  final String? childName;
  final VoidCallback? onTap;
  final VoidCallback? onOpenAnalytics;
  final String analyticsButtonLabel;
  final bool initiallyExpanded;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;

  const ChildDeviceStatsCard({
    super.key,
    required this.isOnline,
    required this.lastResponseText,
    this.protectionStatus = 'Активны',
    this.isProtectionActive = true,
    this.childId,
    this.childName,
    this.onTap,
    this.onOpenAnalytics,
    this.analyticsButtonLabel = 'Аналитика и отчёты',
    this.initiallyExpanded = false,
    this.initiallyLocked = false,
    this.onLockChanged,
  });

  @override
  State<ChildDeviceStatsCard> createState() => _ChildDeviceStatsCardState();
}

class _ChildDeviceStatsCardState extends State<ChildDeviceStatsCard>
    with SingleTickerProviderStateMixin {
  static const double _sheetHeight = 148.0;
  // Уже основного листа на 10px с каждого края
  static const double _sheetHorizontalInset = 10.0;
  static const double _cutoutRadius = 24.0;
  static const double _peekHeight = 56.0;
  static const double _topOverlap = 32.0;
  static const double _bottomHandleHeight = 32.0;
  // Симметричный зазор между нижним разделителем и вершиной выреза
  static const double _dividerToCutoutGap = 14.0;
  static const double _folderBorderWidth = 1.2;

  static const Color _folderSurface = Color(0xFFFFF3D6);
  static const Color _folderDivider = Color(0xFFE8CE96);
  static const Color _sheetSurface = Colors.white;
  static const Color _buttonSurface = Color(0xFFF9FAFB);
  static const Color _buttonBorder = Color(0xFFE5E7EB);
  static const Color _textPrimary = Color(0xFF1F2937);

  late final AnimationController _controller;
  late bool _isLocked;

  @override
  void initState() {
    super.initState();
    _isLocked = widget.initiallyLocked;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: (!_isLocked && widget.initiallyExpanded) ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant ChildDeviceStatsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initiallyLocked != widget.initiallyLocked) {
      setLocked(widget.initiallyLocked, notify: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void setLocked(bool value, {bool notify = true}) {
    if (_isLocked == value) return;
    setState(() {
      _isLocked = value;
    });
    if (_isLocked) {
      _controller.reverse();
    }
    if (notify) {
      widget.onLockChanged?.call(_isLocked);
    }
  }

  void _toggle() {
    widget.onTap?.call();
    if (_isLocked) return;
    if (_controller.value >= 0.5) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_isLocked) return;
    final delta = (details.primaryDelta ?? 0) / _sheetHeight;
    _controller.value = (_controller.value + delta).clamp(0.0, 1.0);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_isLocked) return;
    final velocity = details.primaryVelocity ?? 0;

    if (velocity > 240) {
      _controller.forward();
    } else if (velocity < -240) {
      _controller.reverse();
    } else if (_controller.value >= 0.35) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _handleAnalyticsPressed(BuildContext context) {
    if (widget.onOpenAnalytics != null) {
      widget.onOpenAnalytics!();
      return;
    }

    final resolvedChildId = widget.childId?.trim() ?? '';
    if (resolvedChildId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChildAnalyticsScreen(
            childId: resolvedChildId,
            childName: widget.childName?.trim() ?? '',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Не указан идентификатор профиля для аналитики'),
      ),
    );
  }

  Widget _buildStaticFolder() {
    final onlineLabel = widget.isOnline ? 'В сети' : 'Ожидание сигнала';
    final onlineColor =
        widget.isOnline ? const Color(0xFF1E8E3E) : const Color(0xFFDC2626);
    final protectionColor = widget.isProtectionActive
        ? const Color(0xFF1682D4)
        : const Color(0xFF64748B);
    const neutralIconColor = Color(0xFF475569);

    return CustomPaint(
      painter: const _FolderBodyPainter(
        bodyColor: _folderSurface,
        borderColor: _folderDivider,
        borderWidth: _folderBorderWidth,
        radius: 28.0,
        cutoutRadius: _cutoutRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Text(
                'Статистика устройства',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(
                height: 1,
                thickness: 1,
                color: _folderDivider,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                14,
                12,
                _dividerToCutoutGap,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricColumn(
                      icon: Icons.wifi_tethering_rounded,
                      iconColor: onlineColor,
                      label: onlineLabel,
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      icon: Icons.shield_outlined,
                      iconColor: protectionColor,
                      label: widget.protectionStatus,
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      icon: Icons.history_rounded,
                      iconColor: neutralIconColor,
                      label: widget.lastResponseText,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(
                height: 1,
                thickness: 1,
                color: _folderDivider,
              ),
            ),
            const SizedBox(
              height: _cutoutRadius + _dividerToCutoutGap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetBody(BuildContext context, double t) {
    return Container(
      height: _sheetHeight,
      padding: const EdgeInsets.fromLTRB(16, 44, 16, 8),
      decoration: BoxDecoration(
        color: _sheetSurface,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _handleAnalyticsPressed(context),
              style: OutlinedButton.styleFrom(
                backgroundColor: _buttonSurface,
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: const BorderSide(
                  color: _buttonBorder,
                  width: 1.2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                foregroundColor: _textPrimary,
              ),
              child: Text(
                widget.analyticsButtonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: _isLocked
                ? const Icon(
                    Icons.lock_rounded,
                    size: 20,
                    color: _textPrimary,
                  )
                : Transform.rotate(
                    angle: t * math.pi,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: _textPrimary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomHandleZone(double handleHeight) {
    if (handleHeight <= 0) return const SizedBox.shrink();

    return Positioned(
      left: _sheetHorizontalInset,
      right: _sheetHorizontalInset,
      bottom: 0,
      height: handleHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _isLocked ? null : _toggle,
        onVerticalDragUpdate: _isLocked ? null : _onVerticalDragUpdate,
        onVerticalDragEnd: _isLocked ? null : _onVerticalDragEnd,
        child: const SizedBox.expand(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final staticFolder = _buildStaticFolder();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: AnimatedBuilder(
        animation: _controller,
        child: staticFolder,
        builder: (context, folderChild) {
          final t = _isLocked ? 0.0 : _controller.value.clamp(0.0, 1.0);
          final travelDistance = _sheetHeight - _peekHeight;
          final currentVisibleSheetHeight =
              _isLocked ? _peekHeight : (_peekHeight + travelDistance * t);
          final belowFolderHeight =
              math.max(0.0, currentVisibleSheetHeight - _topOverlap);
          final handleHeight = math.min(_bottomHandleHeight, belowFolderHeight);

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  folderChild!,
                  SizedBox(height: belowFolderHeight),
                ],
              ),
              if (belowFolderHeight > 0)
                Positioned(
                  left: _sheetHorizontalInset,
                  right: _sheetHorizontalInset,
                  bottom: 0,
                  child: _buildSheetBody(context, t),
                ),
              if (belowFolderHeight > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: folderChild,
                  ),
                ),
              _buildBottomHandleZone(handleHeight),
            ],
          );
        },
      ),
    );
  }
}

class _FolderBodyPainter extends CustomPainter {
  final Color bodyColor;
  final Color borderColor;
  final double borderWidth;
  final double radius;
  final double cutoutRadius;

  const _FolderBodyPainter({
    required this.bodyColor,
    required this.borderColor,
    this.borderWidth = 1.2,
    required this.radius,
    required this.cutoutRadius,
  });

  Path _buildFolderPath(Size size) {
    final left = 0.0;
    final top = 0.0;
    final right = size.width;
    final bottom = size.height;
    final r = math.min(radius, (bottom - top) / 2);
    final cx = size.width / 2;
    final cr = math.min(cutoutRadius, (right - left) / 4);

    return Path()
      ..moveTo(left, top + r)
      ..arcToPoint(
        Offset(left + r, top),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..lineTo(right - r, top)
      ..arcToPoint(
        Offset(right, top + r),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..lineTo(right, bottom - r)
      ..arcToPoint(
        Offset(right - r, bottom),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..lineTo(cx + cr, bottom)
      ..arcToPoint(
        Offset(cx - cr, bottom),
        radius: Radius.circular(cr),
        clockwise: false,
      )
      ..lineTo(left + r, bottom)
      ..arcToPoint(
        Offset(left, bottom - r),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildFolderPath(size);

    canvas.drawShadow(
      path.shift(const Offset(0, 4)),
      Colors.black.withValues(alpha: 0.28),
      12.0,
      true,
    );

    final fillPaint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, fillPaint);

    if (borderWidth > 0) {
      final borderPaint = Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(path, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FolderBodyPainter oldDelegate) {
    return bodyColor != oldDelegate.bodyColor ||
        borderColor != oldDelegate.borderColor ||
        borderWidth != oldDelegate.borderWidth ||
        radius != oldDelegate.radius ||
        cutoutRadius != oldDelegate.cutoutRadius;
  }
}

class _MetricColumn extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _MetricColumn({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 34, color: iconColor),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
      ],
    );
  }
}