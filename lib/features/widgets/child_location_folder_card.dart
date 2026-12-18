import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';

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
  final String formattedTimestamp;
  final List<GeofencePoint> geofences;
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
    required this.formattedTimestamp,
    required this.geofences,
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
  // Как у ChildDeviceStatsCard: белый лист выглядывает «язычком» с шевроном
  static const double _peekHeight = 56.0;
  static const double _topOverlap = 26.0;
  static const double _expandedSheetHeight = 252.0;
  static const double _folderBorderWidth = 1.2;

  static const Color _folderSurface = Color(0xFFFFF3D6);
  static const Color _folderDivider = Color(0xFFE8CE96);
  static const Color _sheetSurface = Colors.white;
  static const Color _textPrimary = Color(0xFF1F2937);

  final GlobalKey<FamilyMapWidgetState> _mapKey =
      GlobalKey<FamilyMapWidgetState>();
  late final AnimationController _controller;

  String? _activeZoneTitle;
  double _folderHeight = 340.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.initiallyExpanded ? 1.0 : 0.0,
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

    final speedLabel = '${widget.speedKmh.toStringAsFixed(1)} км/ч';
    final accuracyLabel = widget.accuracyMeters > 0
        ? '${widget.accuracyMeters.toStringAsFixed(0)} м'
        : '—';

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
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                              childId: widget.childId,
                              childName: widget.childName,
                              accuracy: widget.accuracyMeters,
                              speedKmh: widget.speedKmh,
                              geofences: widget.geofences,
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
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(height: 1, thickness: 1, color: _folderDivider),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _FolderInlineTelemetry(
                      icon: Icons.speed_rounded,
                      color: Colors.blue.shade700,
                      text: speedLabel,
                    ),
                  ),
                  const SizedBox(width: _cutoutRadius * 2 + 16),
                  Expanded(
                    child: _FolderInlineTelemetry(
                      icon: Icons.gps_fixed_rounded,
                      color: Colors.indigo.shade600,
                      text: accuracyLabel,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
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
              child: t > 0.12
                  ? SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(14, _topOverlap + 12, 14, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton.icon(
                            onPressed: widget.onPlacesTap ??
                                () => _mapKey.currentState?.openPlacesSheet(
                                      currentChildPos:
                                          hasCoords ? childPosition : null,
                                    ),
                            icon: const Icon(Icons.add_location_alt_rounded),
                            label: Text(
                              'Важные места (${widget.geofences.length})',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: widget.onHistoryTap ??
                                () => _mapKey.currentState?.openHistorySheet(
                                      hasCoords: hasCoords,
                                      targetPos: childPosition,
                                      activeZone: _activeZoneTitle,
                                    ),
                            icon: const Icon(Icons.history_rounded),
                            label: const Text('История'),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            onPressed: widget.onRouteTap ??
                                (hasCoords
                                    ? () => _mapKey.currentState?.openRouteSheet(
                                          hasCoords: hasCoords,
                                          targetPos: childPosition,
                                          activeZone: _activeZoneTitle,
                                        )
                                    : null),
                            icon: const Icon(Icons.directions_rounded),
                            label: const Text('Маршрут'),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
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

class _FolderInlineTelemetry extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _FolderInlineTelemetry({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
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