import 'package:firebase_database/firebase_database.dart';
import 'package:latlong2/latlong.dart';

import '../models/analytics_models.dart';
import 'app_log_service.dart';
import 'location_analytics_helper.dart';

abstract class AnalyticsDataSource {
  Future<List<AnalyticsEvent>> fetchEvents({
    required String childId,
    required DateTime start,
    required DateTime end,
  });
}

class FirebaseAnalyticsDataSource implements AnalyticsDataSource {
  final FirebaseDatabase _database;

  FirebaseAnalyticsDataSource({FirebaseDatabase? database})
      : _database = database ?? FirebaseDatabase.instance;

  @override
  Future<List<AnalyticsEvent>> fetchEvents({
    required String childId,
    required DateTime start,
    required DateTime end,
  }) async {
    if (childId.trim().isEmpty) return const [];

    final startMs = start.millisecondsSinceEpoch;
    final endMs = end.millisecondsSinceEpoch;

    try {
      final ref = _database.ref('analytics_events/$childId');
      final snapshot = await ref
          .orderByChild('timestampMs')
          .startAt(startMs)
          .endAt(endMs)
          .get();

      if (!snapshot.exists || snapshot.value == null) {
        return const [];
      }

      final rawMap = Map<dynamic, dynamic>.from(snapshot.value as Map);
      final events = <AnalyticsEvent>[];

      rawMap.forEach((key, value) {
        if (value is Map) {
          final ev = AnalyticsEvent.fromMap(key.toString(), value);
          if (!ev.timestamp.isBefore(start) && !ev.timestamp.isAfter(end)) {
            events.add(ev);
          }
        }
      });

      events.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return events;
    } catch (e, st) {
      AppLogService.error(
        'ANALYTICS_FETCH',
        'Ошибка запроса событий аналитики для $childId: $e',
        st,
      );
      return const [];
    }
  }
}

class LegacyLocationAnalyticsDataSource implements AnalyticsDataSource {
  final FirebaseDatabase _database;

  LegacyLocationAnalyticsDataSource({FirebaseDatabase? database})
      : _database = database ?? FirebaseDatabase.instance;

  @override
  Future<List<AnalyticsEvent>> fetchEvents({
    required String childId,
    required DateTime start,
    required DateTime end,
  }) async {
    if (childId.trim().isEmpty) return const [];

    try {
      final childRef = _database.ref('children/$childId');
      final zones = await _fetchGeofences(childRef);
      final dayKeys = _enumerateDateKeys(start, end);

      final events = <AnalyticsEvent>[];
      for (final dayKey in dayKeys) {
        final snap = await childRef.child('locationHistory/$dayKey').get();
        if (!snap.exists || snap.value is! Map) continue;

        final rawMap = Map<dynamic, dynamic>.from(snap.value as Map);
        final points = <TrackSamplePoint>[];

        rawMap.forEach((key, val) {
          if (val is! Map) return;
          final lat = double.tryParse(val['latitude']?.toString() ?? '');
          final lng = double.tryParse(val['longitude']?.toString() ?? '');
          final ts = int.tryParse(val['timestamp']?.toString() ?? '0') ?? 0;
          final acc = double.tryParse(val['accuracy']?.toString() ?? '0') ?? 0.0;

          if (lat != null && lng != null && ts > 0 && acc <= 85.0) {
            final dt = DateTime.fromMillisecondsSinceEpoch(ts);
            final rawSpeed =
                double.tryParse(val['speed']?.toString() ?? '0') ?? 0.0;
            points.add(
              TrackSamplePoint(
                id: key.toString(),
                position: LatLng(lat, lng),
                startTime: dt,
                endTime: dt,
                speedKmh: rawSpeed > 0 ? rawSpeed * 3.6 : 0.0,
                batteryLevel:
                    int.tryParse(val['batteryLevel']?.toString() ?? '100') ??
                    100,
                geofenceTitle: val['geofenceTitle']?.toString(),
              ),
            );
          }
        });

        final dayEvents = LocationAnalyticsHelper.buildEventsFromDayTrack(
          childId: childId,
          dateKey: dayKey,
          rawPoints: points,
          zones: zones,
        );

        for (final ev in dayEvents) {
          if (!ev.timestamp.isBefore(start) && !ev.timestamp.isAfter(end)) {
            events.add(ev);
          }
        }
      }

      events.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return events;
    } catch (e, st) {
      AppLogService.error(
        'LEGACY_GEO_ANALYTICS',
        'Ошибка чтения геолокации для аналитики ($childId): $e',
        st,
      );
      return const [];
    }
  }

