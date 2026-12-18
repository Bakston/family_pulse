import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class FolderCardShell extends StatefulWidget {
  final Widget header;
  final Widget body;
  final Widget? footer;
  final Widget nav;

  final bool initiallyExpanded;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final VoidCallback? onHeaderTap;

  final double maxWidth;
  final double sheetHorizontalInset;
  final double cutoutRadius;
  final double peekHeight;
  final double topOverlap;
  final double navTopPadding;
  final double navBottomPadding;
  final double handleHeight;

  const FolderCardShell({
    super.key,
    required this.header,
    required this.body,
    this.footer,
    required this.nav,
    this.initiallyExpanded = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.onHeaderTap,
    this.maxWidth = 420,
    this.sheetHorizontalInset = 10.0,
    this.cutoutRadius = 24.0,
    this.peekHeight = 56.0,
    this.topOverlap = 26.0,
    this.navTopPadding = 12.0,
    this.navBottomPadding = 10.0,
    this.handleHeight = 34.0,
  });

  @override
  State<FolderCardShell> createState() => FolderCardShellState();
}

class FolderCardShellState extends State<FolderCardShell>
    with SingleTickerProviderStateMixin {
  static const Color _folderSurface = Color(0xFFFFF3D6);
  static const Color _folderDivider = Color(0xFFE8CE96);
  static const Color _sheetSurface = Colors.white;
  static const Color _textPrimary = Color(0xFF1F2937);

  late final AnimationController _controller;
  late bool _isLocked;

  double _folderHeight = 200.0;
  double _navContentHeight = 96.0;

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
  void didUpdateWidget(covariant FolderCardShell oldWidget) {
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
    setState(() => _isLocked = value);
    if (_isLocked) {
      _controller.reverse();
    }
    if (notify) {
      widget.onLockChanged?.call(_isLocked);
    }
  }

  double get _expandedSheetHeight => math.max(
        widget.peekHeight,
        widget.topOverlap +
            widget.navTopPadding +
            _navContentHeight +
            widget.navBottomPadding +
            widget.handleHeight,
      );

  void _toggle() {
    widget.onHeaderTap?.call();
    if (_isLocked) return;
    if (_controller.value >= 0.5) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_isLocked) return;
    final span = math.max(1.0, _expandedSheetHeight - widget.peekHeight);
    final delta = (details.primaryDelta ?? 0) / span;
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

  Widget _buildFolder() {
    return CustomPaint(
      painter: _FolderBodyPainter(
        bodyColor: _folderSurface,
        borderColor: _folderDivider,
        borderWidth: 1.2,
        radius: 28.0,
        cutoutRadius: widget.cutoutRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.header,
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(height: 1, thickness: 1, color: _folderDivider),
            ),
            widget.body,
            if (widget.footer != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18),
                child: Divider(height: 1, thickness: 1, color: _folderDivider),
              ),
              widget.footer!,
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildNavSheet(double t, double currentHeight) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Container(
        height: currentHeight,
        decoration: BoxDecoration(
          color: _sheetSurface,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: IgnorePointer(
                    ignoring: t <= 0.12,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      opacity: t > 0.12 ? 1.0 : 0.0,
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          widget.topOverlap + widget.navTopPadding,
                          16,
                          widget.navBottomPadding,
                        ),
                        child: _MeasureSize(
                          onChange: (size) {
                            if (size.height > 0 &&
                                (size.height - _navContentHeight).abs() > 0.5) {
                              setState(() => _navContentHeight = size.height);
                            }
                          },
                          child: widget.nav,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _isLocked ? null : _toggle,
              onVerticalDragUpdate: _isLocked ? null : _onVerticalDragUpdate,
              onVerticalDragEnd: _isLocked ? null : _onVerticalDragEnd,
              child: SizedBox(
                width: double.infinity,
                height: widget.handleHeight,
                child: Center(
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _isLocked ? 0.0 : _controller.value.clamp(0.0, 1.0);
          final currentSheetHeight = widget.peekHeight +
              (_expandedSheetHeight - widget.peekHeight) * t;
          final sheetTop = math.max(0.0, _folderHeight - widget.topOverlap);
          final totalHeight = sheetTop + currentSheetHeight;

          return SizedBox(
            height: totalHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: widget.sheetHorizontalInset,
                  right: widget.sheetHorizontalInset,
                  top: sheetTop,
                  child: _buildNavSheet(t, currentSheetHeight),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: _MeasureSize(
                    onChange: (size) {
                      if (size.height > 0 &&
                          (size.height - _folderHeight).abs() > 0.5) {
                        setState(() => _folderHeight = size.height);
                      }
                    },
                    child: _buildFolder(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MeasureSize extends StatefulWidget {
  final Widget child;
  final ValueChanged<Size> onChange;

  const _MeasureSize({required this.child, required this.onChange});

  @override
  State<_MeasureSize> createState() => _MeasureSizeState();
}

class _MeasureSizeState extends State<_MeasureSize> {
  Size _oldSize = Size.zero;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      if (box.size != _oldSize) {
        _oldSize = box.size;
        widget.onChange(box.size);
      }
    });
    return widget.child;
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
    required this.borderWidth,
    required this.radius,
    required this.cutoutRadius,
  });

  Path _buildFolderPath(Size size) {
    final r = math.min(radius, size.height / 2);
    final cx = size.width / 2;
    final cr = math.min(cutoutRadius, size.width / 4);

    return Path()
      ..moveTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(size.width - r, 0)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r))
      ..lineTo(size.width, size.height - r)
      ..arcToPoint(
        Offset(size.width - r, size.height),
        radius: Radius.circular(r),
      )
      ..lineTo(cx + cr, size.height)
      ..arcToPoint(
        Offset(cx - cr, size.height),
        radius: Radius.circular(cr),
        clockwise: false,
      )
      ..lineTo(r, size.height)
      ..arcToPoint(Offset(0, size.height - r), radius: Radius.circular(r))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildFolderPath(size);
    canvas.drawShadow(
      path.shift(const Offset(0, 4)),
      Colors.black.withValues(alpha: 0.25),
      12,
      true,
    );
    canvas.drawPath(path, Paint()..color = bodyColor);
    if (borderWidth > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FolderBodyPainter oldDelegate) =>
      bodyColor != oldDelegate.bodyColor ||
      borderColor != oldDelegate.borderColor ||
      borderWidth != oldDelegate.borderWidth ||
      radius != oldDelegate.radius ||
      cutoutRadius != oldDelegate.cutoutRadius;
}