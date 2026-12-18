import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/app_log_service.dart';
import 'family_map_widget.dart';
import 'map_markers.dart';

class ChildLocationFolderCard extends StatefulWidget {
  final String childId;
  final String childName;
  final String childAvatarBase64;
  final double? lat;
  final double? lng;
  final double accuracyMeters;
  final double speedKmh;
  final int? batteryLevel;
  final bool isCharging;
  final String formattedTimestamp;
  final List<GeofencePoint> geofences;
  final Future<void> Function() onForceRefresh;
  final VoidCallback? onPlacesTap;
  final VoidCallback? onHistoryTap;
  final VoidCallback? onRouteTap;
  final VoidCallback? onMapReady;
  final bool initiallyExpanded;

  const ChildLocationFolderCard({
    super.key,
    required this.childId,
    required this.childName,
    required this.childAvatarBase64,
    required this.lat,
    required this.lng,
    required this.accuracyMeters,
    required this.speedKmh,
    this.batteryLevel,
    this.isCharging = false,
    required this.formattedTimestamp,
    required this.geofences,
    required this.onForceRefresh,
    this.onPlacesTap,
    this.onHistoryTap,
    this.onRouteTap,
    this.onMapReady,
    this.initiallyExpanded = false,
  });

  @override
  State<ChildLocationFolderCard> createState() =>
      _ChildLocationFolderCardState();
}