  Future<List<AnalyticsGeofenceZone>> _fetchGeofences(
    DatabaseReference childRef,
  ) async {
    final snap = await childRef.child('geofences').get();
    if (!snap.exists || snap.value is! Map) return const [];

    final rawMap = Map<dynamic, dynamic>.from(snap.value as Map);
    final result = <AnalyticsGeofenceZone>[];

    rawMap.forEach((key, val) {
      if (val is! Map) return;
      final lat = double.tryParse(val['latitude']?.toString() ?? '');
      final lng = double.tryParse(val['longitude']?.toString() ?? '');
      final radius =
          double.tryParse(val['radius']?.toString() ?? '100') ?? 100.0;
      final title = val['title']?.toString().trim();
      if (lat != null && lng != null && title != null && title.isNotEmpty) {
        result.add(
          AnalyticsGeofenceZone(
            id: key.toString(),
            title: title,
            center: LatLng(lat, lng),
            radiusMeters: radius > 0 ? radius : 100.0,
          ),
        );
      }
    });

    return result;
  }

  List<String> _enumerateDateKeys(DateTime start, DateTime end) {
    final keys = <String>[];
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);

    while (!cursor.isAfter(last)) {
      final y = cursor.year.toString().padLeft(4, '0');
      final m = cursor.month.toString().padLeft(2, '0');
      final d = cursor.day.toString().padLeft(2, '0');
      keys.add('$y-$m-$d');
      cursor = cursor.add(const Duration(days: 1));
    }
    return keys;
  }
}

class LegacyTasksAnalyticsDataSource implements AnalyticsDataSource {
  final FirebaseDatabase _database;

  LegacyTasksAnalyticsDataSource({FirebaseDatabase? database})
      : _database = database ?? FirebaseDatabase.instance;

  @override
  Future<List<AnalyticsEvent>> fetchEvents({
    required String childId,
    required DateTime start,
    required DateTime end,
  }) async {
    if (childId.trim().isEmpty) return const [];

    try {
      final childRef = _database.ref('children/$childId');
      final events = <AnalyticsEvent>[];

      final historySnap = await childRef.child('taskHistory').get();
      if (historySnap.exists && historySnap.value is Map) {
        final rawMap = Map<dynamic, dynamic>.from(historySnap.value as Map);
        rawMap.forEach((key, val) {
          if (val is! Map) return;
          if (val['isGoal'] == true) return;

          final finishedAt =
              int.tryParse(val['finishedAt']?.toString() ?? '0') ?? 0;
          if (finishedAt <= 0) return;

          final dt = DateTime.fromMillisecondsSinceEpoch(finishedAt);
          if (dt.isBefore(start) || dt.isAfter(end)) return;

          final status = val['status']?.toString() ?? 'completed';
          final title = val['title']?.toString() ?? 'Задание';
          final points = int.tryParse(val['points']?.toString() ?? '0') ?? 0;

          if (status == 'completed') {
            events.add(
              AnalyticsEvent(
                id: 'rtdb_task_done_${childId}_$key',
                childId: childId,
                category: AnalyticsCategory.tasks,
                type: 'task_completed',
                timestamp: dt,
                value: points.toDouble(),
                meta: {
                  'title': title,
                  'points': points,
                  'isLate': val['isLate'] == true,
                  'source': 'taskHistory',
                },
              ),
            );
          } else if (status == 'failed' || status == 'penalty') {
            events.add(
              AnalyticsEvent(
                id: 'rtdb_task_fail_${childId}_$key',
                childId: childId,
                category: AnalyticsCategory.tasks,
                type: 'task_failed',
                timestamp: dt,
                value: points.toDouble(),
                meta: {
                  'title': title,
                  'points': points,
                  'reason': status,
                  'source': 'taskHistory',
                },
              ),
            );
          }
        });
      }

      final tasksSnap = await childRef.child('tasks').get();
      if (tasksSnap.exists && tasksSnap.value is Map) {
        final rawTasks = Map<dynamic, dynamic>.from(tasksSnap.value as Map);
        rawTasks.forEach((key, val) {
          if (val is! Map) return;
          if (val['isGoal'] == true) return;

          final createdAt =
              int.tryParse(val['createdAt']?.toString() ?? '0') ?? 0;
          if (createdAt <= 0) return;

          final dt = DateTime.fromMillisecondsSinceEpoch(createdAt);
          if (dt.isBefore(start) || dt.isAfter(end)) return;

          events.add(
            AnalyticsEvent(
              id: 'rtdb_task_created_${childId}_$key',
              childId: childId,
              category: AnalyticsCategory.tasks,
              type: 'task_created',
              timestamp: dt,
              meta: {
                'title': val['title']?.toString() ?? 'Задание',
                'isDaily': val['isDaily'] == true,
                'source': 'tasks',
              },
            ),
          );
        });
      }

      events.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return events;
    } catch (e, st) {
      AppLogService.error(
        'LEGACY_TASKS_ANALYTICS',
        'Ошибка чтения истории задач для аналитики ($childId): $e',
        st,
      );
      return const [];
    }
  }
}

