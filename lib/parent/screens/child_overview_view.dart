import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../features/widgets/family_map_widget.dart';
import '../../features/widgets/map_markers.dart';
import '../../features/widgets/user_avatar_widget.dart';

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

/// Экран ребёнка: сверху карта и телеметрия, снизу плитки настроек.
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
    required this.batteryLevel,
    required this.isCharging,
    required this.updatedText,
    required this.geofences,
    required this.onEditProfile,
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
  final int batteryLevel;
  final bool isCharging;
  final String updatedText;
  final List<GeofencePoint> geofences;
  final VoidCallback onEditProfile;
  final Future<void> Function() onRefreshLocation;

  final List<ChildOverviewTile> Function() buildTiles;

  @override
  State<ChildOverviewView> createState() => _ChildOverviewViewState();
}

class _ChildOverviewViewState extends State<ChildOverviewView> {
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
          left: 16,
          right: 16,
          top: MediaQuery.of(context).padding.top + 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  _roundButton(
                    soft,
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Назад',
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _buildNameChip(soft)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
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
                  const SizedBox(width: 8),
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
                  const SizedBox(width: 8),
                  _roundButton(
                    soft,
                    icon: Icons.place_rounded,
                    tooltip: 'Места',
                    onTap: _hasCoords ? _openPlaces : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _roundButton(
                soft,
                icon: Icons.refresh_rounded,
                tooltip: 'Обновить местоположение',
                onTap: _refreshLocation,
              ),
              const SizedBox(height: 8),
              if (_hasCoords) ...[
                _roundButton(
                  soft,
                  icon: Icons.my_location_rounded,
                  tooltip: 'Показать на карте',
                  onTap: () =>
                      _mapKey.currentState?.moveTo(_position, zoom: 16.5),
                ),
                const SizedBox(height: 8),
              ],
              _buildTelemetry(soft),
            ],
          ),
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
        width: 110,
        height: 96,
        alignment: Alignment.topCenter,
        child: ChildAvatarMapMarker(
          avatarBase64: widget.avatarBase64,
          childName: widget.childName,
          isOnline: true,
          isMoving: widget.speedKmh > 12.0,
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
    return Material(
      color: soft.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(16),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 22),
        color: soft.textPrimary,
      ),
    );
  }

  Widget _buildNameChip(SoftThemeExtension soft) {
    return Material(
      color: soft.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onEditProfile,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              UserAvatarWidget(
                avatarBase64: widget.avatarBase64,
                radius: 16,
                fallbackIcon: Icons.child_care,
                fallbackBackgroundColor: soft.accent,
                fallbackIconColor: soft.onAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.childName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: soft.textPrimary,
                      ),
                    ),
                    Text(
                      _hasCoords
                          ? '$_zoneTitle (${widget.updatedText})'
                          : _zoneTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: soft.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetry(SoftThemeExtension soft) {
    Widget item(String value, String label) {
      return Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: soft.textPrimary,
                ),
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: soft.textSecondary),
            ),
          ],
        ),
      );
    }

    return Material(
      color: soft.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(
            children: [
              item(
                '${widget.batteryLevel}%',
                widget.isCharging ? 'Зарядка' : 'Заряд',
              ),
              item(widget.speedKmh.toStringAsFixed(1), 'км/ч'),
              item(
                widget.accuracyMeters > 0
                    ? '${widget.accuracyMeters.toStringAsFixed(0)} м'
                    : '—',
                'Точность',
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildTile(SoftThemeExtension soft, ChildOverviewTile tile) {
    return Material(
      color: soft.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: tile.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Badge(
                    isLabelVisible: tile.badge > 0,
                    label: Text('${tile.badge}'),
                    child: Icon(tile.icon, size: 26, color: soft.accent),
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