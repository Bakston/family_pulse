import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/app_log_service.dart';
import 'family_calendar_widget.dart';
import 'map_markers.dart';

class GeofencePoint {
  final String id;
  final String title;
  final String iconType;
  final LatLng center;
  final double radiusMeters;

  const GeofencePoint({
    required this.id,
    required this.title,
    required this.iconType,
    required this.center,
    this.radiusMeters = 150,
  });
}

class _HistoryTrackPoint {
  final String id;
  final LatLng position;
  final DateTime startTime;
  final DateTime endTime;
  final double speedKmh;
  final int batteryLevel;
  final String? geofenceTitle;

  const _HistoryTrackPoint({
    required this.id,
    required this.position,
    required this.startTime,
    required this.endTime,
    required this.speedKmh,
    required this.batteryLevel,
    this.geofenceTitle,
  });

  int get stayDurationMinutes =>
      endTime.difference(startTime).inMinutes.clamp(0, 1440);
}

class FamilyMapWidget extends StatefulWidget {
  const FamilyMapWidget({
    super.key,
    required this.center,
    this.markerPoint,
    this.childMarker,
    this.initialZoom = 15.0,
    this.tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.fallbackTileUrlTemplate,
    this.userAgentPackageName = 'ru.familypulse.app',
    this.followMarker = true,
    this.circles = const [],
    this.polylines = const [],
    this.extraMarkers = const [],
    this.showDefaultMarker = true,
    this.onTap,
    this.onTileError,
    this.onMapReady,
    this.childId = '',
    this.childName = 'Ребёнок',
    this.accuracy = 0.0,
    this.speedKmh = 0.0,
    this.geofences = const [],
  });

  final LatLng center;
  final LatLng? markerPoint;
  final Marker? childMarker;
  final double initialZoom;
  final String tileUrlTemplate;
  final String? fallbackTileUrlTemplate;
  final String userAgentPackageName;
  final bool followMarker;
  final List<CircleMarker> circles;
  final List<Polyline> polylines;
  final List<Marker> extraMarkers;
  final bool showDefaultMarker;
  final void Function(LatLng point)? onTap;
  final void Function(int errorCount)? onTileError;
  final VoidCallback? onMapReady;

  final String childId;
  final String childName;
  final double accuracy;
  final double speedKmh;
  final List<GeofencePoint> geofences;

  @override
  State<FamilyMapWidget> createState() => FamilyMapWidgetState();
}

class FamilyMapWidgetState extends State<FamilyMapWidget> {
  final MapController _mapController = MapController();

  int _tileErrorCount = 0;
  bool _useFallbackTiles = false;
  bool _historyCleanupDone = false;

  DatabaseReference get _childRef =>
      FirebaseDatabase.instance.ref('children/${widget.childId}');

  void moveTo(LatLng point, {double? zoom}) {
    try {
      _mapController.move(point, zoom ?? _mapController.camera.zoom);
    } catch (_) {}
  }

  void fitToPoints(
    List<LatLng> points, {
    EdgeInsets padding = const EdgeInsets.all(48),
    double maxZoom = 16.5,
  }) {
    if (points.isEmpty) return;
    try {
      if (points.length == 1) {
        _mapController.move(points.first, 16.0);
        return;
      }
      final bounds = LatLngBounds.fromPoints(points);
      final latSpan = (bounds.north - bounds.south).abs();
      final lngSpan = (bounds.east - bounds.west).abs();
      if (latSpan < 0.0002 && lngSpan < 0.0002) {
        _mapController.move(points.last, 16.0);
      } else {
        _mapController.fitCamera(
          CameraFit.bounds(bounds: bounds, padding: padding, maxZoom: maxZoom),
        );
      }
    } catch (_) {}
  }

  void resetTileErrors() {
    final hadErrors = _tileErrorCount > 0 || _useFallbackTiles;
    if (!hadErrors) return;
    setState(() {
      _tileErrorCount = 0;
      _useFallbackTiles = false;
    });
    widget.onTileError?.call(0);
  }

  void openRouteSheet({
    required bool hasCoords,
    required LatLng targetPos,
    String? activeZone,
  }) {
    _openRouteSheet(
      hasCoords: hasCoords,
      targetPos: targetPos,
      activeZone: activeZone,
    );
  }

  void openPlacesSheet({required LatLng? currentChildPos}) {
    _openPlacesSheet(currentChildPos: currentChildPos);
  }