class CompositeAnalyticsDataSource implements AnalyticsDataSource {
  final List<AnalyticsDataSource> _sources;

  CompositeAnalyticsDataSource(this._sources);

  @override
  Future<List<AnalyticsEvent>> fetchEvents({
    required String childId,
    required DateTime start,
    required DateTime end,
  }) async {
    final lists = await Future.wait(
      _sources.map(
        (s) => s.fetchEvents(childId: childId, start: start, end: end),
      ),
    );

    final byId = <String, AnalyticsEvent>{};
    for (final list in lists) {
      for (final ev in list) {
        byId[ev.id] = ev;
      }
    }

    final merged = byId.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return merged;
  }
}

class AnalyticsService {
  final AnalyticsDataSource _dataSource;

  AnalyticsService({AnalyticsDataSource? dataSource})
      : _dataSource = dataSource ??
            CompositeAnalyticsDataSource([
              FirebaseAnalyticsDataSource(),
              LegacyLocationAnalyticsDataSource(),
              LegacyTasksAnalyticsDataSource(),
            ]);

  /// Формирует отчёт по запросу за период [start .. end]
  /// и сравнивает ключевые показатели с предыдущим интервалом той же длины.
  Future<ChildAnalyticsReport> buildReportForRange({
    required String childId,
    required DateTime start,
    required DateTime end,
  }) async {
    final normalizedStart = DateTime(start.year, start.month, start.day);
    final normalizedEnd = DateTime(
      end.year,
      end.month,
      end.day,
      23,
      59,
      59,
      999,
    );

    final periodDuration = normalizedEnd.difference(normalizedStart);
    final prevEnd = normalizedStart.subtract(const Duration(milliseconds: 1));
    final prevStart = prevEnd.subtract(periodDuration);

    final results = await Future.wait([
      _dataSource.fetchEvents(
        childId: childId,
        start: normalizedStart,
        end: normalizedEnd,
      ),
      _dataSource.fetchEvents(
        childId: childId,
        start: prevStart,
        end: prevEnd,
      ),
    ]);

    final currentEvents = results[0];
    final previousEvents = results[1];

    final daysCount = (normalizedEnd.difference(normalizedStart).inHours / 24)
        .ceil()
        .clamp(1, 366);

    final currentScreen = _calculateScreenTime(
      currentEvents,
      daysCount: daysCount,
      previousEvents: previousEvents,
    );
    final currentTasks = _calculateTasks(
      currentEvents,
      previousEvents: previousEvents,
    );
    final currentSchedules = _calculateSchedules(
      currentEvents,
      daysCount: daysCount,
    );
    final currentGeofences = _calculateGeofences(currentEvents);
    final series = _buildDailySeries(
      currentEvents,
      start: normalizedStart,
      daysCount: daysCount,
    );

    return ChildAnalyticsReport(
      childId: childId,
      startDate: normalizedStart,
      endDate: normalizedEnd,
      screenTime: currentScreen,
      tasks: currentTasks,
      schedules: currentSchedules,
      geofences: currentGeofences,
      dailySeries: series,
    );
  }

