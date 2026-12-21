import 'package:latlong2/latlong.dart';

import '../models/analytics_models.dart';

class AnalyticsGeofenceZone {
  final String id;
  final String title;
  final LatLng center;
  final double radiusMeters;

  const AnalyticsGeofenceZone({
    required this.id,
    required this.title,
    required this.center,
    required this.radiusMeters,
  });
}

class TrackSamplePoint {
  final String id;
  final LatLng position;
  final DateTime startTime;
  final DateTime endTime;
  final double speedKmh;
  final int batteryLevel;
  final String? geofenceTitle;

  const TrackSamplePoint({
    required this.id,
    required this.position,
    required this.startTime,
    required this.endTime,
    required this.speedKmh,
    required this.batteryLevel,
    this.geofenceTitle,
  });

  TrackSamplePoint copyWith({
    DateTime? startTime,
    DateTime? endTime,
    double? speedKmh,
    int? batteryLevel,
    String? geofenceTitle,
  }) {
    return TrackSamplePoint(
      id: id,
      position: position,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      speedKmh: speedKmh ?? this.speedKmh,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      geofenceTitle: geofenceTitle ?? this.geofenceTitle,
    );
  }
}

class LocationAnalyticsHelper {
  static const Distance _distance = Distance();

  static String? detectActiveZone(
    LatLng pos,
    List<AnalyticsGeofenceZone> zones,
  ) {
    for (final zone in zones) {
      final meters = _distance.as(LengthUnit.Meter, pos, zone.center);
      if (meters <= zone.radiusMeters) {
        return zone.title;
      }
    }
    return null;
  }