class _ChildLocationFolderCardState extends State<ChildLocationFolderCard>
    with SingleTickerProviderStateMixin {
  static const double _sheetHorizontalInset = 10.0;
  static const double _cutoutRadius = 24.0;
  static const double _peekHeight = 116.0;
  static const double _topOverlap = 26.0;
  static const double _expandedSheetHeight = 316.0;
  static const double _folderBorderWidth = 1.2;

  static const Color _folderSurface = Color(0xFFFFF3D6);
  static const Color _folderDivider = Color(0xFFE8CE96);
  static const Color _sheetSurface = Colors.white;
  static const Color _textPrimary = Color(0xFF1F2937);

  final GlobalKey<FamilyMapWidgetState> _mapKey =
      GlobalKey<FamilyMapWidgetState>();
  late final AnimationController _controller;
  late final AnimationController _spinController;

  bool _isRefreshing = false;
  String? _activeZoneTitle;
  double _folderHeight = 310.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.initiallyExpanded ? 1.0 : 0.0,
    );
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _recomputeActiveGeofence();
  }

  @override
  void didUpdateWidget(covariant ChildLocationFolderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lat != widget.lat ||
        oldWidget.lng != widget.lng ||
        !_areGeofencesEqual(oldWidget.geofences, widget.geofences)) {
      _recomputeActiveGeofence();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _spinController.dispose();
    super.dispose();
  }

  bool _areGeofencesEqual(List<GeofencePoint> a, List<GeofencePoint> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].title != b[i].title ||
          a[i].iconType != b[i].iconType ||
          a[i].radiusMeters != b[i].radiusMeters ||
          a[i].center.latitude != b[i].center.latitude ||
          a[i].center.longitude != b[i].center.longitude) {
        return false;
      }
    }
    return true;
  }

  void _recomputeActiveGeofence() {
    if (widget.lat == null || widget.lng == null) {
      _activeZoneTitle = null;
      return;
    }
    const distance = Distance();
    final childPos = LatLng(widget.lat!, widget.lng!);
    for (final zone in widget.geofences) {
      if (distance.as(LengthUnit.Meter, childPos, zone.center) <=
          zone.radiusMeters) {
        _activeZoneTitle = zone.title;
        return;
      }
    }
    _activeZoneTitle = 'Улица';
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    _spinController.repeat();
    try {
      await widget.onForceRefresh();
    } finally {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _openExternalRoute(LatLng target) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${target.latitude},${target.longitude}',
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e, st) {
      AppLogService.error('MAP_ROUTE', 'Ошибка открытия маршрута: $e', st);
    }
  }

  void _toggle() {
    if (_controller.value >= 0.5) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    final span = math.max(1.0, _expandedSheetHeight - _peekHeight);
    final delta = (details.primaryDelta ?? 0) / span;
    _controller.value = (_controller.value + delta).clamp(0.0, 1.0);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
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

  Widget _buildFolderHeader(bool hasCoords, LatLng childPosition) {
    final zoneLabel = hasCoords
        ? '${widget.childName} в зоне: ${_activeZoneTitle ?? 'Улица'}'
        : '${widget.childName}: ожидание GPS';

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
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Text(
                zoneLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(height: 1, thickness: 1, color: _folderDivider),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: SizedBox(
                height: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      !hasCoords
                          ? Container(
                              color: Colors.grey.shade100,
                              child: const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(20),
                                  child: Text(
                                    'Ожидание геопозиции от устройства ребёнка...',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.black54,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : FamilyMapWidget(
                              key: _mapKey,
                              center: childPosition,
                              markerPoint: childPosition,
                              initialZoom: 16.0,
                              followMarker: true,
                              showDefaultMarker: false,
                              userAgentPackageName: 'com.familypulse.app',
                              tileUrlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              onMapReady: widget.onMapReady,
                              onTileError: (errorCount) {
                                AppLogService.error(
                                  'MAP_TILE',
                                  'Ошибок загрузки тайлов: $errorCount',
                                  null,
                                );
                              },
                              circles: [
                                ...widget.geofences.map(
                                  (zone) => CircleMarker(
                                    point: zone.center,
                                    radius: zone.radiusMeters,
                                    useRadiusInMeter: true,
                                    color:
                                        Colors.indigo.withValues(alpha: 0.12),
                                    borderColor:
                                        Colors.indigo.withValues(alpha: 0.5),
                                    borderStrokeWidth: 1.5,
                                  ),
                                ),
                                if (widget.accuracyMeters > 0)
                                  CircleMarker(
                                    point: childPosition,
                                    radius: widget.accuracyMeters,
                                    useRadiusInMeter: true,
                                    color: const Color(0xFF2ECC71)
                                        .withValues(alpha: 0.18),
                                    borderColor: const Color(0xFF2ECC71),
                                    borderStrokeWidth: 1.5,
                                  ),
                              ],
                              extraMarkers: [
                                ...widget.geofences.map(
                                  (zone) => Marker(
                                    point: zone.center,
                                    width: 90,
                                    height: 56,
                                    alignment: Alignment.topCenter,
                                    child: GeofenceMapMarker(
                                      title: zone.title,
                                      iconType: zone.iconType,
                                    ),
                                  ),
                                ),
                              ],
                              childMarker: Marker(
                                point: childPosition,
                                width: 110,
                                height: 96,
                                alignment: Alignment.topCenter,
                                child: ChildAvatarMapMarker(
                                  avatarBase64: widget.childAvatarBase64,
                                  childName: widget.childName,
                                  isOnline: true,
                                  isMoving: widget.speedKmh > 12.0,
                                ),
                              ),
                            ),
                      if (hasCoords)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: FloatingActionButton.small(
                            heroTag: 'center_child_map_${widget.childId}',
                            backgroundColor: Colors.white,
                            onPressed: () => _mapKey.currentState?.moveTo(
                              childPosition,
                              zoom: 16.5,
                            ),
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: Colors.blue,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: _cutoutRadius + 8),
          ],
        ),
      ),
    );
  }

  Widget _buildStretchableSheet(
    double t,
    double currentHeight,
    bool hasCoords,
    LatLng childPosition,
  ) {
    final int? battery = widget.batteryLevel;
    final bool isLowBattery =
        battery != null && !widget.isCharging && battery <= 20;

    final Color batteryColor = widget.isCharging
        ? Colors.green.shade700
        : (isLowBattery ? Colors.red.shade600 : Colors.green.shade600);

    final IconData batteryIcon = widget.isCharging
        ? Icons.battery_charging_full_rounded
        : (isLowBattery
            ? Icons.battery_alert_rounded
            : Icons.battery_full_rounded);

    final String batteryLabel = battery != null
        ? '${battery.clamp(0, 100)}%${widget.isCharging ? ' ⚡' : ''}'
        : '—';
    final String speedLabel = '${widget.speedKmh.toStringAsFixed(1)} км/ч';
    final String accuracyLabel = widget.accuracyMeters > 0
        ? '${widget.accuracyMeters.toStringAsFixed(0)} м'
        : '—';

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
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(14, _topOverlap + 8, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _TelemetryColumn(
                            icon: batteryIcon,
                            color: batteryColor,
                            label: 'Заряд',
                            value: batteryLabel,
                          ),
                        ),
                        Expanded(
                          child: _TelemetryColumn(
                            icon: Icons.speed_rounded,
                            color: Colors.blue.shade700,
                            label: 'Скорость',
                            value: speedLabel,
                          ),
                        ),
                        Expanded(
                          child: _TelemetryColumn(
                            icon: Icons.gps_fixed_rounded,
                            color: Colors.indigo.shade600,
                            label: 'Точность',
                            value: accuracyLabel,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _isRefreshing ? null : _handleRefresh,
                      icon: RotationTransition(
                        turns: _spinController,
                        child: const Icon(Icons.refresh_rounded, size: 18),
                      ),
                      label: Text(
                        _isRefreshing
                            ? 'Запрашиваем координаты...'
                            : 'Обновить • ${widget.formattedTimestamp}',
                      ),
                    ),
                    if (t > 0.12) ...[
                      const SizedBox(height: 10),
                      const Divider(height: 1, color: Color(0xFFE5E7EB)),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: widget.onPlacesTap,
                        icon: const Icon(Icons.add_location_alt_rounded),
                        label: Text('Важные места (${widget.geofences.length})'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: widget.onHistoryTap,
                        icon: const Icon(Icons.history_rounded),
                        label: const Text('История'),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: widget.onRouteTap ??
                            (hasCoords
                                ? () => _openExternalRoute(childPosition)
                                : null),
                        icon: const Icon(Icons.directions_rounded),
                        label: const Text('Маршрут'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              onVerticalDragUpdate: _onVerticalDragUpdate,
              onVerticalDragEnd: _onVerticalDragEnd,
              child: SizedBox(
                width: double.infinity,
                height: 32,
                child: Center(
                  child: Transform.rotate(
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
    final bool hasCoords = widget.lat != null && widget.lng != null;
    final LatLng childPosition = hasCoords
        ? LatLng(widget.lat!, widget.lng!)
        : const LatLng(56.8389, 60.6057);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value.clamp(0.0, 1.0);
          final currentSheetHeight =
              _peekHeight + (_expandedSheetHeight - _peekHeight) * t;
          final sheetTop = math.max(0.0, _folderHeight - _topOverlap);
          final totalHeight = sheetTop + currentSheetHeight;

          return SizedBox(
            height: totalHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: _sheetHorizontalInset,
                  right: _sheetHorizontalInset,
                  top: sheetTop,
                  child: _buildStretchableSheet(
                    t,
                    currentSheetHeight,
                    hasCoords,
                    childPosition,
                  ),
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
                    child: _buildFolderHeader(hasCoords, childPosition),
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

class _TelemetryColumn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _TelemetryColumn({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1F2937),
          ),
        ),
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF64748B),
          ),
        ),
      ],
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
      final renderBox = context.findRenderObject() as RenderBox?;
      if (renderBox == null || !renderBox.hasSize) return;
      final newSize = renderBox.size;
      if (newSize != _oldSize) {
        _oldSize = newSize;
        widget.onChange(newSize);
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

  ui.Path _buildFolderPath(Size size) {
    final r = math.min(radius, size.height / 2);
    final cx = size.width / 2;
    final cr = math.min(cutoutRadius, size.width / 4);

    return ui.Path()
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
    final ui.Path path = _buildFolderPath(size);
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