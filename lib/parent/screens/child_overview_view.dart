import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/family_map_widget.dart';
import '../../features/widgets/map_markers.dart';
import '../../features/widgets/soft_surface.dart';

/// Плитка настроек в нижней половине экрана ребёнка.
class ChildOverviewTile {
  const ChildOverviewTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;
}

/// Экран ребёнка: сверху карта и краткая телеметрия, снизу плитки настроек.
class ChildOverviewView extends StatefulWidget {
  const ChildOverviewView({
    super.key,
    required this.childId,
    required this.childName,
    required this.avatarBase64,
    required this.lat,
    required this.lng,
    required this.accuracyMeters,
    required this.speedKmh,
    required this.updatedText,
    required this.batteryLevel,
    required this.isCharging,
    required this.geofences,
    required this.onRefreshLocation,
    required this.buildTiles,
  });

  final String childId;
  final String childName;
  final String avatarBase64;
  final double? lat;
  final double? lng;
  final double accuracyMeters;
  final double speedKmh;
  final String updatedText;
  final int? batteryLevel;
  final bool isCharging;
  final List<GeofencePoint> geofences;
  final Future<void> Function() onRefreshLocation;

  final List<ChildOverviewTile> Function() buildTiles;

  @override
  State<ChildOverviewView> createState() => _ChildOverviewViewState();
}

class _ChildOverviewViewState extends State<ChildOverviewView> {
  /// Общая высота панели телеметрии и сторона кнопок на карте.
  static const double _mapControlSize = 40;

  /// Прозрачность фона кнопок и панели.
  static const double _mapControlAlpha = 0.5;

  final GlobalKey<FamilyMapWidgetState> _mapKey =
      GlobalKey<FamilyMapWidgetState>();

  bool get _hasCoords => widget.lat != null && widget.lng != null;

  LatLng get _position => _hasCoords
      ? LatLng(widget.lat!, widget.lng!)
      : const LatLng(56.8389, 60.6057);

  String get _zoneTitle {
    if (!_hasCoords) return 'Ожидание GPS';
    const distance = Distance();
    for (final zone in widget.geofences) {
      if (distance.as(LengthUnit.Meter, _position, zone.center) <=
          zone.radiusMeters) {
        return zone.title;
      }
    }
    return 'Улица';
  }