  /// Фильтрует классические «лучи» и телепорты из последовательности точек.
  static List<TrackSamplePoint> filterSpikes(List<TrackSamplePoint> points) {
    if (points.length < 3) return List<TrackSamplePoint>.from(points);

    final result = <TrackSamplePoint>[points.first];
    int i = 1;

    while (i < points.length - 1) {
      final a = result.last;
      final b = points[i];
      final c = points[i + 1];

      final distAB = _distance.as(LengthUnit.Meter, a.position, b.position);
      final distAC = _distance.as(LengthUnit.Meter, a.position, c.position);
      final distBC = _distance.as(LengthUnit.Meter, b.position, c.position);

      final dtACSec = c.startTime.difference(a.startTime).inSeconds.abs();
      final dtABSec = b.startTime.difference(a.startTime).inSeconds.abs();

      final isClassicRay =
          distAB > 100.0 && distAC <= 60.0 && dtACSec <= 180;
      final isTeleport =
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

  /// Склеивает близкие точки (< 30 м) или точки в одной геозоне в интервалы.
  static List<TrackSamplePoint> mergeStops(List<TrackSamplePoint> points) {
    if (points.isEmpty) return const [];

    final merged = <TrackSamplePoint>[points.first];
    for (int i = 1; i < points.length; i++) {
      final prev = merged.last;
      final curr = points[i];

      final dist = _distance.as(LengthUnit.Meter, prev.position, curr.position);
      final sameZone = prev.geofenceTitle != null &&
          prev.geofenceTitle == curr.geofenceTitle;

      if (dist < 30.0 || sameZone) {
        merged[merged.length - 1] = prev.copyWith(
          endTime: curr.endTime,
          batteryLevel: curr.batteryLevel,
          geofenceTitle: prev.geofenceTitle ?? curr.geofenceTitle,
        );
      } else {
        merged.add(curr);
      }
    }
    return merged;
  }

  /// Считает дистанцию между точками в метрах.
  static double calculateDistanceMeters(List<TrackSamplePoint> points) {
    if (points.length < 2) return 0.0;
    double totalMeters = 0.0;
    for (int i = 1; i < points.length; i++) {
      totalMeters += _distance.as(
        LengthUnit.Meter,
        points[i - 1].position,
        points[i].position,
      );
    }
    return totalMeters;
  }

  /// Превращает очищенный трек за день в события аналитики:
  /// - `route_distance` (дистанция в метрах)
  /// - `geofence_enter` / `geofence_exit` (переходы между зонами)
  /// - `geofence_dwell` (длительность нахождения в геозоне в секундах)
  static List<AnalyticsEvent> buildEventsFromDayTrack({
    required String childId,
    required String dateKey,
    required List<TrackSamplePoint> rawPoints,
    required List<AnalyticsGeofenceZone> zones,
  }) {
    if (rawPoints.isEmpty) return const [];

    final sorted = List<TrackSamplePoint>.from(rawPoints)
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final enriched = sorted.map((p) {
      final zone = p.geofenceTitle ?? detectActiveZone(p.position, zones);
      return p.copyWith(geofenceTitle: zone);
    }).toList();

    final clean = filterSpikes(enriched);
    final merged = mergeStops(clean);
    final events = <AnalyticsEvent>[];

    final distanceMeters = calculateDistanceMeters(merged);
    if (distanceMeters > 0) {
      events.add(
        AnalyticsEvent(
          id: 'rtdb_dist_${childId}_$dateKey',
          childId: childId,
          category: AnalyticsCategory.geofences,
          type: 'route_distance',
          timestamp: merged.last.endTime,
          value: distanceMeters,
          meta: {
            'dateKey': dateKey,
            'distanceMeters': distanceMeters.round(),
            'source': 'locationHistory',
          },
        ),
      );
    }

    String? currentZone;
    DateTime? zoneEnterTime;
    int segmentIndex = 0;

    for (final pt in merged) {
      final nextZone = pt.geofenceTitle;
      if (nextZone == currentZone) continue;

      if (currentZone != null && zoneEnterTime != null) {
        final exitTime = pt.startTime;
        final dwellSec = exitTime.difference(zoneEnterTime).inSeconds;
        if (dwellSec > 0) {
          events.add(
            AnalyticsEvent(
              id: 'rtdb_dwell_${childId}_${dateKey}_$segmentIndex',
              childId: childId,
              category: AnalyticsCategory.geofences,
              type: 'geofence_dwell',
              timestamp: exitTime,
              durationSec: dwellSec,
              meta: {
                'zoneName': currentZone,
                'source': 'locationHistory',
              },
            ),
          );
        }
        events.add(
          AnalyticsEvent(
            id: 'rtdb_exit_${childId}_${dateKey}_$segmentIndex',
            childId: childId,
            category: AnalyticsCategory.geofences,
            type: 'geofence_exit',
            timestamp: exitTime,
            meta: {
              'zoneName': currentZone,
              'source': 'locationHistory',
            },
          ),
        );
        segmentIndex++;
      }

      if (nextZone != null) {
        events.add(
          AnalyticsEvent(
            id: 'rtdb_enter_${childId}_${dateKey}_$segmentIndex',
            childId: childId,
            category: AnalyticsCategory.geofences,
            type: 'geofence_enter',
            timestamp: pt.startTime,
            meta: {
              'zoneName': nextZone,
              'source': 'locationHistory',
            },
          ),
        );
        zoneEnterTime = pt.startTime;
      } else {
        zoneEnterTime = null;
      }

      currentZone = nextZone;
    }

    // Если к концу дня/последней точке ребёнок остаётся в геозоне — фиксируем пребывание до последней точки.
    if (currentZone != null && zoneEnterTime != null) {
      final lastTime = merged.last.endTime;
      final dwellSec = lastTime.difference(zoneEnterTime).inSeconds;
      if (dwellSec > 0) {
        events.add(
          AnalyticsEvent(
            id: 'rtdb_dwell_${childId}_${dateKey}_tail',
            childId: childId,
            category: AnalyticsCategory.geofences,
            type: 'geofence_dwell',
            timestamp: lastTime,
            durationSec: dwellSec,
            meta: {
              'zoneName': currentZone,
              'source': 'locationHistory',
            },
          ),
        );
      }
    }

    return events;
  }
}