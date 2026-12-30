import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import 'family_calendar_widget.dart';
import 'map_markers.dart';
import 'soft_action_button.dart';
import 'soft_form.dart';
import 'soft_surface.dart';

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

  /// Открывает ссылку навигатора. Если приложения нет, подсказываем выбрать другое.
  Future<void> _openRouteUri(String appName, String uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(uri),
        mode: LaunchMode.externalApplication,
      );
    } catch (e, st) {
      AppLogService.error('MAP_ROUTE', 'Ошибка открытия маршрута: $e', st);
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text('Не удалось открыть «$appName»')),
      );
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

  Future<void> _openRouteSheet({
    required bool hasCoords,
    required LatLng targetPos,
    required String? activeZone,
  }) async {
    final soft = AppTheme.softOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final lat = targetPos.latitude.toStringAsFixed(6);
    final lng = targetPos.longitude.toStringAsFixed(6);
    final coordText =
        '${targetPos.latitude.toStringAsFixed(5)}, ${targetPos.longitude.toStringAsFixed(5)}';

    final navigators = [
      (
        'Яндекс Навигатор',
        Icons.navigation_rounded,
        'yandexnavi://build_route_on_map?lat_to=$lat&lon_to=$lng',
      ),
      (
        'Яндекс Карты',
        Icons.map_rounded,
        'yandexmaps://maps.yandex.ru/?rtext=~$lat,$lng&rtt=auto',
      ),
      (
        '2ГИС',
        Icons.location_city_rounded,
        'dgis://2gis.ru/routeSearch/rsType/car/to/$lng,$lat',
      ),
      (
        'Google Карты',
        Icons.public_rounded,
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
      ),
      (
        'Другое приложение',
        Icons.apps_rounded,
        'geo:$lat,$lng?q=$lat,$lng',
      ),
    ];

    await showSoftSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftSheetTitle(
              'Маршрут до ребёнка',
              subtitle: activeZone != null
                  ? 'Сейчас в зоне: $activeZone'
                  : widget.childName,
            ),
            SoftSurface(
              radius: 16,
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      coordText,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: soft.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Скопировать координаты',
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 19,
                      color: soft.textSecondary,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: coordText));
                      Navigator.pop(sheetContext);
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Координаты скопированы')),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SoftLabel('Открыть маршрут в'),
            for (final (name, icon, uri) in navigators)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftActionButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openRouteUri(name, uri);
                  },
                  child: Row(
                    children: [
                      Icon(icon),
                      const SizedBox(width: 12),
                      Text(name),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openPlacesSheet({required LatLng? currentChildPos}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.softOf(context).background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PlacesSheet(
        map: this,
        currentChildPos: currentChildPos,
        messenger: ScaffoldMessenger.of(context),
      ),
    );
  }

  void _openHistorySheet({
    required bool hasCoords,
    required LatLng targetPos,
    required String? activeZone,
  }) {
    _cleanupOldHistoryInBackground();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.softOf(context).background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HistorySheet(
        map: this,
        fallbackCenter: hasCoords ? targetPos : widget.center,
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

// ──────────────────────────── Общее для шторок карты ────────────────────────────

/// Рамка карты внутри шторки.
class _SheetMapFrame extends StatelessWidget {
  final double height;
  final Widget child;

  const _SheetMapFrame({required this.height, required this.child});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: child,
        ),
      ),
    );
  }
}