  ScreenTimeAnalytics _calculateScreenTime(
    List<AnalyticsEvent> events, {
    required int daysCount,
    required List<AnalyticsEvent> previousEvents,
  }) {
    int totalSec = 0;
    int unlockTotal = 0;
    int unlockApproved = 0;
    final Map<String, AppUsageItem> appMap = {};

    for (final ev in events) {
      if (ev.category != AnalyticsCategory.screenTime) continue;

      if (ev.type == 'app_usage' || ev.type == 'screen_active') {
        totalSec += ev.durationSec;
        final pkg = ev.meta['packageName']?.toString() ?? 'unknown';
        final name = ev.meta['appName']?.toString() ??
            (pkg == 'unknown' ? 'Приложение' : pkg);

        final prevItem = appMap[pkg];
        appMap[pkg] = AppUsageItem(
          packageName: pkg,
          appName: name,
          durationSec: (prevItem?.durationSec ?? 0) + ev.durationSec,
        );
      } else if (ev.type == 'unlock_request') {
        unlockTotal++;
        final status = ev.meta['status']?.toString() ?? '';
        if (status == 'approved' || status == 'granted') {
          unlockApproved++;
        }
      }
    }

    int prevTotalSec = 0;
    for (final ev in previousEvents) {
      if (ev.category == AnalyticsCategory.screenTime &&
          (ev.type == 'app_usage' || ev.type == 'screen_active')) {
        prevTotalSec += ev.durationSec;
      }
    }

    double? deltaPercent;
    if (prevTotalSec > 0) {
      deltaPercent = ((totalSec - prevTotalSec) / prevTotalSec) * 100.0;
    }

    final sortedApps = appMap.values.toList()
      ..sort((a, b) => b.durationSec.compareTo(a.durationSec));

    return ScreenTimeAnalytics(
      totalDurationSec: totalSec,
      avgDailyDurationSec: totalSec / daysCount,
      deltaPercentVsPrevious: deltaPercent,
      unlockRequestsTotal: unlockTotal,
      unlockRequestsApproved: unlockApproved,
      topApps: sortedApps.take(5).toList(),
    );
  }

  TasksAnalytics _calculateTasks(
    List<AnalyticsEvent> events, {
    required List<AnalyticsEvent> previousEvents,
  }) {
    final summary = _summarizeTasks(events);
    final prevSummary = _summarizeTasks(previousEvents);

    final double? deltaRate =
        (summary.totalTasks > 0 && prevSummary.totalTasks > 0)
            ? summary.completionRatePercent - prevSummary.completionRatePercent
            : null;

    return TasksAnalytics(
      totalTasks: summary.totalTasks,
      completedOnTime: summary.completedOnTime,
      completedLate: summary.completedLate,
      overdueOrFailed: summary.overdueOrFailed,
      completionRatePercent: summary.completionRatePercent,
      deltaRateVsPrevious: deltaRate,
    );
  }

  TasksAnalytics _summarizeTasks(List<AnalyticsEvent> events) {
    int total = 0;
    int onTime = 0;
    int late = 0;
    int failed = 0;

    for (final ev in events) {
      if (ev.category != AnalyticsCategory.tasks) continue;
      switch (ev.type) {
        case 'task_assigned':
        case 'task_created':
          total++;
          break;
        case 'task_completed':
          final isLate = ev.meta['isLate'] == true;
          if (isLate) {
            late++;
          } else {
            onTime++;
          }
          break;
        case 'task_overdue':
        case 'task_failed':
        case 'task_rejected':
          failed++;
          break;
      }
    }

    final doneCount = onTime + late;
    final denominator = total > 0 ? total : (doneCount + failed);
    final rate = denominator > 0 ? (doneCount / denominator) * 100.0 : 0.0;

    return TasksAnalytics(
      totalTasks: denominator,
      completedOnTime: onTime,
      completedLate: late,
      overdueOrFailed: failed,
      completionRatePercent: rate,
      deltaRateVsPrevious: null,
    );
  }

