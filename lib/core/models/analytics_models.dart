enum AnalyticsPeriodPreset {
  week('7 дней', 7),
  month('30 дней', 30);

  final String label;
  final int days;

  const AnalyticsPeriodPreset(this.label, this.days);
}

enum AnalyticsCategory {
  screenTime,
  tasks,
  schedules,
  geofences,
}

class AnalyticsEvent {
  final String id;
  final String childId;
  final AnalyticsCategory category;
  final String type;
  final DateTime timestamp;
  final int durationSec;
  final double value;
  final Map<String, dynamic> meta;

  const AnalyticsEvent({
    required this.id,
    required this.childId,
    required this.category,
    required this.type,
    required this.timestamp,
    this.durationSec = 0,
    this.value = 0,
    this.meta = const {},
  });

  factory AnalyticsEvent.fromMap(String id, Map<dynamic, dynamic> raw) {
    final map = Map<String, dynamic>.from(raw);
    final rawTs = map['timestampMs'] ?? map['timestamp'] ?? map['createdAt'];

    DateTime parsedDate = DateTime.now();
    if (rawTs is int) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is num) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(rawTs.toInt());
    } else if (rawTs is String && rawTs.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawTs) ??
          DateTime.fromMillisecondsSinceEpoch(int.tryParse(rawTs) ?? 0);
    }

    AnalyticsCategory cat = AnalyticsCategory.screenTime;
    final rawCat = map['category']?.toString() ?? '';
    switch (rawCat) {
      case 'tasks':
      case 'task':
        cat = AnalyticsCategory.tasks;
        break;
      case 'schedules':
      case 'schedule':
      case 'protection':
        cat = AnalyticsCategory.schedules;
        break;
      case 'geofences':
      case 'geofence':
      case 'location':
        cat = AnalyticsCategory.geofences;
        break;
      default:
        cat = AnalyticsCategory.screenTime;
    }

    final rawMeta = map['meta'];
    final metaMap = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : <String, dynamic>{};

    return AnalyticsEvent(
      id: id,
      childId: map['childId']?.toString() ?? '',
      category: cat,
      type: map['type']?.toString() ?? '',
      timestamp: parsedDate,
      durationSec: (map['durationSec'] as num?)?.toInt() ?? 0,
      value: (map['value'] as num?)?.toDouble() ?? 0,
      meta: metaMap,
    );
  }
}

class AppUsageItem {
  final String packageName;
  final String appName;
  final int durationSec;

  const AppUsageItem({
    required this.packageName,
    required this.appName,
    required this.durationSec,
  });
}

class DailyMetricPoint {
  final DateTime day;
  final int screenTimeSec;
  final int completedTasks;
  final int distanceMeters;

  const DailyMetricPoint({
    required this.day,
    required this.screenTimeSec,
    required this.completedTasks,
    required this.distanceMeters,
  });
}

class ScreenTimeAnalytics {
  final int totalDurationSec;
  final double avgDailyDurationSec;
  final double? deltaPercentVsPrevious;
  final int unlockRequestsTotal;
  final int unlockRequestsApproved;
  final List<AppUsageItem> topApps;

  const ScreenTimeAnalytics({
    required this.totalDurationSec,
    required this.avgDailyDurationSec,
    required this.deltaPercentVsPrevious,
    required this.unlockRequestsTotal,
    required this.unlockRequestsApproved,
    required this.topApps,
  });
}

class TasksAnalytics {
  final int totalTasks;
  final int completedOnTime;
  final int completedLate;
  final int overdueOrFailed;
  final double completionRatePercent;
  final double? deltaRateVsPrevious;

  const TasksAnalytics({
    required this.totalTasks,
    required this.completedOnTime,
    required this.completedLate,
    required this.overdueOrFailed,
    required this.completionRatePercent,
    required this.deltaRateVsPrevious,
  });
}

class SchedulesAnalytics {
  final int presetActivations;
  final int scheduleViolations;
  final int bypassAttempts;
  final double compliancePercent;
  final Map<String, int> presetUsageCount;

  const SchedulesAnalytics({
    required this.presetActivations,
    required this.scheduleViolations,
    required this.bypassAttempts,
    required this.compliancePercent,
    required this.presetUsageCount,
  });
}

class GeofencesAnalytics {
  final int totalDistanceMeters;
  final int zoneEventsCount;
  final int timeInZonesSec;
  final Map<String, int> timeByZoneSec;

  const GeofencesAnalytics({
    required this.totalDistanceMeters,
    required this.zoneEventsCount,
    required this.timeInZonesSec,
    required this.timeByZoneSec,
  });
}

class ChildAnalyticsReport {
  final String childId;
  final DateTime startDate;
  final DateTime endDate;
  final ScreenTimeAnalytics screenTime;
  final TasksAnalytics tasks;
  final SchedulesAnalytics schedules;
  final GeofencesAnalytics geofences;
  final List<DailyMetricPoint> dailySeries;

  const ChildAnalyticsReport({
    required this.childId,
    required this.startDate,
    required this.endDate,
    required this.screenTime,
    required this.tasks,
    required this.schedules,
    required this.geofences,
    required this.dailySeries,
  });
}