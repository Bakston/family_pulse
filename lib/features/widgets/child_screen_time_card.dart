import 'package:material_ui/material_ui.dart';

import '../../core/services/app_control_service.dart';

class ChildScreenTimeCard extends StatelessWidget {
  final String childName;
  final Map<dynamic, dynamic> childData;
  final VoidCallback onConfigurePressed;

  const ChildScreenTimeCard({
    super.key,
    required this.childName,
    required this.childData,
    required this.onConfigurePressed,
  });

  static const List<Color> _paletteColors = [
    Colors.deepPurple,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.teal,
    Colors.pink,
    Colors.indigo,
  ];

  String _formatDurationRu(int minutes) {
    if (minutes <= 0) return '0 мин';
    if (minutes < 60) return '$minutes мин';
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1).replaceAll('.', ',')} ч';
  }

  String _todayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$h:$min';
  }

  DateTime? _parseToDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        raw < 10000000000 ? raw * 1000 : raw,
      );
    }
    if (raw is num) {
      final v = raw.toInt();
      return DateTime.fromMillisecondsSinceEpoch(
        v < 10000000000 ? v * 1000 : v,
      );
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    final asInt = int.tryParse(str);
    if (asInt != null) {
      return DateTime.fromMillisecondsSinceEpoch(
        asInt < 10000000000 ? asInt * 1000 : asInt,
      );
    }
    if (RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(str)) {
      final parts = str.split(':').map(int.parse).toList();
      final now = DateTime.now();
      return DateTime(
        now.year,
        now.month,
        now.day,
        parts[0],
        parts[1],
        parts.length > 2 ? parts[2] : 0,
      );
    }
    return DateTime.tryParse(str)?.toLocal();
  }

  List _extractTodayLaunches({
    required String packageKey,
    required Map<dynamic, dynamic> appMap,
  }) {
    final now = DateTime.now();
    final todayStr = _todayKey(now);
    final rawCandidates = <dynamic>[];

    void collectFrom(dynamic source) {
      if (source is List<dynamic>) {
        rawCandidates.addAll(source);
      } else if (source is Map) {
        rawCandidates.addAll(source.values);
      }
    }

    collectFrom(appMap['launchTimes']);
    collectFrom(appMap['launches']);
    collectFrom(appMap['sessions']);

    if (childData['screenTimeLogs'] is Map) {
      final logsByDate = Map<dynamic, dynamic>.from(
        childData['screenTimeLogs'] as Map,
      );
      final dayNode = logsByDate[todayStr];
      if (dayNode is Map) {
        final dayMap = Map<dynamic, dynamic>.from(dayNode);
        collectFrom(dayMap[packageKey]);
      }
    }

    final result = [];

    for (final entry in rawCandidates) {
      if (entry == null) continue;

      if (entry is Map) {
        final m = Map<dynamic, dynamic>.from(entry);
        final startDt = _parseToDateTime(
          m['startAt'] ?? m['startedAt'] ?? m['timestamp'] ?? m['time'],
        );
        if (startDt == null) continue;
        if (startDt.year != now.year ||
            startDt.month != now.month ||
            startDt.day != now.day) {
          continue;
        }
        final endDt = _parseToDateTime(m['endAt'] ?? m['endedAt']);
        final durMin = int.tryParse(m['durationMinutes']?.toString() ?? '') ??
            (endDt != null && endDt.isAfter(startDt)
                ? endDt.difference(startDt).inMinutes
                : null);

        result.add({
          'start': startDt,
          'end': endDt,
          'durationMinutes': durMin,
        });
      } else {
        final dt = _parseToDateTime(entry);
        if (dt == null) continue;
        if (dt.year != now.year || dt.month != now.month || dt.day != now.day) {
          continue;
        }
        result.add({
          'start': dt,
          'end': null,
          'durationMinutes': null,
        });
      }
    }

    result.sort(
      (a, b) => (b['start'] as DateTime).compareTo(a['start'] as DateTime),
    );
    return result;
  }

  void _openAppLaunchesSheet(
    BuildContext context,
    Map<String, dynamic> appItem,
  ) {
    final launches =
        (appItem['launches'] as List?) ?? const [];
    final appName = appItem['appName'] as String;
    final category = appItem['category'] as String;
    final totalMins = appItem['minutes'] as int;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  appName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$category • За сегодня: ${_formatDurationRu(totalMins)}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Divider(height: 20),
                Expanded(
                  child: launches.isEmpty
                      ? const Center(
                          child: Text(
                            'Тайминг запусков за сегодня пока не зафиксирован.\n'
                            'Добавьте запись времени запуска при открытии приложения на устройстве ребёнка.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                              height: 1.4,
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: launches.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final launch = launches[idx];
                            final start = launch['start'] as DateTime;
                            final end = launch['end'] as DateTime?;
                            final dur = launch['durationMinutes'] as int?;

                            final timeLabel = end != null
                                ? '${_formatClock(start)} — ${_formatClock(end)}'
                                : 'Запуск в ${_formatClock(start)}';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.schedule_rounded,
                                color: Colors.indigo.shade600,
                                size: 20,
                              ),
                              title: Text(
                                timeLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                  color: Colors.black87,
                                ),
                              ),
                              trailing: dur != null && dur > 0
                                  ? Text(
                                      _formatDurationRu(dur),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: Colors.blue.shade700,
                                      ),
                                    )
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openDetailsSheet(BuildContext context, List<dynamic> rawCategories) {
    final categories = rawCategories
        .whereType()
        .map((c) => Map<String, dynamic>.from(c))
        .toList();
    final titleById = <String, String>{};
    for (final c in categories) {
      titleById[c['id'].toString()] = c['title'].toString();
    }

    final List appsList = [];
    if (childData['installedApps'] is Map) {
      final appsMap = Map<dynamic, dynamic>.from(
        childData['installedApps'] as Map,
      );
      appsMap.forEach((key, val) {
        final keyStr = key.toString();
        if (keyStr.startsWith('_') || val is! Map) return;
        final appMap = Map<dynamic, dynamic>.from(val);
        final mins =
            int.tryParse(appMap['timeSpentMinutes']?.toString() ?? '0') ?? 0;
        if (mins > 0) {
          final rawCat = appMap['category']?.toString() ?? 'other';
          appsList.add({
            'packageKey': keyStr,
            'appName': appMap['appName']?.toString() ?? 'Приложение',
            'category': titleById[rawCat] ?? 'Прочее',
            'minutes': mins,
            'launches': _extractTodayLaunches(
              packageKey: keyStr,
              appMap: appMap,
            ),
          });
        }
      });
    }

    appsList.sort(
      (a, b) => (b['minutes'] as int).compareTo(a['minutes'] as int),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Экранное время: $childName',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Нажмите на приложение, чтобы посмотреть тайминг запусков за сегодня',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Divider(height: 20),
                Expanded(
                  child: appsList.isEmpty
                      ? const Center(
                          child: Text(
                            'Сегодня приложения ещё не использовались',
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: appsList.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final item = appsList[idx];
                            final mins = item['minutes'] as int;
                            final launches =
                                item['launches'] as List;

                            return Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                onTap: () => _openAppLaunchesSheet(context, item),
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    item['appName'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  subtitle: Text(
                                    launches.isNotEmpty
                                        ? '${item['category']} • Запусков: ${launches.length}'
                                        : item['category'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _formatDurationRu(mins),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: Colors.black45,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = AppControlService.getOrderedCategories(childData);
    final catStats = AppControlService.calculateCategoryMinutes(childData);
    final totalMins = catStats['total'] ?? 0;

    return Card(
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetailsSheet(context, categories),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.indigo,
                          size: 20,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Экранное время сегодня',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.black45,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...List.generate(categories.length, (idx) {
                  final cat = categories[idx];
                  final catId = cat['id'].toString();
                  final catTitle = cat['title'].toString();
                  final mins = catStats[catId] ?? 0;
                  final color = _paletteColors[idx % _paletteColors.length];
                  final double ratio = totalMins > 0
                      ? (mins / totalMins).clamp(0.0, 1.0)
                      : 0.0;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            catTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            _formatDurationRu(mins),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(color),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Итого:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      AppControlService.formatTotalDuration(totalMins),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.indigo.shade700,
                      side: BorderSide(color: Colors.indigo.shade200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onConfigurePressed,
                    icon: const Icon(Icons.phonelink_lock_rounded, size: 18),
                    label: const Text(
                      'Настроить экранное время',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}