  Future<void> _refreshLocation() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onRefreshLocation();
      messenger.showSnackBar(
        const SnackBar(content: Text('Запрос на обновление отправлен')),
      );
    } catch (e, st) {
      AppLogService.error('FORCE_LOCATION', e, st);
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось отправить запрос')),
      );
    }
  }

  void _openPlaces() {
    final map = _mapKey.currentState;
    if (map == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Карта появится после получения GPS')),
      );
      return;
    }
    map.openPlacesSheet(currentChildPos: _position);
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final tiles = widget.buildTiles();

    return Scaffold(
      backgroundColor: soft.background,
      body: Column(
        children: [
          Expanded(child: _buildTop(soft)),
          Expanded(
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Column(
                  children: [
                    for (var i = 0; i < tiles.length; i += 2) ...[
                      if (i > 0) const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildTile(soft, tiles[i])),
                            if (i + 1 < tiles.length) ...[
                              const SizedBox(width: 12),
                              Expanded(child: _buildTile(soft, tiles[i + 1])),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTop(SoftThemeExtension soft) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _hasCoords
            ? _buildMap()
            : Center(
                child: Text(
                  'Ожидание геопозиции…',
                  style: TextStyle(color: soft.textSecondary),
                ),
              ),
        Positioned(
          left: 12,
          right: 12,
          top: MediaQuery.of(context).padding.top + 8,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _roundButton(
                soft,
                icon: Icons.arrow_back_rounded,
                tooltip: 'Назад',
                onTap: () => Navigator.pop(context),
              ),
              _roundButton(
                soft,
                icon: Icons.history_rounded,
                tooltip: 'История',
                onTap: _hasCoords
                    ? () => _mapKey.currentState?.openHistorySheet(
                          hasCoords: true,
                          targetPos: _position,
                          activeZone: _zoneTitle,
                        )
                    : null,
              ),
              _roundButton(
                soft,
                icon: Icons.directions_rounded,
                tooltip: 'Маршрут',
                onTap: _hasCoords
                    ? () => _mapKey.currentState?.openRouteSheet(
                          hasCoords: true,
                          targetPos: _position,
                          activeZone: _zoneTitle,
                        )
                    : null,
              ),
              _roundButton(
                soft,
                icon: Icons.place_rounded,
                tooltip: 'Места',
                onTap: _hasCoords ? _openPlaces : null,
              ),
              _roundButton(
                soft,
                icon: Icons.refresh_rounded,
                tooltip: 'Обновить местоположение',
                onTap: _refreshLocation,
              ),
              _roundButton(
                soft,
                icon: Icons.my_location_rounded,
                tooltip: 'Показать ребёнка',
                onTap: _hasCoords
                    ? () => _mapKey.currentState?.moveTo(_position, zoom: 16.5)
                    : null,
              ),
            ],
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 4,
          child: _buildTelemetry(soft),
        ),
      ],
    );
  }

  Widget _buildMap() {
    final position = _position;
    return FamilyMapWidget(
      key: _mapKey,
      center: position,
      markerPoint: position,
      initialZoom: 16.0,
      followMarker: true,
      showDefaultMarker: false,
      userAgentPackageName: 'com.familypulse.app',
      tileUrlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      childId: widget.childId,
      childName: widget.childName,
      accuracy: widget.accuracyMeters,
      speedKmh: widget.speedKmh,
      geofences: widget.geofences,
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
            color: Colors.indigo.withValues(alpha: 0.12),
            borderColor: Colors.indigo.withValues(alpha: 0.5),
            borderStrokeWidth: 1.5,
          ),
        ),
        if (widget.accuracyMeters > 0)
          CircleMarker(
            point: position,
            radius: widget.accuracyMeters,
            useRadiusInMeter: true,
            color: const Color(0xFF2ECC71).withValues(alpha: 0.18),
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
        point: position,
        width: 170,
        height: 96,
        alignment: Alignment.topCenter,
        child: ChildAvatarMapMarker(
          avatarBase64: widget.avatarBase64,
          childName: widget.childName,
          isOnline: true,
          isMoving: widget.speedKmh > 12.0,
          batteryLevel: widget.batteryLevel,
          isCharging: widget.isCharging,
        ),
      ),
    );
  }

  Widget _roundButton(
    SoftThemeExtension soft, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: soft.surface.withValues(alpha: _mapControlAlpha),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox.square(
            dimension: _mapControlSize,
            child: Icon(
              icon,
              size: 20,
              color: onTap == null ? soft.textSecondary : soft.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetry(SoftThemeExtension soft) {
    Widget item(String value, String label) {
      return Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: soft.textPrimary,
                ),
              ),
              Text(
                label,
                style: TextStyle(fontSize: 10.5, color: soft.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: _mapControlSize,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: soft.surface.withValues(alpha: _mapControlAlpha),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
          children: [
            item(widget.speedKmh.toStringAsFixed(1), 'км/ч'),
            item(
              widget.accuracyMeters > 0
                  ? '${widget.accuracyMeters.toStringAsFixed(0)} м'
                  : '—',
              'Точность',
            ),
            item(_hasCoords ? widget.updatedText : '—', 'Обновлено'),
          ],
      ),
    );
  }

  Widget _buildTile(SoftThemeExtension soft, ChildOverviewTile tile) {
    final iconColor = soft.isDark ? soft.accent : const Color(0xFF1F7A63);

    return SoftSurface(
      onTap: tile.onTap,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Badge(
                    isLabelVisible: tile.badge > 0,
                    label: Text('${tile.badge}'),
                    child: Icon(tile.icon, size: 26, color: iconColor),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tile.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tile.subtitle,
                    style: TextStyle(fontSize: 13, color: soft.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}