/// Кнопка поверх карты.
class _MapPill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _MapPill({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return SoftButton(
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

IconData _geofenceIcon(String iconType) => switch (iconType) {
      'home' => Icons.home_rounded,
      'school' => Icons.school_rounded,
      'sport' => Icons.sports_soccer_rounded,
      _ => Icons.place_rounded,
    };

// ──────────────────────────── Важные места ────────────────────────────

class _PlacesSheet extends StatefulWidget {
  final FamilyMapWidgetState map;
  final LatLng? currentChildPos;
  final ScaffoldMessengerState messenger;

  const _PlacesSheet({
    required this.map,
    required this.currentChildPos,
    required this.messenger,
  });

  @override
  State<_PlacesSheet> createState() => _PlacesSheetState();
}

class _PlacesSheetState extends State<_PlacesSheet> {
  static const _placeTypes = [
    ('home', 'Дом'),
    ('school', 'Школа'),
    ('sport', 'Кружок'),
    ('other', 'Место'),
  ];

  final TextEditingController _title = TextEditingController();
  final GlobalKey<FamilyMapWidgetState> _previewKey =
      GlobalKey<FamilyMapWidgetState>();
  final Set<String> _removed = <String>{};

  String _iconType = 'home';
  double _radius = 150;
  late LatLng _point = _defaultPoint;
  String? _editingId;
  bool _listOpen = false;
  bool _saving = false;
  String? _error;

  FamilyMapWidget get _source => widget.map.widget;

  LatLng get _defaultPoint => widget.currentChildPos ?? _source.center;

  List<GeofencePoint> get _zones => widget.map.mounted
      ? _source.geofences.where((z) => !_removed.contains(z.id)).toList()
      : const [];

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _reset() {
    final point = _defaultPoint;
    setState(() {
      _editingId = null;
      _title.clear();
      _iconType = 'home';
      _radius = 150;
      _point = point;
      _error = null;
    });
    _previewKey.currentState?.moveTo(point, zoom: 15.5);
  }

  void _edit(GeofencePoint zone) {
    setState(() {
      _editingId = zone.id;
      _title.text = zone.title;
      _iconType = zone.iconType;
      _radius = zone.radiusMeters.clamp(50.0, 500.0);
      _point = zone.center;
      _listOpen = false;
      _error = null;
    });
    _previewKey.currentState?.moveTo(zone.center, zoom: 16.0);
  }

  Future<void> _delete(GeofencePoint zone) async {
    if (_source.childId.isEmpty) return;
    final confirmed = await confirmSoftSheet(
      context,
      title: 'Удалить место?',
      message: '«${zone.title}» больше не будет отмечаться на карте.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (!confirmed) return;
    await widget.map._childRef.child('geofences/${zone.id}').remove();
    if (!mounted) return;
    setState(() => _removed.add(zone.id));
    if (_editingId == zone.id) _reset();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Введите название места');
      return;
    }
    if (_source.childId.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final editing = _editingId != null;
    final places = widget.map._childRef.child('geofences');
    try {
      final payload = {
        'title': title,
        'iconType': _iconType,
        'latitude': _point.latitude,
        'longitude': _point.longitude,
        'radius': _radius.toInt(),
        editing ? 'updatedAt' : 'createdAt': ServerValue.timestamp,
      };
      if (editing) {
        await places.child(_editingId!).update(payload);
      } else {
        await places.push().set(payload);
      }
      if (mounted) Navigator.pop(context);
      if (widget.messenger.mounted) {
        widget.messenger.showSnackBar(
          SnackBar(
            content: Text(
              editing ? 'Место «$title» обновлено' : 'Место «$title» сохранено',
            ),
          ),
        );
      }
    } catch (e, st) {
      AppLogService.error('GEOFENCE_SAVE', 'Ошибка сохранения места: $e', st);
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Не удалось сохранить';
        });
      }
    }
  }

  Widget _savedPlaces(List<GeofencePoint> zones) {
    final soft = AppTheme.softOf(context);
    return SoftSurface(
      radius: 16,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _listOpen = !_listOpen),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Сохранённые места (${zones.length})',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: soft.textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    _listOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: soft.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_listOpen) ...[
            Divider(height: 1, color: soft.border),
            // Длинный список прокручивается внутри, не растягивая шторку.
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  for (final zone in zones)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _edit(zone),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
                        child: Row(
                          children: [
                            Icon(
                              _geofenceIcon(zone.iconType),
                              size: 20,
                              color: soft.accent,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${zone.title} • ${zone.radiusMeters.toInt()} м',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: _editingId == zone.id
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: soft.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Удалить',
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: soft.textSecondary,
                              ),
                              onPressed: () => _delete(zone),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final editing = _editingId != null;
    final zones = _zones;
    final others = zones.where((z) => z.id != _editingId).toList();
    final childPos = widget.currentChildPos;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftSheetTitle(
              editing ? 'Изменить место' : 'Важные места',
              subtitle: 'Нажмите на карту, чтобы задать центр зоны',
              trailing: editing
                  ? TextButton(
                      onPressed: _saving ? null : _reset,
                      child: const Text('Новое'),
                    )
                  : null,
            ),
            if (zones.isNotEmpty) ...[
              _savedPlaces(zones),
              const SizedBox(height: 14),
            ],
            _SheetMapFrame(
              height: 260,
              child: Stack(
                children: [
                  FamilyMapWidget(
                    key: _previewKey,
                    center: _point,
                    markerPoint: _point,
                    initialZoom: 15.5,
                    followMarker: false,
                    showDefaultMarker: false,
                    userAgentPackageName: _source.userAgentPackageName,
                    tileUrlTemplate: _source.tileUrlTemplate,
                    fallbackTileUrlTemplate: _source.fallbackTileUrlTemplate,
                    circles: [
                      for (final z in others)
                        CircleMarker(
                          point: z.center,
                          radius: z.radiusMeters,
                          useRadiusInMeter: true,
                          color: soft.accent.withValues(alpha: 0.08),
                          borderColor: soft.accent.withValues(alpha: 0.4),
                          borderStrokeWidth: 1.5,
                        ),
                      CircleMarker(
                        point: _point,
                        radius: _radius,
                        useRadiusInMeter: true,
                        color: soft.accent.withValues(alpha: 0.2),
                        borderColor: soft.accent,
                        borderStrokeWidth: 2,
                      ),
                    ],
                    extraMarkers: [
                      for (final z in others)
                        Marker(
                          point: z.center,
                          width: 90,
                          height: 56,
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => _edit(z),
                            child: GeofenceMapMarker(
                              title: z.title,
                              iconType: z.iconType,
                            ),
                          ),
                        ),
                      Marker(
                        point: _point,
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.location_pin,
                          color: soft.accent,
                          size: 42,
                        ),
                      ),
                    ],
                    onTap: (pt) => setState(() => _point = pt),
                  ),
                  if (childPos != null)
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: _MapPill(
                        label: 'К ребёнку',
                        onTap: () {
                          setState(() => _point = childPos);
                          _previewKey.currentState?.moveTo(childPos, zoom: 16);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SoftField(controller: _title, hint: 'Название места'),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (typeId, label) in _placeTypes) ...[
                  if (typeId != 'home') const SizedBox(width: 8),
                  Expanded(
                    child: SoftButton(
                      filled: _iconType == typeId,
                      radius: 16,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onPressed: () => setState(() {
                        _iconType = typeId;
                        if (_title.text.trim().isEmpty && typeId != 'other') {
                          _title.text = label;
                        }
                      }),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_geofenceIcon(typeId)),
                          const SizedBox(height: 2),
                          Text(label, style: const TextStyle(fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SoftLabel('Радиус зоны: ${_radius.toInt()} м'),
            Slider(
              min: 50,
              max: 500,
              divisions: 9,
              value: _radius,
              onChanged: (v) => setState(() => _radius = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.errorColor,
                  ),
                ),
              ),
            SoftActionButton(
              variant: SoftActionButtonVariant.primary,
              onPressed: _saving ? null : _save,
              child: Text(editing ? 'Сохранить изменения' : 'Добавить место'),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────── История ────────────────────────────

class _HistorySheet extends StatefulWidget {
  final FamilyMapWidgetState map;
  final LatLng fallbackCenter;

  const _HistorySheet({required this.map, required this.fallbackCenter});

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  final GlobalKey<FamilyMapWidgetState> _mapKey =
      GlobalKey<FamilyMapWidgetState>();

  DateTime _date = DateTime.now();
  bool _loading = true;
  List<_HistoryTrackPoint> _points = [];
  List<LatLng> _line = [];
  double _distanceKm = 0;
  String? _selectedId;

  FamilyMapWidget get _source => widget.map.widget;

  @override
  void initState() {
    super.initState();
    _load(_date);
  }

  Future<void> _load(DateTime date) async {
    setState(() {
      _date = date;
      _loading = true;
      _selectedId = null;
    });
    var points = <_HistoryTrackPoint>[];
    var line = <LatLng>[];
    var distance = 0.0;
    try {
      final data = await widget.map._fetchDayHistory(date);
      points = data.points;
      line = data.polyline;
      distance = data.distanceKm;
    } catch (e, st) {
      AppLogService.error('MAP_HISTORY', 'Ошибка загрузки истории: $e', st);
    }
    if (!mounted) return;
    setState(() {
      _points = points;
      _line = line;
      _distanceKm = distance;
      _loading = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (points.isEmpty) return;
      if (line.length >= 2) {
        _mapKey.currentState?.fitToPoints(
          line,
          padding: const EdgeInsets.all(44),
          maxZoom: 16.5,
        );
      } else {
        _mapKey.currentState?.moveTo(points.last.position, zoom: 16);
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 14)),
      lastDate: now,
      title: 'Дата маршрута',
    );
    if (picked != null && mounted) await _load(picked);
  }

  Widget _stat(String label, String value) {
    final soft = AppTheme.softOf(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: soft.textPrimary,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: soft.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _pin(Color color, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }

  Widget _pointRow(_HistoryTrackPoint point) {
    final soft = AppTheme.softOf(context);
    final map = widget.map;
    final zone = point.geofenceTitle;
    final stay = point.stayDurationMinutes;
    final time = stay >= 2
        ? '${map._formatTime(point.startTime)} – ${map._formatTime(point.endTime)} (${map._formatStayDuration(stay)})'
        : map._formatTime(point.startTime);
    final coords =
        '${point.position.latitude.toStringAsFixed(4)}, ${point.position.longitude.toStringAsFixed(4)}';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() => _selectedId = point.id);
        _mapKey.currentState?.moveTo(point.position, zoom: 16.5);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: point.id == _selectedId ? soft.panelSurface : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              zone != null
                  ? Icons.place_rounded
                  : (stay >= 5
                      ? Icons.pause_circle_filled_rounded
                      : Icons.circle_outlined),
              size: 20,
              color: zone != null || stay >= 5
                  ? soft.accent
                  : soft.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    zone ?? (stay >= 5 ? 'Стоянка • $coords' : coords),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                  Text(
                    '$time • Заряд ${point.batteryLevel}%${point.speedKmh > 3 ? ' • ${point.speedKmh.toStringAsFixed(0)} км/ч' : ''}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: soft.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final map = widget.map;
    final now = DateTime.now();
    final isToday = map._formatDateKey(now) == map._formatDateKey(_date);
    final selected = _points.where((p) => p.id == _selectedId).firstOrNull;
    final zones = map.mounted ? _source.geofences : const <GeofencePoint>[];
    final screen = MediaQuery.of(context).size.height;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screen * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftSheetTitle(
              'История: ${_source.childName}',
              subtitle: map._formatDateHuman(_date),
              trailing: IconButton(
                tooltip: 'Выбрать дату',
                icon: Icon(Icons.calendar_month_rounded, color: soft.accent),
                onPressed: _loading ? null : _pickDate,
              ),
            ),
            _SheetMapFrame(
              height: screen * 0.34,
              child: Stack(
                children: [
                  FamilyMapWidget(
                    key: _mapKey,
                    center: _points.isNotEmpty
                        ? _points.last.position
                        : widget.fallbackCenter,
                    followMarker: false,
                    showDefaultMarker: false,
                    userAgentPackageName: _source.userAgentPackageName,
                    tileUrlTemplate: _source.tileUrlTemplate,
                    fallbackTileUrlTemplate: _source.fallbackTileUrlTemplate,
                    circles: [
                      for (final z in zones)
                        CircleMarker(
                          point: z.center,
                          radius: z.radiusMeters,
                          useRadiusInMeter: true,
                          color: soft.accent.withValues(alpha: 0.1),
                          borderColor: soft.accent.withValues(alpha: 0.4),
                          borderStrokeWidth: 1.5,
                        ),
                    ],
                    polylines: [
                      if (_line.length >= 2)
                        Polyline(
                          points: _line,
                          strokeWidth: 5,
                          color: soft.accent,
                          borderStrokeWidth: 2,
                          borderColor: Colors.white,
                        ),
                    ],
                    extraMarkers: [
                      for (final z in zones)
                        Marker(
                          point: z.center,
                          width: 84,
                          height: 52,
                          alignment: Alignment.topCenter,
                          child: GeofenceMapMarker(
                            title: z.title,
                            iconType: z.iconType,
                          ),
                        ),
                      if (_points.isNotEmpty)
                        Marker(
                          point: _points.first.position,
                          width: 34,
                          height: 34,
                          child: _pin(
                            AppTheme.successColor,
                            Icons.play_arrow_rounded,
                          ),
                        ),
                      if (_points.length >= 2)
                        Marker(
                          point: _points.last.position,
                          width: 36,
                          height: 36,
                          child:
                              _pin(AppTheme.errorColor, Icons.flag_rounded),
                        ),
                      if (selected != null)
                        Marker(
                          point: selected.position,
                          width: 42,
                          height: 42,
                          child: _pin(
                            AppTheme.warningColor,
                            Icons.person_pin_circle_rounded,
                          ),
                        ),
                    ],
                  ),
                  if (isToday)
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: _MapPill(
                        label: 'Обновить',
                        onTap: _loading ? null : () => _load(_date),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_points.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'За ${map._formatDateHuman(_date).toLowerCase()} записей маршрута нет',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: soft.textSecondary),
                ),
              )
            else ...[
              SoftSurface(
                radius: 16,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    _stat('Пройдено', '${_distanceKm.toStringAsFixed(1)} км'),
                    _stat('Начало', map._formatTime(_points.first.startTime)),
                    _stat(
                      'Крайняя точка',
                      map._formatTime(_points.last.endTime),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SoftSurface(
                  radius: 18,
                  padding: EdgeInsets.zero,
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: _points.length,
                    itemBuilder: (_, i) =>
                        _pointRow(_points[_points.length - 1 - i]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}