  SchedulesAnalytics _calculateSchedules(
    List<AnalyticsEvent> events, {
    required int daysCount,
  }) {
    int activations = 0;
    int violations = 0;
    int bypassAttempts = 0;
    final Map<String, int> presetCounts = {};

    for (final ev in events) {
      if (ev.category != AnalyticsCategory.schedules) continue;
      switch (ev.type) {
        case 'preset_activated':
        case 'schedule_profile_activated':
          activations++;
          final preset = ev.meta['presetName']?.toString() ??
              ev.meta['profileName']?.toString() ??
              'Сценарий';
          presetCounts[preset] = (presetCounts[preset] ?? 0) + 1;
          break;
        case 'schedule_violation':
        case 'limit_exceeded':
          violations++;
          break;
        case 'bypass_attempt':
        case 'admin_disable_attempt':
          bypassAttempts++;
          break;
      }
    }

    final incidents = violations + bypassAttempts;
    final rawCompliance = 100.0 - (incidents * 5.0);
    final compliance = rawCompliance.clamp(0.0, 100.0).toDouble();

    return SchedulesAnalytics(
      presetActivations: activations,
      scheduleViolations: violations,
      bypassAttempts: bypassAttempts,
      compliancePercent: compliance,
      presetUsageCount: presetCounts,
    );
  }

  GeofencesAnalytics _calculateGeofences(List<AnalyticsEvent> events) {
    int distanceMeters = 0;
    int zoneEvents = 0;
    int zoneTimeSec = 0;
    final Map<String, int> byZone = {};

    for (final ev in events) {
      if (ev.category != AnalyticsCategory.geofences) continue;
      switch (ev.type) {
        case 'route_distance':
        case 'movement_segment':
          distanceMeters += ev.value > 0
              ? ev.value.round()
              : (ev.meta['distanceMeters'] as num?)?.round() ?? 0;
          break;
        case 'geofence_enter':
        case 'geofence_exit':
          zoneEvents++;
          break;
        case 'geofence_dwell':
          if (ev.durationSec > 0) {
            zoneTimeSec += ev.durationSec;
            final zoneName = ev.meta['zoneName']?.toString() ?? 'Геозона';
            byZone[zoneName] = (byZone[zoneName] ?? 0) + ev.durationSec;
          }
          break;
      }
    }

    return GeofencesAnalytics(
      totalDistanceMeters: distanceMeters,
      zoneEventsCount: zoneEvents,
      timeInZonesSec: zoneTimeSec,
      timeByZoneSec: byZone,
    );
  }

  List<DailyMetricPoint> _buildDailySeries(
    List<AnalyticsEvent> events, {
    required DateTime start,
    required int daysCount,
  }) {
    final Map<String, _DayAccumulator> buckets = {};

    for (int i = 0; i < daysCount; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      buckets[_dayKey(day)] = _DayAccumulator(day);
    }

    for (final ev in events) {
      final key = _dayKey(ev.timestamp);
      final acc = buckets[key];
      if (acc == null) continue;

      if (ev.category == AnalyticsCategory.screenTime &&
          (ev.type == 'app_usage' || ev.type == 'screen_active')) {
        acc.screenTimeSec += ev.durationSec;
      } else if (ev.category == AnalyticsCategory.tasks &&
          ev.type == 'task_completed') {
        acc.completedTasks += 1;
      } else if (ev.category == AnalyticsCategory.geofences &&
          (ev.type == 'route_distance' || ev.type == 'movement_segment')) {
        acc.distanceMeters += ev.value > 0
            ? ev.value.round()
            : (ev.meta['distanceMeters'] as num?)?.round() ?? 0;
      }
    }

    return buckets.values
        .map(
          (a) => DailyMetricPoint(
            day: a.day,
            screenTimeSec: a.screenTimeSec,
            completedTasks: a.completedTasks,
            distanceMeters: a.distanceMeters,
          ),
        )
        .toList();
  }

  String _dayKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _DayAccumulator {
  final DateTime day;
  int screenTimeSec = 0;
  int completedTasks = 0;
  int distanceMeters = 0;

  _DayAccumulator(this.day);
}