  void openHistorySheet({
    required bool hasCoords,
    required LatLng targetPos,
    String? activeZone,
  }) {
    _openHistorySheet(
      hasCoords: hasCoords,
      targetPos: targetPos,
      activeZone: activeZone,
    );
  }

  @override
  void didUpdateWidget(covariant FamilyMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.tileUrlTemplate != widget.tileUrlTemplate ||
        oldWidget.fallbackTileUrlTemplate != widget.fallbackTileUrlTemplate) {
      _tileErrorCount = 0;
      _useFallbackTiles = false;
    }

    final target = widget.markerPoint ?? widget.center;
    final oldTarget = oldWidget.markerPoint ?? oldWidget.center;
    if (widget.followMarker &&
        (target.latitude != oldTarget.latitude ||
            target.longitude != oldTarget.longitude)) {
      moveTo(target);
    }
  }

  void _handleTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _tileErrorCount++;
        if (!_useFallbackTiles &&
            widget.fallbackTileUrlTemplate != null &&
            widget.fallbackTileUrlTemplate!.isNotEmpty &&
            _tileErrorCount >= 3) {
          _useFallbackTiles = true;
        }
      });
      widget.onTileError?.call(_tileErrorCount);
    });
  }

  String get _activeTileUrl {
    if (_useFallbackTiles &&
        widget.fallbackTileUrlTemplate != null &&
        widget.fallbackTileUrlTemplate!.isNotEmpty) {
      return widget.fallbackTileUrlTemplate!;
    }
    return widget.tileUrlTemplate;
  }

  String? _detectActiveZone(LatLng? pos) {
    if (pos == null || widget.geofences.isEmpty) return null;
    const distance = Distance();
    for (final zone in widget.geofences) {
      if (distance.as(LengthUnit.Meter, pos, zone.center) <=
          zone.radiusMeters) {
        return zone.title;
      }
    }
    return null;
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

  String _formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDateHuman(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(target).inDays;

    if (diffDays == 0) return 'Сегодня';
    if (diffDays == 1) return 'Вчера';

    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatStayDuration(int mins) {
    if (mins < 2) return '';
    if (mins < 60) return '$mins мин';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '$h ч' : '$h ч $m мин';
  }

  Future<void> _cleanupOldHistoryInBackground() async {
    if (_historyCleanupDone || widget.childId.isEmpty) return;
    _historyCleanupDone = true;
    try {
      final rootRef = _childRef.child('locationHistory');
      final snap = await rootRef.get();
      if (!snap.exists || snap.value is! Map) return;

      final cutoffKey = _formatDateKey(
        DateTime.now().subtract(const Duration(days: 14)),
      );
      final rawDays = Map<dynamic, dynamic>.from(snap.value as Map);
      final updates = <String, dynamic>{};
      rawDays.forEach((key, _) {
        final dayKey = key.toString();
        if (dayKey.compareTo(cutoffKey) < 0) {
          updates[dayKey] = null;
        }
      });

      if (updates.isNotEmpty) {
        await rootRef.update(updates);
      }
    } catch (_) {}
  }

  List<_HistoryTrackPoint> _filterTrackSpikes(List<_HistoryTrackPoint> points) {
    if (points.length < 3) return points;
    const distance = Distance();
    final result = <_HistoryTrackPoint>[points.first];

    int i = 1;
    while (i < points.length - 1) {
      final a = result.last;
      final b = points[i];
      final c = points[i + 1];

      final distAB = distance.as(LengthUnit.Meter, a.position, b.position);
      final distAC = distance.as(LengthUnit.Meter, a.position, c.position);
      final distBC = distance.as(LengthUnit.Meter, b.position, c.position);

      final dtACSec = c.startTime.difference(a.startTime).inSeconds.abs();
      final dtABSec = b.startTime.difference(a.startTime).inSeconds.abs();

      final bool isClassicRay =
          distAB > 100.0 && distAC <= 60.0 && dtACSec <= 180;
      final bool isTeleport =
          dtABSec > 0 && (distAB / dtABSec) > 35.0 && distBC > 100.0;

      if (isClassicRay || isTeleport) {
        i++;
      } else {
        result.add(b);
        i++;
      }
    }

    result.add(points.last);
    return result;
  }

  List<_HistoryTrackPoint> _mergeTrackStops(List<_HistoryTrackPoint> points) {
    if (points.isEmpty) return [];
    const distance = Distance();
    final merged = <_HistoryTrackPoint>[points.first];

    for (int i = 1; i < points.length; i++) {
      final prev = merged.last;
      final curr = points[i];

      final dist = distance.as(LengthUnit.Meter, prev.position, curr.position);
      final bool sameZone =
          prev.geofenceTitle != null &&
          prev.geofenceTitle == curr.geofenceTitle;

      if (dist < 30.0 || sameZone) {
        merged[merged.length - 1] = _HistoryTrackPoint(
          id: prev.id,
          position: prev.position,
          startTime: prev.startTime,
          endTime: curr.endTime,
          speedKmh: prev.speedKmh,
          batteryLevel: curr.batteryLevel,
          geofenceTitle: prev.geofenceTitle ?? curr.geofenceTitle,
        );
      } else {
        merged.add(curr);
      }
    }
    return merged;
  }

  List<LatLng> _downsampleTrackPolyline(
    List<_HistoryTrackPoint> points, {
    int maxPoints = 220,
  }) {
    if (points.length <= maxPoints) {
      return points.map((p) => p.position).toList();
    }
    final step = points.length / maxPoints;
    final sampled = <LatLng>[];
    for (int i = 0; i < maxPoints - 1; i++) {
      sampled.add(points[(i * step).floor()].position);
    }
    sampled.add(points.last.position);
    return sampled;
  }

  double _calculateTrackDistanceKm(List<_HistoryTrackPoint> points) {
    if (points.length < 2) return 0.0;
    const distance = Distance();
    double totalMeters = 0.0;
    for (int i = 1; i < points.length; i++) {
      totalMeters += distance.as(
        LengthUnit.Meter,
        points[i - 1].position,
        points[i].position,
      );
    }
    return totalMeters / 1000.0;
  }

  Future<
    ({
      List<_HistoryTrackPoint> points,
      List<LatLng> polyline,
      double distanceKm,
    })
  >
  _fetchDayHistory(DateTime date) async {
    if (widget.childId.isEmpty) {
      return (
        points: <_HistoryTrackPoint>[],
        polyline: <LatLng>[],
        distanceKm: 0.0,
      );
    }
    final dateKey = _formatDateKey(date);
    final snap = await _childRef.child('locationHistory/$dateKey').get();

    final List<_HistoryTrackPoint> rawPoints = [];
    if (snap.exists && snap.value is Map) {
      final rawMap = Map<dynamic, dynamic>.from(snap.value as Map);
      rawMap.forEach((key, val) {
        if (val is Map) {
          final lat = double.tryParse(val['latitude']?.toString() ?? '');
          final lng = double.tryParse(val['longitude']?.toString() ?? '');
          final ts = int.tryParse(val['timestamp']?.toString() ?? '0') ?? 0;
          final acc = double.tryParse(val['accuracy']?.toString() ?? '0') ?? 0.0;

          if (lat != null && lng != null && ts > 0 && acc <= 85.0) {
            final rawSpeed =
                double.tryParse(val['speed']?.toString() ?? '0') ?? 0.0;
            final pos = LatLng(lat, lng);
            final dt = DateTime.fromMillisecondsSinceEpoch(ts);
            rawPoints.add(
              _HistoryTrackPoint(
                id: key.toString(),
                position: pos,
                startTime: dt,
                endTime: dt,
                speedKmh: rawSpeed > 0 ? rawSpeed * 3.6 : 0.0,
                batteryLevel:
                    int.tryParse(val['batteryLevel']?.toString() ?? '100') ??
                    100,
                geofenceTitle:
                    val['geofenceTitle']?.toString() ?? _detectActiveZone(pos),
              ),
            );
          }
        }
      });
      rawPoints.sort((a, b) => a.startTime.compareTo(b.startTime));
    }

    final noSpikes = _filterTrackSpikes(rawPoints);
    final mergedStops = _mergeTrackStops(noSpikes);
    final distKm = _calculateTrackDistanceKm(mergedStops);
    final simplifiedPolyline = _downsampleTrackPolyline(
      mergedStops,
      maxPoints: 220,
    );

    return (
      points: mergedStops,
      polyline: simplifiedPolyline,
      distanceKm: distKm,
    );
  }

  void _openRouteSheet({
    required bool hasCoords,
    required LatLng targetPos,
    required String? activeZone,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final coordText =
            '${targetPos.latitude.toStringAsFixed(5)}, ${targetPos.longitude.toStringAsFixed(5)}';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSheetHandle(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildBackButton(() => Navigator.pop(sheetContext)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.directions_rounded,
                        color: Colors.blue.shade700,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Маршрут до ребёнка',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            activeZone != null
                                ? 'Сейчас в зоне: $activeZone'
                                : (hasCoords
                                      ? 'Построение пути в навигаторе'
                                      : 'Используются последние известные координаты'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: Colors.blueGrey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          coordText,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Скопировать координаты',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: Colors.blueGrey,
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: coordText));
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Координаты скопированы'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniInfoTile(
                        label: 'Скорость',
                        value: '${widget.speedKmh.toStringAsFixed(1)} км/ч',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniInfoTile(
                        label: 'Точность',
                        value: widget.accuracy > 0
                            ? '${widget.accuracy.toStringAsFixed(0)} м'
                            : '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openExternalRoute(targetPos);
                    },
                    icon: const Icon(Icons.navigation_rounded),
                    label: const Text(
                      'Открыть маршрут в картах',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPlacesSheet({required LatLng? currentChildPos}) {
    final titleController = TextEditingController();
    final previewMapKey = GlobalKey<FamilyMapWidgetState>();
    String selectedIcon = 'home';
    double radiusMeters = 150;
    LatLng selectedPoint = currentChildPos ?? widget.center;
    String? editingGeofenceId;
    bool isSaving = false;

    const placeTypes = [
      ('home', 'Дом', Icons.home_rounded),
      ('school', 'Школа', Icons.school_rounded),
      ('sport', 'Кружок', Icons.sports_soccer_rounded),
      ('other', 'Место', Icons.place_rounded),
    ];

    void resetForm(StateSetter setModalState) {
      final nextPoint = currentChildPos ?? widget.center;
      setModalState(() {
        editingGeofenceId = null;
        titleController.clear();
        selectedIcon = 'home';
        radiusMeters = 150;
        selectedPoint = nextPoint;
      });
      previewMapKey.currentState?.moveTo(nextPoint, zoom: 15.5);
    }

    void startEditingZone(GeofencePoint zone, StateSetter setModalState) {
      setModalState(() {
        editingGeofenceId = zone.id;
        titleController.text = zone.title;
        selectedIcon = zone.iconType;
        radiusMeters = zone.radiusMeters.clamp(50.0, 500.0);
        selectedPoint = zone.center;
      });
      previewMapKey.currentState?.moveTo(zone.center, zoom: 16.0);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7F9FC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (modalContext, setModalState) {
          final isEditing = editingGeofenceId != null;

          final existingCircles = widget.geofences
              .where((z) => z.id != editingGeofenceId)
              .map(
                (z) => CircleMarker(
                  point: z.center,
                  radius: z.radiusMeters,
                  useRadiusInMeter: true,
                  color: Colors.indigo.withValues(alpha: 0.12),
                  borderColor: Colors.indigo.withValues(alpha: 0.45),
                  borderStrokeWidth: 1.5,
                ),
              )
              .toList();

          final existingMarkers = widget.geofences
              .where((z) => z.id != editingGeofenceId)
              .map(
                (z) => Marker(
                  point: z.center,
                  width: 90,
                  height: 56,
                  alignment: Alignment.topCenter,
                  child: GestureDetector(
                    onTap: () => startEditingZone(z, setModalState),
                    child: GeofenceMapMarker(
                      title: z.title,
                      iconType: z.iconType,
                    ),
                  ),
                ),
              )
              .toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                12,
                18,
                MediaQuery.of(context).viewInsets.bottom + 18,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSheetHandle(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildBackButton(() => Navigator.pop(sheetContext)),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isEditing
                                ? Icons.edit_location_alt_rounded
                                : Icons.add_location_alt_rounded,
                            color: Colors.teal.shade700,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEditing
                                    ? 'Изменить важное место'
                                    : 'Важные места',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                'Нажмите на карту, чтобы задать центр зоны',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isEditing)
                          TextButton(
                            onPressed: isSaving
                                ? null
                                : () => resetForm(setModalState),
                            child: const Text('Сброс'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildLargeSheetMapFrame(
                      child: Stack(
                        children: [
                          FamilyMapWidget(
                            key: previewMapKey,
                            center: selectedPoint,
                            markerPoint: selectedPoint,
                            initialZoom: 15.5,
                            followMarker: false,
                            showDefaultMarker: false,
                            userAgentPackageName: widget.userAgentPackageName,
                            tileUrlTemplate: widget.tileUrlTemplate,
                            fallbackTileUrlTemplate:
                                widget.fallbackTileUrlTemplate,
                            circles: [
                              ...existingCircles,
                              CircleMarker(
                                point: selectedPoint,
                                radius: radiusMeters,
                                useRadiusInMeter: true,
                                color: Colors.teal.withValues(alpha: 0.18),
                                borderColor: Colors.teal.shade700,
                                borderStrokeWidth: 2,
                              ),
                            ],
                            extraMarkers: [
                              ...existingMarkers,
                              Marker(
                                point: selectedPoint,
                                width: 44,
                                height: 44,
                                child: Icon(
                                  Icons.location_pin,
                                  color: Colors.teal.shade700,
                                  size: 42,
                                ),
                              ),
                            ],
                            onTap: (pt) =>
                                setModalState(() => selectedPoint = pt),
                          ),
                          Positioned(
                            top: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Радиус ${radiusMeters.toInt()} м',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.teal.shade800,
                                ),
                              ),
                            ),
                          ),
                          if (currentChildPos != null)
                            Positioned(
                              bottom: 10,
                              right: 10,
                              child: Material(
                                color: Colors.white,
                                elevation: 3,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setModalState(
                                      () => selectedPoint = currentChildPos,
                                    );
                                    previewMapKey.currentState?.moveTo(
                                      currentChildPos,
                                      zoom: 16.0,
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.child_care_rounded,
                                          size: 16,
                                          color: Colors.teal.shade700,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'К ребёнку',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.teal.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: titleController,
                            decoration: InputDecoration(
                              labelText: 'Название места',
                              hintText: 'Например: Дом, Школа №12, Секция',
                              filled: true,
                              fillColor: const Color(0xFFF7F9FC),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey.shade200,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: placeTypes.map((item) {
                              final (typeId, label, icon) = item;
                              final active = selectedIcon == typeId;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: typeId == 'other' ? 0 : 6,
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      setModalState(() {
                                        selectedIcon = typeId;
                                        if (titleController.text
                                                .trim()
                                                .isEmpty &&
                                            typeId != 'other') {
                                          titleController.text = label;
                                        }
                                      });
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? Colors.teal.shade700
                                            : const Color(0xFFF7F9FC),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: active
                                              ? Colors.teal.shade700
                                              : Colors.grey.shade200,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            icon,
                                            size: 18,
                                            color: active
                                                ? Colors.white
                                                : Colors.teal.shade700,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: active
                                                  ? Colors.white
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(
                                Icons.radar_rounded,
                                size: 18,
                                color: Colors.teal,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Зона оповещения: ${radiusMeters.toInt()} м',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  activeColor: Colors.teal.shade700,
                                  min: 50,
                                  max: 500,
                                  divisions: 9,
                                  value: radiusMeters,
                                  onChanged: (v) =>
                                      setModalState(() => radiusMeters = v),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal.shade700,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      final title = titleController.text.trim();
                                      if (title.isEmpty ||
                                          widget.childId.isEmpty) {
                                        return;
                                      }
                                      setModalState(() => isSaving = true);
                                      try {
                                        final payload = {
                                          'title': title,
                                          'iconType': selectedIcon,
                                          'latitude': selectedPoint.latitude,
                                          'longitude': selectedPoint.longitude,
                                          'radius': radiusMeters.toInt(),
                                          isEditing ? 'updatedAt' : 'createdAt':
                                              ServerValue.timestamp,
                                        };
                                        if (isEditing) {
                                          await _childRef
                                              .child(
                                                'geofences/$editingGeofenceId',
                                              )
                                              .update(payload);
                                        } else {
                                          await _childRef
                                              .child('geofences')
                                              .push()
                                              .set(payload);
                                        }
                                        if (sheetContext.mounted) {
                                          Navigator.pop(sheetContext);
                                        }
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              isEditing
                                                  ? 'Место «$title» обновлено'
                                                  : 'Место «$title» сохранено',
                                            ),
                                            backgroundColor: Colors.teal,
                                          ),
                                        );
                                      } catch (e, st) {
                                        AppLogService.error(
                                          'GEOFENCE_SAVE',
                                          'Ошибка сохранения места: $e',
                                          st,
                                        );
                                        if (modalContext.mounted) {
                                          setModalState(() => isSaving = false);
                                        }
                                      }
                                    },
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      isEditing
                                          ? Icons.check_rounded
                                          : Icons.bookmark_add_rounded,
                                    ),
                              label: Text(
                                isEditing
                                    ? 'Сохранить изменения'
                                    : 'Добавить место',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.geofences.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Сохранённые места (${widget.geofences.length})',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...widget.geofences.map((zone) {
                        final activeZoneEdit = editingGeofenceId == zone.id;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: activeZoneEdit
                                  ? Colors.teal.shade400
                                  : Colors.grey.shade200,
                              width: activeZoneEdit ? 1.5 : 1,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: Colors.teal.withValues(
                                alpha: 0.12,
                              ),
                              child: Icon(
                                _iconForGeofenceType(zone.iconType),
                                size: 18,
                                color: Colors.teal.shade700,
                              ),
                            ),
                            title: Text(
                              zone.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                            subtitle: Text(
                              'Радиус ${zone.radiusMeters.toInt()} м',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            onTap: () => startEditingZone(zone, setModalState),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Редактировать',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 20,
                                    color: Colors.teal.shade700,
                                  ),
                                  onPressed: () =>
                                      startEditingZone(zone, setModalState),
                                ),
                                IconButton(
                                  tooltip: 'Удалить',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                    color: Colors.redAccent,
                                  ),
                                  onPressed: () async {
                                    if (widget.childId.isEmpty) return;
                                    await _childRef
                                        .child('geofences/${zone.id}')
                                        .remove();
                                    if (editingGeofenceId == zone.id) {
                                      resetForm(setModalState);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(titleController.dispose);
  }

  void _openHistorySheet({
    required bool hasCoords,
    required LatLng targetPos,
    required String? activeZone,
  }) {
    final historyMapKey = GlobalKey<FamilyMapWidgetState>();
    DateTime selectedDate = DateTime.now();
    bool isLoading = true;
    bool didInitialLoad = false;
    List<_HistoryTrackPoint> cleanPoints = [];
    List<LatLng> polylinePoints = [];
    double totalDistanceKm = 0.0;
    String? selectedPointId;

    void fitTrack(List<_HistoryTrackPoint> pts, List<LatLng> poly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pts.isEmpty) return;
        if (poly.length >= 2) {
          historyMapKey.currentState?.fitToPoints(
            poly,
            padding: const EdgeInsets.all(44),
            maxZoom: 16.5,
          );
        } else {
          historyMapKey.currentState?.moveTo(pts.last.position, zoom: 16.0);
        }
      });
    }

    Future<void> loadForDate(
      DateTime date,
      BuildContext modalContext,
      StateSetter setModalState,
    ) async {
      setModalState(() {
        selectedDate = date;
        isLoading = true;
        selectedPointId = null;
      });
      try {
        final data = await _fetchDayHistory(date);
        if (!mounted || !modalContext.mounted) return;
        setModalState(() {
          cleanPoints = data.points;
          polylinePoints = data.polyline;
          totalDistanceKm = data.distanceKm;
          isLoading = false;
        });
        fitTrack(data.points, data.polyline);
      } catch (_) {
        if (!mounted || !modalContext.mounted) return;
        setModalState(() {
          cleanPoints = [];
          polylinePoints = [];
          totalDistanceKm = 0.0;
          isLoading = false;
        });
      }
    }

    Future<void> pickDate(
      BuildContext modalContext,
      StateSetter setModalState,
    ) async {
      final now = DateTime.now();
      final picked = await FamilyCalendarWidget.showPickerDialog(
        context: context,
        initialDate: selectedDate,
        firstDate: now.subtract(const Duration(days: 14)),
        lastDate: now,
        title: 'Дата маршрута',
      );
      if (picked != null && mounted && modalContext.mounted) {
        await loadForDate(picked, modalContext, setModalState);
      }
    }

    _cleanupOldHistoryInBackground();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7F9FC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (modalContext, setModalState) {
          if (!didInitialLoad) {
            didInitialLoad = true;
            Future.microtask(() {
              if (modalContext.mounted) {
                loadForDate(selectedDate, modalContext, setModalState);
              }
            });
          }

          final now = DateTime.now();
          final isToday = _formatDateKey(now) == _formatDateKey(selectedDate);
          final _HistoryTrackPoint? highlightedPoint = selectedPointId == null
              ? null
              : cleanPoints.where((p) => p.id == selectedPointId).firstOrNull;

          final existingCircles = widget.geofences
              .map(
                (z) => CircleMarker(
                  point: z.center,
                  radius: z.radiusMeters,
                  useRadiusInMeter: true,
                  color: Colors.indigo.withValues(alpha: 0.1),
                  borderColor: Colors.indigo.withValues(alpha: 0.4),
                  borderStrokeWidth: 1.5,
                ),
              )
              .toList();

          final routePolylines = polylinePoints.length >= 2
              ? [
                  Polyline(
                    points: polylinePoints,
                    strokeWidth: 5.0,
                    color: Colors.blue.shade700,
                    borderStrokeWidth: 2.0,
                    borderColor: Colors.white,
                  ),
                ]
              : const <Polyline>[];

          final trackMarkers = <Marker>[
            ...widget.geofences.map(
              (z) => Marker(
                point: z.center,
                width: 84,
                height: 52,
                alignment: Alignment.topCenter,
                child: GeofenceMapMarker(
                  title: z.title,
                  iconType: z.iconType,
                ),
              ),
            ),
            if (cleanPoints.isNotEmpty)
              Marker(
                point: cleanPoints.first.position,
                width: 34,
                height: 34,
                child: _buildPinBadge(
                  color: Colors.green,
                  icon: Icons.play_arrow_rounded,
                ),
              ),
            if (cleanPoints.length >= 2)
              Marker(
                point: cleanPoints.last.position,
                width: 36,
                height: 36,
                child: _buildPinBadge(
                  color: Colors.redAccent,
                  icon: Icons.flag_rounded,
                ),
              ),
            if (highlightedPoint != null)
              Marker(
                point: highlightedPoint.position,
                width: 44,
                height: 44,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.amber.shade700,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.person_pin_circle,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
          ];

          final mapCenter = cleanPoints.isNotEmpty
              ? cleanPoints.last.position
              : (hasCoords ? targetPos : widget.center);

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.88,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSheetHandle(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildBackButton(() => Navigator.pop(sheetContext)),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: Colors.indigo.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.history_rounded,
                            color: Colors.indigo.shade700,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Маршрут: ${widget.childName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                _formatDateHuman(selectedDate),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Выбрать дату в календаре',
                          icon: Icon(
                            Icons.calendar_month_rounded,
                            color: Colors.indigo.shade700,
                          ),
                          onPressed: isLoading
                              ? null
                              : () => pickDate(modalContext, setModalState),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildLargeSheetMapFrame(
                      child: Stack(
                        children: [
                          FamilyMapWidget(
                            key: historyMapKey,
                            center: mapCenter,
                            markerPoint: null,
                            initialZoom: 15.0,
                            followMarker: false,
                            showDefaultMarker: false,
                            userAgentPackageName: widget.userAgentPackageName,
                            tileUrlTemplate: widget.tileUrlTemplate,
                            fallbackTileUrlTemplate:
                                widget.fallbackTileUrlTemplate,
                            circles: existingCircles,
                            polylines: routePolylines,
                            extraMarkers: trackMarkers,
                          ),
                          if (cleanPoints.isNotEmpty)
                            Positioned(
                              top: 10,
                              left: 10,
                              right: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildSummaryStat(
                                      label: 'Пройдено',
                                      value:
                                          '${totalDistanceKm.toStringAsFixed(1)} км',
                                    ),
                                    _buildSummaryStat(
                                      label: 'Начало',
                                      value: _formatTime(
                                        cleanPoints.first.startTime,
                                      ),
                                    ),
                                    _buildSummaryStat(
                                      label: 'Крайняя точка',
                                      value: _formatTime(
                                        cleanPoints.last.endTime,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (isToday)
                            Positioned(
                              bottom: 10,
                              right: 10,
                              child: Material(
                                color: Colors.white,
                                elevation: 3,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: isLoading
                                      ? null
                                      : () => loadForDate(
                                          selectedDate,
                                          modalContext,
                                          setModalState,
                                        ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.refresh_rounded,
                                          size: 16,
                                          color: Colors.indigo.shade700,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Обновить',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.indigo.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (isLoading)
                            Container(
                              color: Colors.white.withValues(alpha: 0.6),
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: isLoading
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(20),
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : cleanPoints.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    'За ${_formatDateHuman(selectedDate).toLowerCase()} записей маршрута нет',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                itemCount: cleanPoints.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final point =
                                      cleanPoints[cleanPoints.length - 1 - index];
                                  final isSelected = point.id == selectedPointId;
                                  final zoneTitle = point.geofenceTitle;
                                  final stayMins = point.stayDurationMinutes;
                                  final stayText = _formatStayDuration(stayMins);
                                  final timeRange = stayMins >= 2
                                      ? '${_formatTime(point.startTime)} – ${_formatTime(point.endTime)}${stayText.isNotEmpty ? ' ($stayText)' : ''}'
                                      : _formatTime(point.startTime);

                                  return ListTile(
                                    dense: true,
                                    selected: isSelected,
                                    selectedTileColor: Colors.blue
                                        .withValues(alpha: 0.08),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    leading: CircleAvatar(
                                      radius: 17,
                                      backgroundColor: zoneTitle != null
                                          ? Colors.teal.shade50
                                          : Colors.blue.shade50,
                                      child: Icon(
                                        zoneTitle != null
                                            ? Icons.place_rounded
                                            : (stayMins >= 5
                                                  ? Icons.pause_circle_filled
                                                  : Icons.my_location_rounded),
                                        size: 17,
                                        color: zoneTitle != null
                                            ? Colors.teal
                                            : Colors.blue.shade700,
                                      ),
                                    ),
                                    title: Text(
                                      zoneTitle ??
                                          (stayMins >= 5
                                              ? 'Стоянка • ${point.position.latitude.toStringAsFixed(4)}, ${point.position.longitude.toStringAsFixed(4)}'
                                              : '${point.position.latitude.toStringAsFixed(5)}, ${point.position.longitude.toStringAsFixed(5)}'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '$timeRange • Заряд ${point.batteryLevel}%${point.speedKmh > 3 ? ' • ${point.speedKmh.toStringAsFixed(0)} км/ч' : ''}',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.black38,
                                    ),
                                    onTap: () {
                                      setModalState(
                                        () => selectedPointId = point.id,
                                      );
                                      historyMapKey.currentState?.moveTo(
                                        point.position,
                                        zoom: 16.5,
                                      );
                                    },
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPinBadge({required Color color, required IconData icon}) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 4),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }

  Widget _buildSummaryStat({required String label, required String value}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Colors.black54),
        ),
      ],
    );
  }

  Widget _buildBackButton(VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildLargeSheetMapFrame({required Widget child}) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.teal.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: child,
      ),
    );
  }

  IconData _iconForGeofenceType(String iconType) {
    switch (iconType) {
      case 'home':
        return Icons.home_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'sport':
        return Icons.sports_soccer_rounded;
      default:
        return Icons.place_rounded;
    }
  }

  Widget _buildSheetHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildMiniInfoTile({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: Colors.black54),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetPoint = widget.markerPoint ?? widget.center;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: widget.center,
        initialZoom: widget.initialZoom,
        onMapReady: widget.onMapReady,
        onTap: widget.onTap == null
            ? null
            : (_, LatLng point) => widget.onTap!(point),
      ),
      children: [
        TileLayer(
          key: ValueKey(_activeTileUrl),
          urlTemplate: _activeTileUrl,
          userAgentPackageName: widget.userAgentPackageName,
          errorTileCallback: _handleTileError,
        ),
        if (widget.circles.isNotEmpty) CircleLayer(circles: widget.circles),
        if (widget.polylines.isNotEmpty) PolylineLayer(polylines: widget.polylines),
        if (widget.extraMarkers.isNotEmpty ||
            widget.showDefaultMarker ||
            widget.childMarker != null)
          MarkerLayer(
            markers: [
              ...widget.extraMarkers,
              if (widget.showDefaultMarker)
                Marker(
                  point: targetPoint,
                  width: 48,
                  height: 48,
                  child: const Icon(
                    Icons.location_on,
                    size: 48,
                    color: Color(0xFF1F6F54),
                  ),
                ),
              if (widget.childMarker != null) widget.childMarker!,
            ],
          ),
      ],
    );
  }
}